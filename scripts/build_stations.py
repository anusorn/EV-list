#!/usr/bin/env python3
"""Build the station datasets from an EVAT snapshot and supercharge.info.

How the published files were produced (checked against the 28 Oct 2026
snapshot in this repo; the conversion step itself was not previously checked in):

* EVAT rows are the charger list behind https://evsemap.evat.or.th/
  (`evat_stations.json`, fetched by `fetch_evat.py`). File order is kept.
* Within one operator, a later row is dropped when its latitude and longitude
  rounded to 5 decimal places were already kept. That removes the 61 EVAT
  rows present in the raw snapshot and absent from `stations.json`.
  Stations of different operators at the same coordinate are kept.
* Tesla Superchargers are not on the EVAT map. They are appended from
  `sc.json` (supercharge.info `allSites`), country == "Thailand", in file order.
* `flutter_app/assets/stations.json` is a compact array. Coordinates there are
  rounded to 6 decimal places. The CSV and GeoJSON keep the source precision.
* The same compact file is copied to `published/stations.json` (not `data/`,
  which is gitignored because Windows builds drop a Flutter `data` folder there)
  with `published/manifest.json`.

The weekly workflow reruns the fetch, then this script. It writes the outputs
only when the compact station file actually changes, and it refuses a result
whose station count drops below 80% of the previous file or fails basic checks.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import sys
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EVAT_PATH = ROOT / 'evat_stations.json'
TESLA_PATH = ROOT / 'sc.json'
OPERATORS_PATH = ROOT / 'evat_operators.json'
ASSET_PATH = ROOT / 'flutter_app' / 'assets' / 'stations.json'
PUBLISHED_PATH = ROOT / 'published' / 'stations.json'
MANIFEST_PATH = ROOT / 'published' / 'manifest.json'
CSV_PATH = ROOT / 'ev_stations_th.csv'
GEOJSON_PATH = ROOT / 'ev_stations_th.geojson'
SUMMARY_PATH = ROOT / 'summary.md'

SCHEMA_VERSION = 1
MIN_COUNT = 1000
MIN_FRACTION = 0.8
MAX_GROWTH = 2.0
EVAT_SOURCE = 'evsemap.evat.or.th (EVAT Thailand EVSE Map)'
TESLA_SOURCE = 'supercharge.info allSites'
EVAT_PAGE = 'https://evsemap.evat.or.th/'
BANGKOK = timezone(timedelta(hours=7))

# Display names used by the app (colour table keys are prefixes of these).
# Unknown operator keys fall back to evat_operators.json, then the raw key.
BRANDS = {
    'pttor': 'PTT EV Station PluZ (OR)',
    'elexa': 'EleX by EGAT',
    'pea': 'PEA VOLTA',
    'sharge': 'SHARGE / ReverSharger (REVER)',
    'ea': 'EA Anywhere',
    'evolt': 'Evolt',
    'spark': 'Spark EV',
    'mea': 'MEA EV',
    'mg': 'MG Super Charge',
    'altervim': 'Altervim',
    'espro': 'ESPRO',
    'phithan': 'Phithan Green',
    'galvanic': 'Galvanic',
    'gac': 'GAC AION',
    'chargeplus': 'CHARGE+',
    'haup': 'Haupcar',
    'tocharge': 'Tocharge',
    'charge24': 'Charge24',
    'eosvolt': 'EOSVOLT',
    'eigen': 'Eigen Energy',
    'pump': 'PumpCharge',
}

TYPES = {'ac', 'dc', 'both', 'unknown'}
THAI_MONTHS = (
    'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
    'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
)


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def load_json(path: Path):
    with path.open(encoding='utf-8') as fh:
        return json.load(fh)


def operator_names() -> dict:
    if not OPERATORS_PATH.exists():
        return {}
    try:
        rows = load_json(OPERATORS_PATH)
    except (OSError, json.JSONDecodeError):
        return {}
    return {row.get('key'): row.get('name') for row in rows if row.get('key')}


def brand_name(operator: str, names: dict) -> str:
    if operator in BRANDS:
        return BRANDS[operator]
    fallback = names.get(operator)
    if isinstance(fallback, str) and fallback.strip():
        return fallback.strip()
    return operator or 'unknown'


def fmt_kw(value) -> str:
    if value is None or value == '':
        return ''
    try:
        number = float(value)
    except (TypeError, ValueError):
        return ''
    if number == 0:
        return ''
    if number.is_integer():
        number = int(number)
    return f' @{number}kW'


def evat_connectors(row: dict) -> str:
    parts = []
    for conn in row.get('connections') or []:
        kind = conn.get('connector_type') or ''
        qty = conn.get('quantity') if conn.get('quantity') is not None else 1
        parts.append(f'{kind}x{qty}{fmt_kw(conn.get("power_kw"))}')
    return '; '.join(parts)


def charger_type(connectors: str) -> str:
    if not connectors:
        return 'unknown'
    has_ac = 'AC_' in connectors
    has_dc = ('DC_' in connectors) or connectors.startswith('Tesla')
    if has_ac and has_dc:
        return 'both'
    if has_ac:
        return 'ac'
    if has_dc:
        return 'dc'
    return 'unknown'


def text(value) -> str:
    return '' if value is None else str(value)


def dedupe_evat(rows: list) -> list:
    """Keep the first station per operator at each coordinate rounded to 5 d.p."""
    seen = set()
    kept = []
    for row in rows:
        lat, lng = row.get('lat'), row.get('lng')
        if lat is None or lng is None:
            continue
        if row.get('status') not in (None, '', 'active'):
            continue
        key = (row.get('operator'), round(float(lat), 5), round(float(lng), 5))
        if key in seen:
            continue
        seen.add(key)
        kept.append(row)
    return kept


def record_from_evat(row: dict, names: dict) -> dict:
    connectors = evat_connectors(row)
    heads = row.get('num_points')
    return {
        'id': f"evat_{row['id']}",
        'brand': brand_name(text(row.get('operator')), names),
        'station_name': text(row.get('name')),
        'address': text(row.get('address')),
        'district': text(row.get('town')),
        'province': text(row.get('province')),
        'latitude': float(row['lat']),
        'longitude': float(row['lng']),
        'num_heads': int(heads) if isinstance(heads, int) else heads,
        'connectors': connectors,
        'station_status': text(row.get('status') or 'active'),
        'source': EVAT_SOURCE,
        'type': charger_type(connectors),
    }


def record_from_tesla(site: dict) -> dict | None:
    address = site.get('address') or {}
    if address.get('country') != 'Thailand':
        return None
    gps = site.get('gps') or {}
    lat, lng = gps.get('latitude'), gps.get('longitude')
    if lat is None or lng is None:
        return None
    kw = site.get('powerKilowatt') or 0
    connectors = ''
    if kw:
        shown = int(kw) if isinstance(kw, float) and float(kw).is_integer() else kw
        if isinstance(kw, int):
            shown = kw
        connectors = f'Tesla/CCS2 stalls @{shown}kW'
    stalls = site.get('stallCount') or 0
    return {
        'id': f"tesla_{site['id']}",
        'brand': 'Tesla Supercharger',
        'station_name': text(site.get('name')),
        'address': text(address.get('street')),
        'district': text(address.get('city')),
        'province': text(address.get('state')),
        'latitude': float(lat),
        'longitude': float(lng),
        'num_heads': int(stalls) if stalls else None,
        'connectors': connectors,
        'station_status': text(site.get('status')),
        'source': TESLA_SOURCE,
        'type': charger_type(connectors),
    }


def build_records(evat_rows: list, tesla_sites: list) -> list:
    names = operator_names()
    records = [record_from_evat(row, names) for row in dedupe_evat(evat_rows)]
    for site in tesla_sites:
        rec = record_from_tesla(site)
        if rec is not None:
            records.append(rec)
    return records


def compact_row(rec: dict) -> list:
    return [
        rec['id'],
        rec['station_name'],
        rec['brand'],
        rec['address'],
        rec['province'],
        round(float(rec['latitude']), 6),
        round(float(rec['longitude']), 6),
        rec['num_heads'],
        rec['connectors'],
        rec['type'],
    ]


def compact_bytes(records: list) -> bytes:
    rows = [compact_row(rec) for rec in records]
    return json.dumps(rows, ensure_ascii=False, separators=(',', ':')).encode('utf-8')


def previous_count(path: Path) -> int | None:
    if not path.exists():
        return None
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, json.JSONDecodeError):
        return None
    if isinstance(data, list):
        return len(data)
    return None


def validate_records(records: list, previous: int | None) -> str | None:
    """Return an error string, or None when the dataset is safe to publish."""
    count = len(records)
    if count < MIN_COUNT:
        return f'station count {count} is below the minimum of {MIN_COUNT}'
    if previous is not None:
        if count < previous * MIN_FRACTION:
            return (
                f'station count {count} is under {MIN_FRACTION:.0%} of the '
                f'previous {previous}; refusing to publish'
            )
        if count > previous * MAX_GROWTH:
            return (
                f'station count {count} is over {MAX_GROWTH:.0f}× the previous '
                f'{previous}; refusing to publish'
            )
    ids = set()
    for rec in records:
        row = compact_row(rec)
        if len(row) != 10:
            return f'{rec.get("id")} does not have 10 fields'
        if not isinstance(row[0], str) or not row[0] or row[0] in ids:
            return f'duplicate or empty id {row[0]!r}'
        ids.add(row[0])
        if not isinstance(row[5], (int, float)) or not isinstance(row[6], (int, float)):
            return f'{row[0]} is missing coordinates'
        if row[9] not in TYPES:
            return f'{row[0]} has type {row[9]!r}'
        if row[7] is not None and not isinstance(row[7], int):
            return f'{row[0]} has a non-integer head count'
    return None


def csv_bytes(records: list) -> bytes:
    import io
    buf = io.StringIO(newline='')
    fields = [
        'id', 'brand', 'station_name', 'address', 'district', 'province',
        'latitude', 'longitude', 'num_heads', 'connectors', 'station_status', 'source',
    ]
    writer = csv.DictWriter(buf, fieldnames=fields, lineterminator='\n', extrasaction='ignore')
    writer.writeheader()
    for rec in records:
        row = {key: rec[key] for key in fields}
        heads = rec['num_heads']
        row['num_heads'] = '' if heads is None else heads
        writer.writerow(row)
    return buf.getvalue().encode('utf-8-sig')


def geojson_bytes(records: list) -> bytes:
    features = []
    for rec in records:
        heads = rec['num_heads']
        props = {
            'id': rec['id'],
            'brand': rec['brand'],
            'station_name': rec['station_name'],
            'address': rec['address'],
            'district': rec['district'],
            'province': rec['province'],
            'latitude': rec['latitude'],
            'longitude': rec['longitude'],
            'num_heads': '' if heads is None else heads,
            'connectors': rec['connectors'],
            'station_status': rec['station_status'],
            'source': rec['source'],
        }
        features.append({
            'type': 'Feature',
            'geometry': {
                'type': 'Point',
                'coordinates': [rec['longitude'], rec['latitude']],
            },
            'properties': props,
        })
    payload = {'type': 'FeatureCollection', 'features': features}
    return json.dumps(payload, ensure_ascii=False).encode('utf-8')


def thai_stamp(when: datetime) -> str:
    local = when.astimezone(BANGKOK)
    return f'{local.day} {THAI_MONTHS[local.month - 1]} {local.year}'


def summary_text(records: list, when: datetime) -> str:
    brands = Counter(rec['brand'] for rec in records)
    provinces = Counter(rec['province'] for rec in records)
    lines = [
        f'# สรุป ({len(records)} สถานี, ดึงข้อมูล {thai_stamp(when)})',
        '',
        '## ต่อแบรนด์',
    ]
    lines.extend(f'- {name}: {count}' for name, count in brands.most_common())
    lines.extend(['', '## ต่อจังหวัด'])
    lines.extend(f'- {name}: {count}' for name, count in provinces.most_common())
    lines.append('')
    return '\n'.join(lines)


def manifest_bytes(station_hash: str, count: int, when: datetime) -> bytes:
    stamp = when.astimezone(BANGKOK).isoformat(timespec='seconds')
    payload = {
        'schema_version': SCHEMA_VERSION,
        'version': stamp,
        'generated_at': stamp,
        'sha256': station_hash,
        'station_count': count,
        'source': EVAT_PAGE,
    }
    return (json.dumps(payload, ensure_ascii=False, indent=2) + '\n').encode('utf-8')


def write_if_changed(path: Path, data: bytes) -> bool:
    if path.exists() and path.read_bytes() == data:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + '.tmp')
    tmp.write_bytes(data)
    tmp.replace(path)
    return True


def build(evat_rows: list, tesla_sites: list, when: datetime, write: bool) -> int:
    records = build_records(evat_rows, tesla_sites)
    previous = previous_count(ASSET_PATH)
    if previous is None:
        previous = previous_count(PUBLISHED_PATH)
    error = validate_records(records, previous)
    if error:
        print(f'validation failed: {error}', file=sys.stderr)
        return 1
    payload = compact_bytes(records)
    digest = sha256_bytes(payload)
    count = len(records)
    asset_same = ASSET_PATH.exists() and sha256_bytes(ASSET_PATH.read_bytes()) == digest
    if not write:
        problems = []
        if not asset_same:
            problems.append('flutter_app/assets/stations.json')
        if CSV_PATH.exists() and CSV_PATH.read_bytes() != csv_bytes(records):
            problems.append('ev_stations_th.csv')
        if GEOJSON_PATH.exists() and GEOJSON_PATH.read_bytes() != geojson_bytes(records):
            problems.append('ev_stations_th.geojson')
        if problems:
            print(f'check failed; rebuilt output differs: {", ".join(problems)}', file=sys.stderr)
            print(f'built {count} stations sha256={digest}')
            return 2
        print(f'check ok {count} stations sha256={digest}')
        return 0
    if asset_same:
        # Station bytes already match the bundled asset. Publish a copy and a
        # manifest if they are missing, and leave the summary/CSV/GeoJSON alone
        # so a timestamp-only rebuild does not create a commit.
        changed = []
        if write_if_changed(PUBLISHED_PATH, payload):
            changed.append(str(PUBLISHED_PATH.relative_to(ROOT)))
        existing = {}
        if MANIFEST_PATH.exists():
            try:
                existing = json.loads(MANIFEST_PATH.read_text(encoding='utf-8'))
            except (OSError, json.JSONDecodeError):
                existing = {}
        if existing.get('sha256') != digest or existing.get('station_count') != count:
            if write_if_changed(MANIFEST_PATH, manifest_bytes(digest, count, when)):
                changed.append(str(MANIFEST_PATH.relative_to(ROOT)))
        if changed:
            print(f'published {count} stations sha256={digest}')
            print('wrote ' + ', '.join(changed))
        else:
            print(f'unchanged {count} stations sha256={digest}')
        return 0
    changed = []
    pairs = [
        (PUBLISHED_PATH, payload),
        (ASSET_PATH, payload),
        (CSV_PATH, csv_bytes(records)),
        (GEOJSON_PATH, geojson_bytes(records)),
        (SUMMARY_PATH, summary_text(records, when).encode('utf-8')),
        (MANIFEST_PATH, manifest_bytes(digest, count, when)),
    ]
    for path, data in pairs:
        if write_if_changed(path, data):
            changed.append(str(path.relative_to(ROOT)))
    if changed:
        print(f'updated {count} stations sha256={digest}')
        print('wrote ' + ', '.join(changed))
    else:
        print(f'unchanged {count} stations sha256={digest}')
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description='Build EV station data files from EVAT and supercharge.info snapshots.')
    parser.add_argument('--check', action='store_true', help='validate and report; do not write files')
    parser.add_argument('--generated-at', help='ISO timestamp used in the manifest and summary when content changes')
    args = parser.parse_args(argv)
    if not EVAT_PATH.exists():
        print(f'missing {EVAT_PATH.name}; fetch the EVAT charger list first', file=sys.stderr)
        return 1
    try:
        evat_rows = load_json(EVAT_PATH)
        tesla_sites = load_json(TESLA_PATH) if TESLA_PATH.exists() else []
    except json.JSONDecodeError as exc:
        print(f'could not parse source JSON: {exc}', file=sys.stderr)
        return 1
    if not isinstance(evat_rows, list) or not isinstance(tesla_sites, list):
        print('source JSON must be arrays', file=sys.stderr)
        return 1
    if args.generated_at:
        when = datetime.fromisoformat(args.generated_at)
        if when.tzinfo is None:
            when = when.replace(tzinfo=BANGKOK)
    else:
        when = datetime.now(BANGKOK)
    if not TESLA_PATH.exists():
        print('warning: sc.json is missing; building the EVAT charger list only', file=sys.stderr)
    return build(evat_rows, tesla_sites, when, write=not args.check)


if __name__ == '__main__':
    sys.exit(main())
