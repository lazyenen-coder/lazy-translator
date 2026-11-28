# Phase 4 — Live OCR → PiP: provisioning gate

## หลักฐานที่ยืนยันแล้ว

- ผู้ใช้ยืนยัน Beta 0.3.1 อ่านภาษาจีนจาก Douban จริง: Vision PASS, completed 19/19, errors 0, Han frames 18, qualified 17, kept 2, changes 2, elapsed 20s, max OCR 1.9s ยังมี noise บางส่วน
- ภาพหน้าจอบัญชี Apple ที่ผู้ใช้ส่งยืนยัน **Access Unavailable** ใน Certificates, Identifiers & Profiles: resource จำกัดผู้เข้าร่วม developer program หรือทีมขององค์กร จึงลงทะเบียน App Group ผ่านเว็บด้วยบัญชีนี้ไม่ได้
- ตรวจ UI Sideloadly v0.72 บน Windows แบบอ่านอย่างเดียว พบ Advanced Options และ Use custom entitlements แต่ไม่พบเมนูลงทะเบียน App Group ในหน้าหลัก ไม่แก้การตั้งค่าบัญชี/สิทธิ์ และไม่เซ็นด้วยกลุ่มสมมติ
- เอกสาร Apple ปัจจุบันระบุ App Groups รองรับบัญชีไม่เสียเงินใน capability matrix ด้วย แต่ไม่ได้หมายความว่าบัญชีฟรีใช้เว็บ portal ได้ หรือ Sideloadly รองรับการ provision กลุ่มทุกวิธี
- Changelog ทางการ Sideloadly ระบุ custom app entitlements เป็น Apple Developer Program only และ Patreon-exclusive ข้อนี้บล็อกการใช้ **ช่อง custom entitlements แบบที่เอกสารระบุ** ภายใต้เงื่อนไขใช้ฟรี ไม่ใช่ข้อพิสูจน์ว่า signer จะไม่เก็บ entitlement ที่ฝังมาในทุกกรณี

**ยังไม่มี:** App Group ID ที่ลงทะเบียนจริง, profile ของ host/extension ที่ grant กลุ่มเดียวกัน, signed IPA แบบใช้ App Groups หรือผล runtime container/IPC จึงยังไม่สร้าง IPA ที่อ้างว่าพร้อม live IPC และไม่ซื้อบริการ/ถอด entitlement

## วิธีได้ Group ID ที่ใช้ได้จริง

การพิมพ์ชื่อ `group.*` อย่างเดียวไม่สร้างสิทธิ์ ห้ามเอาชื่อของแอปอื่นมาใช้

### ทางเว็บ (บัญชีนี้ถูกบล็อกแล้ว)

Apple ระบุขั้นตอน Certificates, Identifiers & Profiles → Identifiers → + → App Groups → description/identifier → Continue → Register แล้วเปิด App Groups/Configure บน App ID ของทั้ง Beta และ BroadcastUpload เลือกกลุ่มเดียวกัน และ regenerate profiles หากเจอ Access Unavailable ให้หยุด ไม่กด Enroll และไม่จ่ายเงิน

### ทาง Xcode Personal Team (ทางเลือกฟรีเมื่อยืม Mac ได้)

ไม่ต้องซื้อ Mac หรือสมัคร Developer Program ถ้าสามารถยืม Mac ที่มี Xcode ได้: เปิด project ที่ XcodeGen สร้างจาก source นี้ ล็อกอิน Apple Account เดิมด้วยตนเอง เลือก Personal Team ของตนและ automatic signing ให้ host/extension ตั้ง Bundle IDs ที่ไม่ซ้ำและมีความสัมพันธ์ host + suffix จากนั้น Signing & Capabilities → + Capability → App Groups → + สร้างกลุ่ม → เลือกกลุ่มเดียวกันในทั้งสอง target ให้ Xcode ลงทะเบียน/สร้าง profile จริง ถ้า Xcode ปฏิเสธให้เก็บ exact error ไม่ถือว่ากลุ่มสำเร็จ ไม่ใช้ทีม/certificate ของผู้อื่นเพียงเพราะยืมเครื่อง

