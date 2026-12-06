# เอกสารทางเทคนิค — แผนที่สถานีชาร์จ EV ทั่วประเทศไทย

ปรับปรุงล่าสุด: 6 ธ.ค. 2026 (เวลาไทย) · repo git: `main`

## 1. ภาพรวมสถาปัตยกรรม

```
 แหล่งข้อมูลสาธารณะ → pipeline (Python) → ผลลัพธ์

 EVAT EVSE Map (Supabase REST)
   └─► fetch_evat.py ─► evat_stations.json ─┐
 supercharge.info allSites JSON             │
   └─► sc.json ─────────────────────────────┤
                                            ├─► ev_stations_th.csv
                                            │   / .geojson / summary.md
                                            └─► flutter_app/assets/
                                                stations.json (แอป)
 geoBoundaries THA ADM1 (OSM)
   └─► regions/build_regions.py
       └─► flutter_app/assets/regions.json (เส้น 6 ภาค)

 แอป Flutter (Web / Android / Windows / iOS)
   อ่านข้อมูลสถานีจากแคชในเครื่อง ถ้ายังไม่มีก็ใช้ assets ในตัวแอป
   สัปดาห์ละครั้งตรวจ published/manifest.json บน main
   (raw.githubusercontent.com) แล้วโหลด published/stations.json เมื่อเปลี่ยน
    ├─ แผนที่ฐาน: OpenStreetMap tiles
    │   (tile.openstreetmap.org)
    ├─ ค้นหาสถานที่: Nominatim
    │   (nominatim.openstreetmap.org)
    └─ เส้นทาง/นำทาง: OSRM public router
        (router.project-osrm.org)

 Python API (api/server.py, stdlib)
   ให้บริการ CSV เดียวกันเป็น REST + หน้าเว็บ Leaflet สาธิต
```

ใช้เฉพาะบริการฟรี/เปิด (ไม่มี Google API key) ปุ่ม "Google Maps" เป็นเพียงลิงก์ธรรมดา

### 1.1 แอป Flutter (`flutter_app/`)
| ส่วน | รายละเอียด |
|---|---|
| ไฟล์หลัก | `lib/main.dart` (แผนที่), `lib/station_update.dart` (ตัดสินใจอัปเดตและตรวจไฟล์), `lib/place_input.dart` |
| แพ็กเกจ | `flutter_map` ^7 (แผนที่), `flutter_map_marker_cluster` ^1.4 (จัดกลุ่มหมุด), `latlong2`, `http`, `geolocator` ^13 (ตำแหน่ง), `url_launcher` ^6.3 (ลิงก์ Google Maps) |
| Assets | `assets/stations.json` (อาร์เรย์ `[id, name, brand, address, province, lat, lng, heads, connectors, type]`, ชุดที่ฝังมากับแอป ใช้เมื่อออฟไลน์หรือเปิดครั้งแรก), `assets/regions.json` (6 ภาค, 40 KB, ไม่ได้อัปเดตรายสัปดาห์) |
| ข้อมูลที่อัปเดต | แคชใน application support directory (`station_data/stations.json`) ทับ assets เมื่อมีไฟล์ที่ตรวจแล้ว เว็บเก็บใน local storage ถ้าเก็บได้ |
| คลาส/ฟังก์ชันหลัก | `St` (ข้อมูลสถานี), `pinMarker()` (หมุดวงกลม 18 px + ตัวย่อ 2 ตัวอักษร), `dcBrandColor` / `labelOverride` (สีและตัวย่อแบรนด์), `pass()` (ตัวกรอง DC/AC), `findRoute()` (Nominatim + OSRM + แนว ±5 กม.), `details()` (แผ่นรายละเอียด), `navigate()` (Geolocator + OSRM), `animateTo()` |
| เลเยอร์แผนที่ (ล่าง→บน) | OSM tiles → เส้น 6 ภาค → กลุ่มหมุด (cluster) → เส้นทาง/เส้นนำทาง (ขอบขาว) → ป้ายชื่อภาค → หมุดที่เลือก |
| ค่าเริ่มต้น | ไม่แสดงหมุด (DC ปิด, AC ปิด), เส้นภาคเปิด |
| Deep link (web) | `?type=dc|ac|both`, `?from=..&to=..` (เส้นทาง), `?select=<id>` (เปิดรายละเอียด), `&nav=1` (นำทาง), `?view=lat,lng,zoom` |
| สิทธิ์ | Android: INTERNET, ACCESS_FINE/COARSE_LOCATION · iOS: NSLocationWhenInUseUsageDescription |
| การซูม | pinch / scroll-wheel / double-tap / ลาก (ปิดหมุน) + ปุ่ม +/− ทุกโหมด; cluster แตกเป็นหมุดเดี่ยวที่ zoom ≥ 15 (โหมดเส้นทาง ≥ 11) |

### 1.2 Python API (`api/server.py`, ไม่ต้องติดตั้งไลบรารี)
`cd api && python3 server.py 8765`
- `GET /stations?brand=&province=&type=ac|dc|both&bbox=w,s,e,n&format=geojson`
- `GET /stations/{id}`, `/stations/{id}/connectors`, `/stations/{id}/status`
- `GET /status`, `/brands`, `/provinces`, `/app` (เว็บ Leaflet สาธิต), `/map`
- Adapter ต่อแบรนด์ (`ADAPTERS`) — ยังไม่มีแหล่งเรียลไทม์สาธารณะ จึงคืนสถานะ `unknown` เสมอ (ไม่สร้างสถานะขึ้นเอง); reload ข้อมูลทุก 1 ชม.

### 1.3 สคริปต์ข้อมูล
| ไฟล์ | หน้าที่ |
|---|---|
| `fetch_evat.py` | ดึงรายการสถานีที่หน้า https://evsemap.evat.or.th/ ใช้จริง: `stations?select=*,connections(*)` แบ่งหน้าด้วย `Range` แล้วตามด้วย `operators` จาก Supabase REST (อ่านอย่างเดียว) คีย์ส่งทางอาร์กิวเมนต์หรือตัวแปร `EVAT_ANON_KEY` ไม่พิมพ์คีย์ |
| `scripts/fetch_evat_map.py` | เปิดหน้า evsemap เพื่อหาโฮสต์ API แล้วเรียก `fetch_evat.py` ถ้าไม่มี `EVAT_ANON_KEY` หรือดึงไม่สำเร็จ จะคงสแนปช็อตเดิมและออกด้วยรหัส 0 |
| `scripts/fetch_supercharge.py` | GET ครั้งเดียวที่ `supercharge.info/service/supercharge/allSites` (Tesla ไม่ได้อยู่ในแผนที่ EVAT) ล้มเหลวแล้วคง `sc.json` เดิม |
| `scripts/build_stations.py` | รวม EVAT + Tesla ไทย เป็น CSV, GeoJSON, `summary.md`, `flutter_app/assets/stations.json` และสำเนาที่เผยแพร่ `published/stations.json` + `published/manifest.json` เขียนก็ต่อเมื่อเนื้อหาสถานีเปลี่ยน และไม่เขียนถ้าจำนวนน้อยกว่า 80% ของชุดก่อนหน้า |
| `sc.json` | สแนปช็อต allSites จาก supercharge.info (ชุมชน ไม่ใช่ API ทางการ) งานรายสัปดาห์ไม่ commit ไฟล์นี้ |
| `ev_stations_th.csv` / `.geojson` / `summary.md` | ชุดข้อมูลรวมหลัง normalize แบรนด์ + dedupe (CSV เป็น UTF-8 BOM) |
| `flutter_app/assets/stations.json` | อาร์เรย์กะทัดรัดที่แอปใช้ตอนออฟไลน์/ครั้งแรก สร้างโดย `scripts/build_stations.py` |
| `published/manifest.json` | `schema_version`, `version`, `generated_at`, `sha256`, `station_count`, `source` ของไฟล์ที่เผยแพร่ (`published/` ไม่ใช่ `data/` เพราะราก `data/` ถูก ignore สำหรับผล build Windows) |
| `region_counts.py` | นับสถานีต่อภาค (แปลงชื่อจังหวัดสะกดต่าง ๆ เป็นชื่อมาตรฐาน) |
| `regions/build_regions.py` | รวมขอบเขตจังหวัด → 6 ภาค (shapely `unary_union`, simplify 0.01°) → `assets/regions.json` |
| `build_shots/shoot*.py` | ถ่ายภาพหน้าจอเว็บด้วย Playwright (Chrome headless) |

