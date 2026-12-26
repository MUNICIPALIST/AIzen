"""Лепка полями расстояний: каждая форма — функция «сколько метров до поверхности».
Оси как в Godot: x — влево от бойца, y — вверх, z — вперёд. Лепим левую половину."""
import numpy as np
F=np.float32
def v(*a): return np.array(a,F)
def clamp(x,a=0.,b=1.): return np.clip(x,a,b)
def ss(a,b,x): t=clamp((x-a)/(b-a)); return t*t*(3-2*t)
def smin(a,b,k):
    if k<=0: return np.minimum(a,b)
    h=np.maximum(k-np.abs(a-b),0)/k; return np.minimum(a,b)-h*h*k*.25
def smax(a,b,k): return -smin(-a,-b,k)
def cham(a,b,c): return np.maximum(np.maximum(a,b),(a+b)*.7071+c*.7071)   # пересечение с фаской c

class Prim:
    def __init__(s,f,lo,hi,k): s.f=f; s.lo=np.array(lo,F); s.hi=np.array(hi,F); s.k=k
class Shape:
    """Мягкое объединение форм. Считает каждую только там, где она есть."""
    def __init__(s,k=.02): s.p=[]; s.k=k
    def add(s,f,lo,hi,k=None): s.p.append(Prim(f,lo,hi,s.k if k is None else k)); return s
    def ell(s,c,r,k=None,rot=None,fib=0,n=0,ax=0):
        c=v(*c); r=v(*r); R=None if rot is None else rotm(*rot)
        def f(X,Y,Z):
            x,y,z=X-c[0],Y-c[1],Z-c[2]
            if R is not None: x,y,z=(R[0,0]*x+R[1,0]*y+R[2,0]*z,R[0,1]*x+R[1,1]*y+R[2,1]*z,R[0,2]*x+R[1,2]*y+R[2,2]*z)
            q0=np.sqrt((x/r[0])**2+(y/r[1])**2+(z/r[2])**2); q1=np.sqrt((x/r[0]**2)**2+(y/r[1]**2)**2+(z/r[2]**2)**2)+1e-6
            d=q0*(q0-1)/q1
            if fib:
                t=np.arctan2(y,z) if ax==0 else np.arctan2(x,z)
                d=d-fib*np.cos(n*t)
            return d
        m=float(max(r)); return s.add(f,c-m,c+m,k)
    def cone(s,a,b,ra,rb,k=None,bulge=0,fib=0,n=0,flat=None):
        a=v(*a); b=v(*b); ba=b-a; L2=float(ba@ba); L=L2**.5; ax=ba/L
        u=np.cross(ax,v(0,0,1) if abs(ax[2])<.9 else v(0,1,0)); u/=np.linalg.norm(u); w=np.cross(ax,u)
        def f(X,Y,Z):
            x,y,z=X-a[0],Y-a[1],Z-a[2]; h=clamp((x*ba[0]+y*ba[1]+z*ba[2])/L2)
            x,y,z=x-h*ba[0],y-h*ba[1],z-h*ba[2]; q=x*x+y*y+z*z; sc=1.
            if flat is not None:
                nn=v(*flat[0]); nn=nn/np.linalg.norm(nn); cc=x*nn[0]+y*nn[1]+z*nn[2]; q=q+cc*cc*(1/flat[1]**2-1); sc=min(1.,flat[1])**.5
            r=ra+(rb-ra)*h+bulge*np.sin(np.pi*h)
            d=(np.sqrt(q)-r)*sc
            if fib: d=d-fib*np.cos(n*np.arctan2(x*u[0]+y*u[1]+z*u[2],x*w[0]+y*w[1]+z*w[2]))*np.sin(np.pi*clamp(h*.9+.05))
            return d
        m=max(ra,rb)+bulge; return s.add(f,np.minimum(a,b)-m,np.maximum(a,b)+m,k)
    def box(s,c,h,r=.004,k=None,rot=None):
        c=v(*c); h=v(*h); R=None if rot is None else rotm(*rot)
        return s.add(lambda X,Y,Z: boxd(X,Y,Z,c,h,r,R),c-np.linalg.norm(h),c+np.linalg.norm(h),k)
    def ev(s,X,Y,Z,far=.2):
        sh=np.broadcast_shapes(X.shape,Y.shape,Z.shape); out=np.full(sh,far,F); grid=X.ndim==3 and X.size==X.shape[0]
        for p in s.p:
            m=p.k+.045
            if grid:
                sl=[]
                for A,i in((X,0),(Y,1),(Z,2)):
                    q=A.ravel(); a=np.searchsorted(q,p.lo[i]-m); b=np.searchsorted(q,p.hi[i]+m); sl.append(slice(a,b))
                if any(t.stop<=t.start for t in sl): continue
                sl=tuple(sl); d=p.f(X[sl[0]],Y[:,sl[1]],Z[:,:,sl[2]]); out[sl]=smin(out[sl],d,p.k)
            else:
                i=(X>p.lo[0]-m)&(X<p.hi[0]+m)&(Y>p.lo[1]-m)&(Y<p.hi[1]+m)&(Z>p.lo[2]-m)&(Z<p.hi[2]+m)
                if i.any(): out[i]=smin(out[i],p.f(X[i],Y[i],Z[i]),p.k)
        return out
