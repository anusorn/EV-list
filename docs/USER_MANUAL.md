# คู่มือผู้ใช้ — แผนที่สถานีชาร์จ EV ทั่วไทย (ev_th_map)

แอปนี้แสดงสถานีชาร์จรถยนต์ไฟฟ้า 4,813 แห่งในประเทศไทยบนแผนที่ OpenStreetMap ค้นหาสถานีตามเส้นทาง และนำทางไปยังสถานีได้ ไม่ต้องใช้ Google API key

---

## 1. การติดตั้ง

### 1.1 เว็บ (Web)
1. สร้างไฟล์ด้วย `scripts/build_web.sh` หรือ `scripts\build_web.ps1` ไฟล์ที่ได้จะอยู่ใน `flutter_app/build/web/`
2. เปิดผ่าน web server ใดก็ได้ เช่น
   `python3 -m http.server 8080 -d flutter_app/build/web`
3. เปิดเบราว์เซอร์ไปที่ `http://localhost:8080` (การเปิด index.html ตรงๆ ด้วย file:// จะใช้ไม่ได้)
4. หากต้องการตำแหน่งปัจจุบัน ให้กด "อนุญาต" ตำแหน่งในเบราว์เซอร์ (ต้องเปิดผ่าน https หรือ localhost)

### 1.2 Android (ติดตั้ง APK เอง)
1. ไฟล์ APK: `flutter_app/build/app/outputs/flutter-apk/app-release.apk`
2. คัดลอกไฟล์ไปที่โทรศัพท์ หรือใช้คำสั่ง `adb install app-release.apk`
3. เปิดไฟล์บนโทรศัพท์ ถ้ามีคำเตือน ให้ไปที่ ตั้งค่า → ความปลอดภัย แล้วเปิด "อนุญาตให้ติดตั้งแอปที่ไม่รู้จัก" สำหรับแอปที่ใช้เปิดไฟล์
4. เมื่อเปิดแอปครั้งแรก ให้อนุญาตตำแหน่ง (Location) เพื่อใช้ปุ่มตำแหน่งของฉันและการนำทาง

### 1.3 Windows
1. รัน `scripts\build_windows.bat` (หรือ `scripts\build_windows.ps1`) บนเครื่อง Windows ที่ติดตั้ง Flutter และ Visual Studio (Desktop C++) แล้ว
2. สคริปต์จะ build ไปที่
   `C:\Users\anuso\source\ev_stations\flutter_app\build\windows\x64\runner\Release\`
   **แล้วคัดลอกทุกอย่างในโฟลเดอร์ Release** (`ev_th_map.exe`, `*.dll`, โฟลเดอร์ `data\`) ไปไว้ที่รากโปรเจกต์
   `C:\Users\anuso\source\ev_stations\` (อยู่ข้างโฟลเดอร์ `flutter_app\`)
3. ดับเบิลคลิก `C:\Users\anuso\source\ev_stations\ev_th_map.exe`
4. สำคัญ: ไฟล์ .exe ต้องอยู่ร่วมกับ `*.dll` และโฟลเดอร์ `data\` เสมอ ถ้าจะย้ายไปเครื่องอื่น ให้คัดลอกไปทั้งชุด (ไฟล์เหล่านี้อยู่ใน .gitignore จึงไม่ถูก commit)

---

## 2. วิธีใช้งานทีละขั้น

### 2.1 เปิดแอป
แอปเปิดมาโดยยังไม่มีหมุด (DC และ AC ปิดอยู่ทั้งคู่) แต่จะเห็นเส้นแบ่ง 6 ภาค

ข้อมูลสถานีถูกตรวจอัปเดตเองประมาณสัปดาห์ละครั้งเมื่อมีอินเทอร์เน็ต ถ้ามีรายการใหม่ แอปจะโหลดให้ทันทีและขึ้นข้อความว่าอัปเดตข้อมูลสถานีแล้ว ไม่ต้องปิดแอป ถ้าตรวจไม่ได้ แอปยังใช้ข้อมูลเดิม ปุ่มรูปเมฆที่ขอบขวาใช้สั่งให้ตรวจทันที

![เปิดแอป](../build_shots/01_default_map_only_no_pins.png)

### 2.2 ปุ่ม DC / AC
- **DC** แสดงสถานีชาร์จเร็ว DC ทั้งหมด 3,583 แห่ง (รวมสถานีที่มีทั้ง DC และ AC) หมุดเป็นสีของแบรนด์ เช่น PTT ฟ้า, PEA ม่วง
- **AC** แสดงสถานี AC 2,335 แห่ง หมุดเป็นสีเทา สถานีที่ไม่ทราบประเภทจะแสดงเป็นวงกลมสีขาวขอบเทา (เฉพาะตอนเปิด AC)
- หมุดแต่ละอันมีอักษรย่อแบรนด์ 2 ตัว (เช่น PT, PE, EA, C+, C2, GA, GV, OC) ส่วนวงกลมที่มีตัวเลขคือกลุ่มสถานี (cluster) ตัวเลขบอกจำนวนสถานีในกลุ่ม

| เปิด DC | เปิด AC |
|---|---|
| ![DC](../build_shots/02_dc_on_zoom_letter_pins.png) | ![AC](../build_shots/03_ac_on_zoom.png) |

เมื่อเปิดทั้ง DC และ AC จะเห็นทุกแบรนด์:

![ทุกแบรนด์](../build_shots/12_dc_ac_all_brands_zoomed_in.png)

### 2.3 ปุ่ม "ภาค"
ใช้เปิดหรือปิดเส้นขอบและชื่อภาค 6 ภาค (เปิดไว้ตั้งแต่เริ่ม) ข้อมูลขอบเขตมาจาก geoBoundaries (ODbL 1.0)

| ภาพรวมประเทศ | ภาคกลาง |
|---|---|
| ![ไทย](../build_shots/16_thailand_overview.png) | ![กลาง](../build_shots/18_region_central.png) |

### 2.4 การซูม
- ซูมด้วยการบีบสองนิ้ว ล้อเมาส์ หรือแตะสองครั้ง
- หรือใช้ปุ่ม **+ / −** ที่มุมขวาล่าง (ระดับซูม 5–18)
- ซูมเข้าแล้วกลุ่มจะแตกออกเป็นหมุดรายสถานี

| ซูมออก | ซูมเข้า |
|---|---|
| ![ออก](../build_shots/11_dc_ac_all_brands_zoomed_out.png) | ![เข้า](../build_shots/12_dc_ac_all_brands_zoomed_in.png) |

### 2.5 ค้นหาสถานีตามเส้นทาง
1. กดไอคอนเส้นทางที่มุมขวาบน
2. พิมพ์ต้นทาง (เช่น กรุงเทพ) และปลายทาง (เช่น หัวหิน)
3. กด **หาสถานีตามเส้นทาง** แอปจะวาดเส้นทาง (ข้อมูลจาก OSRM) และแสดงสถานีใกล้เส้นทาง

![ฟอร์มเส้นทาง](../build_shots/23_route_search_form.png)

| ผลเส้นทาง (ซูมออก) | ซูมเข้า |
|---|---|
| ![route](../build_shots/09_route_dc_zoomed_out.png) | ![route in](../build_shots/10_route_dc_zoomed_in.png) |

### 2.6 ดูรายละเอียดสถานี
แตะหมุดเพื่อดูรายละเอียด ได้แก่ ชื่อ แบรนด์ ประเภท DC/AC หัวชาร์จ ที่อยู่ และแหล่งข้อมูล หมุดที่เลือกจะขยายใหญ่ขึ้น

| PTT | PEA |
|---|---|
| ![ptt](../build_shots/07_ptt_lightblue_selected.png) | ![pea](../build_shots/08_pea_purple_selected.png) |

### 2.7 นำทางไปสถานี
ในหน้ารายละเอียดสถานี กด **นำทาง** แอปจะวาดเส้นทางจากตำแหน่งของคุณไปยังสถานี พร้อมแสดงระยะทางและเวลาโดยประมาณ ถ้าต้องการนำทางจริง ให้กดลิงก์เปิด Google Maps

![นำทาง](../build_shots/24_navigate_from_my_location.png)

ปุ่ม ◎ ใช้เลื่อนแผนที่ไปยังตำแหน่งปัจจุบัน

---

## 3. การ build ใหม่ (สคริปต์ใน `scripts/`)

| แพลตฟอร์ม | คำสั่ง | ผลลัพธ์ |
|---|---|---|
| Windows | `scripts\build_windows.bat` | `flutter_app\build\windows\x64\runner\Release\` แล้ว **คัดลอกไปที่รากโปรเจกต์** (`ev_th_map.exe`, `*.dll`, `data\`) |
| Web | `scripts/build_web.sh` / `.ps1` | `flutter_app/build/web/` |
| Android | `scripts/build_android.sh` / `.ps1` | `flutter_app/build/app/outputs/flutter-apk/app-release.apk` |
| iOS (ยังไม่ได้ทดสอบ ต้องใช้ macOS + Xcode) | `scripts/build_ios.sh` | `flutter_app/build/ios/ipa/` |
| ทั้งหมด | `scripts/build_all.sh` / `.ps1` | ทุกข้อด้านบน |

ทุกสคริปต์จะตรวจว่ามี `flutter` หรือไม่ จากนั้นรัน `flutter pub get` แล้ว build แบบ release และพิมพ์ path ของไฟล์ที่ได้

**เครื่องที่ใช้ build:** เครื่องหลักคือ ThinkingMachine (Windows เนทีฟ) ซึ่งติดตั้ง Flutter 3.47.8 (`C:\src\flutter`), Android Studio + Android SDK/NDK (`C:\Users\anuso\AppData\Local\Android\Sdk`) และ Visual Studio Community 2026 ไว้ครบ ใช้สคริปต์ `.bat` / `.ps1` ได้ทั้ง Android และ Windows ส่วนเครื่อง box (Linux) ยังใช้ build Web/Android ได้เป็นเครื่องสำรอง

- Android บน ThinkingMachine ใช้เวลาประมาณ 3 นาที (APK 49.9 MB) ถ้าคัดลอกซอร์สมาจากเครื่องอื่น ให้ลบ `flutter_app\android\local.properties` ก่อน
- Windows ใช้เวลาประมาณ 73 วินาที คำเตือน "Nuget.exe not found" ไม่เป็นปัญหา ถ้า CMake แจ้งว่า cache path ไม่ตรง ให้ลบ `flutter_app\build\windows` แล้ว build ใหม่
- วิธีติดตั้งเครื่องมือบนเครื่อง Windows ใหม่ ดูหัวข้อ 3.2 ใน `docs/TECHNICAL.md`

---

## 4. สถาปัตยกรรมและข้อมูลตำแหน่ง (สรุป)
- **แอป:** Flutter + flutter_map
  - แผนที่: OpenStreetMap
  - เส้นทาง: OSRM
  - ค้นหาสถานที่: Nominatim
- **ข้อมูลสถานี:** ชุดที่ติดมากับแอปอยู่ใน `flutter_app/assets/stations.json` (4,813 แห่ง จากแผนที่ EVAT https://evsemap.evat.or.th/ และ Tesla จาก supercharge.info) หลังจากติดตั้ง แอปจะใช้สำเนาที่ดาวน์โหลดไว้ในเครื่องถ้ามี และตรวจหาชุดใหม่จาก GitHub ประมาณสัปดาห์ละครั้ง
  - DC 2,478 แห่ง
  - มีทั้ง DC และ AC 1,105 แห่ง
  - AC 1,083 แห่ง
  - ไม่ทราบประเภท 147 แห่ง
- **ขอบเขตภาค:** `flutter_app/assets/regions.json` สร้างจาก geoBoundaries THA ADM1 (ODbL 1.0) ด้วย `regions/build_regions.py`
- **API (Python):** พอร์ต 8765 เป็นส่วนเสริม
- **หมายเหตุ:** สถานะว่าง/ไม่ว่างของหัวชาร์จจะไม่ถูกแสดง ถ้าแหล่งข้อมูลไม่มีข้อมูลนี้ (แอปไม่สร้างสถานะขึ้นเอง)

รายละเอียดเพิ่มเติมอยู่ใน `docs/TECHNICAL.md`

## 5. ตำแหน่งไฟล์ต้นฉบับ
- **Box (Linux):** `/workspace/ev_stations/`
  - แอป: `flutter_app/lib/main.dart`
  - สคริปต์: `scripts/`
  - เอกสาร: `docs/`
  - ภาพหน้าจอ: `build_shots/`
- **Windows (ThinkingMachine, เครื่อง build หลัก):** `C:\Users\anuso\source\ev_stations\` (git repo)
  - ไฟล์ .exe หลังรันสคริปต์: `C:\Users\anuso\source\ev_stations\ev_th_map.exe` (อยู่ร่วมกับไฟล์จาก Release รวม 23 ไฟล์)
  - APK: `C:\Users\anuso\source\ev_stations\flutter_app\build\app\outputs\flutter-apk\app-release.apk`
  - เครื่องมือ: Flutter `C:\src\flutter` · Android SDK `C:\Users\anuso\AppData\Local\Android\Sdk` · Android Studio `C:\devx\Android\Android Studio`
- **Box (Linux, เครื่องสำรอง):** Flutter `/home/box/sdk/flutter` · Android SDK `/home/box/sdk/android`
