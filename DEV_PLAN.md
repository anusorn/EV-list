# DEV_PLAN — EV Stations Thailand (Flutter + API)

ปรับปรุง 28 ต.ค. 2026 (เวลาไทย): จำกัดขอบเขตเฟส 1 (MVP) ให้เหลือ 3 ฟีเจอร์ ส่วนที่เหลือย้ายไป "เฟสถัดไป" (ไม่ได้ลบ)

## เฟส 1 — MVP
### ขอบเขต (มีแค่ 3 อย่าง)
1. **หน้าแผนที่แสดงตำแหน่งสถานีชาร์จ**: แผนที่ OSM (flutter_map), แพน/ซูมได้, คลัสเตอร์, ไอคอนหัวใจสีตามแบรนด์ (เลขในหัวใจ = จำนวนหัว), แตะเพื่อดูรายละเอียดพื้นฐาน (ชื่อ, แบรนด์, ที่อยู่, ประเภท/จำนวนหัว)
2. **สถานีตามเส้นทาง**: กรอกต้นทาง/ปลายทาง → เส้นทางจาก OSRM → แสดงสถานีในแนว ±5 กม. (ค่าคงที่) พร้อมจำนวนสถานี/หัว และรายการเรียงตามระยะ (geocode ต้นทาง/ปลายทางด้วย Nominatim เพื่อใช้กับเส้นทางเท่านั้น)
3. **ตัวกรอง DC / AC / ทั้งหมด**: มีผลกับแผนที่และผลเส้นทาง; สถานีที่ไม่ทราบประเภทแสดงเฉพาะเมื่อเลือก "ทั้งหมด" และมีป้ายระบุว่าไม่ทราบ

### หน้าจอเฟส 1
- แผนที่หลัก (มีชิป AC/DC/ทั้งหมด + ปุ่มเส้นทาง)
- แผงเส้นทาง (ต้นทาง/ปลายทาง + สรุปผล + รายการ)
- ป๊อปอัป/การ์ดรายละเอียดพื้นฐานของสถานี
- mockup อ้างอิง: 01_map_home, 03_route_planner (ส่วนที่เกินขอบเขตใน mockup เช่น แถบค้นหาสถานที่ ถือเป็นเฟสถัดไป)

### แหล่งข้อมูลเฟส 1
- dataset ev_stations_th.geojson (4,813 สถานี) โหลดแบบ static asset ในแอป หรือดึงจาก API
- **API เฟส 1**: `GET /stations?type=ac|dc|both` (คืนทั้งหมด หรือ `format=geojson`) และ `GET /stations/{id}` เท่านั้น

### สิ่งที่ต้องส่งมอบ (Deliverables) เฟส 1
- โปรเจกต์ Flutter `flutter_app/` (web + Android ก่อน)
- web build ที่ทดสอบแล้ว + ภาพหน้าจอใน `build_shots/`
- Android APK (debug/release)
- README วิธีรัน/บิลด์ (iOS ต้องใช้ Mac + Xcode, Windows ต้องใช้เครื่อง Windows ดูภาคผนวก D)

### ลำดับงาน
1. หน้าแผนที่ → 2. สถานีตามเส้นทาง → 3. ตัวกรอง AC/DC → 4. build web + ทดสอบ → 5. build APK

## เฟสถัดไป
ย้ายมาจากแผนเดิม (ยังไม่ทำในเฟส 1):
- ค้นหาสถานที่/ชื่อสถานี (Nominatim) + fly-to + ชิปนับจำนวนในรัศมี 5/10/25/50 กม. และนับในจอ
- ตัวกรองแบรนด์ (multi-select), จังหวัด, จำนวนหัวขั้นต่ำ; ปรับความกว้างแนวเส้นทาง ±2/5/10 กม.
- รายละเอียดสถานีแบบเต็ม (bottom sheet, รายหัว, kW, คัดลอกพิกัด, ลิงก์นำทาง Google Maps/OSM)
- สถานะเรียลไทม์รายหัว: endpoints `/stations/{id}/connectors`, `/stations/{id}/status`, `/status`, adapter ต่อแบรนด์ + refresh job (ต้องได้ OCPI/partner API ก่อน; ตอนนี้คืน 'unknown')
- endpoints `/brands`, `/provinces`, ตัวกรอง `brand`, `province`, `bbox`
- หน้าข้อมูลผู้ให้บริการ/API
- Dark mode, layout แท็บเล็ต/เดสก์ท็อปแบบหลายแผง, accessibility เต็มรูปแบบ (ทำพื้นฐานในเฟส 1)
- build iOS (Mac/Xcode) และ Windows
- เพิ่มแหล่งข้อมูล OSM/Open Charge Map, normalize ชื่อจังหวัด (ของ Tesla), dedupe ข้ามแบรนด์

