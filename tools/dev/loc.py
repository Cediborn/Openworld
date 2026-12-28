import math,sys,json
d=json.load(open('/home/claude/openworld/game/data/tsukimi.json'))
c=d['center'];y=d['yaw']
def W(x,z): return c[0]+x*math.cos(y)+z*math.sin(y), c[1]-x*math.sin(y)+z*math.cos(y)
# loc.py name:x;h;z;x;h;z;hour ... (valley frame) -> what place_shot wants
out=[]
for a in sys.argv[1:]:
    n,v=a.split(':'); v=[float(t) for t in v.split(';')]
    e=W(v[0],v[2]); l=W(v[3],v[5])
    out.append('%s:%.2f;%g;%.2f;%.2f;%g;%.2f;%g'%(n,e[0],v[1],e[1],l[0],v[4],l[1],v[6]))
print(','.join(out))
