# แหล่งข้อมูลตำแหน่งสถานีชาร์จ EV (DATA_SOURCES)

โปรเจกต์ ev_stations · ข้อมูลชุดปัจจุบัน `flutter_app/assets/stations.json` / `ev_stations_th.csv` / `ev_stations_th.geojson` = **4,813 สถานี, 22 แบรนด์** (ดึงข้อมูลเมื่อ 28 ต.ค. 2026 เวลาไทย)

เอกสารนี้อ้างอิงเฉพาะหลักฐานที่อยู่ในโปรเจกต์ ได้แก่ `fetch_evat.py`, `evat.js`, `evat.log`, `sc.log`, `urls.log`, `fetch.log`, `ocm.json`, `osm.json`, `evat_operators.json`, ฟิลด์ `id` และ `source` ในไฟล์ข้อมูล, `regions/`, `flutter_app/lib/main.dart`, `api/app.html`, `DEV_PLAN.md`, `README.md`, `api_urls.md`, `api_contacts.md` ถ้าไม่มีหลักฐานจะเขียนว่า **ไม่ทราบ**

## 1. สรุปสั้น

- **ไม่มีการดึงข้อมูลจากเว็บหรือ API ของผู้ให้บริการรายใดโดยตรง** ทุกแบรนด์ยกเว้น Tesla มาจากแผนที่รวมของสมาคมยานยนต์ไฟฟ้าไทย (EVAT) ที่ https://evsemap.evat.or.th/ (ฟิลด์ `source` = `evsemap.evat.or.th (EVAT Thailand EVSE Map)`, id ขึ้นต้น `evat_<operator>_`)
- **Tesla Supercharger** มาจาก supercharge.info ซึ่งเป็นฐานข้อมูลของชุมชน ไม่ใช่ของ Tesla (ฟิลด์ `source` = `supercharge.info allSites`, id ขึ้นต้น `tesla_`)
- ไม่มีแหล่งใดให้สถานะหัวชาร์จแบบเรียลไทม์ (EVAT มีแค่ `status=active`, supercharge.info มีแค่ OPEN/CONSTRUCTION)

## 2. แหล่งรวม (aggregator) และ endpoint ที่ใช้จริง

### 2.1 EVAT Thailand EVSE Map

| รายการ | ค่า |
|---|---|
| หน้าเว็บ | `https://evsemap.evat.or.th/` |
| Backend | Supabase (PostgREST) โฮสต์ `https://qaxelkpljhgxgbyfpedw.supabase.co` พบใน `evat.js` (ไฟล์ JavaScript ของหน้าเว็บ EVAT ที่บันทึกไว้) พร้อม path `rest/v1` |
| สคริปต์ | `fetch_evat.py` รับ anon key กับ base URL ทางอาร์กิวเมนต์ หรือทาง `EVAT_ANON_KEY` / `EVAT_BASE_URL` งานรายสัปดาห์อ่านคีย์จาก secret `EVAT_ANON_KEY` และหาโฮสต์จากหน้าเว็บด้วย `scripts/fetch_evat_map.py` |
| Endpoint 1 | `GET {B}/stations?select=*,connections(*)` แบ่งหน้าด้วย header `Range: 0-999`, `1000-1999`, … จนได้น้อยกว่า 1,000 แถว → `evat_stations.json` |
| Endpoint 2 | `GET {B}/operators?select=key,name,logo_url` → `evat_operators.json` (23 operator) |
| Header | `apikey: <key>` และ `Authorization: Bearer <key>` |
| ผลลัพธ์ | `evat.log` = 4,815 สถานี; ในชุดข้อมูลสุดท้ายเหลือ 4,754 สถานี |
| ฟิลด์ที่ได้ | ชื่อ, ที่อยู่, ตำบล/อำเภอ, จังหวัด, lat/lng, operator, num_points, status, connections (connector_type เช่น AC_TYPE2 / DC_CCS2 / DC_CHADEMO, quantity, power_kw ซึ่งส่วนใหญ่ว่าง) |

