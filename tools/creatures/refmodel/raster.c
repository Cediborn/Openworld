// Tiny triangle rasterisers for refmodel (built by raster.py with gcc).
// zbuf: rasterise triangles (pixel x, y, depth) keeping the nearest depth
//       (smaller = nearer) and the triangle id per pixel.
// uvfill: rasterise UV triangles into a texture: per texel the triangle id
//         and barycentric weights.
#include <math.h>
static float edge(float ax,float ay,float bx,float by,float px,float py){return (bx-ax)*(py-ay)-(by-ay)*(px-ax);}
void zbuf(const float* P,const int* F,int nf,int W,int H,float* depth,int* tid){
  for(int i=0;i<W*H;i++){depth[i]=1e30f;tid[i]=-1;}
  for(int t=0;t<nf;t++){
    const float*a=P+3*F[3*t],*b=P+3*F[3*t+1],*c=P+3*F[3*t+2];
    float minx=fminf(a[0],fminf(b[0],c[0])),maxx=fmaxf(a[0],fmaxf(b[0],c[0]));
    float miny=fminf(a[1],fminf(b[1],c[1])),maxy=fmaxf(a[1],fmaxf(b[1],c[1]));
    int x0=(int)floorf(minx),x1=(int)ceilf(maxx),y0=(int)floorf(miny),y1=(int)ceilf(maxy);
    if(x0<0)x0=0;if(y0<0)y0=0;if(x1>W-1)x1=W-1;if(y1>H-1)y1=H-1;
    float ar=edge(a[0],a[1],b[0],b[1],c[0],c[1]); if(fabsf(ar)<1e-12f)continue;
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
      float px=x+0.5f,py=y+0.5f;
      float w0=edge(b[0],b[1],c[0],c[1],px,py)/ar,w1=edge(c[0],c[1],a[0],a[1],px,py)/ar,w2=1-w0-w1;
      if(w0<-1e-4f||w1<-1e-4f||w2<-1e-4f)continue;
      float d=w0*a[2]+w1*b[2]+w2*c[2];
      int k=y*W+x; if(d<depth[k]){depth[k]=d;tid[k]=t;}
    }
  }
}
void uvfill(const float* UV,const int* F,int nf,int S,int* tid,float* bary){
  for(int i=0;i<S*S;i++)tid[i]=-1;
  for(int t=0;t<nf;t++){
    float ax=UV[2*F[3*t]]*S,ay=UV[2*F[3*t]+1]*S,bx=UV[2*F[3*t+1]]*S,by=UV[2*F[3*t+1]+1]*S,cx=UV[2*F[3*t+2]]*S,cy=UV[2*F[3*t+2]+1]*S;
    int x0=(int)floorf(fminf(ax,fminf(bx,cx)))-1,x1=(int)ceilf(fmaxf(ax,fmaxf(bx,cx)))+1;
    int y0=(int)floorf(fminf(ay,fminf(by,cy)))-1,y1=(int)ceilf(fmaxf(ay,fmaxf(by,cy)))+1;
    if(x0<0)x0=0;if(y0<0)y0=0;if(x1>S-1)x1=S-1;if(y1>S-1)y1=S-1;
    float ar=edge(ax,ay,bx,by,cx,cy); if(fabsf(ar)<1e-12f)continue;
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
      float px=x+0.5f,py=y+0.5f;
      float w0=edge(bx,by,cx,cy,px,py)/ar,w1=edge(cx,cy,ax,ay,px,py)/ar,w2=1-w0-w1;
      // a small outward margin so seams get colour too
      if(w0<-0.08f||w1<-0.08f||w2<-0.08f)continue;
      int k=y*S+x; if(tid[k]>=0 && (w0<0||w1<0||w2<0))continue;
      tid[k]=t;bary[3*k]=w0;bary[3*k+1]=w1;bary[3*k+2]=w2;
    }
  }
}
