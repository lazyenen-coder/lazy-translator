# Phase 3 — Chinese Screen OCR (Beta)

## สถานะหลักฐาน

- ผู้ใช้ยืนยันแล้ว: แอปพื้นฐาน/PiP เหนือ Douban ปรับขนาด ย้ายตำแหน่ง และ counter ทำงานเบื้องหลัง บัญชี Apple ฟรี
- ผู้ใช้ยืนยันแล้ว: ReplayKit รุ่นเดิมรับ 30 valid video frames โดย Sideloadly v0.72 พร้อม `FRAME_PROBE_PASS`
- Phase 3 นี้เพิ่มโค้ดใหม่: ผลทดสอบเดิมยังไม่ยืนยัน Vision OCR, ภาษา/ลำดับข้อความ, mailbox, Beta PiP หรือหน่วยความจำของรุ่นนี้
- ผล CI ของแต่ละ commit ให้ตรวจที่ GitHub Actions; build ผ่านไม่ใช่การทดสอบบน iPhone

## แยกจากแอปที่ทำงานแล้ว

`LazyTranslator` ใช้ Sources/App เดิมทั้งหมด ไม่แก้ไฟล์เหล่านั้น ส่วน `LazyTranslatorExperimental` ใช้ Sources/Beta แยก และแสดงชื่อ **Lazy Translator Beta** พร้อม extension **Lazy Translator Beta OCR** Bundle IDs ยังแยกจากแอปพื้นฐานตามเดิม

## การทำงาน

Extension ใช้ `VNRecognizeTextRequest` revision 3, accurate, `zh-Hans` และ `zh-Hant` โดยตรวจ supported languages ตอนเริ่มงาน หากขาดภาษาใดจะรายงานล้มเหลว ไม่แกล้งทำงานด้วยภาษาอื่น Capture เฉพาะ **ด้านบน 48% ของหน้าจอแนวตั้งหรือแนวนอนหลังปรับ orientation** และลดด้านยาวของภาพที่ส่ง Vision ให้ไม่เกิน 1280 pixels

คัดเลือกไม่เกิน 1 เฟรม/วินาทีด้วย monotonic clock ทำงาน serial และถือ source buffer ได้หนึ่งเฟรมพร้อมกันเท่านั้น ถ้า Vision ช้าจะทิ้งเฟรมใหม่ ไม่สะสมคิว ใช้ autoreleasepool และไม่เก็บรูปภาพ ประมวลผล SHA256 ของ crop ที่ลดขนาดใน RAM: ภาพเหมือนเดิมข้าม Vision, ข้อความเหมือนเดิมไม่เพิ่ม revision ไม่มีการแฮชส่งออกและไม่มี screenshot บันทึกไว้

เรียงข้อความแนวนอนจากบนลงล่าง ซ้ายไปขวา แยกคอลัมน์เมื่อมีช่องว่างชัด และเก็บ newline/paragraph gap ตาม geometry ใช้ confidence ขั้นต่ำ 0.25 ไม่ใช่ document parser: layout ซับซ้อน, แนวตั้งขวาไปซ้าย, ตัวเล็ก, ตาราง และคอลัมน์ที่ไม่มี gutter อาจเรียงผิดหรืออ่านตก ต้องทดสอบจริง ไม่มีการแปลภาษา

## กันอ่าน PiP ซ้ำ

วาง PiP **ทั้งหน้าต่างในครึ่งล่างของจอ** รวมตอนปรับขนาด จึงไม่เข้า crop บน 48% เว้นช่องว่าง 2% การตรวจภาพเปลี่ยนคิดเฉพาะ crop จึงไม่ถูกรบกวนจาก counter ใน PiP ด้านล่าง ก่อนย้าย PiP หรือหมุนจอให้หยุด capture แล้วจัดตำแหน่งใหม่

