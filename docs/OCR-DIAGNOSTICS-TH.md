# Beta: วินิจฉัย OCR ด้วยตัวอย่างจีนหลายชุด

## ข้อเท็จจริงจากการทดสอบก่อนหน้า

ผู้ใช้รายงาน iPhone จริง: `attempts=19, skipped=0, changes=14, zh-Hans+zh-Hant, No IPC configured` เปิด Douban ระหว่าง capture แต่ popup ปรากฏเมื่อเปลี่ยนไป ChatGPT และตัวอย่างสุดท้ายเป็น `28`

ข้อมูลนี้ยืนยันว่าระบบเข้าเส้นทาง OCR และได้ผลข้อความเปลี่ยนหลายครั้ง แต่ **ยังไม่ยืนยันการอ่านจีนสำเร็จ** `zh-Hans+zh-Hant` คือการเปิดภาษา ไม่ใช่ผลตรวจพบภาษา โค้ดเดิมหยิบเฉพาะผลล่าสุด ซึ่งอาจเป็นตัวเลขจากแอปที่เพิ่งสลับไป ไม่สามารถย้อนยืนยันได้ว่าก่อนหน้านั้นอ่านข้อความจีนหรือไม่

## สิ่งที่แก้

- เก็บตัวอย่างข้อความที่มี Han อย่างน้อย 4 ตัวและ confidence เฉลี่ยถ่วงตามจำนวน Han อย่างน้อย 0.35 สูงสุด 6 ตัวอย่าง ตัวอย่างละ 320 characters ใน RAM ของ extension เท่านั้น ไม่มีภาพหรือประวัติบนดิสก์สำหรับชุดตัวอย่างนี้
- เก็บเฉพาะบรรทัดที่มี Han และยังคง line breaks/paragraph geometry ภายในตัวอย่าง ตัด numeric-only/English-only ออกจากตัวอย่างจีน ค่า `28` หรือ `ChatGPT` จึงไม่ล้างตัวอย่างจีนที่เก็บแล้ว
- รวมข้อความที่ต่างแค่ whitespace เป็นตัวอย่างเดียว และจัดอันดับโดยจำนวน Han, confidence, สัดส่วน Han เลือกตัวอย่างที่มีเนื้อหามากแทน label สั้น ๆ
- final diagnostic ส่งตัวอย่างดีที่สุดสูงสุด 3 ตัวอย่าง ตัวอย่างละ 90 characters พร้อมเวลาที่พบ (นับจาก OCR engine เริ่มทำงาน) จำกัดความยาวเพราะ system dialog อาจตัดข้อความ
- `Vision=PASS/PARTIAL/FAIL/NOT_RUN` แยกจำนวน request ที่ทำสำเร็จ `completed` จากจำนวนที่พยายาม `attempts` และ `errors`
- `Chinese=HAN_SAMPLES_FOUND` หมายถึงมี candidate ผ่าน heuristic Han/confidence; **ยังไม่ใช่การรับรองว่าอักษรอ่านถูกต้อง** `Chinese=NOT_CONFIRMED` หมายถึงไม่พบตัวอย่างที่ผ่านเกณฑ์ แม้ Vision จะ PASS
- `hanFrames` คือผลที่มี Han แม้ยังสั้นหรือ confidence ไม่ถึง; `qualified` คือเฟรมที่ผ่านเกณฑ์; `kept` คือตัวอย่างต่างกันที่ยังเก็บใน RAM (ไม่เกิน 6)
- ไม่เอาผลไม่ใช่จีนมาเขียนทับ `text` ที่ส่งใน optional mailbox; state ระบุเมื่อเฟรมล่าสุดไม่มีจีน แต่ข้อความที่เห็นเป็นผลจีนก่อนหน้า ไม่มีการอ้างว่าเป็นผลใหม่
- เพิ่ม `elapsed`, `maxOCR` และ `finishRequested` (ISO8601 UTC) พร้อม OSLog แบบตัวเลข `OCR_FINISH_REQUESTED` ไม่มีเนื้อหา OCR ใน log ที่แอปเขียนเอง ใช้ monotonic clock สำหรับเส้นตาย 20 วินาที