เมื่อ Xcode ยืนยันสำเร็จ อ่าน Group ID จริงจากรายการและ profiles แล้วจึงใส่ `app_group_id` ใน Actions ไม่ต้องส่ง Apple ID/รหัสผ่าน/private key ข้ามเครื่อง หากจะกลับมาเซ็นด้วย Sideloadly ต้องตรวจอีกครั้งว่า signer คงสิทธิ์ไว้ ไม่ถือว่า Xcode สำเร็จแล้ว Sideloadly จะสำเร็จอัตโนมัติ

### ทาง Windows โดยเปลี่ยน signer เท่านั้น (ยังไม่ติดตั้ง/ทดสอบ)

AltStore Classic + AltServer มีเส้นทางฟรีบน Windows และ source ของ AltStore/SideStore มีการจัดการ App Groups จึงเป็น candidate สำหรับทดสอบ provisioning โดยยังใช้ shared mailbox และ public APIs ของแอปเดิม ไม่ใช่การเปลี่ยนสถาปัตยกรรม IPC หรือการรับรองว่าจะใช้กับบัญชี/iOS นี้ได้ทันที

ต้องเลือกทดลองเครื่องมือก่อน ไม่ติดตั้ง/ย้ายบัญชีให้อัตโนมัติ: signer อาจ register/rename group ด้วย Team suffix และอาจ refresh certificates/profiles กระทบแอปที่เซ็นเดิม อย่าถอดแอปพื้นฐานเพื่อเปิดช่องโดยไม่จำเป็น ไม่สร้าง integration เรียก undocumented Apple provisioning endpoints เอง และไม่ใช้ dylib hook/ปลอม shared container หาก signer ใช้ชื่อกลุ่มใหม่ต้องอ่านชื่อจริง ตรวจทั้งสอง profile แล้วปรับ Info.plist ให้ตรง ห้ามอ้างว่าสิทธิ์พร้อมเพียงเพราะ installer แจ้งสำเร็จ

## Configure/build เมื่อมี ID จริงแล้ว

1. ใช้ registered Group ID ของตนเท่านั้น ไม่ใช้ตัวอย่างในเอกสารเป็น ID จริง
2. GitHub Actions → Build unsigned iOS IPA → Run workflow → ช่อง `app_group_id` ใส่ ID ที่ตรวจแล้ว
3. สคริปต์ `scripts/configure-app-groups.py` เดิมสร้าง entitlement `com.apple.security.application-groups` กลุ่มเดียวกันสำหรับ Beta และ BroadcastUpload พร้อม Info.plist `OCRAppGroupIdentifier` ทั้งสอง ไม่เปลี่ยน target พื้นฐาน
4. ดาวน์โหลด artifact ลงท้าย `-AppGroups` (unsigned) จาก run นี้ ไม่ใช่ artifact standalone
5. เซ็นด้วยบัญชีเดิมผ่านเส้นทางที่รองรับกลุ่มจริง เก็บ PlugIns และ required entitlement ทั้ง host/extension ไว้ครบ หากเครื่องมือขอจ่ายเงินหรือบอก capability ไม่รองรับ ให้หยุดและเก็บ exact error
6. ตรวจ signed output ตามด้านล่างก่อนอ้างว่า provision ผ่าน ถ้าเครื่องมือ export ได้เฉพาะ unsigned IPA ผลนั้นยังใช้ยืนยันสิทธิ์ไม่ได้

## ตรวจ matching ของ signed IPA บน Windows

ใช้ Python 3 โดยไม่ต้องลง dependency หรือส่งข้อมูลออกเครื่อง:

```powershell
Set-Location E:\Projects\ChinesePractice\LazyTranslator
python scripts/verify-signed-ipa.py "PATH-TO-SIGNED-IPA.ipa" --expected-group "YOUR-REGISTERED-GROUP-ID"
```

สคริปต์อ่าน ZIP ใน RAM ไม่ extract/write สแกน entitlement XML ใน Mach-O signature ของ host และ extension และ decode plist ภายใน CMS profile:

