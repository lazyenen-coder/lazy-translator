import Foundation
import Network
#if SWIFT_PACKAGE
import OCRCore
#endif

// Public Network APIs. Bound to 127.0.0.1 ONLY; no LAN, Bonjour, URLSession, or external service.
// Images exist only as bounded encrypted messages in memory; no image file paths exist here.
final class LoopbackFrameServer {
    private let queue = DispatchQueue(label: "LazyTranslator.visual.receiver", qos: .utility)
    private var listener: NWListener?
    private var connection: NWConnection?
    private var generation = UUID()
    private var sequence = -1
    func start(session: UUID, key: Data, ready: @escaping (UInt16) -> Void,
               frame: @escaping (VisualPacket) -> Void, failed: @escaping (String) -> Void) throws {
        stop()
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        let listener = try NWListener(using: parameters, on: .any)
        self.listener = listener
        let generation = self.generation
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            guard let self, self.generation == generation else { return }
            if case .ready = state, let port = listener?.port {
                DispatchQueue.main.async { ready(port.rawValue) }
            } else if case .failed = state {
                DispatchQueue.main.async { failed("Local frame listener failed") }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self, self.generation == generation, self.connection == nil else { connection.cancel(); return }
            self.connection = connection
            connection.stateUpdateHandler = { [weak self, weak connection] state in
                guard let self, let connection else { return }
                if case .ready = state { self.receive(connection, session: session, key: key, generation: generation, frame: frame) }
                else if case .failed = state { self.close(connection) }
                else if case .cancelled = state { self.close(connection) }
            }
            connection.start(queue: self.queue)
        }
        listener.start(queue: queue)
    }
    func stop() {
        // All calls originate on main; state cleanup is serialized with incoming frames.
        let oldListener = listener; listener = nil
        queue.sync {
            generation = UUID(); sequence = -1
            connection?.cancel(); connection = nil
        }
        oldListener?.cancel()
    }
    private func close(_ connection: NWConnection) {
        connection.cancel()
        if self.connection === connection { self.connection = nil }
    }
    private func read(_ connection: NWConnection, count: Int, collected: Data = Data(),
                      completion: @escaping (Data?) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: count - collected.count) { [weak self] data, _, done, error in
            guard let self else { return }
            var accumulated = collected
            if let data { accumulated.append(data) }
            if accumulated.count == count { completion(accumulated) }
            else if done || error != nil { completion(nil) }
            else { self.read(connection, count: count, collected: accumulated, completion: completion) }
        }
    }
    private func receive(_ connection: NWConnection, session: UUID, key: Data, generation: UUID,
                         frame: @escaping (VisualPacket) -> Void) {
        guard self.generation == generation else { close(connection); return }
        let deadlineToken = UUID()
        var finished = false
        queue.asyncAfter(deadline: .now() + 5) { [weak self, weak connection] in
            _ = deadlineToken
            if !finished, let connection { self?.close(connection) }
        }
        read(connection, count: 4) { [weak self] header in
            guard let self, let header else { finished = true; self?.close(connection); return }
            let count = header.reduce(0) { $0 * 256 + Int($1) }
            guard count >= 28, count <= VisualWire.maximumBytes else { finished = true; self.close(connection); return }
            self.read(connection, count: count) { [weak self] bytes in
                finished = true
                guard let self, self.generation == generation, let bytes else { self?.close(connection); return }
                do {
                    let packet = try VisualWire.open(bytes, key: key, session: session, after: self.sequence, now: Date())
                    self.sequence = packet.sequence
                    DispatchQueue.main.async { [weak self] in
                        guard let self else { return }
                        frame(packet)
                        self.queue.async {
                            guard self.generation == generation else { self.close(connection); return }
                            // ACK only after the host accepts the frame: at most one frame in flight.
                            connection.send(content: Data([1]), completion: .contentProcessed { error in
                                if error != nil { self.close(connection) }
                                else { self.receive(connection, session: session, key: key, generation: generation, frame: frame) }
                            })
                        }
                    }
                } catch { self.close(connection) }
            }
        }
    }
}

final class LoopbackFrameSender {
    private let queue = DispatchQueue(label: "LazyTranslator.visual.sender", qos: .utility)
    private var connection: NWConnection?
    private var ready = false
    private var inFlight = false
    private var generation = UUID()
    private var configuration = ""
    private var transfer = UUID()
    func offer(_ packet: VisualPacket, port: UInt16, key: Data) {
        queue.async { [weak self] in
            guard let self, key.count == 32, port > 0, let endpointPort = NWEndpoint.Port(rawValue: port) else { return }
            let configuration = "\(packet.session.uuidString):\(port)"
            if self.configuration != configuration || self.connection == nil {
                self.connection?.cancel(); self.ready = false; self.inFlight = false
                self.configuration = configuration; self.generation = UUID()
                let connection = NWConnection(host: .ipv4(.loopback), port: endpointPort, using: .tcp)
                self.connection = connection
                let generation = self.generation
                connection.stateUpdateHandler = { [weak self] state in
                    guard let self, self.generation == generation else { return }
                    if case .ready = state { self.ready = true }
                    else if case .failed = state { self.connection?.cancel(); self.connection = nil; self.ready = false; self.inFlight = false }
                }
                connection.start(queue: self.queue)
            }
            guard self.ready, !self.inFlight, let connection = self.connection else { return }
            do {
                let bytes = try VisualWire.seal(packet, key: key)
                var length = UInt32(bytes.count).bigEndian
                let header = withUnsafeBytes(of: &length) { Data($0) }
                self.inFlight = true
                self.transfer = UUID()
                let transfer = self.transfer
                let generation = self.generation
                self.queue.asyncAfter(deadline: .now() + 5) { [weak self] in
                    guard let self, self.generation == generation, self.transfer == transfer, self.inFlight else { return }
                    connection.cancel(); self.connection = nil; self.ready = false; self.inFlight = false
                }
                connection.send(content: header + bytes, completion: .contentProcessed { [weak self] error in
                    guard let self, self.generation == generation else { return }
                    if error != nil { connection.cancel(); self.connection = nil; self.inFlight = false; return }
                    connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [weak self] data, _, _, error in
                        guard let self, self.generation == generation else { return }
                        self.inFlight = false
                        if error != nil || data != Data([1]) { connection.cancel(); self.connection = nil; self.ready = false }
                    }
                })
            } catch { self.inFlight = false }
        }
    }
    func stop() { queue.async { [weak self] in self?.generation = UUID(); self?.connection?.cancel(); self?.connection = nil; self?.ready = false; self?.inFlight = false } }
}
