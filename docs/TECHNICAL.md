# เอกสารทางเทคนิค — แผนที่สถานีชาร์จ EV ทั่วประเทศไทย

ปรับปรุงล่าสุด: 28 ต.ค. 2026 (เวลาไทย) · repo git: `main`

## 1. ภาพรวมสถาปัตยกรรม

```
 แหล่งข้อมูลสาธารณะ                 pipeline (Python)                    ผลลัพธ์
 ───────────────────               ───────────────────                  ─────────
 EVAT EVSE Map (Supabase REST) ──► fetch_evat.py ──► evat_stations.json ─┐
 supercharge.info allSites JSON ──► sc.json ──────────────────────────────┤
                                                                         ├─► ev_stations_th.csv / .geojson / summary.md
                                                                         ├─► flutter_app/assets/stations.json (แอป)
 geoBoundaries THA ADM1 (OSM) ────► regions/build_regions.py ────────────┴─► flutter_app/assets/regions.json (เส้น 6 ภาค)

 แอป Flutter (Web / Android / Windows / iOS) ── อ่าน assets ในตัวแอป (ออฟไลน์ได้สำหรับข้อมูลสถานี)
    ├─ แผนที่ฐาน: OpenStreetMap tiles (tile.openstreetmap.org)
    ├─ ค้นหาสถานที่: Nominatim (nominatim.openstreetmap.org)
    └─ เส้นทาง/นำทาง: OSRM public router (router.project-osrm.org)

 Python API (api/server.py, stdlib) ── ให้บริการ CSV เดียวกันเป็น REST + หน้าเว็บ Leaflet สาธิต
```

ใช้เฉพาะบริการฟรี/เปิด (ไม่มี Google API key) ปุ่ม "Google Maps" เป็นเพียงลิงก์ธรรมดา

### 1.1 แอป Flutter (`flutter_app/`)
| ส่วน | รายละเอียด |
|---|---|
| ไฟล์หลัก | `lib/main.dart` (~350 บรรทัด, ไฟล์เดียว) |
| แพ็กเกจ | `flutter_map` ^7 (แผนที่), `flutter_map_marker_cluster` ^1.4 (จัดกลุ่มหมุด), `latlong2`, `http`, `geolocator` ^13 (ตำแหน่ง), `url_launcher` ^6.3 (ลิงก์ Google Maps) |
| Assets | `assets/stations.json` (อาร์เรย์ `[id, name, brand, address, province, lat, lng, heads, connectors, type]`, 4,813 แถว), `assets/regions.json` (6 ภาค, 40 KB) |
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
| `fetch_evat.py` | ดึง `stations?select=*,connections(*)` และ `operators` จาก Supabase REST ของ EVAT (anon key สาธารณะที่เว็บ evsemap ใช้เอง; อ่านอย่างเดียว) |
| `sc.json` | ข้อมูล Tesla Supercharger จาก supercharge.info (ชุมชน ไม่ใช่ API ทางการ) |
| `ev_stations_th.csv` / `.geojson` / `summary.md` | ชุดข้อมูลรวมหลัง normalize แบรนด์ + dedupe (CSV เป็น UTF-8 BOM) |
| `flutter_app/assets/stations.json` | แปลงจาก CSV เป็นอาร์เรย์กะทัดรัดให้แอป (ขั้นตอนแปลงทำครั้งเดียวระหว่างพัฒนา — ยังไม่มีสคริปต์แยกในรีโป) |
| `region_counts.py` | นับสถานีต่อภาค (แปลงชื่อจังหวัดสะกดต่าง ๆ เป็นชื่อมาตรฐาน) |
| `regions/build_regions.py` | รวมขอบเขตจังหวัด → 6 ภาค (shapely `unary_union`, simplify 0.01°) → `assets/regions.json` |
| `build_shots/shoot*.py` | ถ่ายภาพหน้าจอเว็บด้วย Playwright (Chrome headless) |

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

## 3. ตำแหน่งไฟล์ซอร์ส

- บน box: `/workspace/ev_stations` (ลิงก์เดิม `/workspace/ev_stations_th` เป็น symlink)
- บน Windows ("Thinking Machine"): `C:\Users\anuso\source\ev_stations`
  - exe ที่ build แล้ว: `C:\Users\anuso\source\ev_stations\flutter_app\build\windows\x64\runner\Release\ev_th_map.exe`
  - หลังรัน `scripts\build_windows.bat` จะมีสำเนาที่ราก: `C:\Users\anuso\source\ev_stations\ev_th_map.exe` (+ `*.dll`, `data\`)
- Flutter SDK บน Windows: `C:\src\flutter` · Visual Studio Community 2026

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

ผลทดสอบบน box (Linux, 28 ต.ค. 2026): `build_web.sh` ✅ และ `build_android.sh` ✅ (exit 0) · สคริปต์ .ps1/.bat และ `build_ios.sh` ไม่ได้รันบน box

**สิ่งที่ต้องมีก่อน**
- ทุกระบบ: Flutter SDK (stable) ใน PATH, อินเทอร์เน็ต (pub get)
- Windows desktop: Visual Studio 2022 ขึ้นไป + workload "Desktop development with C++"
- Android: Android Studio / Android SDK + JDK 17, รัน `flutter doctor --android-licenses`
- iOS: macOS + Xcode + CocoaPods + บัญชี Apple Developer สำหรับ signing
- Web: เบราว์เซอร์ Chrome/Edge สำหรับ `flutter run -d chrome`

`.gitignore` มี `/ev_th_map.exe`, `/*.dll`, `/data/` เพื่อไม่ให้ไฟล์ Windows ที่คัดลอกไว้ที่รากถูก commit

## 5. ข้อจำกัดที่ทราบ
- ไม่มีสถานะเรียลไทม์/ราคา/เวลาเปิด จากแหล่งสาธารณะ (ต้องเป็นพันธมิตร OCPI)
- สีแบรนด์ส่วนใหญ่เป็นค่าประมาณ
- ปุ่ม "ภาค" บนจอแคบ (390 px) ตัวอักษรถูกตัดบางส่วน
- ใช้ OSM tiles / Nominatim / OSRM สาธารณะ ซึ่งมีข้อจำกัดการใช้งาน (ไม่เหมาะกับปริมาณผู้ใช้จำนวนมากใน production)