- Info.plist group ตรงกับ signed entitlement และ profile ของทั้งสอง bundle
- Bundle ID/application-identifier ตรงกัน, extension ขึ้นต้นด้วย host ID และใช้ broadcast-services-upload
- Team IDs ตรงกัน, profile ยังไม่หมดอายุ, มี common development device และ allowed signing certificate
- หาก signer เปลี่ยน group/suffix, ถอดกลุ่ม, ไม่มี profile หรือรับ unsigned export จะระบุ blocker ไม่เงียบผ่าน

ผล `STRUCTURAL_MATCH` **ไม่ใช่ cryptographic verification**: ยังไม่ได้ตรวจ CMS trust chain/CodeDirectory hashes หรือพิสูจน์ว่า cert ที่อยู่ใน profile เป็น cert ที่เซ็น executable จริง ถ้า DER-only entitlements จะรายงาน UNVERIFIED ไม่เดา ให้ตรวจ signature บน Mac (`codesign --verify --deep --strict`, `codesign -d --entitlements :-`, `security cms -D`) และพิสูจน์การติดตั้ง/เข้าถึง group บน iPhone ไม่ commit/upload signed IPA, profiles หรือ certificates ไป GitHub

## Live test หลัง provisioning ผ่าน

Mailbox เดิมมี continuous branch อยู่แล้วเมื่อ group ใช้งานได้ (ไม่มีเส้นตาย 20s) ส่วน no-group branch คง standalone 20s ที่ผ่านแล้ว ไม่มี screenshot ถูกเก็บหรือส่งผ่าน mailbox มีเฉพาะ latest OCR text บนเครื่อง

1. เปิด Beta ต้องระบุว่า host container accessible เท่านั้น ยังไม่ถือว่า IPC ผ่าน
2. Prepare OCR session → Start PiP → วางทั้ง PiP ในครึ่งล่าง → Start screen OCR ผ่าน system picker
3. เปิด Douban เปลี่ยนย่อหน้าจีนครึ่งบนอย่างน้อย 3 ครั้ง ดูข้อความใน PiP เปลี่ยนตรงกัน และ capture ต้องต่อเนื่องเกิน 20s
4. ตรวจ extension packet received, session freshness และ revision ใหม่; ข้อความเก่า/ผลสังเคราะห์ไม่ใช่หลักฐาน live delivery
5. กลับ Beta จะ suppress OCR ป้องกัน inline preview อ่านตัวเอง ทดสอบ Stop/ล้าง text, system Stop, timeout เมื่อ host ไม่ส่ง heartbeat, รักษาตำแหน่ง PiP ด้านล่าง
6. ยังไม่ทำ translation จนกว่าผู้ใช้ยืนยัน live IPC จาก iPhone จริง และจะลด diagnostic UI เพิ่มเมื่อเส้นทาง provisioning พร้อมทดสอบโดยไม่รบกวน standalone ที่ผ่านแล้ว

## สิ่งที่ยังติดอยู่

Portal ใช้ไม่ได้กับบัญชีนี้เป็น blocker ที่ยืนยันแล้ว ส่วน **free Sideloadly App Group provisioning ยังไม่ได้ทดสอบด้วย registered group/profile จริง** จึงห้ามสรุปว่า Apple ห้าม free App Groups ทุกทาง ขณะนี้ยังไม่ควรสร้าง build โดยกรอกชื่อ group สมมติ หรือเปลี่ยนเป็น clipboard/Darwin-name encoding/localhost/private API

อ้างอิง: [Register group](https://developer.apple.com/help/account/identifiers/register-an-app-group/), [Enable capability](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/), [Xcode groups](https://developer.apple.com/documentation/xcode/configuring-app-groups), [Apple matrix](https://developer.apple.com/help/account/reference/supported-capabilities-ios/), [Sideloadly changelog](https://sideloadly.io/changelog.html), [AltStore Windows](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows), [AltStore signing source](https://github.com/altstoreio/AltStore/blob/develop/AltStore/Operations/ResignAppOperation.swift), [SideStore group provisioning source](https://github.com/SideStore/SideStore/blob/develop/SideStore/Core/Auth/DeveloperPortalProxy.swift)