`skipped=0` ไม่ใช่ข้อผิดพลาดโดยตัวมันเอง: การ skip ใช้ hash ของ pixel crop ที่ลดขนาดแบบตรงกันทุก byte หากมี animation, indicator, antialiasing หรือการเลื่อนแม้เล็กน้อยก็จะต่างกันได้ ยังไม่ปรับเป็น fuzzy dedup เพราะอาจทำให้มองข้ามการเปลี่ยนอักษรจีนตัวเล็ก

## ทำไม popup อาจแสดงช้า

Apple อธิบาย `finishBroadcastWithError` ว่าหยุด broadcast และส่ง NSError กลับผ่าน ReplayKit ไม่ได้ให้สัญญาว่าจะแสดง alert เหนือทุกแอปทันที โค้ดของ extension ไม่ได้สร้าง UIKit popup เอง

ยังพิสูจน์สาเหตุเฉพาะเครื่องไม่ได้ มีสมมติฐานที่ต้องแยกทดสอบ:

1. ผู้ใช้สลับไป ChatGPT ใกล้เส้นตาย 20 วินาที จึงเป็นเวลาเดียวกับที่ extension จบจริง
2. Vision request ที่ทำงานบน serial queue ใช้เวลานาน ทำให้ timer callback จบช้ากว่า 20 วินาที ดู `elapsed` และ `maxOCR`
3. iOS เลื่อนการแสดง system UI จน app/scene transition ข้อนี้เป็น inference จากอาการ ไม่ใช่พฤติกรรมที่ Apple รับรอง

รุ่นนี้ไม่สามารถบังคับเวลาแสดง popup ไม่ถือว่า popup เป็น live IPC หาก capture indicator ดับแต่ popup ยังไม่มา ให้เปลี่ยน app หลังครบเวลาแล้วอ่านข้อความ เปรียบเทียบเวลาปัจจุบันกับ `finishRequested` เพื่อประเมินว่ามี UI delay หรือไม่ หากต้องการแยกปัญหาอย่างละเอียดต้องดู timestamp ของ `OCR_FINISH_REQUESTED` ใน device console; ไม่ต้องบันทึกวิดีโอหรือ screenshot

## IPC แบบฟรี: ผลการตรวจเอกสาร

ตรวจตาราง Apple ปัจจุบันวันที่ 2026-11-28: แถว **App groups** มีเครื่องหมายรองรับในคอลัมน์ **Apple Developer** ซึ่ง Apple นิยามว่าไม่มีค่าสมาชิกด้วย จึงไม่ควรสรุปว่า App Groups ต้องเสียเงินเสมอไป อย่างไรก็ตาม support ของ capability ไม่ได้ยืนยันว่า Sideloadly v0.72 จะสร้าง/ผูก App Group และ profile ให้สอง target ได้จริง ต้องพิสูจน์ในเครื่องโดยไม่ลบ entitlement

| เส้นทาง public API | ผลประเมินสำหรับโปรเจกต์นี้ |
| --- | --- |
| Provisioned App Group + shared container | เส้นทางมาตรฐาน มี optional build อยู่แล้ว ต้องกลุ่มเดียวกันใน host/extension และ profile ที่เซ็นจริง |
| Darwin notifications | แจ้งสัญญาณได้ แต่ `userInfo` ถูก ignore ไม่ใช่ช่องส่งเนื้อหา OCR; ไม่ encode OCR ลงชื่อ notification |
| RPBroadcastController serviceInfo | public API รุ่นเก่า ใช้กับ controller ที่แอปได้รับจาก flow นั้น; system picker ปัจจุบันไม่ได้คืน controller ให้ host และเอกสารปัจจุบันระบุ no longer supported จึงไม่อ้างว่าใช้ส่งสดได้ |
| General NSExtensionContext / custom XPC | ไม่ได้ให้ทางเชื่อม Broadcast Upload Extension กับ containing app แบบอิสระสำหรับ flow นี้ |
| Clipboard / URL scheme | ไม่เหมาะกับ silent live delivery: privacy/UI activation หรือเปลี่ยนแอป ไม่ใช้เป็นทางลัด |

