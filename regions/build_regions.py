# Dissolve geoBoundaries THA ADM1 (OSM, ODbL 1.0) into 6 official regions (same grouping as region_counts.py)
import json
from shapely.geometry import shape, mapping
from shapely.ops import unary_union
R={'north':('เหนือ',"Chiang Mai|Chiang Rai|Lampang|Lamphun|Mae Hong Son|Nan|Phayao|Phrae|Uttaradit"),
'central':('กลาง',"Bangkok|Nonthaburi|Pathum Thani|Samut Prakan|Samut Sakhon|Samut Songkhram|Nakhon Pathom|Phra Nakhon Si Ayutthaya|Ang Thong|Lopburi|Sing Buri|Chai Nat|Saraburi|Nakhon Nayok|Suphan Buri|Kamphaeng Phet|Phichit|Phitsanulok|Sukhothai|Phetchabun|Nakhon Sawan|Uthai Thani"),
'northeast':('ตะวันออกเฉียงเหนือ',"Nakhon Ratchasima|Buri Ram|Surin|Si Sa Ket|Ubon Ratchathani|Yasothon|Chaiyaphum|Amnat Charoen|Bueng Kan|Nong Bua Lam Phu|Khon Kaen|Udon Thani|Loei|Nong Khai|Maha Sarakham|Roi Et|Kalasin|Sakon Nakhon|Nakhon Phanom|Mukdahan"),
'south':('ใต้',"Chumphon|Surat Thani|Nakhon Si Thammarat|Phatthalung|Songkhla|Satun|Trang|Krabi|Phangnga|Phuket|Ranong|Pattani|Yala|Narathiwat"),
'east':('ตะวันออก',"Chon Buri|Rayong|Chanthaburi|Trat|Chachoengsao|Prachin Buri|Sa Kaeo"),
'west':('ตะวันตก',"Tak|Kanchanaburi|Ratchaburi|Phetchaburi|Prachuap Khiri Khan")}
p2r={p:k for k,(_,ps) in R.items() for p in ps.split('|')}
g=json.load(open('adm1.geojson')); parts={k:[] for k in R}
for f in g['features']:
    n=f['properties']['shapeName'].replace(' Province','')
    parts[p2r[n]].append(shape(f['geometry']).buffer(0))
assert sum(map(len,parts.values()))==77
out=[]
for k,(th,_) in R.items():
    u=unary_union(parts[k]).buffer(0.002).buffer(-0.002).simplify(0.01,preserve_topology=True)
    polys=[u] if u.geom_type=='Polygon' else list(u.geoms)
    rings=[[[round(x,4),round(y,4)] for x,y in p.exterior.coords] for p in polys if p.area>0.002]
    lp=u.representative_point()
    out.append({'id':k,'name':th,'label':[round(lp.y,4),round(lp.x,4)],'rings':rings})
    print(k,len(parts[k]),len(rings),sum(len(r) for r in rings))
json.dump(out,open('../flutter_app/assets/regions.json','w'),ensure_ascii=False,separators=(',',':'))
