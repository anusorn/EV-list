function heart(s,dark){const bc={ac:'#1E88E5',dc:'#FB8C00',both:'#1E88E5',unk:'#9E9E9E'}[s.t];const dash=s.t=='unk'?'stroke-dasharray="3 2"':'';
const p='M15 27 C5 19 1 14 1 9 A6.5 6.5 0 0 1 15 6 A6.5 6.5 0 0 1 29 9 C29 14 25 19 15 27Z';
const second=s.t=='both'?`<path d="${p}" fill="none" stroke="#FB8C00" stroke-width="2" stroke-dasharray="6 6" stroke-dashoffset="6"/>`:'';
return L.divIcon({className:'',iconSize:[30,30],iconAnchor:[15,27],html:`<div class="hw"><svg viewBox="0 0 30 30"><path d="${p}" fill="${s.col}" stroke="${dark?'#fff':bc}" stroke-width="${dark?1.5:2.5}" ${dash}/>${dark?'':second}<text x='15' y='16' text-anchor='middle' font-size='11' font-weight='700' fill='#fff' stroke='#0006' stroke-width='.6' font-family='Noto Sans Thai,sans-serif'>${s.num_heads||'?'}</text></svg></div>`})}
function mkmap(z,center,dark){const m=L.map('map',{zoomControl:false,attributionControl:true}).setView(center||C,z);L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{attribution:'© OpenStreetMap'}).addTo(m);return m}
function addSt(m,list,dark){(list||ST).forEach(s=>L.marker([s.latitude,s.longitude],{icon:heart(s,dark)}).addTo(m))}