หมายเหตุ: base URL ที่หน้าเว็บใช้ตอนนี้คือ `https://qaxelkpljhgxgbyfpedw.supabase.co/rest/v1` (โฮสต์อยู่ในบันเดิล `evat.js` / `/assets/index-UwI4uz7G.js`) `scripts/build_stations.py` แปลง `evat_stations.json` เป็น CSV, GeoJSON และ `stations.json` เหตุที่ 4,815 เหลือ 4,754 คือใน operator เดียวกัน แถวที่พิกัดปัด 5 ตำแหน่งทศนิยมซ้ำกับแถวที่เก็บไว้ก่อนหน้าถูกตัดออก 61 แถว (คนละ operator ที่พิกัดเดียวกันยังคงไว้) EVAT ไม่มีเอกสาร API ทางการ

### 2.2 supercharge.info (Tesla)

| รายการ | ค่า |
|---|---|
| Endpoint | `https://supercharge.info/service/supercharge/allSites` (JSON สาธารณะ ไม่เป็นทางการ) |
| ไฟล์ที่ได้ | `sc.json` (ทั่วโลก ขนาด 6,619,062 ไบต์ ตาม `sc.log`) |
| ผลลัพธ์ | 59 แห่งในไทย ฟิลด์ที่ใช้: ชื่อ, ที่อยู่, พิกัด, stallCount, powerKilowatt, status |
| สคริปต์กรองเฉพาะประเทศไทย | `scripts/build_stations.py` เก็บไซต์ที่ `address.country` เป็น `Thailand` ตามลำดับในไฟล์ รวมสถานะ OPEN, CONSTRUCTION, PLAN และ VOTING |

### 2.3 แหล่งที่ลองแล้วแต่ไม่ได้ใช้

| แหล่ง | Endpoint | ผล |
|---|---|---|
| Open Charge Map | `https://api.openchargemap.io/v3/poi` | ต้องใช้ API key (`ocm.json` = ข้อความแจ้งให้ใส่ key) ไม่ได้ใช้ |
| OpenStreetMap Overpass | `https://overpass-api.de/api/interpreter`, `https://overpass.kumi.systems/api/interpreter`, `https://maps.mail.ru/osm/tools/overpass/api/interpreter` | ได้คำตอบผิดพลาด (`fetch.log` ~156-160 ไบต์, `osm.json` = 504 Gateway Time-out) ไม่ได้ใช้ |
| PTT ArcGIS | `https://pttarcgisserver.pttplc.com/arcgis/rest/services/OR_EVStationPluz/LANDMARK/MapServer/0/query?where=1%3D1&returnCountOnly=true&f=json` | ตอบ 200 (`urls.log`) ได้ count 2,150,430 (`ptt_count.json`) เป็นชั้นข้อมูล landmark ไม่ใช่รายการสถานีชาร์จ ไม่ได้ใช้ |
| PEA VOLTA map | `https://peavoltaev.pea.co.th/volta-map` | 404 (`urls.log`) |

## 3. รายแบรนด์

คอลัมน์ "เว็บไซต์ทางการ (อ้างอิง)" **ไม่ได้ใช้ดึงข้อมูล** ตรวจด้วย curl เมื่อ 30 ต.ค. 2026 ~17:35 น. เวลาไทย ใส่เฉพาะที่ตอบ HTTP 200 ที่เหลือเขียนว่า ไม่ทราบ หรือระบุผล
"both" = สถานีมีทั้ง AC และ DC; "unknown" = ไม่มีข้อมูลหัวชาร์จ