นี่เป็นเงื่อนไขพื้นที่ที่ผู้ใช้ต้องรักษา ไม่ใช่ระบบติดตาม PiP อัตโนมัติ Public API ไม่ให้ host ตรวจตำแหน่ง PiP บนหน้าจอ จึงไม่รับประกันการกัน feedback หากลาก PiP เข้า capture area ไม่ใช้ private API หรือการจับตำแหน่งหน้าต่างระบบ ใน App Groups mode จะสั่ง suppress OCR เมื่อ Beta อยู่ foreground เพื่อไม่อ่านข้อความจาก inline preview ของตัวเอง แล้วกลับมาจับเมื่อออกไปแอปอื่น (ต้องทดสอบบนเครื่อง) ใน standalone อย่าเปิด synthetic Chinese display test ระหว่าง capture

## IPC และบัญชีฟรี

เส้นทางมาตรฐานของ Apple คือ App Groups พร้อม entitlement/profile ที่ตรงกันของทั้ง host และ extension **ยังไม่มีหลักฐานว่า Apple Account/Sideloadly ของผู้ใช้ provision กลุ่มได้** จึงไม่เปิดกลุ่มใน IPA ปกติ และไม่ใส่ group ID ปลอมให้เหมือนพร้อมใช้งาน

- Default Beta: OCR ใน extension ได้ แต่ **ไม่ส่งข้อความสดเข้า PiP** รัน 20 วินาทีแล้วหยุดโดยตั้งใจพร้อม `OCR_PROBE_DONE`, จำนวน attempts/skipped/changes และตัวอย่างข้อความไม่เกิน 500 ตัวอักษรใน system diagnostic ข้อความใน error อาจถูกระบบแสดงหรือลง diagnostic logs; แอปไม่บันทึกประวัติ OCR และไม่ log เนื้อหาเอง หาก iOS แสดงข้อความทั่วไปอย่างเดียวผลอ่านอักษรยังไม่ยืนยัน
- Optional App Groups build: workflow_dispatch ระบุ `app_group_id` ที่ provision ให้สอง target ได้จริง สคริปต์สร้าง overlay และ entitlement ให้ทั้งสอง เปลี่ยนชื่อ artifact ลงท้าย `-AppGroups` คง entitlement ไว้ครบ หากเซ็นไม่ได้ให้เก็บ error ห้ามถอด entitlement แล้วอ้างว่า IPC ใช้ได้
- Host ตรวจ container ได้เป็นเพียงหลักฐานฝั่ง host; ต้องเห็น packet สดจาก extension จึงยืนยัน delivery และต้องเห็น PiP เปลี่ยนตามข้อความใหม่จึงยืนยันเส้นทางครบ
- ใช้ไฟล์ latest-text JSON ไม่เกิน 64 KiB ใน App Group ที่ provision แล้วเท่านั้น มี session UUID, heartbeat และคำสั่ง Stop ไม่มี screenshot, video หรือประวัติ ตั้ง exclude from backup ลบ latest text ตอนหยุด TTL ฝั่ง host 4 วินาที, host lease 8 วินาที ถ้า process ถูก kill กะทันหันไฟล์ข้อความล่าสุดอาจค้างจนเปิด/หยุดครั้งถัดไป เป็นการเก็บ **ข้อความ** ชั่วคราวบนเครื่อง ไม่ใช่ memory-only IPC
- Darwin notification ไม่รองรับ payload userInfo จึงไม่ใช้ชื่อ notification ซ่อนข้อความ OCR; ไม่ใช้ clipboard, localhost server, socket ที่เลี่ยง sandbox, private API หรือ external service

