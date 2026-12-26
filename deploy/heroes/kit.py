"""Детали брони и сборка бойца."""
import time
from sdf import *
import body
# Краска: (плита/металл/ткань, вставка, свет). Ткань 0, металл .5, плита 1.
SUIT=(0.,0,0); METAL=(.5,0,0); PLATE=(1.,0,0); TRIM=(1.,1.,0); GLOW=(.5,0,1.); GLASS=(.25,0,0)
class Hero:
    def __init__(s,**b): s.form=body.make(smooth=True,**{**b,'fib':0}); s.suit=body.make(**b); s.parts=[]
    def part(s,f,lo,hi,bone,col=PLATE,paint=(),vox=.0026,mid=False,tris=None,name=''):
        """f — поле, bone — кость или {кость: доля}, paint — [(поле_области, краска)], mid — деталь на оси, зеркалить не нужно."""
        s.parts.append(dict(f=f,lo=lo,hi=hi,bone=bone,col=col,paint=paint,vox=vox,mid=mid,tris=tris,name=name))
def limb(ax,c0,c1):
    """Развёртка вокруг руки или ноги: u — дуга в метрах, v — вдоль. c0,c1 — ось (две другие координаты) в начале и конце."""
    def g(X,Y,Z):
        if ax=='y': t=(Y-c0[0])/(c1[0]-c0[0]); cx=c0[1]+(c1[1]-c0[1])*t; cz=c0[2]+(c1[2]-c0[2])*t; return np.arctan2(X-cx,Z-cz)*.07,Y
        t=(X-c0[0])/(c1[0]-c0[0]); cy=c0[1]+(c1[1]-c0[1])*t; cz=c0[2]+(c1[2]-c0[2])*t; return np.arctan2(Z-cz,Y-cy)*.055,X
    return g
FRONT=lambda X,Y,Z:(X,Y)
SIDE=lambda X,Y,Z:(Z,Y)
TOP=lambda X,Y,Z:(X,Z)
THIGH=limb('y',(.85,.111,.0),(.52,.111,.022)); SHIN=limb('y',(.48,.111,.012),(.12,.111,-.01)); UARM=limb('x',(.19,1.352,-.05),(.455,1.348,-.052)); FARM=limb('x',(.455,1.347,-.052),(.767,1.347,-.041))
def inset(P,k):
    """Углы плиты, сдвинутые внутрь на k: сюда встают заклёпки."""
    P=np.array(P,float); n=len(P); A=sum(P[i-1][0]*P[i][1]-P[i][0]*P[i-1][1] for i in range(n)); o=[]
    for i in range(n):
        a=P[i]-P[i-1]; b=P[(i+1)%n]-P[i]; a/=np.linalg.norm(a)+1e-9; b/=np.linalg.norm(b)+1e-9; m=np.array([-(a+b)[1],(a+b)[0]])*(1 if A>0 else -1); L=np.linalg.norm(m)
        if L>.5: o.append(P[i]+m/L*k*min(2./L,1.7))
    return o
def plate(form,P,uv,t=.016,r=.004,bev=.0032,inner=-.012,clip=None,layers=(),grooves=(),cuts=(),crown=0,sym=False,rivets=None):
    """Плита по форме тела. layers: [(многоугольник или отступ, добавка толщины)], grooves: [(многоугольник или отступ, ширина, глубина)], cuts: многоугольники-отверстия."""
    def reg(Q,u,w,base):
        if isinstance(Q,(int,float)): return base+Q
        return poly(Q,u,w,r*.6)
    Pa=np.array(P,float); ext=np.ptp(Pa,axis=0)
    if rivets is None: rivets=.0165 if ext.min()>.085 else 0
    R=[q for q in inset(P,rivets) if not sym or q[0]>.012] if rivets else []
    def f(X,Y,Z):
        B=form.ev(X,Y,Z,.1); u,w=uv(np.abs(X) if sym else X,Y,Z); p=poly(P,u,w,r)
        if clip is not None: p=np.maximum(p,clip(X,Y,Z))
        tt=t+(crown*ss(0,-.05,p) if crown else 0); d=cham(B-tt,p,bev)
        for L in layers: q=np.maximum(reg(L[0],u,w,p),p+.001); d=np.minimum(d,cham(B-tt-L[1],q,bev*.6 if L[1]>0 else 0))
        for g in grooves: q=np.abs(reg(g[0],u,w,p))-g[1]*.5; d=np.maximum(d,-np.maximum(q,-(B-tt+g[2])))
        for c in cuts: d=np.maximum(d,-cham(-(B-tt+.007),reg(c,u,w,p),-.0) if False else -np.maximum(reg(c,u,w,p),-(B-tt+.007)))
        for q in R:   # головка заклёпки в лунке
            c=np.sqrt((u-q[0])**2+(w-q[1])**2); d=np.maximum(d,-np.maximum(np.abs(c-.0048)-.0011,-(B-tt+.0022))); d=np.minimum(d,cham(B-tt-.0014,c-.0036,.001))
        return np.maximum(d,-(B-inner))
    return f
