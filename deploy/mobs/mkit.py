"""Лепка боевых машин. Точки в метрах модели на сцене, вперёд −Z, L — отрицательный X.
Каждый узел собирается из простых форм; швы, болты и решётки ложатся сами по развёртке граней."""
import json,pickle,sys,time
from sdf import *
RIG=json.load(open('rig.json'))
#        плита/металл, вставка, темнота
PLATE=(1.,0.,0.); PLATE2=(1.,0.,.5); METAL=(.5,0.,0.); DARK=(0.,0.,0.); ACC=(1.,1.,0.); CHROME=(.5,1.,0.); GLOW='glow'
class Fr:
    """Своя система координат: y вдоль a→b, z — вперёд."""
    def __init__(s,a,b=None,front=(0,0,-1)):
        s.o=np.array(a,float); y=np.array(b,float)-s.o if b is not None else np.array((0,1.,0)); s.L=float(np.linalg.norm(y)); y/=s.L
        z=np.array(front,float); z-=y*(z@y)
        if np.linalg.norm(z)<1e-3: z=np.array((0,1.,0)); z-=y*(z@y)
        z/=np.linalg.norm(z); s.R=np.stack([np.cross(y,z),y,z],0)
    def l(s,X,Y,Z):
        x,y,z=X-F(s.o[0]),Y-F(s.o[1]),Z-F(s.o[2]); r=[]
        for q in s.R.astype(F):
            t=0.
            for c,w in zip(q,(x,y,z)):
                if abs(c)>1e-5: t=t+c*w
            r.append(t)
        return r
    def g(s,p): return s.o+np.array(p,float)@s.R
    def turn(s,p,rx=0,ry=0,rz=0):
        f=Fr.__new__(Fr); f.o=s.g(p); f.L=1; f.R=np.array(rotm(rx,ry,rz),float).T@s.R; return f
W=Fr((0,0,0),front=(0,0,1))
def cbox(x,y,z,h,c):
    a,b,d=np.abs(x)-h[0],np.abs(y)-h[1],np.abs(z)-h[2]; m=np.maximum(np.maximum(a,b),d)
    if c: m=np.maximum(m,np.maximum(np.maximum(a+b,b+d),a+d)*.7071+c*.7071)
    return m
def tile(seed,big=46,small=13,n=1024,plain=.45):
    """Рисунок листов брони: высота (в вокселях), тон, болты. Пиксель — полвокселя, рисунок повторяется."""
    r=np.random.RandomState(seed); H=np.zeros((n,n),F); T=np.zeros((n,n),F); M=np.zeros((n,n),F); todo=[(0,0,n,n)]
    while todo:
        x,y,w,h=todo.pop(); a,b=w/2,h/2
        if a>big or b>big or (min(a,b)>small*2 and max(a,b)>small*2.6 and r.rand()<.5):
            q=r.uniform(.33,.67)
            if a>b: k=int(w*q); todo+=[(x,y,k,h),(x+k,y,w-k,h)]
            else: k=int(h*q); todo+=[(x,y,w,k),(x,y+k,w,h-k)]
            continue
        u,v_=np.meshgrid(np.arange(w)+.5,np.arange(h)+.5,indexing='ij'); u/=2; v_/=2
        c=r.choice([0,0,2.5,4]); eu=np.minimum(u,a-u); ev=np.minimum(v_,b-v_); e=np.minimum(np.minimum(eu,ev),(eu+ev-c)*.7071) if r.rand()<.5 else np.minimum(eu,ev)
        z=np.zeros_like(e); t=np.full_like(e,r.uniform(.25,.75)); m=np.zeros_like(e); k=r.rand()
        if k>plain:
            if k<plain+.18: z+=1.1*clamp((e-2.6)/1.0)
            elif k<plain+.36: z-=1.5*clamp((e-2.8)/.9)
            elif k<plain+.45 and min(a,b)>9:
                ins=clamp((e-3.4)/.7); L=v_ if a>b else u; z-=ins*(1.1+1.7*((L%5.)<2.4)); m+=ins*.8
            elif min(a,b)>12:
                q=np.sqrt((u-a/2)**2+(v_-b/2)**2); R=min(a,b)*.27; z-=1.5*(np.abs(q-R)<.9); z+=.8*(q<R-1.6)
        if min(a,b)>8 and r.rand()<.6:
            for i,j in((3.6,3.6),(a-3.6,3.6),(3.6,b-3.6),(a-3.6,b-3.6)):
                q=np.sqrt((u-i)**2+(v_-j)**2); z=np.where(q<1.5,z+.9,np.where(q<2.4,z-.7,z)); m=np.where(q<1.5,1,m)
        z=np.where(e<.85,-1.7,z); H[x:x+w,y:y+h]=z; T[x:x+w,y:y+h]=t; M[x:x+w,y:y+h]=clamp(m)
    return H,T,M
