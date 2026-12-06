import json, os, sys, urllib.request

# Charger list for https://evsemap.evat.or.th/ (Supabase REST).
# Key and base URL: argv (historical) or EVAT_ANON_KEY + EVAT_BASE_URL.
# The key is never printed.
if len(sys.argv) >= 3:
    K, B = sys.argv[1], sys.argv[2]
else:
    K, B = os.environ.get('EVAT_ANON_KEY', ''), os.environ.get('EVAT_BASE_URL', '')
if not K or not B:
    sys.exit('EVAT anon key and base URL are required (arguments or EVAT_ANON_KEY and EVAT_BASE_URL)')
B = B.rstrip('/')
OUT = os.environ.get('EVAT_OUTPUT_DIR', '.')
H = {
    'apikey': K,
    'Authorization': 'Bearer ' + K,
    'Accept': 'application/json',
    'User-Agent': 'EVStationsTH/1.0 (weekly station refresh; +https://github.com/anusorn/EV-list)',
}

def get(p, rng=None):
    h = dict(H)
    if rng:
        h['Range'] = rng
    req = urllib.request.Request(B + p, headers=h)
    with urllib.request.urlopen(req, timeout=60) as resp:
        return json.load(resp)

def dump(name, obj):
    path = os.path.join(OUT, name)
    tmp = path + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as fh:
        json.dump(obj, fh, ensure_ascii=False)
    os.replace(tmp, path)

out = []
i = 0
while True:
    d = get('/stations?select=*,connections(*)', f'{i}-{i+999}')
    out += d
    if len(d) < 1000:
        break
    i += 1000
dump('evat_stations.json', out)
dump('evat_operators.json', get('/operators?select=key,name,logo_url'))
print(len(out))