def rotm(x=0,y=0,z=0):
    x,y,z=np.radians([x,y,z]); cx,sx,cy,sy,cz,sz=np.cos(x),np.sin(x),np.cos(y),np.sin(y),np.cos(z),np.sin(z)
    return (np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])@np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])).astype(F)
def loc(X,Y,Z,c,R):
    x,y,z=X-c[0],Y-c[1],Z-c[2]
    if R is None: return x,y,z
    return R[0,0]*x+R[1,0]*y+R[2,0]*z,R[0,1]*x+R[1,1]*y+R[2,1]*z,R[0,2]*x+R[1,2]*y+R[2,2]*z
def boxd(X,Y,Z,c,h,r,R=None):
    x,y,z=loc(X,Y,Z,c,R); x=np.abs(x)-h[0]+r; y=np.abs(y)-h[1]+r; z=np.abs(z)-h[2]+r
    return np.sqrt(np.maximum(x,0)**2+np.maximum(y,0)**2+np.maximum(z,0)**2)+np.minimum(np.maximum(x,np.maximum(y,z)),0)-r
def cyl(X,Y,Z,c,axis,r,h,ch=.002):
    c=v(*c); a=v(*axis); a=a/np.linalg.norm(a); x,y,z=X-c[0],Y-c[1],Z-c[2]; t=x*a[0]+y*a[1]+z*a[2]
    return cham(np.sqrt(np.maximum(x*x+y*y+z*z-t*t,0))-r,np.abs(t)-h,ch)
def poly(P,U,V,r=0.):
    """Расстояние до многоугольника на плоскости, r — скругление углов."""
    P=np.array(P,F); d=None; s=None; n=len(P)
    for i in range(n):
        a=P[i]; b=P[i-1]; e=b-a; wu,wv=U-a[0],V-a[1]; t=clamp((wu*e[0]+wv*e[1])/(e@e+1e-12)); q=(wu-e[0]*t)**2+(wv-e[1]*t)**2
        d=q if d is None else np.minimum(d,q)
        c1=V>=a[1]; c2=V<b[1]; c3=e[0]*wv>e[1]*wu; f=(c1&c2&c3)|(~c1&~c2&~c3); s=f if s is None else s^f
    d=np.sqrt(d); return np.where(s,-d,d)-r
def nets(f,lo,hi,vox):
    """Сетка по полю (surface nets). f(X,Y,Z) -> расстояние."""
    lo=np.array(lo,F); n=np.ceil((np.array(hi)-lo)/vox).astype(int)+1
    X=(lo[0]+np.arange(n[0])*vox).astype(F)[:,None,None]; Y=(lo[1]+np.arange(n[1])*vox).astype(F)[None,:,None]; Z=(lo[2]+np.arange(n[2])*vox).astype(F)[None,None,:]
    D=np.broadcast_to(f(X,Y,Z),tuple(n)).astype(F).copy(); D[0]=D[-1]=1;D[:,0]=D[:,-1]=1;D[:,:,0]=D[:,:,-1]=1
    I=D<0; c=I[:-1,:-1,:-1].astype(np.uint8); cnt=np.zeros_like(c)
    for i in(0,1):
        for j in(0,1):
            for k in(0,1): cnt+=I[i:n[0]-1+i,j:n[1]-1+j,k:n[2]-1+k]
    act=(cnt>0)&(cnt<8); ci=np.argwhere(act); idx=np.full(act.shape,-1,np.int64); idx[act]=np.arange(len(ci))
    if not len(ci): return np.zeros((0,3),F),np.zeros((0,4),int)
    S=np.zeros((len(ci),3),np.float64); W=np.zeros(len(ci))
    C=[(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]; val={o:D[ci[:,0]+o[0],ci[:,1]+o[1],ci[:,2]+o[2]] for o in C}
    for a in C:
        for x in range(3):
            if a[x]==0:
                b=list(a); b[x]=1; b=tuple(b); m=(val[a]<0)!=(val[b]<0); t=np.where(m,val[a]/np.where(m,val[a]-val[b],1),0)
                q=np.array(a,float)[None]+t[:,None]*np.eye(3)[x]; S[m]+=q[m]; W[m]+=1
    V=(lo+(ci+S/W[:,None])*vox).astype(F); Q=[]
    for x in range(3):
        y,z=(x+1)%3,(x+2)%3; a=np.moveaxis(I,x,0); e=np.argwhere(I[tuple(slice(0,-1) if i==x else slice(1,-1) for i in range(3))]!=I[tuple(slice(1,None) if i==x else slice(1,-1) for i in range(3))])
        e=e+np.array([0 if i==x else 1 for i in range(3)]); u=np.zeros(3,int); w=np.zeros(3,int); u[y]=1; w[z]=1
        ins=I[e[:,0],e[:,1],e[:,2]]; g=lambda o:idx[tuple((e-o).T)]
        q=np.stack([g(u+w),g(w),g(0*u),g(u)],1); q[~ins]=q[~ins][:,::-1]; Q.append(q)
    return V,np.concatenate(Q)