class Part:
    def __init__(s,mob,node,k=0.): s.m=mob; s.node=node; s.p=[]; s.c=[]; s.gl=[]; s.k=k; s.vox=mob.vox; s.tris=None
    def add(s,fr,f,lo,hi,col=PLATE,det=1.,k=None,sub=False):
        P=np.array([fr.g((x,y,z)) for x in(lo[0],hi[0]) for y in(lo[1],hi[1]) for z in(lo[2],hi[2])]); q=dict(fr=fr,f=f,lo=P.min(0),hi=P.max(0),col=col,det=det,k=s.k if k is None else k)
        (s.c if sub else s.gl if col==GLOW else s.p).append(q); return s
    # --- формы. st — строки (y, полуширина x, полуглубина z, сдвиг z, сдвиг x)
    def beam(s,fr,st,ch,col=PLATE,det=1.,**o):
        A=np.array([list(r)+[0]*(5-len(r)) for r in st],F); y0,y1=A[0,0],A[-1,0]
        def f(x,y,z):
            i=lambda n:np.interp(y,A[:,0],A[:,n]).astype(F); a=np.abs(x-i(4))-i(1); b=np.abs(z-i(3))-i(2); c=np.maximum(y0-y,y-y1)
            return np.maximum(np.maximum(np.maximum(a,b),(a+b+ch)*.7071),np.maximum(c,np.maximum(a+c,b+c)*.7071+ch*.35))
        w=(np.abs(A[:,4])+A[:,1]).max(); return s.add(fr,f,(-w,y0,(A[:,3]-A[:,2]).min()),(w,y1,(A[:,3]+A[:,2]).max()),col,det,**o)
    def box(s,fr,c,h,ch=None,col=PLATE,det=1.,rot=None,**o):
        if rot: fr=fr.turn(c,*rot); c=(0,0,0)
        ch=min(h)*.35 if ch is None else ch; return s.add(fr,lambda x,y,z:cbox(x-F(c[0]),y-F(c[1]),z-F(c[2]),h,ch),np.subtract(c,h),np.add(c,h),col,det,**o)
    def side(s,fr,P,x0,x1,ch=.004,col=PLATE,det=1.,taper=None,**o):
        """Профиль сбоку (z,y), вытянутый по x от x0 до x1. taper — на сколько сужается к x1."""
        P=np.array(P,F); m=(x0+x1)/2; h=abs(x1-x0)/2
        def f(x,y,z):
            d=poly(P,z,y); e=np.abs(x-m)-h
            if taper: d=d+taper*clamp((x-x0)/(x1-x0))
            return cham(d,e,ch)
        return s.add(fr,f,(min(x0,x1),P[:,1].min(),P[:,0].min()),(max(x0,x1),P[:,1].max(),P[:,0].max()),col,det,**o)
    def face(s,fr,P,z0,z1,ch=.004,col=PLATE,det=1.,taper=None,sym=False,**o):
        """Профиль спереди (x,y), вытянутый по z. sym — зеркально по x."""
        P=np.array(P,F); m=(z0+z1)/2; h=abs(z1-z0)/2
        def f(x,y,z):
            d=poly(P,np.abs(x) if sym else x,y); e=np.abs(z-m)-h
            if taper: d=d+taper*clamp((z-z0)/(z1-z0))
            return cham(d,e,ch)
        a=P[:,0].max() if sym else 0; return s.add(fr,f,(-a if sym else P[:,0].min(),P[:,1].min(),min(z0,z1)),(P[:,0].max(),P[:,1].max(),max(z0,z1)),col,det,**o)
    def cyl(s,fr,c,axis,r,h,ch=None,col=METAL,det=0.,**o):
        c=np.array(c,float); a=np.array(axis,float); a/=np.linalg.norm(a); e=np.sqrt(np.maximum(1-a*a,0))*r+np.abs(a)*h; ch=min(r,h)*.22 if ch is None else ch
        return s.add(fr,lambda x,y,z:cyl(x,y,z,c,a,r,h,ch),c-e,c+e,col,det,**o)
    def lathe(s,a,b,prof,col=METAL,det=0.,**o):
        """Точёная деталь: prof — [(доля пути, радиус)], ступени задавай парами с одной долей."""
        fr=Fr(a,b,(0,1,0) if abs(np.subtract(b,a)[1])<abs(np.subtract(b,a)).max()*.9 else (0,0,-1)); t=np.array([q[0] for q in prof],float)*fr.L; t+=np.arange(len(t))*1e-6; r=np.array([q[1] for q in prof],float); m=r.max()
        def f(x,y,z):
            d=(np.sqrt(x*x+z*z)-np.interp(y,t,r).astype(F))*.85; return np.maximum(d,np.maximum(t[0]-y,y-t[-1]))
        return s.add(fr,f,(-m,t[0],-m),(m,t[-1],m),col,det,**o)
    def rod(s,a,b,r,col=METAL,**o): return s.lathe(a,b,[(0,r),(1,r)],col,**o)
    def piston(s,a,b,r):
        """Гидроцилиндр: гильза, шток и проушины."""
        a=np.array(a,float); b=np.array(b,float); s.lathe(a,a+(b-a)*.62,[(0,r*.8),(.08,r),(.86,r),(.86,r*1.18),(1,r*1.18)],DARK); s.lathe(a,b,[(0,r*.55),(1,r*.55)],CHROME); d=(b-a)/np.linalg.norm(b-a); n=np.cross(d,(0,1,0) if abs(d[1])<.8 else (1,0,0)); n/=np.linalg.norm(n)
        for q in(a,b): s.cyl(W,q,n,r*1.15,r*.8,col=METAL)
        return s
    def cable(s,pts,r,rib=0,col=DARK):
        P=[np.array(p,float) for p in pts]; P=[2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]; C=[]
        for i in range(1,len(P)-2):
            for t in np.linspace(0,1,6,endpoint=False): C.append(.5*((2*P[i])+(-P[i-1]+P[i+1])*t+(2*P[i-1]-5*P[i]+4*P[i+1]-P[i+2])*t*t+(-P[i-1]+3*P[i]-3*P[i+1]+P[i+2])*t**3))
        C.append(P[-2]); C=np.array(C,F)
        def f(X,Y,Z):
            D=None; A0=None; L=0.
            for a,b in zip(C[:-1],C[1:]):
                ba=b-a; l2=float(ba@ba); h=clamp(((X-a[0])*ba[0]+(Y-a[1])*ba[1]+(Z-a[2])*ba[2])/l2); q=(X-a[0]-h*ba[0])**2+(Y-a[1]-h*ba[1])**2+(Z-a[2]-h*ba[2])**2
                if rib: al=L+h*l2**.5; A0=al if D is None else np.where(q<D,al,A0)
                D=q if D is None else np.minimum(D,q); L+=l2**.5
            return np.sqrt(D)-r-(rib*(np.abs(A0%(r*1.1)-r*.55)<r*.3) if rib else 0)
        return s.add(W,f,C.min(0)-r-rib,C.max(0)+r+rib,col,0.)
    def joint(s,c,axis,r,h,col=METAL,cap=PLATE,bolts=6,**o):
        """Шарнир: барабан, крышки со ступенькой и болтами по кругу."""
        c=np.array(c,float); a=np.array(axis,float); a/=np.linalg.norm(a); s.cyl(W,c,a,r*.86,h,col=DARK,**o); s.cyl(W,c,a,r,h*.62,col=col,**o); fr=Fr(c,c+a)
        for e in(-1,1):
            s.cyl(fr,(0,e*h*.95,0),(0,1,0),r*.72,h*.14,col=cap); s.cyl(fr,(0,e*h*1.05,0),(0,1,0),r*.30,h*.16,col=METAL)
            for i in range(bolts): t=np.pi*2*(i+.5)/bolts; s.cyl(fr,(np.cos(t)*r*.52,e*h*1.09,np.sin(t)*r*.52),(0,1,0),r*.085,h*.05,col=METAL)
        return s
    def eye(s,fr,c,r,deep=.4,axis=(0,0,1)):
        """Объектив: оправа, тёмное кольцо и утопленное светящееся стекло."""
        c=np.array(c,float); a=np.array(axis,float); a/=np.linalg.norm(a); s.cyl(fr,c,a,r*1.45,r*.9,col=METAL); s.cyl(fr,c+a*r*.75,a,r*1.05,r*.6,col=DARK,ch=0,sub=True); s.cyl(fr,c+a*r*(.9-deep*1.5),a,r*.62,r*.30,col=GLOW); return s
    def slit(s,fr,c,h,rot=None,t=None):
        """Узкая светящаяся щель в тёмной оправе."""
        fr=fr.turn(c,*(rot or (0,0,0))); t=t or h[1]; s.box(fr,(0,0,0),(h[0]+t*1.1,h[1]+t*1.1,h[2]),t*.6,DARK,0); s.box(fr,(0,0,h[2]*.75),(h[0],h[1],h[2]*.6),0,DARK,0,sub=True); s.box(fr,(0,0,h[2]*.32),(h[0]*.96,h[1]*.62,h[2]*.22),0,GLOW,0); return s
    # --- сетка
    def grid(s,prims,cuts,det=True):
        v=s.vox; lo=np.min([p['lo'] for p in prims],0)-v*5; hi=np.max([p['hi'] for p in prims],0)+v*5; n=np.ceil((hi-lo)/v).astype(int)+1
        A=[(lo[i]+np.arange(n[i])*v).astype(F) for i in range(3)]; D=np.full(tuple(n),9.,F); I=np.zeros(tuple(n),np.uint8)
        def sl(q,m): return tuple(slice(max(int((q['lo'][i]-m-lo[i])/v),0),int((q['hi'][i]+m-lo[i])/v)+2) for i in range(3))
        def at(k): return A[0][k[0]][:,None,None],A[1][k[1]][None,:,None],A[2][k[2]][None,None,:]
        for j,q in enumerate(prims):
            k=sl(q,v*4+q['k']); X=at(k); d=np.broadcast_to(q['f'](*q['fr'].l(*X)),D[k].shape); c=D[k]; I[k]=np.where(d<c,j,I[k]); D[k]=smin(c,d.astype(F),q['k'])
        for q in cuts:
            k=sl(q,v*3); d=np.broadcast_to(q['f'](*q['fr'].l(*at(k))),D[k].shape); m=-d; w=m>D[k]; I[k]=np.where(w&(m>-v*1.5),255,I[k]); D[k]=np.maximum(D[k],m)
        T=np.full(D.shape,.5,F); M=np.zeros(D.shape,F)
        if det:
            b=np.argwhere(np.abs(D)<v*3.2); b=b[np.all((b>0)&(b<n-1),1)]; i,j,k=b.T
            G=np.stack([D[i+1,j,k]-D[i-1,j,k],D[i,j+1,k]-D[i,j-1,k],D[i,j,k+1]-D[i,j,k-1]],1); own=I[i,j,k]; P=np.stack([A[0][i],A[1][j],A[2][k]],1); dh=np.zeros(len(b),F)
            for t,q in enumerate(prims):
                if not q['det']: continue
                w=np.flatnonzero(own==t)
                if not len(w): continue
                R=q['fr'].R.astype(F); L=(P[w]-q['fr'].o.astype(F))@R.T; g=np.abs(G[w]@R.T); ax=g.argmax(1); H,TT,MM=s.m.tiles[(t+len(s.node))%len(s.m.tiles)]; N=H.shape[0]
                U=np.where(ax==0,L[:,2],L[:,0]); V=np.where(ax==1,L[:,2],L[:,1]); off=(t*61+ax*227)%N
                # от середины детали: швы ложатся ровно
                a=(np.floor(U/v*2).astype(int)+off)%N; c=(np.floor(V/v*2).astype(int)+off*2)%N
                near=np.take_along_axis(g,ax[:,None],1)[:,0]/(np.linalg.norm(g,axis=1)+1e-9); s_=clamp((near-.72)/.12)
                dh[w]=H[a,c]*v*q['det']*s_; T[i[w],j[w],k[w]]=TT[a,c]; M[i[w],j[w],k[w]]=MM[a,c]*(s_>.5)
            D[i,j,k]-=dh
        return D,I,T,M,lo,A
    def mesh(s,prims,cuts,det=True):
        D,I,T,M,lo,A=s.grid(prims,cuts,det); V,Q=netsD(D,lo,s.vox)
        if not len(V): return None
        c=np.clip(np.round((V-lo.astype(F))/s.vox).astype(int),0,np.array(D.shape)-1); i=I[c[:,0],c[:,1],c[:,2]]; C=np.array([p['col'] if p['col']!=GLOW else (0,0,0) for p in prims]+[(0,0,0)]*(256-len(prims)),F)[i]
        m=M[c[:,0],c[:,1],c[:,2]][:,None]; C=C*(1-m)+np.array(METAL,F)*m; return V,Q,np.concatenate([C,T[c[:,0],c[:,1],c[:,2]][:,None]],1)
