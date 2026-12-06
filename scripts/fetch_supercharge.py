#!/usr/bin/env python3
"""Refresh sc.json from supercharge.info allSites.

Tesla Superchargers are not on https://evsemap.evat.or.th/. The dataset
appends the Thailand sites from this public JSON, which is the request that
produced the committed sc.json. One GET. If it fails, the committed snapshot
is left untouched and the script exits 0.
"""
from __future__ import annotations

import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
URL = 'https://supercharge.info/service/supercharge/allSites'
DEST = ROOT / 'sc.json'
UA = 'EVStationsTH/1.0 (weekly station refresh; +https://github.com/anusorn/EV-list)'


def main() -> int:
    try:
        req = urllib.request.Request(URL, headers={'User-Agent': UA, 'Accept': 'application/json'})
        with urllib.request.urlopen(req, timeout=120) as resp:
            raw = resp.read()
        data = json.loads(raw)
        if not isinstance(data, list):
            raise ValueError('allSites was not a JSON array')
    except Exception as exc:
        print(
            '::warning::Could not download Tesla sites from supercharge.info '
            f'({exc}). Keeping the snapshot already in the repository.'
        )
        return 0
    tmp = DEST.with_suffix('.json.tmp')
    tmp.write_bytes(raw)
    tmp.replace(DEST)
    thai = sum(1 for site in data if (site.get('address') or {}).get('country') == 'Thailand')
    print(f'supercharge.info allSites: {len(data)} sites, {thai} in Thailand')
    return 0


if __name__ == '__main__':
    sys.exit(main())
