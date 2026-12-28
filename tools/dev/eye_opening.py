# where the lids open, seen from the front, against the middle of the ball behind them (metres)
import sys,glob,numpy as np
sys.argv=[sys.argv[0]]+sys.argv[1:]
src=open(__import__('pathlib').Path(__file__).with_name('eye_sheet.py')).read().split('for p in sys.argv[1:]:')[0]; exec(src)
def tri(j,b,m):
    pr=m['primitives'][0]; P=acc(j,b,pr['attributes']['POSITION']).astype(float); F=acc(j,b,pr['indices']).reshape(-1,3).astype(int); return P,F
def zbuf(P,F,x0,y0,s,n):
    Z=np.full((n,n),-9.0); T=P[F]; lo=T.min(1); hi=T.max(1); k=(hi[:,0]>x0)&(lo[:,0]<x0+s*n)&(hi[:,1]>y0)&(lo[:,1]<y0+s*n)&(hi[:,2]>0.0)
    for t in T[k]:
        a,b,c=t; d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-14: continue
        i0,i1=np.clip([(t[:,0].min()-x0)/s,(t[:,0].max()-x0)/s+1],0,n).astype(int); j0,j1=np.clip([(t[:,1].min()-y0)/s,(t[:,1].max()-y0)/s+1],0,n).astype(int)
        if i1<=i0 or j1<=j0: continue
        X,Y=np.meshgrid(x0+(np.arange(i0,i1)+.5)*s,y0+(np.arange(j0,j1)+.5)*s)
        u=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d; v=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/d; ok=(u>=0)&(v>=0)&(u+v<=1); z=a[2]+u*(b[2]-a[2])+v*(c[2]-a[2])
        q=Z[j0:j1,i0:i1]; q[ok]=np.maximum(q[ok],z[ok])
    return Z
if __name__=="__main__":
    s=0.00025; n=200
    for p in sorted(sys.argv[1:]):
        j,b=load(p); M={m['name'].rsplit('_',1)[1]:tri(j,b,m) for m in j['meshes']}
        row=[]
        for sd in (-1,1):
            E,EF=M['eyes']; e=E[E[:,0]*sd>0]; c=(e.max(0)+e.min(0))/2; r=(e.max(0)-e.min(0)).max()/2
            x0,y0=c[0]-s*n/2,c[1]-s*n/2; ze=zbuf(E,EF,x0,y0,s,n); zh=zbuf(*M['head'],x0,y0,s,n); vis=(ze>-1)&(ze>zh)
            yy,xx=np.where(vis); X=x0+(xx+.5)*s-c[0]; Y=y0+(yy+.5)*s-c[1]; near=np.abs(X)<0.019; X,Y=X[near],Y[near]
            if len(X)<50: print(p,sd,'hidden',len(X)); row.append((0,0,0,0,r*1000)); continue
            # the widest single patch only
            w=X.max()-X.min(); mid=(X.max()+X.min())/2; col=np.abs(X-mid)<0.0015; col=col if col.any() else np.abs(X-mid)<0.006; top,bot=Y[col].max(),Y[col].min()
            row.append((mid*sd*1000,top*1000,bot*1000,w*1000,r*1000))
        L,R=row[1],row[0]; print('%-18s outward L %+.1f R %+.1f | top %+.1f %+.1f | bottom %+.1f %+.1f | wide %.0f %.0f | ball %.1f'%(p.split('/')[-1][:-4],L[0],R[0],L[1],R[1],L[2],R[2],L[3],R[3],L[4]))
