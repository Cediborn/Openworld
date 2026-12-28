#!/usr/bin/env python3
"""town places of Hanakawa in world numbers. hk.py shot "name:x;h;z;lookx;h;lookz;hour" ... | hk.py stand "kaizen;x;z;facing(0=up the street);clip" ..."""
import sys,math
def w(x,z): return (-452.55+0.70710678*(x-z), 452.55+0.70710678*(x+z))
k=sys.argv[1]; out=[]
for a in sys.argv[2:]:
    if k=="shot":
        n,s=a.split(":"); v=[float(q) for q in s.split(";")]; e=w(v[0],v[2]); l=w(v[3],v[5]); out.append("%s:%.2f;%s;%.2f;%.2f;%s;%.2f;%s"%(n,e[0],v[1],e[1],l[0],v[4],l[1],v[6]))
    else:
        q=a.split(";"); p=w(float(q[1]),float(q[2])); out.append("%s;%.2f;%.2f;%.1f;%s"%(q[0],p[0],p[1],float(q[3])-45.0,q[4]))
print(("," if k=="shot" else "|").join(out))