def region(P,uv,r=.002,sym=False,clip=None):
    def f(X,Y,Z):
        u,w=uv(np.abs(X) if sym else X,Y,Z); q=poly(P,u,w,r); return q if clip is None else np.maximum(q,clip(X,Y,Z))
    return f
fr=lambda X,Y,Z:-Z+.0; bk=lambda X,Y,Z:Z+.0; ou=lambda X,Y,Z:-X+.08
def tube(pts,r,rib=0.,n=9):
    """Шланг по точкам: сглаженная ломаная, с кольцами."""
    P=[v(*p) for p in pts]; P=[2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]; C=[]
    for i in range(1,len(P)-2):
        for t in np.linspace(0,1,n,endpoint=False): C.append(.5*((2*P[i])+(-P[i-1]+P[i+1])*t+(2*P[i-1]-5*P[i]+4*P[i+1]-P[i+2])*t*t+(-P[i-1]+3*P[i]-3*P[i+1]+P[i+2])*t**3))
    C.append(P[-2]); S=Shape(.0012)
    for i in range(len(C)-1): S.cone(C[i],C[i+1],r,r); S.p[-1].lo-=.0; 
    if rib:
        for i in range(0,len(C)-1):
            m=(C[i]+C[i+1])/2; a=C[i+1]-C[i]; S.add(lambda X,Y,Z,m=m,a=a:cyl(X,Y,Z,m,a,r+rib,.0022,.0008),m-r-rib-.002,m+r+rib+.002)
    return S,np.min(C,0)-r-rib-.006,np.max(C,0)+r+rib+.006
def smooth_id(bones):
    return bones if isinstance(bones,dict) else {bones:1.}
HS=1.10  # шлем чуть крупнее и ниже, чем голова прежнего робота
def build(h):
    """-> список (вершины, грани, краска, веса) уже с правой стороной."""
    out=[]; t0=time.time()
    fs=[p for p in h.parts]
    V,Q=nets(lambda X,Y,Z:h.suit.ev(X,Y,Z),(-.012,.08,-.19),(.80,1.64,.17),.0036)
    # прячем костюм под плитами: эти грани никто не увидит
    hid=np.zeros(len(V),bool)
    for p in fs:
        i=np.all((V>np.array(p['lo'])-.005)&(V<np.array(p['hi'])+.005),1)
        if i.any(): q=V[i]; hid[np.flatnonzero(i)]|=np.broadcast_to(p['f'](q[:,0],q[:,1],q[:,2]),(len(q),))<-.0045
    W=body.weights(V); out.append(('suit',V,Q[~hid[Q].all(1)],np.tile(np.array(SUIT,F),(len(V),1)),W,False,None))
    for n,p in enumerate(fs):
        V,Q=nets(p['f'],p['lo'],p['hi'],p['vox'])
        if not len(V): print('ПУСТО',n,p['name']); continue
        C=np.tile(np.array(p['col'],F),(len(V),1)); V0=V
        for g,c in p['paint']: a=clamp(.5-np.broadcast_to(g(V[:,0],V[:,1],V[:,2]),(len(V),))/(p['vox']*1.3))[:,None].astype(F); C=C*(1-a)+np.array(c,F)*a
        if p['lo'][1]>=1.42 and not callable(p['bone']) and any(k.startswith('head') for k in p['bone']): V=np.stack([V[:,0]*HS,1.468+(V[:,1]-1.553)*HS,V[:,2]*HS],1)
        W=body.weights(V) if isinstance(p['bone'],str) and p['bone']=='suit' else p['bone'](V0) if callable(p['bone']) else {k:np.full(len(V),w,F) for k,w in smooth_id(p['bone']).items()}
        out.append((p['name'] or 'p%d'%n,V,Q,C,W,p['mid'],p['tris']))
    print('лепка %.0f с, деталей %d, вершин %d'%(time.time()-t0,len(out),sum(len(o[1]) for o in out)),flush=True); return out
