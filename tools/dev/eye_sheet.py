import json,struct,sys,numpy as np,glob
def load(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); off=20+n+8; return j,b[off:]
CT={5126:('f4',4),5123:('u2',2),5125:('u4',4),5121:('u1',1)}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc(j,bin_,i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]; t,s=CT[a['componentType']]; c=NC[a['type']]; o=bv.get('byteOffset',0)+a.get('byteOffset',0); st=bv.get('byteStride',0)
    if st and st!=s*c: return np.stack([np.frombuffer(bin_,'<'+t,c,o+k*st) for k in range(a['count'])])
    return np.frombuffer(bin_,'<'+t,a['count']*c,o).reshape(-1,c)
for p in sys.argv[1:]:
    j,b=load(p)
    for m in j['meshes']:
        if not m['name'].endswith('_eyes'): continue
        pr=m['primitives'][0]['attributes']; P=acc(j,b,pr['POSITION']); U=acc(j,b,pr['TEXCOORD_0'])
        out=[p.split('/')[-1]]
        for sd in (-1,1):
            k=P[:,0]*sd>0; q=P[k]; u=U[k]
            c=(q.max(0)+q.min(0))/2; r=(q.max(0)-q.min(0))/2
            f=q[:,2]>c[2]+0.5*r[2]            # the front of it
            A=np.c_[q[f,0]-c[0],q[f,1]-c[1],np.ones(f.sum())]
            su=np.linalg.lstsq(A,u[f,0],rcond=None)[0]; sv=np.linalg.lstsq(A,u[f,1],rcond=None)[0]
            # where on the ball the middle of the iris (0.496,0.501) lies
            i=np.argmin(np.hypot(u[:,0]-0.496,u[:,1]-0.501)); d=(q[i]-c)/r.max()
            out.append('side %+d centre x %.4f y %.4f z %.4f r %.4f | dU/dx %+.1f dV/dy %+.1f | iris points out %+.1f deg, up %+.1f deg'%(sd,*c,r.max(),su[0],sv[1],np.degrees(np.arctan2(d[0],d[2])),np.degrees(np.arctan2(d[1],np.hypot(d[0],d[2])))))
        print('\n   '.join(out))