| แบรนด์ (ชื่อในข้อมูล) | id prefix / operator key ของ EVAT | แหล่งข้อมูล (ดูข้อ 2) | รวม | DC | AC | both | unknown | เว็บไซต์ทางการ (อ้างอิง, ไม่ได้ใช้ดึงข้อมูล) |
|---|---|---|---|---|---|---|---|---|
| PTT EV Station PluZ (OR) | evat_pttor / pttor | EVAT (เท่านั้น) | 1,365 | 784 | 56 | 525 | 0 | `https://evstationpluz.pttor.com` |
| EleX by EGAT | evat_elexa / elexa | EVAT (เท่านั้น) | 556 | 363 | 167 | 24 | 2 | `https://www.elexaev.com` |
| PEA VOLTA | evat_pea / pea | EVAT (เท่านั้น) | 495 | 320 | 10 | 165 | 0 | `https://peavoltaev.pea.co.th` |
| SHARGE / ReverSharger (REVER) | evat_sharge / sharge | EVAT (เท่านั้น) | 467 | 198 | 165 | 97 | 7 | `https://sharge.co.th` |
| EA Anywhere | evat_ea / ea | EVAT (เท่านั้น) | 463 | 242 | 88 | 133 | 0 | `https://www.eaanywhere.com` |
| Evolt | evat_evolt / evolt | EVAT (เท่านั้น) | 335 | 45 | 252 | 38 | 0 | `https://www.evolt.co.th` |
| Spark EV | evat_spark / spark | EVAT (เท่านั้น) | 214 | 214 | 0 | 0 | 0 | `https://sparkev.co` |
| MEA EV | evat_mea / mea | EVAT (เท่านั้น) | 166 | 0 | 30 | 0 | 136 | `https://www.mea.or.th` |
| MG Super Charge | evat_mg / mg | EVAT (เท่านั้น) | 140 | 140 | 0 | 0 | 0 | `https://www.mgcars.com/th` |
| Altervim | evat_altervim / altervim | EVAT (เท่านั้น) | 119 | 23 | 3 | 93 | 0 | `https://altervim.com` |
| ESPRO | evat_espro / espro | EVAT (เท่านั้น) | 101 | 0 | 99 | 2 | 0 | ไม่ทราบ |
| Phithan Green | evat_phithan / phithan | EVAT (เท่านั้น) | 99 | 0 | 97 | 2 | 0 | ไม่ทราบ |
| Galvanic | evat_galvanic / galvanic | EVAT (เท่านั้น) | 60 | 17 | 35 | 8 | 0 | ไม่ทราบ |
| Tesla Supercharger | tesla | supercharge.info (ชุมชน) | 59 | 57 | 0 | 0 | 2 | ไม่ทราบ (tesla.com ตอบ 403) |
| GAC AION | evat_gac / gac | EVAT (เท่านั้น) | 58 | 37 | 9 | 12 | 0 | ไม่ทราบ |
| CHARGE+ | evat_chargeplus / chargeplus | EVAT (เท่านั้น) | 48 | 11 | 32 | 5 | 0 | ไม่ทราบ |
| Haupcar | evat_haup / haup | EVAT (เท่านั้น) | 23 | 0 | 23 | 0 | 0 | `https://www.haupcar.com` |
| Tocharge | evat_tocharge / tocharge | EVAT (เท่านั้น) | 16 | 16 | 0 | 0 | 0 | ไม่ทราบ |
| Charge24 | evat_charge24 / charge24 | EVAT (เท่านั้น) | 10 | 9 | 1 | 0 | 0 | ไม่ทราบ |
| EOSVOLT | evat_eosvolt / eosvolt | EVAT (เท่านั้น) | 7 | 2 | 4 | 1 | 0 | ไม่ทราบ |
| Eigen Energy | evat_eigen / eigen | EVAT (เท่านั้น) | 7 | 0 | 7 | 0 | 0 | ไม่ทราบ |
| PumpCharge | evat_pump / pump | EVAT (เท่านั้น) | 5 | 0 | 5 | 0 | 0 | ไม่ทราบ |
| **รวม** | | | **4,813** | | | | | |

- operator ใน EVAT ที่ไม่มีสถานีในชุดข้อมูลสุดท้าย: `onion` (on-ion / ARUN+) และ `chosen` (CHOSEN) — เหตุผล **ไม่ทราบ** (สคริปต์แปลงไม่อยู่ในโปรเจกต์)
- REVER / ReverSharger เป็นเครือข่ายเดียวกับ SHARGE (ดู `api_urls.md`) จึงรวมเป็นแถวเดียว
- "TEA" ที่เคยถูกถาม: ไม่พบผู้ให้บริการชื่อนี้ใน EVAT (ดู `DEV_PLAN.md`)

## 4. ขอบเขตภูมิภาค