### 1.4 โฟลว์การทำงานของโปรแกรม

ไดอะแกรมนี้สรุปจาก `flutter_app/lib/main.dart` ตั้งแต่เปิดแอปจนจบการใช้งาน โค้ดชุดเดียวใช้กับทุกแพลตฟอร์ม โฟลว์จึงเหมือนกัน ต่างกันเฉพาะจุดที่ระบุในตารางด้านล่าง ขั้นโหลดสถานีในไดอะแกรมใช้แคชในเครื่องถ้ามีไฟล์ที่ตรวจแล้ว ไม่เช่นนั้นใช้ `assets/stations.json` จากนั้นตรวจอัปเดตตามหัวข้อ 1.5

```mermaid
flowchart TD
  A([ผู้ใช้เปิดแอป]) --> B["main() → runApp → Home"]
  B --> C["initState(): โหลด assets/regions.json<br/>และ assets/stations.json → List&lt;St&gt;"]
  C --> D{"มี query ใน Uri.base?<br/>(มีผลเฉพาะเว็บ)"}
  D -- "type / view / select / from+to" --> D2["ตั้ง DC/AC, ย้ายกล้อง,<br/>เปิด details/navigate หรือ findRoute"]
  D -- ไม่มี --> E
  D2 --> E["แผนที่ฐาน OSM + เส้น 6 ภาค<br/>ยังไม่มีหมุด (DC/AC ปิด)"]
  E --> F["ผู้ใช้กดปุ่ม DC / AC"]
  F --> G["pass(): กรองสถานีตาม DC/AC"]
  G --> H["MarkerClusterLayer:<br/>หมุดสีแบรนด์ + ตัวย่อ, รวมกลุ่ม"]
  E --> R["โหมดเส้นทาง: กรอกต้นทาง/ปลายทาง"]
  R --> R1["findRoute(): Nominatim แปลงชื่อเป็นพิกัด"]
  R1 --> R2["OSRM ขอเส้นทาง"]
  R2 --> R3["กรองสถานีห่างเส้นทาง ≤ 5 กม.<br/>เรียงตามระยะ (ผ่าน pass())"]
  R3 --> R4["รายการสถานี + แบ่งช่วง<br/>ทุกช่วง / ต้น / กลาง / ปลาย"]
  H --> I["กดหมุด"]
  R4 --> I
  I --> J["details(): animateTo กล้อง<br/>→ bottom sheet รายละเอียด"]
  J -- นำทาง --> K["navigate(): Geolocator<br/>ตรวจ/ขอสิทธิ์ตำแหน่ง"]
  K -- ไม่อนุญาต --> K2["แสดง 'นำทางไม่สำเร็จ'"]
  K -- อนุญาต --> L["getCurrentPosition → OSRM"]
  L --> M["วาดเส้นนำทาง + ระยะทาง (กม.)<br/>และเวลา (นาที)"]
  J -- Google Maps --> N["url_launcher: launchUrl<br/>(externalApplication)"]
  M --> Z([ปิดแถบนำทาง / ปิดแอป<br/>จบการใช้งาน])
  N --> Z
  K2 --> Z
  J -- ปิด sheet --> E
```

![โฟลว์การทำงานของโปรแกรม](img/program_flow.png)

ภาพ PNG สร้างจาก `docs/img/program_flow.mmd` ด้วย mermaid-cli (`mmdc`)

**ความต่างระหว่างแพลตฟอร์ม (ตรวจจากโค้ดและไฟล์ build จริง)**

| จุด | เว็บ | Android | Windows |
|---|---|---|---|
| Deep link (`Uri.base.queryParameters`) | ใช้ได้ (อ่าน query ของ URL) | ไม่มี query (Uri.base ไม่ใช่ URL หน้าเว็บ) จึงข้ามขั้นนี้ | เช่นเดียวกับ Android |
| สิทธิ์ตำแหน่ง (`Geolocator.checkPermission/requestPermission`) | เบราว์เซอร์ถามสิทธิ์ | ขอสิทธิ์ขณะรันตาม `ACCESS_FINE/COARSE_LOCATION` ใน AndroidManifest | ใช้การตั้งค่าตำแหน่งของ Windows (ปลั๊กอิน geolocator_windows) |
| ปุ่ม Google Maps (`launchUrl`, `externalApplication`) | เปิดแท็บ/หน้าต่างใหม่ | เปิดแอปหรือเบราว์เซอร์ที่รองรับลิงก์ | เปิดเบราว์เซอร์เริ่มต้น |
| แคชข้อมูลสถานี | local storage ถ้าเบราว์เซอร์รับไฟล์ได้ ไม่เช่นนั้นใช้ assets | ไฟล์ใน application support | ไฟล์ใน application support |

### 1.5 การอัปเดตข้อมูลสถานี

รายการสถานีมาจาก https://evsemap.evat.or.th/ GitHub Actions (`.github/workflows/refresh-stations.yml`) รันทุกวันอาทิตย์ 02:15 UTC (09:15 น. เวลาไทย) และเมื่อกดรันเอง ลำดับคือดึง EVAT, ดึง supercharge.info, แล้ว `scripts/build_stations.py` ถ้าจำนวนสถานีน้อยกว่า 1,000 หรือน้อยกว่า 80% ของไฟล์เดิม หรืองานสร้างไฟล์ไม่ผ่าน งานจะล้มและไม่ commit ถ้าเนื้อหาไม่เปลี่ยน จะไม่ commit เช่นกัน

แอปตอนเปิด (และเมื่อกดปุ่มตรวจอัปเดต) ทำดังนี้

1. โหลดแคชที่ตรวจแล้ว ถ้าไม่มีหรือไฟล์เสีย ใช้ `assets/stations.json`
2. ถ้าตรวจสำเร็จครั้งล่าสุดเกิน 7 วัน หรือผู้ใช้กดปุ่ม จะดึง `published/manifest.json` จาก `raw.githubusercontent.com` สาขา `main`
3. เทียบ `sha256` (หรือ `version` ถ้าไม่มีแฮช) กับข้อมูลที่ใช้อยู่ ตรงกันแล้วไม่ดาวน์โหลด
4. ถ้าไม่มี manifest หรือเทียบไม่ได้ จะดาวน์โหลด `published/stations.json` ทั้งไฟล์ (ส่ง `If-None-Match` เมื่อเคยเก็บ ETag ไว้)
5. ตรวจว่าเป็นอาร์เรย์สคีมาเวอร์ชัน 1, แฮชตรงกับ manifest, และจำนวนไม่ต่ำกว่า 80% ของชุดที่แสดงอยู่ จากนั้นเขียนไฟล์แบบ atomic แล้วโหลดใหม่ในโปรเซส พร้อม snackbar `อัปเดตข้อมูลสถานีแล้ว`
6. พลาดแล้วเงียบ ใช้ข้อมูลเดิม ครั้งถัดไปจึงลองใหม่ (ไม่เลื่อนเวลา 7 วันเมื่อตรวจไม่สำเร็จ)

