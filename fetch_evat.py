import sys,json,urllib.request
K,B=sys.argv[1:]
H={'apikey':K,'Authorization':'Bearer '+K}
def get(p,rng=None):
    h=dict(H)
    if rng: h['Range']=rng
    return json.load(urllib.request.urlopen(urllib.request.Request(B+p,headers=h),timeout=60))
out=[];i=0
while True:
    d=get('/stations?select=*,connections(*)',f'{i}-{i+999}');out+=d
    if len(d)<1000:break
    i+=1000
json.dump(out,open('evat_stations.json','w'),ensure_ascii=False)
json.dump(get('/operators?select=key,name,logo_url'),open('evat_operators.json','w'),ensure_ascii=False)
print(len(out))
