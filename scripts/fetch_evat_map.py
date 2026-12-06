#!/usr/bin/env python3
"""Download the charger list from https://evsemap.evat.or.th/.

The page is a static shell. Its JavaScript reads stations from the Supabase
project the map is built against (the same request `fetch_evat.py` already
makes: paged `stations?select=*,connections(*)`). This script finds that host
from the live page, then runs `fetch_evat.py` with the key in EVAT_ANON_KEY.

If the secret is missing or the site cannot be reached, the script exits 0 and
leaves the EVAT snapshot already in the repo in place so the rest of the
refresh can still run.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PAGE = 'https://evsemap.evat.or.th/'
# Host embedded in the site bundle saved as evat.js (index-UwI4uz7G.js).
FALLBACK_BASE = 'https://qaxelkpljhgxgbyfpedw.supabase.co/rest/v1'
KNOWN_SCRIPT = '/assets/index-UwI4uz7G.js'
UA = 'EVStationsTH/1.0 (weekly station refresh; +https://github.com/anusorn/EV-list)'


def warn(message: str) -> None:
    print(f'::warning::{message}')


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={'User-Agent': UA, 'Accept': '*/*'})
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def discover_base() -> str:
    try:
        html = fetch(PAGE).decode('utf-8', 'replace')
    except Exception as exc:
        warn(f'Could not open {PAGE} ({exc}). Using the API host recorded from the saved EVAT bundle.')
        return FALLBACK_BASE
    match = re.search(r'src="(/assets/index-[^"]+\.js)"', html)
    if not match:
        warn(f'{PAGE} has no app script. Using the API host recorded from the saved EVAT bundle.')
        return FALLBACK_BASE
    script = match.group(1)
    if script == KNOWN_SCRIPT:
        return FALLBACK_BASE
    try:
        js = fetch(PAGE.rstrip('/') + script).decode('utf-8', 'replace')
    except Exception as exc:
        warn(f'Could not read the EVAT script {script} ({exc}). Using the recorded API host.')
        return FALLBACK_BASE
    host = re.search(r'https://([a-z0-9]+)\.supabase\.co', js)
    if not host:
        warn('The EVAT script does not name a Supabase host. Using the recorded API host.')
        return FALLBACK_BASE
    found = f'https://{host.group(1)}.supabase.co/rest/v1'
    if found != FALLBACK_BASE:
        print(f'EVAT map API host is now {found}')
    return found


def main() -> int:
    if not os.environ.get('EVAT_ANON_KEY'):
        warn(
            'EVAT_ANON_KEY is not set, so the charger list was not downloaded from '
            'https://evsemap.evat.or.th/. The refresh keeps the EVAT snapshot already '
            'in the repository. Add the secret as described in the README.'
        )
        return 0
    base = discover_base()
    env = os.environ.copy()
    env['EVAT_BASE_URL'] = base
    print(f'Fetching the charger list used by {PAGE}')
    result = subprocess.run([sys.executable, str(ROOT / 'fetch_evat.py')], cwd=ROOT, env=env)
    if result.returncode != 0:
        warn(
            'The EVAT charger list could not be downloaded. The refresh keeps the '
            'EVAT snapshot already in the repository.'
        )
        return 0
    return 0


if __name__ == '__main__':
    sys.exit(main())