เส้นภาค (`regions.json`) มาจาก geoBoundaries และไม่ได้ดึงซ้ำรายสัปดาห์

## 2. ข้อมูลตำแหน่ง

### 2.1 แหล่งข้อมูล
- **EVAT Thailand EVSE Map** — https://evsemap.evat.or.th (สมาคมยานยนต์ไฟฟ้าไทย) ผ่าน Supabase REST `https://qaxelkpljhgxgbyfpedw.supabase.co/rest/v1` — 4,754 สถานี (ทุกแบรนด์ยกเว้น Tesla)
- **supercharge.info** — https://supercharge.info/service/supercharge/allSites — Tesla Supercharger 59 แห่ง (ข้อมูลชุมชน)
- ไม่มีข้อมูลเวลาให้บริการ / สถานะเรียลไทม์ / ราคา จากแหล่งสาธารณะ — แอปแสดง "ไม่มีข้อมูล"
- ไม่มีข้อมูลศูนย์บริการ Tesla และไม่มีสถานีของ One Charge ในชุดข้อมูล

### 2.2 สรุปจำนวน
- สถานีทั้งหมด **4,813** · แบรนด์ในข้อมูล **22** (+ One Charge กำหนดตัวย่อ/สีไว้ล่วงหน้า = 23 รายการในตาราง)
- ประเภท: DC อย่างเดียว 2,478 · AC อย่างเดียว 1,083 · AC+DC 1,105 · ไม่ทราบ 147
- แสดงเมื่อเปิด DC = 3,583 สถานี (DC + AC+DC) · เปิด AC = 2,335 (AC + AC+DC + ไม่ทราบ)

### 2.3 แบรนด์ ตัวย่อ และสี
หมุด AC = เทา `#8E8E93` · หมุด DC (รวม AC+DC) = สีแบรนด์ · ไม่ทราบประเภท = วงขาวขอบเทา · สีตัวอักษรเลือกขาว/ดำอัตโนมัติตามความสว่าง
"ประมาณ" = ยังไม่ได้ยืนยันจากเว็บ/โลโก้ทางการ

| แบรนด์ | สถานี | ตัวย่อ | สี DC | ที่มาของสี |
|---|---:|---|---|---|
| PTT EV Station PluZ (OR) | 1,365 | PT | `#4FC3F7` | ฟ้าอ่อนตามที่ผู้ใช้เลือก |
| EleX by EGAT | 556 | EL | `#154295` | ประมาณ — สีหลักเว็บ egat.co.th (ไม่ใช่ของ EleX โดยตรง) |
| PEA VOLTA | 495 | PE | `#6A1B9A` | ประมาณ — ม่วงสไตล์ PEA |
| SHARGE / ReverSharger (REVER) | 467 | SH | `#E53935` | ประมาณ |
| EA Anywhere | 463 | EA | `#00A651` | ประมาณ |
| Evolt | 335 | EV | `#FD8223` | สีที่ใช้บ่อยสุดใน HTML evolt.co.th |
| Spark EV | 214 | SP | `#FF6D00` | ประมาณ |
| MEA EV | 166 | ME | `#FE5000` | พบใน HTML mea.or.th |
| MG Super Charge | 140 | MG | `#C8102E` | ประมาณ |
| Altervim | 119 | AL | `#0DAD4B` | ประมาณ — พบใน HTML altervim.com (ครั้งเดียว) |
| ESPRO | 101 | ES | `#1E88E5` | ประมาณ |
| Phithan Green | 99 | PH | `#2E7D32` | ประมาณ |
| Galvanic | 60 | GV | `#00897B` | ประมาณ |
| Tesla Supercharger | 59 | TE | `#E31937` | ประมาณ (tesla.com บล็อกการดึง) |
| GAC AION | 58 | GA | `#00A3E0` | ประมาณ |
| CHARGE+ | 48 | C+ | `#00C389` | ประมาณ |
| Haupcar | 23 | HA | `#1565C0` | ประมาณ |
| Tocharge | 16 | TO | `#3949AB` | ประมาณ |
| Charge24 | 10 | C2 | `#6D4C41` | ประมาณ |
| EOSVOLT | 7 | EO | `#5E35B1` | ประมาณ |
| Eigen Energy | 7 | EI | `#00796B` | ประมาณ |
| PumpCharge | 5 | PU | `#D81B60` | ประมาณ |
| One Charge | 0 | OC | `#263238` | ประมาณ — ยังไม่มีสถานีในข้อมูล |

ตัวย่อ = 2 ตัวอักษรแรกของชื่อแบรนด์ (ตัวพิมพ์ใหญ่) ยกเว้น C+, C2, GV, OC ที่กำหนดใน `labelOverride` เพื่อไม่ให้ซ้ำ — ปัจจุบันไม่มีตัวย่อซ้ำ

### 2.4 ภาค (เส้นแบ่ง 6 ภาค)
- ที่มา: **geoBoundaries `gbOpen/THA/ADM1`** (77 จังหวัด, simplified) จาก OpenStreetMap (Wambacher) — สัญญาอนุญาต **ODbL 1.0** — ต้องให้เครดิต "© OpenStreetMap contributors, geoBoundaries"
  URL: https://github.com/wmgeolab/geoBoundaries/raw/9469f09/releaseData/gbOpen/THA/ADM1/geoBoundaries-THA-ADM1_simplified.geojson
- รวมจังหวัดเป็น 6 ภาคทางการ (ไม่วาดรูปทรงเอง); เกาะเล็กมาก (< ~0.002 ตร.องศา) ถูกตัดออกตอน simplify

| ภาค | สถานี |
|---|---:|
| กลาง (รวม กทม.) | 2,593 |
| ตะวันออกเฉียงเหนือ | 590 |
| ตะวันออก | 588 |
| ใต้ | 450 |
| เหนือ | 310 |
| ตะวันตก | 275 |
| จัดภาคไม่ได้ (ลาว 3, ไม่มีจังหวัด 3, "กระทุ่มราย" 1) | 7 |

## 3. ตำแหน่งไฟล์ซอร์สและเครื่องมือ

### 3.1 เครื่อง build หลัก: ThinkingMachine (Windows เนทีฟ)
ตั้งแต่ 30 ต.ค. 2026 เครื่องมือ build ทั้งหมดรันบน Windows เนทีฟที่ ThinkingMachine (ไม่ใช้ WSL)

