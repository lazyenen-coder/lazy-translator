# AltStore → Live OCR/PiP test (0.4.0)

## หลักฐานล่าสุด

ผู้ใช้ยืนยัน AltStore ติดตั้งแล้ว/เข้า My Apps ได้ และแอปพื้นฐานกับ Beta เดิมยังเปิดได้ทั้งคู่ ยังไม่มีหลักฐานว่า App Group ของ Lazy Translator ถูกสร้างหรือ IPC ใช้งานได้ ห้ามตีความการติดตั้ง AltStore ว่า certificate ทุกตัวเหมือนเดิม เพียงยืนยันว่าแอปเดิมเปิดได้ ณ เวลาทดสอบ

โค้ดทางการของ AltStore มี `updateAppGroups`: อ่าน group entitlement ที่แอปขอ เพิ่ม Team suffix แล้ว fetch/create/assign กลุ่มให้ App ID ของ host และ extension ดังนั้นการทดสอบนี้ใช้ขั้นตอนของ signer ไม่ต้องให้ผู้ใช้สร้าง Group ID เองบนเว็บ และไม่เรียก Apple provisioning endpoint แบบทำเอง

## ไฟล์ทดสอบและสิทธิ์

- แอปใหม่แยกชื่อ **Lazy Translator Live** (`org.lazyenen.lazytranslator.live`) พร้อม extension `org.lazyenen.lazytranslator.live.broadcast`
- ขอชื่อฐาน `group.org.lazyenen.lazytranslator.live` เป็น **registration request เท่านั้น** ยังไม่ใช่ Group ID ที่มีสิทธิ์จริง จนกว่า AltStore/Apple จะสร้างและออก profile ให้
- CI คอมไพล์โดยปิด Apple signing แล้วใส่ ad-hoc signature พร้อม entitlement request ให้ AltStore มองเห็นสิทธิ์ที่ต้อง provision ทั้งสอง target ขั้นตอนนี้ไม่มี Apple certificate/credentials และไม่ทำให้ IPA ติดตั้งตรงได้
- Artifact ชื่อ `LazyTranslatorLive-provisioning-test`; ไฟล์ IPA ลงท้าย `adhoc-provisioning-test.ipa` **ไม่ใช่ไฟล์ที่ provision แล้ว**
- เมื่อ AltStore เซ็น แอปอ่านเฉพาะ `embedded.mobileprovision` ของ bundle ตัวเองด้วย Foundation แล้วเลือก group ที่ตรงชื่อฐานหรือชื่อฐาน + Team ที่ profile ระบุ ไม่เดา Team ID ไม่เลือกกลุ่มของแอปอื่น
- Profile ที่อ่านเป็น configuration evidence ไม่ได้ grant สิทธิ์ แอปยังต้องเปิด container ด้วย public `FileManager.containerURL` จริง หากสิทธิ์ไม่ครบต้องขึ้น Provisioning failed ไม่มีการปลอม container/ถอด entitlement/ย้อนกลับไป standalone แบบเงียบ
- Host/extension ส่ง Group ID ที่ resolve จริงและ session UUID ผ่าน mailbox เดิม หากไม่มี packet สดจากอีก process ยังไม่ถือว่า IPC ผ่าน

## ข้อจำกัดช่องติดตั้ง — ต้องเลือกก่อนนำเข้า

ตาม FAQ ทางการ บัญชีฟรีจำกัด 3 sideloaded apps ต่อเครื่อง ตอนนี้มี basic + Beta + AltStore แล้ว **ห้ามนำ Live เข้าแบบสุ่มเพราะอาจต้อง deactivate/ลบ/แทนที่แอปเดิม**

การเตรียม IPA ไม่แก้แอปบน iPhone แต่การนำเข้าต้องให้ผู้ใช้เลือกแนวทางก่อน:

1. ใช้ iPhone/iPad อีกเครื่องเพื่อเก็บทั้งสามแอปเดิมในเครื่องนี้ไว้ (ถ้ามี)
2. ยินยอมพักหรือแทนที่ **Beta เท่านั้น** เพื่อทดลอง Live โดยเก็บ basic ไว้ เก็บ IPA Beta 0.3.1 และ source commit `8fe69a6` สำหรับกลับมาทดสอบเดิม การ deactivate ของ AltStore มีการเอาแอปออกจากอุปกรณ์ ไม่ใช่เพียงซ่อนไอคอน และอาจจัดการแอปจาก Sideloadly ไม่ได้โดยตรง จึงไม่ทำโดยอัตโนมัติ
3. ถ้าต้องเก็บทั้งสามแอปใช้งานพร้อมกันบนเครื่องเดียว ให้หยุดที่ IPA พร้อมทดสอบก่อน ไม่อ้างว่ามีวิธีข้ามข้อจำกัดฟรี