## Design reference: PugEV (ต้นแบบหลักของเฟส 1)
อ้างอิงภาพหน้าจอที่ผู้ใช้ให้มาใน design_refs/*.jpg (pugev.com)
- **โทนสี**: พื้นครีมอุ่น #F1EEE7 / การ์ด #FFFBF3, ปุ่มหลักสีแทน/น้ำตาล #B08968, accent เขียวเสจ (ประมาณ #7A9A6E) สำหรับ badge, ส้ม #E07A3F สำหรับ badge kW, ข้อความ #2B2620
- **หน้าแผนที่**: แถบค้นหาลอยมุมโค้ง (มีมาสคอต) + ปุ่มตัวกรอง, แถวชิป (พร้อมใช้งาน, DC, AC, …), หมุดเป็นวงกลมโลโก้แบรนด์ + badge เขียว "ว่าง/ทั้งหมด" + badge ส้ม kW, ปุ่มตำแหน่งฉัน, bottom sheet ลากได้ "สถานีใกล้เคียง" เป็นการ์ด (kW สูงสุด, พอร์ต, ราคา)
- **หน้าเส้นทาง**: เส้นสีน้ำเงิน, หมุดมีเลขลำดับตามเส้นทาง, bottom sheet "N สถานี ตามเส้นทาง เรียงตามระยะ", ชิป ทั้งหมด/DC/AC, แท็บช่วง ทุกช่วง/ต้น/กลาง/ปลาย (มีจำนวน), การ์ดรายการ (kW, ประเภท)
- **รายละเอียดสถานี**: โลโก้ + ชื่อ + ระยะ, ที่อยู่, แถวสถิติ 3 ช่อง (kW สูงสุด | พอร์ต | ราคา), ปุ่ม ไปที่แอป/แชร์/บันทึก, ปุ่มหลัก "นำทาง"
- **ที่ปรับสำหรับเราในเฟส 1**: ไม่มีสถานะสด/ราคา → แสดง "จำนวนหัวทั้งหมด" (ไม่ใช่ ว่าง/ทั้งหมด) และไม่แสดงราคา; kW แสดงเมื่อมีข้อมูลเท่านั้น; หมุด = **รูปหัวใจสีแบรนด์ + อักษรย่อแบรนด์** (แทนโลโก้ ซึ่งยังไม่มีสิทธิ์ใช้) + badge เขียวจำนวนหัว; ไม่มีแถบค้นหาสถานที่/มาสคอต (เป็นเฟสถัดไป)
- Tesla reference: ข้าม (เว็บบล็อก)

## Design reference: Tesla (อ้างอิงรอง)
ภาพจาก design_refs/tesla_map1.jpg, tesla_map2.jpg, tesla_detail.jpg (tesla.com/findus)
- สไตล์มินิมอล โทนขาวดำ แผนที่สีเทาอ่อน
- แถบค้นหาสีขาวลอย + ปุ่มตัวกรอง
- หมุด: วงกลมแดง+สายฟ้า = Supercharger, หมุดเข้มโลโก้ Tesla = ศูนย์บริการ/สโตร์, หมุดเทา = Destination charger
- ปุ่มซูม +/- และปุ่มตำแหน่งฉัน มุมขวาล่าง
- Bottom sheet รายละเอียด: ป้ายประเภท, ชื่อตัวใหญ่, ที่อยู่, ไอคอนสิ่งอำนวยความสะดวก, ปุ่มนำทางสีเทา, ปุ่ม "ดูสถานที่ทั้งหมด"
- **เปรียบเทียบ**: PugEV = อบอุ่น ข้อมูลแน่น โลโก้แบรนด์+badge; Tesla = มินิมอล ไอคอนสีเดียว
- **ตัดสินใจ**: ใช้ PugEV เป็นสไตล์หลัก ยืมจาก Tesla: ปุ่มซูม/ตำแหน่งฉันที่สะอาดมุมขวาล่าง และ detail sheet แบบเรียบง่าย (ป้ายประเภท → ชื่อใหญ่ → ที่อยู่ → ข้อมูลสั้น → ปุ่มนำทาง)

# ภาคผนวก
หมายเหตุ: แผนนี้ไม่มีส่วน "ผู้ติดต่อ" — ช่องทางติดต่อผู้ให้บริการยังไม่ได้รวบรวม (มีเฉพาะ Spark EV: 02-096-6278, LINE @SparkEV จาก sparkev.co)

สถานะ: โค้ด Flutter อยู่ที่ flutter_app/ (pubspec.yaml, lib/main.dart) — ยังไม่ได้ build (ตามคำสั่ง; หยุดติดตั้ง Flutter SDK แล้ว)

## ภาคผนวก D: คำสั่ง build ทุกแพลตฟอร์ม
- สร้างโฟลเดอร์แพลตฟอร์ม: `cd flutter_app && flutter create --platforms=web,android,ios,windows .`
- Web: `flutter build web --dart-define=API=https://<api-host>`
- Android: `flutter build apk --dart-define=API=...` (ต้องมี Android SDK)
- iOS: `flutter build ipa` (ต้องใช้ macOS + Xcode)
- Windows: `flutter build windows` (ต้องใช้เครื่อง Windows + Visual Studio)
- Backend: `cd api && python3 server.py 8765` (ต้อง deploy ให้เข้าถึงจากมือถือได้; ตอนนี้ localhost บน box เท่านั้น)

## ภาคผนวก A: ตาราง URL แหล่งข้อมูล/API ของผู้ให้บริการ (ตรวจสอบโดย fetch จริง 28 ต.ค. 2026 ~16:30 น. เวลาไทย)

| ผู้ให้บริการ | URL ที่ยืนยันแล้ว (HTTP) | ประเภท | ตำแหน่ง | จำนวนหัว | สถานะเรียลไทม์ |
|---|---|---|---|---|---|
| PTT EV Station PluZ (OR) | https://evstationpluz.pttor.com (200, เว็บ) ; ArcGIS https://pttarcgisserver.pttplc.com/arcgis/rest/services/OR_EVStationPluz/LANDMARK/MapServer (200) | ไม่มี API สาธารณะที่มีเอกสาร; ArcGIS layer เป็น "ตำแหน่งสถานที่สำคัญ (landmark)" ยังไม่ยืนยันว่าเป็นรายการสถานีชาร์จ | ผ่าน EVAT map | ผ่าน EVAT | ไม่มีสาธารณะ (เฉพาะในแอป) |
| TEA | ไม่พบผู้ให้บริการสถานีชื่อ TEA; ที่ใกล้สุดคือ สมาคมยานยนต์ไฟฟ้าไทย (EVAT) ซึ่งทำแผนที่รวม https://evsemap.evat.or.th/ (200) | แผนที่รวม 21-23 operator (backend Supabase, read แบบสาธารณะผ่าน anon key ที่เว็บใช้เอง; ไม่มีเอกสาร API ทางการ) | ✅ | ✅ (connections.quantity) | ❌ มีแค่ status=active |
| EleX by EGAT | https://www.elexaev.com/station-maps-th (200, หน้าแผนที่) | ไม่มี API สาธารณะ | ผ่าน EVAT | ผ่าน EVAT | ในแอป EleXA เท่านั้น |
| EA Anywhere | https://www.eaanywhere.com/maps (200, หน้าแผนที่) | ไม่มี API สาธารณะ | ผ่าน EVAT | ผ่าน EVAT | ในแอปเท่านั้น |
| PEA VOLTA | https://peavoltaev.pea.co.th/volta-map → 404; ข้อมูลเปิดบางจังหวัดใน data.go.th/gdcatalog (เช่น สุพรรณบุรี, สระบุรี) | ไม่มี API สาธารณะ; มีแพลตฟอร์ม roaming สำหรับ operator พันธมิตร | ผ่าน EVAT | ผ่าน EVAT | ในแอป PEA VOLTA (ต้องเป็นพันธมิตร/roaming) |
| Altervim | ไม่ได้ตรวจยืนยันเว็บ | ไม่มี API สาธารณะที่พบ | ผ่าน EVAT | ผ่าน EVAT | ไม่มี |
| MEA EV | ไม่พบ API สาธารณะ | – | ผ่าน EVAT | ผ่าน EVAT | ไม่มี |
| Tesla | https://supercharge.info/service/supercharge/allSites (200, JSON ชุมชน ไม่ใช่ของ Tesla) ; tesla.com/findus ไม่มี API สาธารณะ | JSON สาธารณะ (ไม่เป็นทางการ) | ✅ 59 จุด | ✅ stallCount | ❌ (status=OPEN/CONSTRUCTION ไม่ใช่ occupancy) |
| Spark EV (บจ. สปาร์ค อีวี — JV ของ Cornerstone Technologies HK, ติดตั้งที่ปั๊มบางจาก) | https://sparkev.co/ (เว็บบริษัท) | ไม่มี API สาธารณะ | ผ่าน EVAT 214 | ผ่าน EVAT | ในแอป SPARK เท่านั้น |
| REVER / ReverSharger (Rêver Automotive ผู้จำหน่าย BYD; ระบบดำเนินการโดย Sharge Management Co., Ltd.) | https://reverautomotive.com/en (เว็บ) ; แอป ReverSharger (App Store id1492566430, ผู้พัฒนา Sharge Management) | ไม่มี API สาธารณะ; เป็นเครือข่ายเดียวกับ SHARGE | ผ่าน EVAT (รวมใน SHARGE 467) | ผ่าน EVAT | ในแอปเท่านั้น (แอประบุมี real-time) |
| Open Charge Map | https://openchargemap.org/site/develop/api (200); API https://api.openchargemap.io/v3/poi ต้องใช้ API key (ได้ 403 ถ้าไม่มี key) | API ทางการ มีฟิลด์ StatusType (รายงานโดยชุมชน ไม่ใช่เรียลไทม์) | ยังไม่ได้ดึง (ต้องสมัคร key ฟรี) | – | ❌ |
| OpenStreetMap Overpass | overpass-api.de ตอบ 406/ว่างจาก box นี้ ยังดึงไม่สำเร็จ | – | ยังไม่ได้ | – | ❌ |

**สรุปเรียลไทม์:** ไม่พบแหล่งสถานะหัวชาร์จเรียลไทม์แบบสาธารณะสำหรับผู้ให้บริการรายใดในไทย ต้องขอสิทธิ์ OCPI (roaming/partner) หรือ API พันธมิตรจากแต่ละ CPO โดยตรง
**ผู้ผลิตฮาร์ดแวร์ (ABB, Delta, Huawei ฯลฯ):** ไม่ได้ค้นเพิ่มตามคำสั่ง; API คลาวด์ของผู้ผลิตโดยทั่วไปใช้ได้เฉพาะเจ้าของ/ผู้ให้บริการเครื่อง ไม่ได้ verify URL

## ภาคผนวก B: ข้อจำกัดต่อผู้ให้บริการ (จากข้อมูลที่ตรวจแล้วเท่านั้น)
แหล่งที่ใช้ได้จริงตอนนี้: EVAT map (evsemap.evat.or.th) ให้ field: ชื่อ, ที่อยู่, ตำบล/อำเภอ(town), จังหวัด, lat/lng, operator, num_points, status(=active), connections(connector_type AC_TYPE2/DC_CCS2/DC_CHADEMO, quantity, power_kw ส่วนใหญ่ว่าง). ไม่มีราคา/เวลาเปิด/จอง/สถานะสด.

| ผู้ให้บริการ | ตำแหน่ง | จำนวนหัว | สถานะเรียลไทม์ | AC/DC | กำลังไฟ kW | ราคา | เวลาเปิด | จอง | แหล่ง |
|---|---|---|---|---|---|---|---|---|---|
| PTT EV Station PluZ | yes (EVAT 1,365) | yes (EVAT) | no public | yes | unknown (ส่วนใหญ่ว่าง) | no | no | no public (แอป) | EVAT |
| TEA | unknown — ไม่พบผู้ให้บริการชื่อนี้ (EVAT คือสมาคม/ผู้รวบรวม) | unknown | unknown | unknown | unknown | unknown | unknown | unknown | – |
| EleX by EGAT | yes (556) | yes | no public | yes | unknown | no | no | no public | EVAT |
| EA Anywhere | yes (463) | yes | no public | yes | unknown | no | no | no public | EVAT |
| PEA VOLTA | yes (495) | yes | no public (มีในแอป/roaming พันธมิตร) | yes | unknown | no | no (บางจังหวัดมีใน data.go.th) | no public | EVAT, data.go.th |
| Altervim | yes (119) | yes | no public | yes | unknown | no | no | no | EVAT |
| Tesla Supercharger | yes (59) | yes (stallCount) | no (มีแค่ OPEN/CONSTRUCTION) | DC | yes (powerKilowatt) | no | no | no | supercharge.info |
| Spark EV | yes (214) | yes | no public | yes | unknown | no | no | no public | EVAT |
| REVER / ReverSharger (=SHARGE) | yes (467 รวม SHARGE) | yes | no public (แอปมี real-time) | yes | unknown | no | no | no public (แอปมีจอง) | EVAT, App Store |

ทุกรายที่ต้องการสถานะสด/ราคา/จอง: ต้องขอ OCPI/partner API อย่างเป็นทางการจาก CPO

## ภาคผนวก E: บันทึกสถานะงาน (28 ต.ค. 2026 ~16:35 น. เวลาไทย)
- ✅ Dataset: ev_stations_th.csv / .geojson — 4,813 สถานี, 22 แบรนด์, มีพิกัดทุกแถว (EVAT 4,754 + Tesla 59), summary.md
- ✅ Backend API (Python stdlib) api/server.py — รันอยู่ที่ http://localhost:8765 บน box (ภายในเท่านั้น); endpoints /stations (brand, province, type=ac|dc|both, bbox, format=geojson), /stations/{id}, /connectors, /status, /status, /brands, /provinces, /app, /map; ทดสอบด้วย curl แล้ว
- ✅ เว็บแอป Leaflet (demo) api/app.html เสิร์ฟที่ /app: หัวใจ+จำนวนหัว, ค้นหา Nominatim/ชื่อสถานี, นับในจอ/รัศมี, เส้นทาง OSRM+นับในแนว, กรองแบรนด์/จังหวัด/AC-DC, ลิงก์ Google Maps (ไม่ใช้ key) — ยังไม่ได้ทดสอบในเบราว์เซอร์ (ทดสอบแค่ HTTP 200)
- ⏸ Flutter: โค้ดอยู่ flutter_app/ (ยังไม่ได้ compile/build); หยุดติดตั้ง Flutter SDK/JDK/Android SDK ตามคำสั่ง
- ❌ ยังไม่ได้: OSM Overpass (406/ว่างจาก box), Open Charge Map (ต้องมี API key), ตรวจรายจังหวัดชื่อซ้ำ (จังหวัดของ Tesla เป็นภาษาอังกฤษ → ยังไม่ normalize, มี 148 ค่าจังหวัด)
- สถานะเรียลไทม์: ไม่มีแหล่งสาธารณะสำหรับรายใด → API คืน 'unknown' + source + last_updated

## ภาคผนวก C: อ้างอิงการออกแบบ UI/UX (ครอบคลุมทุกเฟส; เฟส 1 ใช้เฉพาะส่วนที่เกี่ยวข้อง) — mockup: mockups/01–08*.png

### รายการหน้าจอ
1. **แผนที่หลัก (Map Home)**: แผนที่ OSM, หัวใจแสดงสถานี (เลขข้างในคือจำนวนหัวชาร์จ), คลัสเตอร์, ชิปตัวกรอง, ชิปนับ "ในจอ: X สถานี / Y หัว"
2. **ค้นหา (Search)**: ค้นชื่อสถานี (ข้อมูลในเครื่อง) + สถานที่/ที่อยู่ (Nominatim), แสดงผลล่าสุดและผลแนะนำ
3. **วางแผนเส้นทาง (Route Planner)**: ต้นทาง/ปลายทาง, OSRM, ความกว้างแนวเส้นทาง ±2/5/10 กม., รายการสถานีตามระยะทางบนเส้นทาง
4. **แผงตัวกรอง (Filters)**: แบรนด์ (multi-select), จังหวัด, AC/DC/ทั้งหมด, จำนวนหัวขั้นต่ำ, รัศมี 5/10/25/50 กม.
5. **รายละเอียดสถานี (Bottom sheet)**: ชื่อ, แบรนด์, ที่อยู่, หัวชาร์จแยกตามประเภทและจำนวน, kW, สถานะรายหัว (unknown + แหล่ง + เวลาอัปเดต), ปุ่ม "นำทาง" (Google Maps/OSM), ปุ่มคัดลอกพิกัด
6. **ข้อมูลผู้ให้บริการ/API**: ตาราง URL ที่ตรวจแล้ว, ข้อจำกัดของแต่ละราย, วันที่ดึงข้อมูล, ลิงก์แหล่งที่มา

### Layout ตามขนาดจอ
- **มือถือ (<600dp)**: แผนที่เต็มจอ, แถบค้นหาลอยด้านบน, ชิปตัวกรองเลื่อนแนวนอนอยู่ใต้แถบค้นหา, FAB เส้นทาง/ตำแหน่งฉัน มุมขวาล่าง, รายละเอียดใช้ bottom sheet แบบลากได้ (peek 25% / half / full), ตัวกรองใช้ bottom sheet เต็มจอ
- **แท็บเล็ต (600–1024dp)**: แผงด้านซ้ายกว้าง 360dp (ค้นหา/ตัวกรอง/ผลลัพธ์) พับเก็บได้ + แผนที่, รายละเอียดใช้ side sheet
- **เดสก์ท็อป/เว็บ (>1024dp)**: แผงซ้าย 400dp + แผนที่ + แผงขวา 360dp (รายละเอียด/เส้นทาง), รองรับคีย์ลัด

```
มือถือ                         เดสก์ท็อป
┌───────────────────┐        ┌────────┬──────────────────┬────────┐
│[🔍 ค้นหา...    ][⚙]│        │ 🔍 ค้นหา │                  │ รายละเอียด│
│(PTT)(EleX)(AC)(DC)│        │ ตัวกรอง  │      แผนที่        │ สถานี   │
│                   │        │ ☐ PTT   │   ❤3  ❤2  (25)    │ ❤ 4 หัว  │
│   ❤2   ❤4  (12)   │        │ ☐ EleX  │                  │ CCS2 x2 │
│      ◉ ค้นหา       │        │ AC|DC|ทั้งหมด│  [ในจอ: 120/310] │ สถานะ: ? │
│ [ในรัศมี10กม.: 8/21]│        │ ผลลัพธ์... │                  │[นำทาง]  │
│              [➤]  │        └────────┴──────────────────┴────────┘
├───────────────────┤
│ ▔▔ bottom sheet    │
│ ชื่อสถานี · แบรนด์    │
└───────────────────┘
```

### สี (Color palette)
- Primary #1B5E20 (เขียวพลังงาน), Secondary #0277BD, Accent/หัวใจตั้งต้น #E0245E, พื้นหลัง #FAFAFA, พื้นผิว #FFFFFF, ข้อความ #1C1B1F / #5F6368
- **สีหัวใจตามแบรนด์**: PTT EV Station PluZ #0057B8 · EleX by EGAT #F7A600 · PEA VOLTA #6A1B9A · EA Anywhere #00A651 · SHARGE/ReverSharger #E53935 · Evolt #00ACC1 · Spark EV #FF6D00 · MEA EV #F57C00 · Altervim #7CB342 · Tesla #CC0000 · MG #8D6E63 · อื่น ๆ #757575 (สีออกแบบเอง ไม่ใช่สีแบรนด์ทางการ ต้องตรวจกับ brand guideline ก่อนใช้จริง)
- **AC กับ DC**: ใช้ขอบหัวใจ + ไอคอนย่อ ไม่ใช้สีอย่างเดียว: AC = ขอบน้ำเงิน #1E88E5 + ปลั๊ก, DC = ขอบส้ม #FB8C00 + ⚡, มีทั้งสองแบบ = ขอบสองสี, ไม่ทราบ = ขอบเทาประ #9E9E9E + "?"
- **สีสถานะ**: ว่าง #2E7D32 · กำลังใช้ #F9A825 · ออฟไลน์/เสีย #C62828 · **ไม่ทราบ #9E9E9E** (ค่าเริ่มต้นตอนนี้ ห้ามแสดงเป็นสีเขียว) + ป้ายข้อความเสมอ

### ตัวอักษร
- Noto Sans Thai (หลัก) / Sarabun (สำรอง), ตัวเลขใช้ Noto Sans tabular
- ขนาด: หัวข้อ 20/24sp, หัวข้อย่อย 16sp, เนื้อหา 14sp, คำอธิบาย 12sp; line-height ≥1.5 (สระ/วรรณยุกต์ไทยไม่ถูกตัด)

### การโต้ตอบหลัก
- ซูม: pinch/scroll/ปุ่ม +/-; คลัสเตอร์แสดงจำนวนสถานี (และจำนวนหัวใน tooltip), แตกออกเมื่อซูมเกิน 13
- ค้นหา: เลือกผลแล้ว fly-to (ประมาณ 1 วินาที) + หมุดปัก + วงรัศมี + **ชิปนับ "ในรัศมี 10 กม.: 8 สถานี / 21 หัว"** (แตะชิปเพื่อเปลี่ยนรัศมี)
- เส้นทาง: เส้นสีน้ำเงิน + แถบโปร่งแสงแสดงแนว ±กม., รายการสถานีเรียงตามระยะจากต้นทาง, แตะรายการแล้วแผนที่เลื่อนไปที่สถานีนั้น
- ชิปแบรนด์/AC-DC: toggle ได้ทันที นับใหม่ทุกครั้ง แสดงจำนวนในชิป เช่น "DC (3,583)"
- Bottom sheet: แตะหัวใจเพื่อ peek ลากขึ้นดูหัวรายตัว; สถานะ unknown แสดง "ไม่มีข้อมูลเรียลไทม์สาธารณะ · แหล่ง: EVAT · อัปเดต 28 ต.ค. 2026"

### การเข้าถึง (Accessibility)
- คอนทราสต์ ≥ 4.5:1, ไม่สื่อความหมายด้วยสีอย่างเดียว (มีไอคอน/ข้อความประกอบ), ปุ่มแตะ ≥ 48dp
- Semantics label สำหรับ screen reader (TalkBack/VoiceOver) เช่น "สถานี PTT บางนา, 4 หัว, DC, สถานะไม่ทราบ"
- รองรับขยายตัวอักษรถึง 200%, ใช้คีย์บอร์ดบนเว็บ/เดสก์ท็อปได้ (Tab, Enter, / = ค้นหา), ลด animation ตามการตั้งค่าระบบ

### Dark mode
- พื้นหลัง #121212, พื้นผิว #1E1E1E, ข้อความ #E6E1E5; tiles แผนที่โทนมืด (เช่น CARTO Dark, ต้องตรวจเงื่อนไขการใช้งาน) หรือใช้ filter
- สีหัวใจเพิ่มความสว่างประมาณ 15% + ขอบขาวบาง ๆ ให้เห็นชัด; ตามการตั้งค่าระบบ + สลับเองได้

## อัปเดต (28 ต.ค. 2026): หมุดสไตล์ Tesla + หน้ารายละเอียด + นำทาง
- **หมุด:** วงกลมพร้อมไอคอนสายฟ้า โดย **แดง #E31937 = DC**, **เทา #8E8E93 = AC**
  - สถานีที่มีทั้ง AC และ DC นับเป็น DC (สีแดง)
  - ไม่ทราบประเภท = วงกลมขาว ขอบเทา (147 สถานี)
- **"T" สีดำ (ศูนย์บริการ Tesla):** ชุดข้อมูลไม่มีข้อมูลศูนย์บริการ จึงยังไม่แสดง
- **ผู้ให้บริการ:** ป้ายตัวย่อเล็กๆ มุมล่างขวาของหมุด (เช่น PTT, EA, PEA)
  - นี่เป็นการตีความของเรา Tesla เองไม่มีป้ายแบบนี้
- **แตะหมุด:** แผนที่เลื่อนไปที่หมุดแบบมีแอนิเมชัน แล้วเปิดแผ่นรายละเอียด แสดง:
  - ชื่อ, ผู้ให้บริการ, ที่อยู่
  - เวลาให้บริการ: ไม่มีข้อมูล (ไม่มีแหล่งข้อมูล)
  - AC/DC, จำนวนหัว, หัวชาร์จ
  - สถานะเรียลไทม์: ไม่มีข้อมูลสาธารณะ
- **นำทาง:**
  - ขอตำแหน่งปัจจุบันด้วย geolocator แล้วใช้ OSRM วาดเส้นทางในแอป พร้อมแบนเนอร์ระยะทาง/เวลา
  - ปุ่ม Google Maps เป็นลิงก์ธรรมดา ไม่ใช้ API key
- **สิทธิ์ตำแหน่ง:**
  - Android: ACCESS_FINE/COARSE_LOCATION (เพิ่มแล้ว)
  - iOS: NSLocationWhenInUseUsageDescription (เพิ่มแล้ว)
- **Deep link สำหรับทดสอบ:** `?select=<id>` และ `?select=<id>&nav=1`

## ลำดับแพลตฟอร์มและการตั้งค่าเครื่อง Windows ("Thinking Machine")
ลำดับ: Windows, Web, Android ก่อน แล้วจึงทำ iOS ภายหลังบน Mac ของ Max

1. ติดตั้ง Flutter SDK (stable) เช่นที่ `C:\src\flutter` แล้วเพิ่ม `C:\src\flutter\bin` ลงใน PATH
2. ติดตั้ง Visual Studio 2022 พร้อม workload **"Desktop development with C++"** (จำเป็นสำหรับ build บน Windows)
3. ติดตั้ง Android Studio พร้อม Android SDK, Platform-Tools และ cmdline-tools แล้วรัน `flutter doctor --android-licenses`
4. ติดตั้ง Chrome (สำหรับ web)
5. รันคำสั่งต่อไปนี้ใน flutter_app:
```
flutter doctor
flutter pub get
flutter run -d windows | flutter run -d chrome
flutter build windows --release   # build\windows\x64\runner\Release\
flutter build web --release       # build\web\
flutter build apk --release       # build\app\outputs\flutter-apk\app-release.apk
```
6. iOS (ภายหลังบน Mac ของ Max): ติดตั้ง Xcode และ CocoaPods แล้วรัน `flutter build ipa`

## อัปเดต (28 ต.ค. 2026, 17:30 เวลาไทย): หมุดเล็ก + ตัวอักษรแบรนด์ + สีแบรนด์ + ค่าเริ่มต้น DC
- **ขนาดหมุด:** จาก 30px เป็น 18px (ตอนเลือกอยู่ 40px เป็น 26px) พื้นที่แตะยังเป็น 32×32 แบบโปร่งใส
  - ฟองกลุ่ม (cluster) จาก 44 เป็น 30
  - เส้นทางวาดทับเหนือหมุดและฟองกลุ่ม พร้อมขอบสีขาว 2px
- **ตัวอักษรบนหมุด:** แสดงอักษรตัวแรกของชื่อผู้ให้บริการ (แทนสายฟ้า/ลำดับเส้นทาง)
  - มีอักษรซ้ำกัน: P = PTT/PEA/Phithan/PumpCharge, E = EA/EleX/Evolt/ESPRO/EOSVOLT/Eigen, M = MEA/MG, S = SHARGE/Spark, T = Tesla/Tocharge, C = CHARGE+/Charge24, G = GAC/Galvanic
  - สีช่วยแยกแบรนด์ได้บางส่วน ถ้าต้องการแยกชัดขึ้นในเฟสถัดไปค่อยใช้ 2 ตัวอักษร
- **ตัวเลขบนแผนที่:** คือจำนวนสถานีในฟองกลุ่ม (`ms.length`) เท่านั้น
  - ลำดับ 1,2,3 ของเส้นทางเหลือเฉพาะในรายการชีต
- **สี:** AC = เทา #8E8E93 ส่วน DC (รวม AC+DC) = สีแบรนด์ และสถานีไม่ทราบประเภท = วงขาวขอบเทา
  - **การแยก DC/AC ตอนนี้ดูจาก "มีสี" กับ "เทา" แทนแดงกับเทา**
- **เปิดแอปครั้งแรกไม่แสดงหมุดเลย** (มีแต่แผนที่) มีปุ่มสลับ 2 ปุ่มคือ DC และ AC ซึ่งปิดอยู่ตอนเริ่ม แทนชิปแบบเดิม ทั้งหมด/DC/AC
  - สถานีที่มีทั้ง AC+DC แสดงเมื่อเปิดปุ่มใดปุ่มหนึ่ง
  - สถานีไม่ทราบประเภทแสดงเฉพาะตอนเปิด AC
  - EA Anywhere แสดงเหมือนผู้ให้บริการอื่น ไม่มีปุ่มแยก
  - Deep link `?type=dc|ac|both` ยังใช้ได้

## อัปเดต (28 ต.ค. 2026, 18:45 เวลาไทย): ตัวย่อบนหมุด + ตารางสี
หมุดแสดงตัวย่อ 2 ตัวอักษร คือ 2 ตัวแรกของชื่อแบรนด์ (ตัดสัญลักษณ์และช่องว่างออก) เป็นตัวพิมพ์ใหญ่ ขนาดตัวอักษร 7.5pt บนหมุด 18px
- ถ้าซ้ำกันจะกำหนดตัวย่อเฉพาะไว้ใน `labelOverride` ใน `lib/main.dart`
- ตอนนี้ไม่มีตัวย่อซ้ำกันแล้ว
- AC = เทา #8E8E93, DC (รวม AC+DC) = สีแบรนด์, ไม่ทราบประเภท = วงขาวขอบเทา
- ตัวอักษรเลือกขาวหรือดำอัตโนมัติตามความสว่างของพื้น

| แบรนด์ | ตัวย่อ | สี DC | ที่มาของสี |
|---|---|---|---|
| PTT EV Station PluZ (OR) | PT | #4FC3F7 | ฟ้าอ่อนตามที่ผู้ใช้เลือก |
| PEA VOLTA | PE | #6A1B9A | ม่วงสไตล์ PEA (ประมาณ) |
| EA Anywhere | EA | #00A651 | ประมาณ |
| EleX by EGAT | EL | #154295 | สีหลักของเว็บ egat.co.th ไม่ใช่สีของ EleX โดยตรง (ประมาณ) |
| Evolt | EV | #FD8223 | สีหลักใน HTML ของ evolt.co.th |
| MEA EV | ME | #FE5000 | พบใน HTML ของ mea.or.th |
| Altervim | AL | #0DAD4B | พบใน HTML ของ altervim.com (ประมาณ) |
| Tesla Supercharger | TE | #E31937 | ประมาณ (tesla.com บล็อกการดึงข้อมูล) |
| SHARGE / ReverSharger | SH | #E53935 | ประมาณ |
| Spark EV | SP | #FF6D00 | ประมาณ |
| MG Super Charge | MG | #C8102E | ประมาณ |
| ESPRO | ES | #1E88E5 | ประมาณ |
| Phithan Green | PH | #2E7D32 | ประมาณ |
| Galvanic | GV | #00897B | ประมาณ |
| GAC AION | GA | #00A3E0 | ประมาณ |
| CHARGE+ | C+ | #00C389 | ประมาณ |
| Charge24 | C2 | #6D4C41 | ประมาณ |
| Haupcar | HA | #1565C0 | ประมาณ |
| Tocharge | TO | #3949AB | ประมาณ |
| EOSVOLT | EO | #5E35B1 | ประมาณ |
| Eigen Energy | EI | #00796B | ประมาณ |
| PumpCharge | PU | #D81B60 | ประมาณ |
| One Charge | OC | #263238 | ประมาณ |

**หมายเหตุ One Charge:** ตอนนี้ใส่ไว้แค่ตัวย่อและสี ข้อมูลยังไม่มีสถานีของ One Charge
- ใน EVAT ไม่มี operator ชื่อนี้
- มีสถานีเดียวที่ชื่อมีคำว่า "ย้ายค่ายจากวันชาร์จ" (elexa_0548) ซึ่งตอนนี้เป็นของ EleX แล้ว
- แหล่งข้อมูลที่อาจใช้ได้ในอนาคตคือแอปหรือเว็บของ One Charge หรือ Open Charge Map (ต้องมี API key) ต้องตรวจสอบก่อนใช้ และห้ามสร้างข้อมูลขึ้นเอง

## อัปเดต (28 ต.ค. 2026, 19:00 เวลาไทย): เส้นแบ่ง 6 ภาค
- **ที่มาของข้อมูลขอบเขต:**
  - geoBoundaries `gbOpen/THA/ADM1` (77 จังหวัด, simplified) จาก OpenStreetMap (Wambacher)
  - สัญญาอนุญาต **ODbL 1.0** ต้องให้เครดิต "© OpenStreetMap contributors, geoBoundaries"
  - URL: https://github.com/wmgeolab/geoBoundaries/raw/9469f09/releaseData/gbOpen/THA/ADM1/geoBoundaries-THA-ADM1_simplified.geojson
- **วิธีสร้าง:** `regions/build_regions.py` รวมจังหวัดเป็น 6 ภาคทางการ ใช้การจัดกลุ่มเดียวกับ `region_counts.py`
  - ใช้ shapely `unary_union` แล้ว simplify 0.01°
  - ได้ผลเป็น `flutter_app/assets/regions.json` (40KB)
  - ไม่ได้วาดหรือแก้รูปทรงเอง
- **ในแอป:**
  - วาดเป็นเส้นขอบสีของแต่ละภาค พร้อมป้ายชื่อภาษาไทย
  - ปุ่ม "ภาค" เปิดอยู่เป็นค่าเริ่มต้น
  - Deep link `?view=lat,lng,zoom` ใช้ถ่ายภาพหน้าจอ
- **จำนวนสถานีต่อภาค:**
  - กลาง 2,593
  - ตะวันออกเฉียงเหนือ 590
  - ตะวันออก 588
  - ใต้ 450
  - เหนือ 310
  - ตะวันตก 275
  - จัดภาคไม่ได้ 7
