# EV Stations Thailand

Files: ev_stations_th.csv (UTF-8 BOM), ev_stations_th.geojson, summary.md, map.html (Leaflet; ต้องมีเน็ตโหลด Leaflet/tiles), api/server.py, api_urls.md

## API (stdlib Python, ไม่ต้องติดตั้งอะไร)
`cd api && python3 server.py 8765` → http://localhost:8765 (ใช้ได้บน box เท่านั้น ยังไม่ได้ deploy)

- GET /stations?brand=&province=&type=ac|dc|both&bbox=w,s,e,n&format=geojson
- GET /stations/{id}, /stations/{id}/connectors, /stations/{id}/status
- GET /status?brand=  (status per head; ทุกตัวเป็น 'unknown' + source + last_updated เพราะไม่มีแหล่งเรียลไทม์สาธารณะ)
- GET /brands, /provinces
- GET /app  → เว็บแอปแผนที่ (หัวใจ+จำนวนหัว, ค้นหา Nominatim/ชื่อสถานี, นับในจอ/รัศมี, เส้นทาง OSRM + นับสถานีในแนวเส้นทาง, ตัวกรอง AC/DC, ลิงก์ Google Maps (ไม่ใช้ key), กรองแบรนด์/จังหวัด)
- GET /map → แผนที่ static
- Adapter ต่อแบรนด์: class Adapter ใน server.py (ADAPTERS[brand]=...) ; refresh job reload ทุก 1 ชม.

# แหล่งข้อมูล/API ของผู้ให้บริการ (ตรวจสอบโดย fetch จริง 28 ต.ค. 2026 ~16:30 น. เวลาไทย)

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
- ดู DEV_PLAN.md หัวข้อ 'อัปเดต (28 ต.ค. 2026)' สำหรับสเปกหมุด/การนำทาง/การตั้งค่า Windows

## อัปเดตข้อมูลสถานี (สัปดาห์ละครั้ง)

รายการหัวชาร์จดึงจากแผนที่ EVAT https://evsemap.evat.or.th/ (สคริปต์ `fetch_evat.py` เรียก Supabase REST ที่หน้าเว็บใช้อยู่) Tesla Supercharger ไม่ได้อยู่ในแผนที่นั้น จึงยังต่อท้ายจาก supercharge.info เหมือนชุดข้อมูลเดิม ไฟล์ที่แอปดาวน์โหลดอยู่ที่ `published/stations.json` พร้อม `published/manifest.json` (ไม่ใช้โฟลเดอร์ `data/` ที่รากโปรเจกต์ เพราะโฟลเดอร์นั้นถูก gitignore ไว้สำหรับไฟล์ Windows ที่สคริปต์ build คัดลอกมา) (schema_version, version, generated_at, sha256, station_count) บนสาขา `main` แอปใช้ไฟล์ใน `flutter_app/assets/` เมื่อยังไม่มีเน็ตหรือยังไม่เคยอัปเดต

เวิร์กโฟลว์ `.github/workflows/refresh-stations.yml` รันทุกวันอาทิตย์ 02:15 UTC (09:15 น. เวลาไทย) และรันเองได้จากแท็บ Actions มันจะดึงข้อมูล ตรวจว่าอ่านได้และจำนวนสถานีไม่ต่ำกว่า 80% ของชุดก่อนหน้า แล้ว commit เฉพาะเมื่อเนื้อหาเปลี่ยน

เปลี่ยนวันได้โดยแก้ช่องสุดท้ายของ cron ใน `.github/workflows/refresh-stations.yml` (0 = Sunday … 6 = Saturday)

สิ่งที่ต้องทำเองครั้งเดียว:

1. เปิด GitHub → Settings → Secrets and variables → Actions → New repository secret
2. ชื่อ secret: `EVAT_ANON_KEY`
3. ค่าคือ anon key (JWT แบบ public, อ่านอย่างเดียว) ที่หน้า https://evsemap.evat.or.th/ ฝังในไฟล์ JavaScript ของตัวเอง เปิดเครื่องมือนักพัฒนา หาข้อความ `supabase.co` ในบันเดิล แล้วคัดลอก JWT ที่อยู่ข้าง ๆ อย่า commit คีย์ลงรีโป
4. Settings → Actions → General → Workflow permissions เลือก Read and write เพื่อให้เวิร์กโฟลว์ push ไฟล์ข้อมูลขึ้น `main` ได้ ถ้าสาขา `main` ล็อกด้วย branch protection ต้องอนุญาตให้ `github-actions[bot]` push ด้วย
5. เปิดใช้งาน GitHub Actions ถ้ายังปิดอยู่ แล้วลองรันเวิร์กโฟลว์ Refresh EV station data ด้วยมือหนึ่งครั้ง

ถ้ายังไม่ใส่ `EVAT_ANON_KEY` งานจะไม่ล้ม แต่จะข้ามการดึง EVAT และใช้สแนปช็อตที่มีอยู่ในรีโป ถ้า supercharge.info ตอบไม่ได้ ก็ใช้ `sc.json` เดิมเช่นกัน