จึงคง **No IPC configured** ใน IPA ปกติ ไม่เปิด App Groups อัตโนมัติ ไม่ใส่ group ID ปลอม และไม่ใช้ external/localhost server หรือ paid service ยังไม่มีหลักฐานบน iPhone ว่า optional App Group provisioning และ text-to-PiP ใช้งานได้

## วิธีทดสอบ Beta รอบนี้

1. ดาวน์โหลด artifact `LazyTranslatorExperimental-unsigned` จาก run ของ commit ใหม่ แตก ZIP แล้วติดตั้ง `.ipa` ผ่าน Sideloadly v0.72 โดยเก็บ Broadcast Extension ไว้ แอปพื้นฐานและ PiP implementation ทั้งพื้นฐาน/Beta ไม่ได้เปลี่ยน
2. รอบแรกปิด PiP เตรียม Douban ที่มีจีนเป็นย่อหน้าชัด ๆ อยู่ **ด้านบน 48%** ไม่ใช้เฉพาะ label 2–3 ตัว ถ้ามี PiP ต้องอยู่ครึ่งล่างทั้งหน้าต่างตามเดิม
3. เริ่ม system broadcast ไป **Lazy Translator Beta OCR** แล้วสลับไป Douban ให้เร็ว หรือเริ่มจาก Control Center ขณะอยู่ Douban เลือก provider นี้ ไม่เลือก Photos
4. เปิดเนื้อหาจีนหน้าแรกนิ่งประมาณ 6–8 วินาที จากนั้นเลื่อนไปย่อหน้าอื่นอย่างช้า ๆ ให้อีก 6–8 วินาที อย่าสลับไป ChatGPT ระหว่างเก็บตัวอย่างในรอบแรก
5. อยู่ Douban ต่อจนครบประมาณ 25–30 วินาทีหลัง countdown ตรวจ indicator ว่าหยุดแล้วหรือไม่ หากหยุดแต่ยังไม่มี dialog ค่อยกลับ Beta/ChatGPT หากยังไม่หยุด ให้ Stop Broadcast จากระบบแล้วรายงานว่าไม่ auto-stop
6. อ่าน `Vision`, `completed/attempts/errors`, `Chinese`, `hanFrames/qualified/kept`, `S1–S3`, `elapsed`, `maxOCR`, `finishRequested` ถ้าแสดง `HAN_SAMPLES_FOUND` ให้ตรวจด้วยตาว่า samples เป็นภาษาจีนที่อยู่บนหน้าจอจริง ไม่ใช่แค่ glyph จีนที่ OCR เดาผิด
7. รอบสอง: อยู่ Douban 10–12 วินาที แล้วสลับไปหน้าที่มีตัวเลข/อังกฤษ เช่น ChatGPT ผลจบควรยังมีตัวอย่างจีนจาก Douban และไม่ถูก `28` ทับ ทำเมื่อรอบแรกยืนยัน Chinese samples ได้แล้ว
8. ทดสอบซ้ำกับข้อความตัวย่อและตัวเต็ม รวมย่อหน้า บันทึกเฉพาะข้อความ diagnostic/ตัวเลข, device/iOS, commit และ Sideloadly version หากเห็นข้อความถูกตัดหรือ generic stop ให้ระบุว่า diagnostic ไม่ครบ ยังไม่ถือว่าผ่าน

ตัวอย่างทั้งหมดอยู่ใน RAM จนจบ session แล้วถูกปล่อย final diagnostic มี **ข้อความ OCR** ซึ่ง iOS อาจแสดงหรือใส่ไว้ใน system diagnostics ได้ ไม่รับรองว่าระบบจะไม่เก็บ error text; ตัวแอปไม่เขียน sample bank ลงไฟล์ ไม่บันทึก/อัปโหลดภาพ และไม่มี translation

อ้างอิง: [ReplayKit finishBroadcastWithError](https://developer.apple.com/documentation/replaykit/rpbroadcastsamplehandler/finishbroadcastwitherror(_:)), [Apple capability matrix](https://developer.apple.com/help/account/reference/supported-capabilities-ios/), [App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups), [Darwin notifications](https://developer.apple.com/documentation/corefoundation/cfnotificationcentergetdarwinnotifycenter()), [RPBroadcastController serviceInfo](https://developer.apple.com/documentation/replaykit/rpbroadcastcontroller/serviceinfo)
