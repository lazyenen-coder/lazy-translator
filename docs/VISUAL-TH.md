# Live 0.5.1: อ่านท้ายคอมเมนต์ได้ด้วยโหมดส่วนล่าง

ภาพที่ผู้ใช้ส่งยืนยันว่ามีภาพ Douban พร้อมคำแปลไทยปรากฏใน PiP แล้ว แต่คุณภาพและความต่อเนื่องของรุ่นภาพยังไม่ได้ยืนยันครบ

## เมื่อข้อความอยู่ท้ายหน้าและเลื่อนขึ้นไม่ได้

1. กลับ Live กด **Stop OCR and PiP** รอไฟแชร์หน้าจอดับ หากยังไม่ดับให้หยุดผ่าน Control Center
2. เลือก **ส่วนล่าง / ท้ายคอมเมนต์** ในพื้นที่อ่านและแปล (เปลี่ยนได้ตอนหยุด session เท่านั้น)
3. กด Start OCR session แล้ว Start PiP
4. ย้าย PiP **ทั้งกรอบไปครึ่งบน** ก่อนเริ่ม Broadcast
5. เริ่ม Broadcast แล้วเปิด Douban: PiP จะแสดงและแปลส่วนล่าง 48% รวมท้ายหน้าที่เลื่อนขึ้นไม่ได้
6. หากจะกลับโหมดส่วนบน ให้หยุดก่อน เลือกส่วนบน แล้ววาง PiP ครึ่งล่างก่อนเริ่ม Broadcast ใหม่

ยังไม่จับเต็มจอพร้อม PiP เพราะจะจับภาพตัวเองซ้ำ แบ่งครึ่งและเว้นช่องกลาง 4% เพื่อหลีกเลี่ยงปัญหานี้ อย่าเลื่อน PiP เข้าพื้นที่ที่กำลังจับ

การ build ผ่านไม่ยืนยันว่าตำแหน่งภาพ/คำแปลโหมดส่วนล่างถูกต้องบน iPhone ต้องทดสอบข้อความท้ายหน้า การเปลี่ยนโหมด และ Stop จริงอีกครั้ง

---

# Live 0.5.0: ภาพ Douban พร้อมคำแปลไทยใน PiP

ผู้ใช้ยืนยันรุ่นข้อความแล้ว: เลื่อน Douban แล้วข้อความเปลี่ยนตาม ทำงานครบ 60 วินาที ไม่มี OCR DISCONNECTED ผ่าน AltStore และบัญชี Apple ฟรีของผู้ใช้ ผลนี้ยืนยันเฉพาะ text IPC ไม่ใช่ image IPC หรือการแปลรุ่นใหม่

## วิธีทดสอบ

1. อัปเดต Lazy Translator Live ผ่าน AltStore ด้วย IPA ใหม่ โดยเก็บ App Groups และ extension ไว้ ใช้ Bundle ID เดิม ไม่ต้องลบ basic หรือเปลี่ยน certificate หาก AltStore ขอ revoke/replace certificate ให้หยุดก่อน
2. เปิด Live กด **1. Prepare Chinese → Thai** ขณะอยู่หน้าแอป อนุญาตดาวน์โหลดโมเดลภาษาของ Apple หากมี รอข้อความ models ready ถ้าขึ้น unsupported แสดงว่าคู่นี้ใช้ไม่ได้บนเครื่องนั้น รุ่นนี้จะคงภาพจีน ไม่เรียกบริการแปลภายนอก
3. กด Start OCR session แล้ว Start PiP วาง PiP ทั้งกรอบไว้ครึ่งล่าง
4. กดปุ่มระบบ Start screen OCR เลือก Lazy Translator Live OCR แล้ว Start Broadcast จากนั้นเปิด Douban
5. ภาพใน PiP เป็นเฉพาะ **ส่วนบน 48%** ของหน้าจอ คำแปลไทยจะทับบริเวณข้อความจีนภายในภาพนี้ ไม่ทับแอป Douban จริง ข้อความที่ยังแปลไม่เสร็จจะยังเป็นจีน
6. เลื่อนช้า ๆ ทดสอบอย่างน้อย 60 วินาที ตรวจภาพหงายถูกด้าน ตำแหน่งไทยตรงข้อความ ภาพเปลี่ยนตาม และคำแปลทำงานเมื่อ Live อยู่เบื้องหลัง ความเร็วอาจต่ำกว่า 1 fps เพราะ Vision และการแปล
7. กลับ Live ดู Images / Thai overlays และสถานะการแปล หากมีภาพแต่ overlays เป็น 0 ให้รายงานข้อความสถานะ ใช้ Stop OCR and PiP แล้วตรวจสัญลักษณ์แชร์หน้าจอดับ หากยังไม่ดับให้หยุดผ่าน Control Center

## ขอบเขตและความเป็นส่วนตัว

- Live ต้อง iOS 18 ขึ้นไปสำหรับ Apple Translation; basic และ standalone Beta ยังคง iOS 16 และโหมดเดิม
- ใช้ Vision zh-Hans/zh-Hant; การแปลตั้งต้น zh-Hans → th ต้องตรวจความพร้อมจริงด้วย LanguageAvailability บนเครื่อง การแปลตัวเต็มและคุณภาพชื่อเฉพาะยังต้องตรวจ
- ภาพ JPEG ชั่วคราวอยู่ RAM เท่านั้น ส่งผ่าน public Network.framework ที่ bind 127.0.0.1 พร้อม ChaChaPoly และกุญแจสุ่มต่อ session ไม่มี external server, LAN discovery, image file หรือ image upload
- App Groups mailbox ยังคงเก็บเฉพาะข้อความล่าสุด/control และเพิ่ม port/กุญแจชั่วคราว ไม่เก็บภาพ Stop ล้างภาพใน RAM และกุญแจใน control
- OCR สูงสุดประมาณ 1 fps มีภาพส่งรอ ACK ได้หนึ่งภาพ ขนาดจำกัด และหมดอายุเมื่อช่องภาพหยุด แปลข้อความเป็นชุดและ cache ใน RAM
- อย่าย้าย PiP เข้าเขตบน 48% เพราะจะอ่านภาพตัวเอง หยุด capture ก่อนย้ายหรือปรับขนาด
- อาจมีคำแปลล้นหรือเล็กในกล่องเดิม รุ่นนี้ยังไม่มีการจัดย่อหน้าใหม่ การตรวจหน่วยความจำ แบตเตอรี่ การเชื่อมต่อ loopback ระหว่าง process บน iPhone และ TranslationSession เบื้องหลังยังต้องทดสอบจริง
- การ build/test บน macOS ไม่ยืนยันการทำงานบน iPhone ไม่เปลี่ยน certificate/profile อัตโนมัติ และไม่ถอด entitlement เพื่อหลีกเลี่ยงปัญหา

อ้างอิง public API: [TranslationSession](https://developer.apple.com/documentation/translation/translationsession), [LanguageAvailability](https://developer.apple.com/documentation/translation/languageavailability), [Network](https://developer.apple.com/documentation/network), [ChaChaPoly](https://developer.apple.com/documentation/cryptokit/chachapoly)