| รายการ | Path / เวอร์ชัน |
|---|---|
| ซอร์ส (git repo) | `C:\Users\anuso\source\ev_stations` |
| Flutter SDK | `C:\src\flutter` — Flutter 3.47.8 stable, Dart 3.13.7 |
| Android Studio | `C:\devx\Android\Android Studio` (2023.1) |
| JDK (JBR ที่มากับ Android Studio) | `C:\devx\Android\Android Studio\jbr` — OpenJDK 17.0.7 |
| Android SDK | `C:\Users\anuso\AppData\Local\Android\Sdk` |
| ├ cmdline-tools | `cmdline-tools\latest` (12.0) |
| ├ platform-tools | 37.0.1 |
| ├ platforms | android-35, android-36 |
| ├ build-tools | 35.0.0, 36.0.0 |
| └ NDK | `ndk\28.2.13676358` |
| Visual Studio | Community 2026 (18.11.3) + Windows SDK 10.0.26100.0 |
| APK ที่ได้ | `C:\Users\anuso\source\ev_stations\flutter_app\build\app\outputs\flutter-apk\app-release.apk` (49.9 MB) |
| exe ที่ได้ | `flutter_app\build\windows\x64\runner\Release\ev_th_map.exe` และสำเนาที่ราก `C:\Users\anuso\source\ev_stations\ev_th_map.exe` (อยู่ร่วมกับไฟล์จาก Release รวม 23 ไฟล์: `*.dll`, `data\`) |

**Environment variables (ระดับ User)**
- `ANDROID_HOME` และ `ANDROID_SDK_ROOT` = `C:\Users\anuso\AppData\Local\Android\Sdk`
- `JAVA_HOME` = `C:\devx\Android\Android Studio\jbr`
- `PATH` เพิ่ม `C:\src\flutter\bin`, `%ANDROID_HOME%\platform-tools`, `%ANDROID_HOME%\cmdline-tools\latest\bin`

`flutter doctor` บนเครื่องนี้: ไม่พบปัญหา (No issues found)

### 3.2 ขั้นตอนติดตั้งบนเครื่อง Windows ใหม่
1. ติดตั้ง Git for Windows
2. ติดตั้ง Visual Studio Community (2022 ขึ้นไป; ที่ใช้คือ 2026) เลือก workload **"Desktop development with C++"** พร้อม Windows SDK (10.0.26100.0)
3. ดาวน์โหลด Flutter SDK (stable) แตกไฟล์ไว้ที่ `C:\src\flutter`
4. ติดตั้ง Android Studio (ที่ใช้คือ `C:\devx\Android\Android Studio`) เปิดครั้งแรกแล้วให้ติดตั้ง Android SDK ไปที่ `%LOCALAPPDATA%\Android\Sdk`
5. ใน SDK Manager (หรือ `sdkmanager`) ติดตั้ง: `cmdline-tools;latest`, `platform-tools`, `platforms;android-35`, `platforms;android-36`, `build-tools;35.0.0`, `build-tools;36.0.0`, `ndk;28.2.13676358`
6. ตั้ง environment variables ระดับ User (PowerShell):
   ```
   $sdk="$env:LOCALAPPDATA\Android\Sdk"; $jbr="C:\devx\Android\Android Studio\jbr"
   [Environment]::SetEnvironmentVariable('ANDROID_HOME',$sdk,'User')
   [Environment]::SetEnvironmentVariable('ANDROID_SDK_ROOT',$sdk,'User')
   [Environment]::SetEnvironmentVariable('JAVA_HOME',$jbr,'User')
   # เพิ่มใน PATH (User): C:\src\flutter\bin ; $sdk\platform-tools ; $sdk\cmdline-tools\latest\bin
   ```
7. เปิด terminal ใหม่ แล้วรัน
   ```
   flutter config --android-sdk "$env:LOCALAPPDATA\Android\Sdk" --jdk-dir "C:\devx\Android\Android Studio\jbr"
   flutter doctor --android-licenses
   flutter doctor
   ```
   ต้องไม่มีข้อผิดพลาด

### 3.3 การ build บน ThinkingMachine
**Android**
```
cd C:\Users\anuso\source\ev_stations\flutter_app
del android\local.properties   # ถ้าคัดลอกมาจากเครื่องอื่น (path ของ Linux)
flutter pub get                # สร้าง local.properties ใหม่
flutter build apk --release    # ประมาณ 3 นาที
```
ผลลัพธ์: `flutter_app\build\app\outputs\flutter-apk\app-release.apk` (49.9 MB) หรือรัน `scripts\build_android.ps1`

**Windows**
```
cd C:\Users\anuso\source\ev_stations\flutter_app
rmdir /s /q build\windows      # เฉพาะเมื่อ CMake แจ้งว่า cache path ไม่ตรง (build ที่คัดลอกมา)
flutter build windows --release   # ประมาณ 73 วินาที
```
คำเตือน "Nuget.exe not found" ไม่มีผลกับการ build ข้ามได้ จากนั้นคัดลอกเนื้อหา `build\windows\x64\runner\Release\` ไปที่รากโปรเจกต์ (สคริปต์ `scripts\build_windows.bat` / `.ps1` ทำให้อัตโนมัติ) ที่รากจะมี `ev_th_map.exe` อยู่ร่วมกับไฟล์จาก Release รวม 23 ไฟล์

### 3.4 เครื่องสำรอง/เดิม: box (Linux)
ใช้เป็นเครื่อง build ทางเลือก (legacy) สำหรับ Web และ Android
- ซอร์ส: `/workspace/ev_stations` (ลิงก์เดิม `/workspace/ev_stations_th` เป็น symlink)
- Flutter: `/home/box/sdk/flutter` (3.47.8) · Android SDK: `/home/box/sdk/android` (NDK 28.2)

รายการไฟล์ (ไม่รวม `build/`, ไอคอนแอป, `design_refs/`, `mockups/src/`):

```
.gitignore
DEV_PLAN.md
README.md
api/app.html
api/server.py
api_contacts.md
api_urls.md
build_shots/01_default_map_only_no_pins.png
build_shots/02_dc_on_zoom_letter_pins.png
build_shots/03_ac_on_zoom.png
build_shots/04_dc_on_overview.png
build_shots/06_ptt_lightblue_zoom.png
build_shots/07_ptt_lightblue_selected.png
build_shots/08_pea_purple_selected.png
build_shots/09_route_dc_zoomed_out.png
build_shots/10_route_dc_zoomed_in.png
build_shots/11_dc_ac_all_brands_zoomed_out.png
build_shots/12_dc_ac_all_brands_zoomed_in.png
build_shots/13_unique_labels.png
build_shots/15_spark_sp.png
build_shots/16_thailand_overview.png
build_shots/17_region_north.png
build_shots/18_region_central.png
build_shots/19_region_northeast.png
build_shots/20_region_south.png
build_shots/21_region_east.png
build_shots/22_region_west.png
build_shots/23_route_search_form.png
build_shots/24_navigate_from_my_location.png
build_shots/shoot.py
build_shots/shoot2.py
build_shots/shoot3.py
build_shots/shoot4.py
colors/c.sh
colors/out.txt
ev_stations_th.csv
ev_stations_th.geojson
evat.html
evat.js
evat_operators.json
evat_stations.json
fetch_evat.py
flutter_app/.gitignore
flutter_app/.metadata
flutter_app/README.md
flutter_app/analysis_options.yaml
flutter_app/android/.gitignore
flutter_app/android/app/build.gradle.kts
flutter_app/android/app/src/debug/AndroidManifest.xml
flutter_app/android/app/src/main/AndroidManifest.xml
flutter_app/android/app/src/main/kotlin/th/ev/ev_th_map/MainActivity.kt
flutter_app/android/app/src/profile/AndroidManifest.xml
flutter_app/android/build.gradle.kts
flutter_app/android/gradle.properties
flutter_app/android/gradle/wrapper/gradle-wrapper.properties
flutter_app/android/settings.gradle.kts
flutter_app/assets/regions.json
flutter_app/assets/stations.json
flutter_app/ios/.gitignore
flutter_app/ios/Flutter/AppFrameworkInfo.plist
flutter_app/ios/Flutter/Debug.xcconfig
flutter_app/ios/Flutter/Release.xcconfig
flutter_app/ios/Runner.xcodeproj/project.pbxproj
flutter_app/ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata
flutter_app/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist
flutter_app/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings
flutter_app/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme
flutter_app/ios/Runner.xcworkspace/contents.xcworkspacedata
flutter_app/ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist
flutter_app/ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings
flutter_app/ios/Runner/AppDelegate.swift
flutter_app/ios/Runner/Base.lproj/LaunchScreen.storyboard
flutter_app/ios/Runner/Base.lproj/Main.storyboard
flutter_app/ios/Runner/Info.plist
flutter_app/ios/Runner/Runner-Bridging-Header.h
flutter_app/ios/Runner/SceneDelegate.swift
flutter_app/ios/RunnerTests/RunnerTests.swift
flutter_app/lib/main.dart
flutter_app/pubspec.lock
flutter_app/pubspec.yaml
flutter_app/web/favicon.png
flutter_app/web/icons/Icon-192.png
flutter_app/web/icons/Icon-512.png
flutter_app/web/icons/Icon-maskable-192.png
flutter_app/web/icons/Icon-maskable-512.png
flutter_app/web/index.html
flutter_app/web/manifest.json
flutter_app/windows/.gitignore
flutter_app/windows/CMakeLists.txt
flutter_app/windows/flutter/CMakeLists.txt
flutter_app/windows/flutter/generated_plugin_registrant.cc
flutter_app/windows/flutter/generated_plugin_registrant.h
flutter_app/windows/flutter/generated_plugins.cmake
flutter_app/windows/runner/CMakeLists.txt
flutter_app/windows/runner/Runner.rc
flutter_app/windows/runner/flutter_window.cpp
flutter_app/windows/runner/flutter_window.h
flutter_app/windows/runner/main.cpp
flutter_app/windows/runner/resource.h
flutter_app/windows/runner/resources/app_icon.ico
flutter_app/windows/runner/runner.exe.manifest
flutter_app/windows/runner/utils.cpp
flutter_app/windows/runner/utils.h
flutter_app/windows/runner/win32_window.cpp
flutter_app/windows/runner/win32_window.h
map.html
mockups/01_map_home.png
mockups/02_search.png
mockups/03_route_planner.png
mockups/04_filters_panel.png
mockups/05_station_details.png
mockups/06_provider_api_info.png
mockups/07_desktop_map.png
mockups/08_dark_map.png
ocm.json
osm.json
ptt_count.json
region_counts.py
regions/adm1.geojson
regions/build_regions.py
regions/meta.json
run3.sh
run4.sh
run_all.sh
sc.json
scripts/_common.ps1
scripts/_common.sh
scripts/build_all.ps1
scripts/build_all.sh
scripts/build_android.ps1
scripts/build_android.sh
scripts/build_ios.sh
scripts/build_web.ps1
scripts/build_web.sh
scripts/build_windows.bat
scripts/build_windows.ps1
summary.md
```

## 4. สคริปต์ build (`scripts/`)

| สคริปต์ | ระบบ | ทำอะไร | ผลลัพธ์ |
|---|---|---|---|
| `build_windows.bat` | Windows | wrapper เรียก `build_windows.ps1` ด้วย `-ExecutionPolicy Bypass` (ดับเบิลคลิกได้) | – |
| `build_windows.ps1` | Windows | ตรวจ flutter → `pub get` → `flutter build windows --release` → **คัดลอกเนื้อหาโฟลเดอร์ Release (ev_th_map.exe, *.dll, data\) ไปไว้ที่ราก project** | `flutter_app\build\windows\x64\runner\Release\` และ `<ราก>\ev_th_map.exe` |
| `build_web.ps1` / `build_web.sh` | Win / Linux / macOS | `flutter build web --release` | `flutter_app/build/web/` |
| `build_android.ps1` / `build_android.sh` | Win / Linux / macOS | `flutter build apk --release` | `flutter_app/build/app/outputs/flutter-apk/app-release.apk` |
| `build_ios.sh` | macOS (Mac ของ Max) — **ยังไม่ได้ทดสอบ** | `pod install` → `flutter build ipa --release` | `flutter_app/build/ios/ipa/` |
| `build_all.ps1` | Windows | Windows + Web + Android | – |
| `build_all.sh` | Linux / macOS | Web + Android (+ iOS ถ้าเป็น macOS) | – |
| `_common.ps1` / `_common.sh` | – | ใช้ร่วม: หา `flutter_app/`, ตรวจว่ามี `flutter` (ลอง `C:\src\flutter\bin` หรือ `~/sdk/flutter/bin` ให้อัตโนมัติ), `flutter pub get` | – |

เครื่อง build หลักคือ ThinkingMachine (Windows เนทีฟ) ใช้สคริปต์ `.ps1` / `.bat` · สคริปต์ `.sh` ใช้บน box (Linux, เครื่องสำรอง)

ผลทดสอบ: บน ThinkingMachine (30 ต.ค. 2026) `flutter build apk --release` ✅ และ `flutter build windows --release` ✅ · บน box (28 ต.ค. 2026) `build_web.sh` ✅ และ `build_android.sh` ✅ · `build_ios.sh` ยังไม่ได้ทดสอบ

**สิ่งที่ต้องมีก่อน**
- ทุกระบบ: Flutter SDK (stable) ใน PATH, อินเทอร์เน็ต (pub get)
- Windows desktop: Visual Studio 2022 ขึ้นไป + workload "Desktop development with C++" (ThinkingMachine: VS Community 2026)
- Android: Android Studio / Android SDK + JDK 17 (ThinkingMachine: JBR ของ Android Studio), รัน `flutter doctor --android-licenses` · ถ้าคัดลอกซอร์สมาจากเครื่องอื่น ให้ลบ `flutter_app/android/local.properties` ก่อน (ดูหัวข้อ 3.2–3.3)
- iOS: macOS + Xcode + CocoaPods + บัญชี Apple Developer สำหรับ signing
- Web: เบราว์เซอร์ Chrome/Edge สำหรับ `flutter run -d chrome`

`.gitignore` มี `/ev_th_map.exe`, `/*.dll`, `/data/` เพื่อไม่ให้ไฟล์ Windows ที่คัดลอกไว้ที่รากถูก commit

## 5. ข้อจำกัดที่ทราบ
- ไม่มีสถานะเรียลไทม์/ราคา/เวลาเปิด จากแหล่งสาธารณะ (ต้องเป็นพันธมิตร OCPI)
- สีแบรนด์ส่วนใหญ่เป็นค่าประมาณ
- ปุ่ม "ภาค" บนจอแคบ (390 px) ตัวอักษรถูกตัดบางส่วน
- ใช้ OSM tiles / Nominatim / OSRM สาธารณะ ซึ่งมีข้อจำกัดการใช้งาน (ไม่เหมาะกับปริมาณผู้ใช้จำนวนมากใน production)

---

## ภาคผนวก: รายการไฟล์ทั้งหมดในโปรเจกต์

รายการไฟล์ทั้งหมดที่ git ติดตาม (`git ls-files`) จำนวน **198 ไฟล์** จัดตามโฟลเดอร์ พร้อมคำอธิบายสั้นๆ ไฟล์ boilerplate ของแพลตฟอร์ม Flutter และไอคอน PNG ใช้คำอธิบายร่วมกันได้ แต่ยังแสดงชื่อทุกไฟล์


### ราก (`/`) (22)

| ไฟล์ | คำอธิบาย |
|---|---|
| `.gitignore` | กำหนดไฟล์/โฟลเดอร์ที่ไม่เก็บใน git (build, .dart_tool, ไฟล์ Windows ที่รากโปรเจกต์ ฯลฯ) |
| `DEV_PLAN.md` | แผนพัฒนา: ขอบเขตเฟส 1 (MVP) และฟีเจอร์เฟสถัดไป |
| `README.md` | คำอธิบายโปรเจกต์ระดับราก: ไฟล์ข้อมูล และวิธีรัน API |
| `api_contacts.md` | ช่องทางติดต่อขอ API/OCPI/พาร์ทเนอร์ ของผู้ให้บริการสถานีชาร์จในไทย |
| `api_urls.md` | รายการแหล่งข้อมูล/API ของผู้ให้บริการที่ตรวจสอบแล้ว |
| `ev_stations_th.csv` | ข้อมูลสถานีชาร์จ 4,813 แห่ง (CSV, UTF-8 BOM) — ผลลัพธ์หลักของ pipeline |
| `ev_stations_th.geojson` | ข้อมูลสถานีชุดเดียวกันในรูปแบบ GeoJSON |
| `evat.html` | หน้า HTML ของเว็บ EVAT EVSE Map ที่บันทึกไว้เพื่อศึกษาแหล่งข้อมูล |
| `evat.js` | ไฟล์ JavaScript (bundle) ของเว็บ EVAT ที่บันทึกไว้เพื่อหา endpoint ข้อมูล |
| `evat_operators.json` | รายชื่อผู้ให้บริการ (operator) จาก EVAT พร้อม URL โลโก้ |
| `evat_stations.json` | ข้อมูลสถานีดิบที่ดึงจาก EVAT (ผลของ fetch_evat.py) |
| `fetch_evat.py` | สคริปต์ดึงข้อมูลสถานี/ผู้ให้บริการจาก EVAT (Supabase REST) |
| `map.html` | แผนที่ Leaflet แบบไฟล์เดียว แสดงสถานีจากข้อมูลที่รวบรวม |
| `ocm.json` | ผลตอบกลับจาก Open Charge Map (ข้อความแจ้งว่าต้องใช้ API key — ไม่มีข้อมูล) |
| `osm.json` | ผลตอบกลับจาก Overpass/OSM (หน้า 504 Gateway Time-out — ไม่มีข้อมูล) |
| `ptt_count.json` | ผลตอบกลับการนับจำนวนจาก endpoint ของ PTT ที่ทดลองเรียก |
| `region_counts.py` | นับจำนวนสถานีแยกตาม 6 ภาค จากจังหวัด |
| `run3.sh` | สคริปต์ช่วยบน box: build web แล้วถ่ายภาพหน้าจอด้วย shoot3.py |
| `run4.sh` | สคริปต์ช่วยบน box: build web, ถ่ายภาพ shoot3.py แล้ว build APK |
| `run_all.sh` | สคริปต์ช่วยบน box: build web, ถ่ายภาพ shoot.py แล้ว build APK |
| `sc.json` | ข้อมูลดิบ allSites จาก supercharge.info (ทั่วโลก; กรองเฉพาะไทยใน pipeline) |
| `summary.md` | สรุปจำนวนสถานีต่อแบรนด์/ประเภท |

### `api/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `app.html` | หน้าเว็บ Leaflet สาธิตที่ API ให้บริการที่ /app |
| `server.py` | REST API (Python stdlib) ให้บริการข้อมูลสถานีจาก CSV |

### `build_shots/` (26)

| ไฟล์ | คำอธิบาย |
|---|---|
| `01_default_map_only_no_pins.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: default map only no pins |
| `02_dc_on_zoom_letter_pins.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: dc on zoom letter pins |
| `03_ac_on_zoom.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: ac on zoom |
| `04_dc_on_overview.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: dc on overview |
| `06_ptt_lightblue_zoom.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: ptt lightblue zoom |
| `07_ptt_lightblue_selected.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: ptt lightblue selected |
| `08_pea_purple_selected.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: pea purple selected |
| `09_route_dc_zoomed_out.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: route dc zoomed out |
| `10_route_dc_zoomed_in.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: route dc zoomed in |
| `11_dc_ac_all_brands_zoomed_out.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: dc ac all brands zoomed out |
| `12_dc_ac_all_brands_zoomed_in.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: dc ac all brands zoomed in |
| `13_unique_labels.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: unique labels |
| `15_spark_sp.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: spark sp |
| `16_thailand_overview.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: thailand overview |
| `17_region_north.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: region north |
| `18_region_central.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: region central |
| `19_region_northeast.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: region northeast |
| `20_region_south.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: region south |
| `21_region_east.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: region east |
| `22_region_west.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: region west |
| `23_route_search_form.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: route search form |
| `24_navigate_from_my_location.png` | ภาพหน้าจอแอปที่ใช้ในคู่มือ: navigate from my location |
| `shoot.py` | สคริปต์ Playwright ถ่ายภาพ 13 และ 15 (ป้ายตัวอักษร, Spark) |
| `shoot2.py` | สคริปต์ Playwright ถ่ายภาพ 10 และ 12 (เส้นทาง, ทุกแบรนด์) |
| `shoot3.py` | สคริปต์ Playwright ถ่ายภาพ 16–22 (ทั้งประเทศและรายภาค) |
| `shoot4.py` | สคริปต์ Playwright ถ่ายภาพ 23–24 (ฟอร์มค้นเส้นทาง, นำทางจากตำแหน่งฉัน) |

### `colors/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `c.sh` | สคริปต์ดึงหน้าเว็บแบรนด์เพื่อหาสีหลัก (theme color) |
| `out.txt` | ผลลัพธ์สีที่พบจาก c.sh |

### `design_refs/` (10)

| ไฟล์ | คำอธิบาย |
|---|---|
| `01M60Z9GTXRGD74K3SMBQ4XGBS.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `01M60Z9MZQPPZXAXRGFYRSFY89.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `01M60Z9Q3050PJ0AGZZ74FGRZ6.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `01M60Z9S1PTMRDX92G0N1T6W53.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `01M60Z9V8VA6CDN3N48HABC11S.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `01M60Z9XB8ZETZBQC3MGNMGSB8.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `01M60Z9ZDF63M2T4DKS8APJQTQ.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `tesla_detail.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `tesla_map1.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |
| `tesla_map2.jpg` | ภาพอ้างอิงการออกแบบ (แอป PugEV/Tesla Find Us) |

### `docs/` (7)

| ไฟล์ | คำอธิบาย |
|---|---|
| `TECHNICAL.md` | เอกสารเทคนิค (ไฟล์นี้) |
| `TECHNICAL.pdf` | เอกสารเทคนิคฉบับ PDF |
| `USER_MANUAL.md` | คู่มือผู้ใช้: ติดตั้ง ใช้งาน และ build ใหม่ |
| `USER_MANUAL.pdf` | คู่มือผู้ใช้ฉบับ PDF |
| `DATA_SOURCES.md` | แหล่งข้อมูลตำแหน่งสถานีรายแบรนด์ (EVAT, supercharge.info), endpoint, จำนวนสถานี, ขอบเขตภาค และบริการแผนที่ พร้อมสัญญาอนุญาต |
| `DATA_SOURCES.pdf` | เอกสารแหล่งข้อมูลฉบับ PDF |
| `make_pdf.py` | แปลง TECHNICAL.md / USER_MANUAL.md / DATA_SOURCES.md เป็น PDF (markdown + Playwright/Chrome) |

### `docs/img/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `program_flow.mmd` | ซอร์ส mermaid ของไดอะแกรมโฟลว์โปรแกรม (หมวด 1.4) |
| `program_flow.png` | ภาพไดอะแกรมโฟลว์โปรแกรมที่ render แล้ว ใช้ใน PDF |

### `flutter_app/` (6)

| ไฟล์ | คำอธิบาย |
|---|---|
| `.gitignore` | ไฟล์ ignore มาตรฐานของ Flutter |
| `.metadata` | ข้อมูลเวอร์ชัน/แพลตฟอร์มที่ Flutter สร้าง (ใช้ตอน migrate) |
| `README.md` | README ของแอป Flutter |
| `analysis_options.yaml` | กฎ lint/analyzer ของ Dart |
| `pubspec.lock` | ล็อกเวอร์ชันแพ็กเกจ Dart |
| `pubspec.yaml` | นิยามแอป: แพ็กเกจที่ใช้ (flutter_map ฯลฯ) และ assets |

### `flutter_app/android/` (4)

| ไฟล์ | คำอธิบาย |
|---|---|
| `.gitignore` | ignore ของโปรเจกต์ Android |
| `build.gradle.kts` | ตั้งค่า Gradle ระดับโปรเจกต์ Android |
| `gradle.properties` | คุณสมบัติ Gradle (หน่วยความจำ JVM, AndroidX) |
| `settings.gradle.kts` | ตั้งค่าปลั๊กอิน/โมดูล Gradle |

### `flutter_app/android/app/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `build.gradle.kts` | ตั้งค่า build แอป Android (applicationId, SDK, signing) |

### `flutter_app/android/app/src/debug/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `AndroidManifest.xml` | manifest เพิ่มเติมสำหรับ debug |

### `flutter_app/android/app/src/main/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `AndroidManifest.xml` | manifest หลัก: ชื่อแอป สิทธิ์ (อินเทอร์เน็ต/ตำแหน่ง) |

### `flutter_app/android/app/src/main/kotlin/th/ev/ev_th_map/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `MainActivity.kt` | Activity หลักของ Android (โฮสต์ Flutter) |

### `flutter_app/android/app/src/main/res/drawable/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `launch_background.xml` | พื้นหลังหน้าจอเปิดแอป Android |

### `flutter_app/android/app/src/main/res/drawable-v21/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `launch_background.xml` | พื้นหลังหน้าจอเปิดแอป Android |

### `flutter_app/android/app/src/main/res/mipmap-hdpi/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `ic_launcher.png` | ไอคอน launcher Android (แต่ละความละเอียด) |

### `flutter_app/android/app/src/main/res/mipmap-mdpi/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `ic_launcher.png` | ไอคอน launcher Android (แต่ละความละเอียด) |

### `flutter_app/android/app/src/main/res/mipmap-xhdpi/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `ic_launcher.png` | ไอคอน launcher Android (แต่ละความละเอียด) |

### `flutter_app/android/app/src/main/res/mipmap-xxhdpi/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `ic_launcher.png` | ไอคอน launcher Android (แต่ละความละเอียด) |

### `flutter_app/android/app/src/main/res/mipmap-xxxhdpi/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `ic_launcher.png` | ไอคอน launcher Android (แต่ละความละเอียด) |

### `flutter_app/android/app/src/main/res/values/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `styles.xml` | ธีม/สไตล์ Android (โหมดปกติ/กลางคืน) |

### `flutter_app/android/app/src/main/res/values-night/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `styles.xml` | ธีม/สไตล์ Android (โหมดปกติ/กลางคืน) |

### `flutter_app/android/app/src/profile/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `AndroidManifest.xml` | manifest เพิ่มเติมสำหรับ profile |

### `flutter_app/android/gradle/wrapper/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `gradle-wrapper.properties` | เวอร์ชัน Gradle wrapper |

### `flutter_app/assets/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `regions.json` | เส้นขอบเขต 6 ภาค (จาก geoBoundaries, ODbL) ที่แอปวาดซ้อน |
| `stations.json` | ข้อมูลสถานีที่ฝังในแอป |

### `flutter_app/ios/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `.gitignore` | ignore ของโปรเจกต์ iOS |

### `flutter_app/ios/Flutter/` (3)

| ไฟล์ | คำอธิบาย |
|---|---|
| `AppFrameworkInfo.plist` | ค่าคอนฟิก build ของ Flutter สำหรับ iOS |
| `Debug.xcconfig` | ค่าคอนฟิก build ของ Flutter สำหรับ iOS |
| `Release.xcconfig` | ค่าคอนฟิก build ของ Flutter สำหรับ iOS |

### `flutter_app/ios/Runner/` (4)

| ไฟล์ | คำอธิบาย |
|---|---|
| `AppDelegate.swift` | จุดเริ่มแอป iOS (ลงทะเบียนปลั๊กอิน) |
| `Info.plist` | ตั้งค่าแอป iOS (ชื่อ, ข้อความขอสิทธิ์ตำแหน่ง) |
| `Runner-Bridging-Header.h` | bridging header Swift/Obj-C |
| `SceneDelegate.swift` | จัดการ scene ของแอป iOS |

### `flutter_app/ios/Runner.xcodeproj/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `project.pbxproj` | ไฟล์โปรเจกต์ Xcode |

### `flutter_app/ios/Runner.xcodeproj/project.xcworkspace/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `contents.xcworkspacedata` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |

### `flutter_app/ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `IDEWorkspaceChecks.plist` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |
| `WorkspaceSettings.xcsettings` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |

### `flutter_app/ios/Runner.xcodeproj/xcshareddata/xcschemes/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `Runner.xcscheme` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |

### `flutter_app/ios/Runner.xcworkspace/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `contents.xcworkspacedata` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |

### `flutter_app/ios/Runner.xcworkspace/xcshareddata/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `IDEWorkspaceChecks.plist` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |
| `WorkspaceSettings.xcsettings` | ไฟล์ workspace/scheme ของ Xcode (Flutter สร้าง) |

### `flutter_app/ios/Runner/Assets.xcassets/AppIcon.appiconset/` (16)

| ไฟล์ | คำอธิบาย |
|---|---|
| `Contents.json` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-1024x1024@1x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-20x20@1x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-20x20@2x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-20x20@3x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-29x29@1x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-29x29@2x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-29x29@3x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-40x40@1x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-40x40@2x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-40x40@3x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-60x60@2x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-60x60@3x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-76x76@1x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-76x76@2x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |
| `Icon-App-83.5x83.5@2x.png` | ไอคอนแอป iOS (แต่ละขนาด) / ดัชนี Contents.json |

### `flutter_app/ios/Runner/Assets.xcassets/LaunchImage.imageset/` (5)

| ไฟล์ | คำอธิบาย |
|---|---|
| `Contents.json` | ภาพหน้าจอเปิดแอป iOS / ดัชนี |
| `LaunchImage.png` | ภาพหน้าจอเปิดแอป iOS / ดัชนี |
| `LaunchImage@2x.png` | ภาพหน้าจอเปิดแอป iOS / ดัชนี |
| `LaunchImage@3x.png` | ภาพหน้าจอเปิดแอป iOS / ดัชนี |
| `README.md` | ภาพหน้าจอเปิดแอป iOS / ดัชนี |

### `flutter_app/ios/Runner/Base.lproj/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `LaunchScreen.storyboard` | storyboard ของ iOS (หน้าเปิด/หน้าหลัก) |
| `Main.storyboard` | storyboard ของ iOS (หน้าเปิด/หน้าหลัก) |

### `flutter_app/ios/RunnerTests/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `RunnerTests.swift` | เทมเพลต unit test ของ iOS |

### `flutter_app/lib/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `main.dart` | ซอร์สหลักของแอป: แผนที่, หมุด, ปุ่ม DC/AC/ภาค, ค้นหา, เส้นทาง |

### `flutter_app/web/` (3)

| ไฟล์ | คำอธิบาย |
|---|---|
| `favicon.png` | ไอคอนแท็บเบราว์เซอร์ |
| `index.html` | หน้า HTML เริ่มต้นของเวอร์ชันเว็บ |
| `manifest.json` | Web app manifest (PWA: ชื่อ ไอคอน สี) |

### `flutter_app/web/icons/` (4)

| ไฟล์ | คำอธิบาย |
|---|---|
| `Icon-192.png` | ไอคอน PWA ของเวอร์ชันเว็บ |
| `Icon-512.png` | ไอคอน PWA ของเวอร์ชันเว็บ |
| `Icon-maskable-192.png` | ไอคอน PWA ของเวอร์ชันเว็บ |
| `Icon-maskable-512.png` | ไอคอน PWA ของเวอร์ชันเว็บ |

### `flutter_app/windows/` (2)

| ไฟล์ | คำอธิบาย |
|---|---|
| `.gitignore` | ignore ของโปรเจกต์ Windows |
| `CMakeLists.txt` | CMake ระดับบนของแอป Windows (ชื่อ exe = ev_th_map) |

### `flutter_app/windows/flutter/` (4)

| ไฟล์ | คำอธิบาย |
|---|---|
| `CMakeLists.txt` | ไฟล์ที่ Flutter สร้าง: ลงทะเบียนปลั๊กอิน / CMake ของ engine |
| `generated_plugin_registrant.cc` | ไฟล์ที่ Flutter สร้าง: ลงทะเบียนปลั๊กอิน / CMake ของ engine |
| `generated_plugin_registrant.h` | ไฟล์ที่ Flutter สร้าง: ลงทะเบียนปลั๊กอิน / CMake ของ engine |
| `generated_plugins.cmake` | ไฟล์ที่ Flutter สร้าง: ลงทะเบียนปลั๊กอิน / CMake ของ engine |

### `flutter_app/windows/runner/` (11)

| ไฟล์ | คำอธิบาย |
|---|---|
| `CMakeLists.txt` | CMake ของ runner (ซอร์ส C++) |
| `Runner.rc` | resource: ไอคอน, ข้อมูลเวอร์ชัน |
| `flutter_window.cpp` | โค้ด C++ ของหน้าต่าง Win32 ที่โฮสต์ Flutter (เทมเพลต) |
| `flutter_window.h` | โค้ด C++ ของหน้าต่าง Win32 ที่โฮสต์ Flutter (เทมเพลต) |
| `main.cpp` | จุดเริ่มโปรแกรม Windows (wWinMain) |
| `resource.h` | ค่าคงที่ resource |
| `runner.exe.manifest` | manifest ของ exe (DPI awareness) |
| `utils.cpp` | โค้ด C++ ของหน้าต่าง Win32 ที่โฮสต์ Flutter (เทมเพลต) |
| `utils.h` | โค้ด C++ ของหน้าต่าง Win32 ที่โฮสต์ Flutter (เทมเพลต) |
| `win32_window.cpp` | โค้ด C++ ของหน้าต่าง Win32 ที่โฮสต์ Flutter (เทมเพลต) |
| `win32_window.h` | โค้ด C++ ของหน้าต่าง Win32 ที่โฮสต์ Flutter (เทมเพลต) |

### `flutter_app/windows/runner/resources/` (1)

| ไฟล์ | คำอธิบาย |
|---|---|
| `app_icon.ico` | ไอคอนแอป Windows |

### `mockups/` (8)

| ไฟล์ | คำอธิบาย |
|---|---|
| `01_map_home.png` | ภาพ mockup UI: map home |
| `02_search.png` | ภาพ mockup UI: search |
| `03_route_planner.png` | ภาพ mockup UI: route planner |
| `04_filters_panel.png` | ภาพ mockup UI: filters panel |
| `05_station_details.png` | ภาพ mockup UI: station details |
| `06_provider_api_info.png` | ภาพ mockup UI: provider api info |
| `07_desktop_map.png` | ภาพ mockup UI: desktop map |
| `08_dark_map.png` | ภาพ mockup UI: dark map |

### `mockups/src/` (12)

| ไฟล์ | คำอธิบาย |
|---|---|
| `01.html` | ซอร์ส HTML ของ mockup หน้าจอ 01 |
| `02.html` | ซอร์ส HTML ของ mockup หน้าจอ 02 |
| `03.html` | ซอร์ส HTML ของ mockup หน้าจอ 03 |
| `04.html` | ซอร์ส HTML ของ mockup หน้าจอ 04 |
| `05.html` | ซอร์ส HTML ของ mockup หน้าจอ 05 |
| `06.html` | ซอร์ส HTML ของ mockup หน้าจอ 06 |
| `07.html` | ซอร์ส HTML ของ mockup หน้าจอ 07 |
| `08.html` | ซอร์ส HTML ของ mockup หน้าจอ 08 |
| `base.css` | สไตล์ร่วมของ mockup |
| `base.js` | สคริปต์ร่วมของ mockup (วาดแผนที่/หมุด) |
| `data.js` | ข้อมูลสถานีตัวอย่างสำหรับ mockup |
| `data_all.json` | ข้อมูลสถานีทั้งหมดสำหรับ mockup |

### `regions/` (3)

| ไฟล์ | คำอธิบาย |
|---|---|
| `adm1.geojson` | ขอบเขตจังหวัด (ADM1) ของไทยจาก geoBoundaries |
| `build_regions.py` | รวมจังหวัดเป็น 6 ภาค แล้วเขียน assets/regions.json |
| `meta.json` | ข้อมูลเมตา/สัญญาอนุญาตของชุดข้อมูล geoBoundaries |

### `scripts/` (11)

| ไฟล์ | คำอธิบาย |
|---|---|
| `_common.ps1` | ฟังก์ชันร่วม (PowerShell): หา flutter_app, ตรวจ flutter, pub get |
| `_common.sh` | ฟังก์ชันร่วม (bash): หา flutter_app, ตรวจ flutter, pub get |
| `build_all.ps1` | build Windows + Web + Android บน Windows |
| `build_all.sh` | build Web + Android (+ iOS บน macOS) |
| `build_android.ps1` | build APK (Windows) |
| `build_android.sh` | build APK (Linux/macOS) |
| `build_ios.sh` | build iOS IPA บน macOS (ยังไม่ทดสอบ) |
| `build_web.ps1` | build เว็บ (Windows) |
| `build_web.sh` | build เว็บ (Linux/macOS) |
| `build_windows.bat` | ตัวเรียก build_windows.ps1 แบบดับเบิลคลิก |
| `build_windows.ps1` | build Windows Release แล้วคัดลอก exe/DLL/data ไปรากโปรเจกต์ |

### ไฟล์ที่ไม่ได้อยู่ใน git

- **ไฟล์ Windows Release** อยู่ที่รากของ `C:\Users\anuso\source\ev_stations` บนเครื่อง ThinkingMachine: `ev_th_map.exe`, `flutter_windows.dll`, `geolocator_windows_plugin.dll`, `url_launcher_windows_plugin.dll` และโฟลเดอร์ `data\` (12 ไฟล์) รวม 16 ไฟล์ ไม่ถูก commit (ignore ด้วย `/ev_th_map.exe`, `/*.dll`, `/data/`) สร้างใหม่ได้ด้วย `scripts/build_windows.ps1`
- **ผลลัพธ์ build ที่สร้างใหม่ได้** (ไม่เก็บใน git): `flutter_app/build/` (เว็บ, APK, Windows), `flutter_app/.dart_tool/`, `flutter_app/android/.gradle/`, `.flutter-plugins*` และ `.plugin_symlinks` ใน `ephemeral/`, `ios/Pods/`, `android/local.properties`, ไฟล์ `*.log` และ `*.zip`
