"""EV Stations Thailand API (stdlib only). Run: python3 server.py [port]"""
import json,sys,os,time,threading,collections
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from urllib.parse import urlparse,parse_qs
HERE=os.path.dirname(os.path.abspath(__file__))
GJ=os.path.join(HERE,'..','ev_stations_th.geojson')
LOADED=time.strftime('%Y-%m-%dT%H:%M:%S%z')
S={}
def load():
    global S,LOADED
    S={f['properties']['id']:f['properties'] for f in json.load(open(GJ))['features']}
    for st in S.values():
        c=st.get('connectors') or ''
        a='AC_' in c; d=('DC_' in c) or c.startswith('Tesla')
        st['has_ac']=a; st['has_dc']=d; st['charger_type']='ac+dc' if a and d else 'ac' if a else 'dc' if d else 'unknown'
    LOADED=time.strftime('%Y-%m-%dT%H:%M:%S%z')
# --- pluggable status adapters: one per brand. None has a public live feed today -> 'unknown'.
class Adapter:
    live=False; note='No public real-time source; needs OCPI/partner API from operator'
    def status(self,st): return None
ADAPTERS=collections.defaultdict(Adapter)  # register e.g. ADAPTERS['PEA VOLTA']=PeaOcpiAdapter()
def connectors(st):
    out=[];i=0
    for part in filter(None,(st.get('connectors') or '').split('; ')):
        typ=part.split('x')[0].split(' @')[0]
        try: q=int(part.split('x')[1].split('@')[0])
        except: q=1
        for _ in range(q):
            i+=1;out.append({'connector_id':f"{st['id']}-{i}",'type':typ,'spec':part,'status':'unknown'})
    return out
def status(st):
    a=ADAPTERS[st['brand']];live=a.status(st)
    cs=connectors(st)
    if live: return live
    return {'station_id':st['id'],'brand':st['brand'],'live':False,'status':'unknown','station_listing_status':st.get('station_status'),
      'connectors':[{'connector_id':c['connector_id'],'status':'unknown'} for c in cs],'num_heads':st.get('num_heads'),
      'source':st['source'],'last_updated':LOADED,'note':a.note}
def refresh_job():
    while True:
        time.sleep(3600)
        try: load()
        except Exception as e: print('refresh failed',e)
class H(BaseHTTPRequestHandler):
    def j(self,o,code=200):
        b=json.dumps(o,ensure_ascii=False).encode();self.send_response(code)
        self.send_header('Content-Type','application/json; charset=utf-8');self.send_header('Access-Control-Allow-Origin','*');self.end_headers();self.wfile.write(b)
    def do_GET(self):
        u=urlparse(self.path);q={k:v[0] for k,v in parse_qs(u.query).items()};p=u.path.rstrip('/').split('/')[1:]
        if p==['stations'] or p==['status']:
            r=list(S.values())
            if q.get('brand'): r=[s for s in r if q['brand'].lower() in s['brand'].lower()]
            if q.get('province'): r=[s for s in r if q['province'] in s['province']]
            t=q.get('type','both')
            if t=='ac': r=[s for s in r if s['has_ac']]
            elif t=='dc': r=[s for s in r if s['has_dc']]
            if q.get('bbox'):
                w,so,e,n=map(float,q['bbox'].split(','));r=[s for s in r if w<=s['longitude']<=e and so<=s['latitude']<=n]
            if p==['status']: return self.j([status(s) for s in r])
            if q.get('format')=='geojson': return self.j({'type':'FeatureCollection','features':[{'type':'Feature','geometry':{'type':'Point','coordinates':[s['longitude'],s['latitude']]},'properties':s} for s in r]})
            return self.j({'count':len(r),'stations':r})
        if len(p)>=2 and p[0]=='stations':
            s=S.get(p[1])
            if not s: return self.j({'error':'not found'},404)
            if len(p)==2: return self.j(s)
            if p[2]=='connectors': return self.j({'station_id':s['id'],'num_heads':s.get('num_heads'),'connectors':connectors(s),'live':False})
            if p[2]=='status': return self.j(status(s))
        if p in (['app'],['map']):
            b=open(os.path.join(HERE,'app.html' if p==['app'] else '../map.html'),'rb').read();self.send_response(200);self.send_header('Content-Type','text/html; charset=utf-8');self.end_headers();return self.wfile.write(b)
        if p==['brands']: return self.j(collections.Counter(s['brand'] for s in S.values()).most_common())
        if p==['provinces']: return self.j(collections.Counter(s['province'] for s in S.values()).most_common())
        if p==[]: return self.j({'endpoints':['/stations?brand=&province=&type=ac|dc|both&bbox=w,s,e,n&format=geojson','/stations/{id}','/stations/{id}/connectors','/stations/{id}/status','/status?brand=','/brands','/provinces'],'loaded':LOADED})
        self.j({'error':'not found'},404)
load();threading.Thread(target=refresh_job,daemon=True).start()
port=int(sys.argv[1]) if len(sys.argv)>1 else 8765
print('listening',port);ThreadingHTTPServer(('0.0.0.0',port),H).serve_forever()