อ้างอิง: [Vision Chinese languages](https://developer.apple.com/documentation/vision/recognizing-text-in-images), [App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups), [Group container](https://developer.apple.com/documentation/foundation/filemanager/containerurl(forsecurityapplicationgroupidentifier:)), [Darwin notifications](https://developer.apple.com/documentation/corefoundation/cfnotificationcentergetdarwinnotifycenter())

## ทดสอบที่ทำได้ทันที — ไม่มี App Groups

1. ดาวน์โหลด `LazyTranslatorExperimental-unsigned` จาก run ใหม่ แตก ZIP แล้วติดตั้ง `.ipa` ผ่าน Sideloadly v0.72 โดยเก็บ extension ไว้ ไม่เลือก Remove App Extensions และไม่เลือก Bundle ID ทับแอปพื้นฐาน
2. เปิด **Lazy Translator Beta** ตรวจชื่อและสถานะ standalone ยังไม่เปิด PiP ในรอบแรก ปุ่ม Test Beta PiP display เป็นข้อความสังเคราะห์ ไม่ใช่ผล OCR
3. เตรียมข้อความจีนตัวย่อ/ตัวเต็มใน Douban หรือแอปข้อความ เช่น `这是简体中文测试。` / `這是繁體中文測試。` และข้อความ 2 ย่อหน้า ให้อยู่ครึ่งบนของจอ
4. จาก Beta แตะปุ่มระบบข้าง **Start screen OCR / System Stop** เลือก **Lazy Translator Beta OCR** แล้ว Start Broadcast ปิดไมโครโฟนไว้ จากนั้นสลับไปหน้าอักษรจีนทันที หรือเปิดหน้าอักษรจีนก่อนแล้วเลือก provider ใน Control Center โดยกดค้างปุ่ม Screen Recording **อย่าเลือก Photos**
5. นิ่ง 5 วินาที แล้วเปลี่ยนข้อความหรือเลื่อนช้า ๆ ภายในเวลารวม 20 วินาที รอ system diagnostic `OCR_PROBE_DONE` บันทึกเฉพาะข้อความผล OCR และตัวเลข ถ้าอ่านจาก dialog ไม่ครบให้รายงานว่าไม่ชัดเจน ไม่ต้องอัดวิดีโอ/ส่ง screenshot
6. หากต้องหยุดก่อนเวลา ใช้ปุ่ม broadcast เดิมเพื่อเปิด system panel แล้ว **Stop Broadcast** หรือหยุดจาก indicator/Control Center ปุ่ม **Stop OCR and clear text** ใน no-group mode บอกทางหยุดระบบ แต่ไม่มีสิทธิ์หยุด extension โดยตรง
7. ลองซ้ำทั้ง Simplified/Traditional, ย่อหน้า, นิ่งและเลื่อน, portrait/landscape, เปิด PiP ในครึ่งล่าง ความนิ่งควรมี skipped เพิ่ม แต่ animation/status changes อาจทำให้ OCR เกิดใหม่ได้

## ทดสอบส่งข้อความสดเข้า PiP — เมื่อ provision App Groups ได้แล้วเท่านั้น

1. ให้ host/extension ใช้กลุ่มเดียวกันใน profile จริง จาก Actions → Run workflow ระบุ `app_group_id` และติดตั้ง artifact ลงท้าย `-AppGroups` ห้ามถือว่า unsigned build สำเร็จยืนยันสิทธิ์แล้ว
2. เปิด Beta ต้องเห็น host container accessible ถ้า `APP_GROUP_UNAVAILABLE` ให้หยุดและส่ง signing error ไม่ถอด entitlement
3. แตะ **Prepare OCR session**, **Start PiP**, วาง PiP ด้านล่าง แล้ว **Start screen OCR** ผ่านปุ่มระบบ สลับไป Douban
4. เปลี่ยนข้อความจีนครึ่งบนอย่างน้อยสองแบบ ต้องเห็นข้อความเดียวกันใน PiP ตามลำดับ พร้อม revision เพิ่ม ปุ่ม synthetic display ไม่ใช่หลักฐาน IPC
5. กลับ Beta ตรวจ `extension packet received`, OCR attempts/skipped/revisions และข้อความ หาก packet หายเกิน 4 วินาที PiP ต้องขึ้น `OCR DISCONNECTED` ไม่แสดงผลเก่าว่าเป็นผลสด
6. แตะ **Stop OCR and clear text** ต้องล้างข้อความ/หยุด OCR ผ่าน mailbox และตรวจ indicator ดับ หากไม่ดับให้หยุดด้วยระบบ ทดสอบหยุดจากระบบด้วย หาก host ถูก suspend/kill lease จะหมดและ extension หยุด (ต้องพิสูจน์จริง)

รายงานผล: device/iOS, commit, Sideloadly version, build แบบไหน, signing errors, languages/readability, paragraphs, attempts/skips, PiP position/orientation, packet/revision behavior, Stop และอาการความร้อน/หน่วยความจำ ไม่ต้องส่งภาพจับหน้าจอ ไม่ส่ง Apple ID หรือ profile/token
