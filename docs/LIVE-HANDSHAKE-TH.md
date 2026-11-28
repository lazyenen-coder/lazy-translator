# Live 0.4.1: startup handshake diagnosis

## หลักฐานจาก iPhone

ผู้ใช้ติดตั้ง Live ผ่าน AltStore และเห็น `Ready · host container only` แต่ PiP ขึ้น OCR DISCONNECTED จากนั้นระบบแจ้งว่า Live OCR หยุดเพราะ `Open Lazy Translator Beta and tap Prepare OCR before starting broadcast.`

จากโค้ด ข้อความนี้แปลว่า extension สร้าง mailbox ได้ แต่ guard รวมของ control ล้มเหลว (อ่านไม่ได้/ไม่มีไฟล์, running=false หรือ age>=8s) ไม่ยืนยันว่า OCR หรือ live IPC ผ่าน และยังบอกไม่ได้ว่าข้อใดเป็นสาเหตุจริง host/extension อาจยังไม่ได้อ่าน control เดียวกัน ต้องดู error รุ่นใหม่ ไม่ถือว่าปรับ timeout แล้วพิสูจน์ root cause ได้

## การแก้

- Host ต้องเขียน control และอ่านกลับด้วย session เดียวกันให้ผ่านก่อนขึ้น Prepared หากล้มเหลวขึ้น Session preparation failed และมี code ใน Diagnostics ไม่แสดงว่าพร้อมเฉย ๆ
- ช่วงเปิด system picker ยอมรับ prepared control อายุไม่เกิน 120s (เดิม 8s) เพราะผู้ใช้ต้องเปิด PiP/ย้ายหน้าต่าง/รอ countdown
- หลังเชื่อมต่อมี grace 12s สำหรับ ACK แล้วต้องมี host heartbeat ไม่เกิน 20s คำสั่ง Stop และ session replacement ยังหยุดทันที ไม่มีการต่ออายุการยินยอมแบบไม่จำกัด
- Extension ส่ง ACK ก่อนรอผล OCR แต่จะทำ OCR เฉพาะเมื่อ heartbeat สด ไม่ใช้คำสั่งเตรียมเก่าเพื่อประมวลผลภาพต่อ
- แยก CONTROL_MISSING, CONTROL_READ_FAILED domain#code, CONTROL_SCHEMA_MISMATCH, CONTROL_STOPPED, PREPARE_EXPIRED, SESSION_REPLACED และ HOST_HEARTBEAT_EXPIRED พร้อมอายุ control/Group ID เท่าที่เกี่ยวข้อง ไม่มี OCR text หรือภาพใน log error นี้
- ปุ่ม Reset / Start session ใช้ได้เมื่อการเชื่อมต่อล้มเหลว ไม่ติด disabled ตลอด และแก้ปุ่มเปิด system picker ให้สีขาวบนพื้นเทาเพื่อมองเห็นใน dark UI
- แก้คำสั่งที่ยังเรียก Beta/Prepare เป็นชื่อ Live/ปุ่มปัจจุบัน

แอปพื้นฐาน, PiP controller/renderer ทั้งพื้นฐานและ Beta, Vision pipeline, sample retention และ standalone OCR fallback ไม่ได้แก้ ไม่มีการเปลี่ยน certificate/profile/Group ID ไม่มี translation ไม่มี screenshot ถูกเก็บ/ส่ง

## ทดสอบ

1. ใช้ AltStore นำเข้า Live 0.4.1 เป็นการอัปเดต Live เดิม ไม่เพิ่มช่องติดตั้ง ไม่ลบ basic/AltStore ไม่ถอด extension หรือ entitlement หากขอ revoke/replace certificate ให้หยุดก่อน
2. เปิด Live (ดู Diagnostics เพื่ออ่านรายละเอียด) กด Stop OCR and PiP จากนั้น Start OCR session ต้องไม่มี Session preparation failed ถ้ามีให้ส่ง code นั้น
3. กด Start PiP วางทั้งหน้าต่างครึ่งล่าง แล้วแตะปุ่มระบบสีขาวหรือใช้ Control Center เลือก Lazy Translator Live OCR และ Start Broadcast ภายใน 120s
4. หากกลับ Live ต้องเห็น extension packet received/Connected ซึ่งยืนยัน ACK เท่านั้น เปิด Douban และเปลี่ยนย่อหน้าต่างกัน จึงตรวจว่าข้อความจีนเข้า PiP จริงและต่อเนื่องเกิน 20s
5. ถ้าหยุด ให้จด exact error code + age ที่ระบบแสดง และ Group ID ใน Diagnostics ฝั่ง host เพื่อเปรียบเทียบ (ไม่ส่ง Apple ID, profiles, keys หรือ screenshot ของเนื้อหาที่ capture)
6. CONTROL_MISSING ยังไม่ใช่แค่กดช้า: ถ้า host read-back ผ่านแต่ extension หาไฟล์ไม่พบ ต้องตรวจ Group ID/profile ของสองฝั่งและไฟล์ร่วมจริงต่อ อย่าลองซ้ำไปเรื่อย ๆ หรือถอด entitlement

CI/build ผ่านไม่ยืนยันว่า startup/IPC รุ่นใหม่นี้ผ่าน iPhone จริง ต้องรอผลจากผู้ใช้