def netsD(D,lo,vox):
    D=D.copy(); D[0]=D[-1]=1;D[:,0]=D[:,-1]=1;D[:,:,0]=D[:,:,-1]=1; n=D.shape
    I=D<0; c=I[:-1,:-1,:-1].astype(np.uint8); cnt=np.zeros_like(c); C=[(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]
    for i,j,k in C: cnt+=I[i:n[0]-1+i,j:n[1]-1+j,k:n[2]-1+k]
    act=(cnt>0)&(cnt<8); ci=np.argwhere(act); idx=np.full(act.shape,-1,np.int32); idx[act]=np.arange(len(ci)); S=np.zeros((len(ci),3)); Wt=np.zeros(len(ci)); val={o:D[ci[:,0]+o[0],ci[:,1]+o[1],ci[:,2]+o[2]] for o in C}
    for a in C:
        for x in range(3):
            if a[x]==0:
                b=list(a); b[x]=1; b=tuple(b); m=(val[a]<0)!=(val[b]<0); t=np.where(m,val[a]/np.where(m,val[a]-val[b],1),0); q=np.array(a,float)[None]+t[:,None]*np.eye(3)[x]; S[m]+=q[m]; Wt[m]+=1
    V=(lo+(ci+S/np.maximum(Wt,1)[:,None])*vox).astype(F); Q=[]
    for x in range(3):
        y,z=(x+1)%3,(x+2)%3; e=np.argwhere(I[tuple(slice(0,-1) if i==x else slice(1,-1) for i in range(3))]!=I[tuple(slice(1,None) if i==x else slice(1,-1) for i in range(3))])+np.array([0 if i==x else 1 for i in range(3)]); u=np.zeros(3,int); w=np.zeros(3,int); u[y]=1; w[z]=1
        ins=I[e[:,0],e[:,1],e[:,2]]; g=lambda o:idx[tuple((e-o).T)]; q=np.stack([g(u+w),g(w),g(0*u),g(u)],1); q[~ins]=q[~ins][:,::-1]; Q.append(q)
    return V,np.concatenate(Q)
class Mob:
    def __init__(s,name,vox,seed=1,big=46,small=13,plain=.45,scale=None): s.name=name; s.vox=vox; s.parts=[]; s.mir={}; s.tiles=[tile(seed*10+i,big,small,plain=plain) for i in range(3)]; s.at={q['name']:None for q in RIG[name]['nodes']} if name in RIG else {}
    def part(s,node,k=0.): p=Part(s,node,k); s.parts.append(p); return p
    def mirror(s,a,b): s.mir.setdefault(a,[]).append((b,True))
    def same(s,a,b): s.mir.setdefault(a,[]).append((b,False))
    def save(s):
        out=[]; t0=time.time()
        for p in s.parts:
            a=p.mesh(p.p,p.c); z=p.mesh(p.p,p.c,False)[:2]; g=p.mesh(p.gl,[],False) if p.gl else None; out.append(dict(node=p.node,main=a,low=z,glow=g,tris=p.tris)); print('%s %s: %d'%(s.name,p.node,len(a[0])),flush=True)
        pickle.dump(dict(parts=out,mir=s.mir,vox=s.vox),open('out/%s.pkl'%s.name,'wb'),4); print('ЛЕПКА %s %.0f с'%(s.name,time.time()-t0),flush=True)
