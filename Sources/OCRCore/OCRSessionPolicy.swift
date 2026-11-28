import Foundation

public enum OCRSessionPolicy {
    public static let prepareWindow: TimeInterval = 120
    public static let heartbeatTimeout: TimeInterval = 20
    public static let handshakeGrace: TimeInterval = 12
    public static func rejection(running: Bool, updated: Date, now: Date, starting: Bool,
                                 connectedFor: TimeInterval = 0) -> String? {
        guard running else { return "CONTROL_STOPPED" }
        let age = now.timeIntervalSince(updated)
        guard age >= -5 else { return "CONTROL_CLOCK_INVALID" }
        if starting { return age <= prepareWindow ? nil : "PREPARE_EXPIRED" }
        if connectedFor < handshakeGrace { return nil }
        return age <= heartbeatTimeout ? nil : "HOST_HEARTBEAT_EXPIRED"
    }
}