หาก installer ขอ Revoke/Replace Certificate, refresh ทั้งทีม, ลบ extensions หรือแจ้งว่าแอปเดิมจะหยุดทำงาน ให้ **Cancel/หยุดก่อน** ตามเงื่อนไขผู้ใช้ ไม่กดอนุมัติให้เอง

## หลังเลือกช่องติดตั้งแล้ว

1. แตก artifact ZIP เอา IPA ไปไว้ใน Files บน iPhone เปิด AltServer บน PC เดิม เชื่อม USB/ปลดล็อก
2. AltStore → My Apps → + → เลือก `LazyTranslatorLive-adhoc-provisioning-test.ipa` เก็บ Broadcast Upload Extension และ App Group permission ไว้ครบ หากมีคำเตือน certificate/ช่องติดตั้งตามด้านบนให้หยุด
3. หลังติดตั้ง เปิด **Lazy Translator Live** ต้องเห็น `Ready · host container only` ไม่ใช่ Provisioning failed เปิด Diagnostics อ่าน Group ID ที่ resolve จริง ห้ามส่ง Apple ID/profile/key มาในแชท
4. **Start OCR session → Start PiP → วาง PiP ทั้งหน้าต่างในครึ่งล่าง → ปุ่มระบบ Start screen OCR → เลือก Lazy Translator Live OCR → Start Broadcast**
5. เปิด Douban ให้ข้อความอยู่ด้านบน 48% เปลี่ยนย่อหน้าอย่างน้อย 3 ครั้ง ต้องเห็นข้อความจีนใน PiP เปลี่ยนตรงกัน และทำงานต่อเนื่องเกิน 20 วินาที (ลอง 60 วินาที) นี่จึงเป็นหลักฐาน live IPC; ข้อความสังเคราะห์/ข้อความค้างไม่ใช่หลักฐาน
6. กลับแอป Live: ขึ้น Connected/Paused เพื่อกันอ่าน inline preview ของตัวเอง เปิด Diagnostics ดู packet และ Chinese changes แล้วกด **Stop OCR and PiP** ตรวจ capture indicator ดับ ถ้าไม่ดับใช้ System Stop
7. ทดสอบ Stop จากระบบ, host heartbeat หาย, การเชื่อมต่อขาด และกลับมาเปิด session ใหม่ เมื่อไม่มี packet สด UI ต้องแสดง disconnected และล้างข้อความ ไม่แสดงผลค้างว่าเป็น live

Standalone Beta เดิมยังรัน diagnostic 20s และ sample retention แบบเดิม แอป basic และ PiP renderer/controller ของทั้ง basic/Beta ไม่ได้แก้ ไม่มี translation ไม่มีการบันทึก/อัปโหลด screenshot ใช้เฉพาะ latest OCR text ใน App Group mailbox ตามเดิม

## ตรวจ signed output หาก export ได้

ใช้ `scripts/verify-signed-ipa.py --expected-group ACTUAL-GROUP-ID` กับ IPA **หลัง AltStore เซ็น** เท่านั้น ตัวตรวจยอมรับ mapping ชื่อฐาน → Team suffix เฉพาะ Live ที่เปิด `OCRResolveProvisionedGroup` และยังตรวจ signed entitlement/profile ของทั้งสองให้ตรง actual Group ID เดียวกัน ผล STRUCTURAL_MATCH ไม่แทน cryptographic validation และ runtime test ไม่มี signed export ก็รายงานว่ายังตรวจไฟล์เซ็นไม่ครบ ไม่เอา ad-hoc CI artifact มาแทน

อ้างอิงหลัก: [AltStore provisioning source](https://github.com/altstoreio/AltStore/blob/develop/AltStore/Operations/FetchProvisioningProfilesOperation.swift), [3-app limit / deactivation](https://faq.altstore.io/altstore-classic/your-altstore)