| รายการ | ค่า |
|---|---|
| แหล่ง | geoBoundaries `gbOpen/THA/ADM1` (77 จังหวัด, simplified) ข้อมูลต้นทาง OpenStreetMap (Wambacher) |
| URL | `https://github.com/wmgeolab/geoBoundaries/raw/9469f09/releaseData/gbOpen/THA/ADM1/geoBoundaries-THA-ADM1_simplified.geojson` |
| ไฟล์ | `regions/adm1.geojson`, `regions/meta.json` → `regions/build_regions.py` รวมเป็น 6 ภาค → `flutter_app/assets/regions.json` |
| สัญญาอนุญาต | Open Data Commons Open Database License (ODbL) 1.0 |
| เครดิตที่ต้องแสดง | "© OpenStreetMap contributors, geoBoundaries" |

## 5. บริการที่แอปเรียกขณะใช้งาน

| บริการ | URL ที่ใช้ในโค้ด | ใช้ทำอะไร | ไฟล์ | สัญญาอนุญาต / ข้อกำหนด |
|---|---|---|---|---|
| OpenStreetMap tiles | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` (เว็บเดโมใช้ `https://{s}.tile.openstreetmap.org/...`) | ภาพแผนที่ | main.dart, api/app.html | ข้อมูล ODbL; ต้องแสดง "© OpenStreetMap contributors"; ต้องทำตาม Tile Usage Policy (ไม่ใช้หนัก) |
| Nominatim | `https://nominatim.openstreetmap.org/search?format=json&countrycodes=th&limit=1&q=...` | แปลงชื่อสถานที่เป็นพิกัด | main.dart, api/app.html | ข้อมูล ODbL; ตาม Nominatim Usage Policy (ไม่เกิน 1 คำขอ/วินาที, ต้องระบุ User-Agent) |
| OSRM (demo server) | `https://router.project-osrm.org/route/v1/driving/{lon},{lat};{lon},{lat}?overview=full&geometries=geojson` | คำนวณเส้นทาง | main.dart, api/app.html | ข้อมูลเส้นทางจาก OSM (ODbL); เซิร์ฟเวอร์ demo ไม่รับประกันการใช้งานจริง |
| Google Maps (ลิงก์เท่านั้น) | `https://www.google.com/maps/dir/?api=1&destination={lat},{lng}` | เปิดนำทางในแอป Google Maps | main.dart, api/app.html | เป็นลิงก์ ไม่ได้ดึงข้อมูล ไม่ใช้ API key |
| Leaflet / markercluster (เว็บเดโม) | unpkg.com/leaflet@1.9.4, unpkg.com/leaflet.markercluster@1.5.3 | ไลบรารีแผนที่ของ api/app.html | api/app.html | BSD-2-Clause / MIT |

## 6. สัญญาอนุญาตของข้อมูลสถานี

- EVAT: ไม่พบเงื่อนไขการใช้ข้อมูลหรือสัญญาอนุญาตในโปรเจกต์ → **ไม่ทราบ** ควรขออนุญาต EVAT (contact@evat.or.th ตาม `api_contacts.md`) ก่อนเผยแพร่เชิงพาณิชย์ และให้เครดิต "ข้อมูลสถานี: EVAT Thailand EVSE Map"
- supercharge.info: ไม่พบสัญญาอนุญาตในโปรเจกต์ → **ไม่ทราบ** ให้เครดิต "Tesla Supercharger: supercharge.info"

## 7. สิ่งที่ไม่ทราบ

1. ค่า anon key ที่ใช้ดึงสแนปช็อต 28 ต.ค. 2026 (ไม่ได้บันทึกในรีโป; โฮสต์ Supabase มาจาก `evat.js` และงานรายสัปดาห์อ่านคีย์จาก secret `EVAT_ANON_KEY`)
2. เหตุที่ operator `onion` และ `chosen` ไม่มีสถานีใน `evat_stations.json` ทั้งที่อยู่ใน `evat_operators.json` (สแนปช็อตที่ดึงมาไม่มีแถวของสองคีย์นี้)
3. สัญญาอนุญาตของข้อมูล EVAT และ supercharge.info
4. เว็บไซต์ทางการของแบรนด์ที่เขียนว่า ไม่ทราบ ในตารางข้อ 3
