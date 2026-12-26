"""Общие части машин: ноги, руки, кисти, оружие."""
from mkit import *
def mid(a,b,t=.5): return np.array(a,float)*(1-t)+np.array(b,float)*t
def leg(M,tag,hip,knee,ankle,w,foot=(.16,.07,.09),hw=.0,claw=False,heavy=1.,acc=True,pre=''):
    """Нога L: бедро, голень, стопа. w — полуширина бедра; колено назад или вперёд понимает само."""
    hip,knee,ankle=[np.array(q,float) for q in(hip,knee,ankle)]; T=M.part('Thigh'+tag); S=M.part('Shin'+tag); Ft=M.part('Foot'+tag); s=w
    bend=-1. if knee[2]<(hip[2]+ankle[2])/2 else 1.      # −1: колено вперёд
    front=(0,0,-1)
    fr=Fr(hip,knee,front); L=fr.L
    T.joint(hip,(1,0,0),s*1.25,s*.95,bolts=8); T.beam(fr,[(L*.02,s*.42,s*.55),(L*.5,s*.40,s*.50),(L*1.0,s*.36,s*.42)],s*.15,DARK,.7)
    T.beam(fr,[(L*.10,s*.74,s*.34,s*.62),(L*.30,s*.92,s*.44,s*.66),(L*.72,s*.74,s*.34,s*.56),(L*.84,s*.55,s*.22,s*.50)],s*.26,PLATE)
    T.beam(fr,[(L*.16,s*.55,s*.26,-s*.72),(L*.40,s*.70,s*.34,-s*.74),(L*.74,s*.52,s*.24,-s*.62)],s*.2,PLATE2)
    T.side(fr,[(-s*.75,L*.20),(s*.35,L*.13),(s*.62,L*.34),(s*.40,L*.70),(-s*.30,L*.76),(-s*.72,L*.52)],-s*.70,-s*1.02,s*.1,PLATE); T.side(fr,[(-s*.75,L*.20),(s*.35,L*.13),(s*.62,L*.34),(s*.40,L*.70),(-s*.30,L*.76),(-s*.72,L*.52)],s*.70,s*1.02,s*.1,PLATE)
    if acc: T.box(fr,(s*1.02,L*.36,-s*.05),(s*.05,L*.11,s*.18),s*.03,ACC,0)
    T.piston(fr.g((0,L*.22,-s*.95)),fr.g((0,L*.93,-s*.55)),s*.17)
    T.joint(knee,(1,0,0),s*.72,s*.86,bolts=6)
    fs=Fr(knee,ankle,front); L=fs.L
    S.joint(knee,(1,0,0),s*.62,s*.60,bolts=0); S.beam(fs,[(0,s*.34,s*.40),(L*.5,s*.36,s*.42),(L,s*.28,s*.30)],s*.13,DARK,.7)
    S.beam(fs,[(L*.02,s*.50,s*.26,s*.62),(L*.10,s*.74,s*.36,s*.66),(L*.40,s*.78,s*.40,s*.62),(L*.86,s*.50,s*.26,s*.46)],s*.24,PLATE)
    S.beam(fs,[(-L*.10,s*.40,s*.16,s*.84),(L*.03,s*.56,s*.22,s*.92),(L*.17,s*.36,s*.14,s*.86)],s*.14,PLATE2 if acc else METAL,.5)
    S.beam(fs,[(L*.12,s*.52,s*.30,-s*.58),(L*.32,s*.66,s*.40,-s*.64),(L*.66,s*.46,s*.26,-s*.50)],s*.2,PLATE)
    for e in(-1,1): S.box(fs,(e*s*.76,L*.34,0),(s*.09,L*.17,s*.30),s*.06,PLATE2); S.piston(fs.g((e*s*.42,L*.55,-s*.50)),fs.g((e*s*.34,L*1.0,-s*.42)),s*.13)
    S.cable([fs.g((s*.5,L*.05,-s*.35)),fs.g((s*.62,L*.30,-s*.62)),fs.g((s*.40,L*.62,-s*.55)),fs.g((s*.30,L*.80,-s*.2))],s*.09,s*.02)
    Ft.joint(ankle,(1,0,0),s*.50,s*.52,bolts=5)
    toe,heel,fw=foot; h=ankle[1]; a=Fr((ankle[0],0,ankle[2]),None)
    if claw:
        Ft.beam(a,[(h*.25,s*.48,s*.6,s*.12),(h*.72,s*.40,s*.45,0),(h*1.05,s*.26,s*.30,0)],s*.15,PLATE)
        for ang,ln in((-24,toe),(0,toe*1.12),(24,toe),(180,heel)):
            r=np.radians(ang); d=np.array((np.sin(r),0,-np.cos(r))); b=np.array((ankle[0],h*.42,ankle[2]))+d*s*.35; m=np.array((ankle[0],h*.36,ankle[2]))+d*ln*.6; e=np.array((ankle[0],h*.0+s*.03,ankle[2]))+d*ln; q=Fr(b,m,(0,1,0)); Ft.beam(q,[(0,s*.22,s*.24),(q.L,s*.19,s*.20)],s*.08,PLATE2); Ft.joint(m,np.cross(d,(0,1,0)),s*.17,s*.17,bolts=0); q=Fr(m,e,(0,1,0)); Ft.beam(q,[(0,s*.17,s*.18),(q.L*.6,s*.12,s*.13),(q.L,s*.03,s*.03)],s*.05,METAL,0)
    else:
        Ft.side(a,[(-heel,0),(-heel,h*.42),(-heel*.55,h*.80),(s*.30,h*.92),(toe*.62,h*.46),(toe,h*.26),(toe,0)],-fw,fw,fw*.35,PLATE,.8); Ft.side(a,[(-heel*1.05,0),(-heel*1.05,h*.16),(toe*1.05,h*.16),(toe*1.05,0)],-fw*1.08,fw*1.08,fw*.12,DARK,0)
        for i in range(6): Ft.box(a,(0,0,-heel+(toe+heel)*(i+.5)/6),(fw*1.2,h*.045,(toe+heel)*.018),0,DARK,0,sub=True)
        Ft.box(a,(0,h*.62,toe*.32),(fw*.62,h*.10,toe*.20),h*.04,PLATE2,.5,rot=(-24,0,0)); Ft.box(a,(0,h*.27,toe*.86),(fw*.80,h*.15,toe*.10),h*.05,METAL,0)
        for e in(-1,1): Ft.piston((ankle[0]+e*fw*.62,h*.95,ankle[2]+s*.30),(ankle[0]+e*fw*.72,h*.42,ankle[2]+heel*.75),s*.10)
    for n in('Thigh','Shin','Foot'): M.mirror(n+tag,n+tag.replace('L','R'))
def arm(P,sh,el,wr,w,hand=True,pad=1.,acc=True,front=(0,0,-1),grip=None):
    """Рука целиком в одном узле: наплечник, плечо, локоть, предплечье, кисть."""
    sh,el,wr=[np.array(q,float) for q in(sh,el,wr)]; s=w; e=-1. if sh[0]<0 else 1.
    P.joint(sh,(1,0,0),s*1.05,s*.9,bolts=6); fr=Fr(sh,el,front); L=fr.L; o=np.sign(fr.R[0][0])*e   # куда смотрит наружу
    P.beam(fr,[(0,s*.50,s*.52),(L,s*.40,s*.42)],s*.16,DARK,.7); P.beam(fr,[(L*.34,s*.66,s*.60),(L*.55,s*.72,s*.66),(L*.82,s*.56,s*.54)],s*.22,PLATE); P.box(fr,(o*s*.70,L*.58,0),(s*.09,L*.13,s*.34),s*.05,PLATE2)
    P.joint(el,fr.R[0],s*.62,s*.66,bolts=6)
    if pad:
        q=Fr(sh+np.array((e*s*.55,s*.35,0))*pad,None).turn((0,0,0),0,0,0); m=pad
        P.face(q,[(-e*s*-1.05*m,s*.95*m),(-e*s*.75*m,s*1.15*m),(-e*s*1.35*m*1.0,s*.55*m),(-e*s*1.45*m,-s*.75*m),(-e*s*1.05*m,-s*1.05*m),(-e*s*.95*m,s*.10*m),(-e*s*.45*m,s*.62*m),(e*s*.95*m,s*.62*m)],-s*1.05*m,s*1.05*m,s*.22*m,PLATE)
        P.box(q,(-e*s*1.46*m,-s*.10*m,0),(s*.07*m,s*.42*m,s*.62*m),s*.05,PLATE2); P.box(q,(-e*s*.35*m,s*1.10*m,0),(s*.42*m,s*.07*m,s*.60*m),s*.04,ACC if acc else PLATE2,0,rot=(0,0,-e*-12))
    f2=Fr(el,wr,front if abs(np.dot((wr-el)/np.linalg.norm(wr-el),front))<.9 else (0,1,0)); L=f2.L; o=np.sign(f2.R[0][0])*e
    P.beam(f2,[(0,s*.36,s*.38),(L,s*.30,s*.30)],s*.12,DARK,.6); P.beam(f2,[(L*.10,s*.52,s*.50),(L*.28,s*.70,s*.66),(L*.70,s*.60,s*.54),(L*.90,s*.42,s*.40)],s*.24,PLATE); P.beam(f2,[(L*.18,s*.40,s*.13,s*.72),(L*.55,s*.44,s*.15,s*.70),(L*.74,s*.30,s*.10,s*.58)],s*.08,PLATE2); P.box(f2,(o*s*.72,L*.45,0),(s*.08,L*.17,s*.22),s*.04,METAL,.5)
    P.piston(fr.g((0,fr.L*.52,-s*.62)),f2.g((0,L*.22,-s*.62)),s*.13)
    if hand: fist(P,wr,f2,s*.62)
def fist(P,c,fr,s):
    """Сжатая механическая кисть."""
    L=fr.L; P.cyl(fr,(0,L,0),(0,1,0),s*.52,s*.25,col=METAL); P.box(fr,(0,L+s*.62,0),(s*.62,s*.52,s*.36),s*.16,PLATE2,.5)
    for i in range(4):
        x=(i-1.5)*s*.31; P.box(fr,(x,L+s*1.12,-s*.18),(s*.125,s*.26,s*.17),s*.05,METAL,0); P.box(fr,(x,L+s*1.22,-s*.52),(s*.12,s*.16,s*.24),s*.05,DARK,0); P.box(fr,(x,L+s*.96,-s*.68),(s*.115,s*.24,s*.12),s*.04,METAL,0)
    P.box(fr,(s*.62,L+s*.66,-s*.40),(s*.14,s*.36,s*.16),s*.05,METAL,0,rot=(25,0,0))
def gun(P,g,L,s,kind='rifle'):
    """Оружие вдоль −Z от рукояти g. L — длина вперёд, s — размер."""
    f=Fr(g,None); x=lambda t:t   # локальный z вперёд
    if kind=='rifle':
        P.side(f,[(-s*3.4,s*.35),(-s*3.4,-s*1.0),(-s*2.9,-s*1.05),(-s*1.0,-s*.05),(-s*.5,-s*.10),(s*3.6,-s*.10),(s*4.2,s*.25),(s*4.2,s*1.05),(s*3.2,s*1.25),(-s*1.2,s*1.25),(-s*2.2,s*.80)],-s*.42,s*.42,s*.16,PLATE)
        P.side(f,[(-s*.55,0),(s*.25,0),(-s*.05,-s*1.55),(-s*.75,-s*1.45)],-s*.27,s*.27,s*.1,DARK,0); P.side(f,[(s*1.25,0),(s*2.25,0),(s*2.55,-s*1.9),(s*1.65,-s*2.0)],-s*.25,s*.25,s*.07,METAL,.5); P.side(f,[(s*.25,-s*.1),(s*1.25,-s*.1),(s*1.2,-s*.62),(s*.35,-s*.62)],-s*.10,s*.10,s*.03,METAL,0); P.box(f,(0,-s*.33,s*.78),(s*.2,s*.18,s*.34),0,DARK,0,sub=True)
        P.beam(Fr(f.g((0,s*.55,s*4.0)),f.g((0,s*.55,L*.80)),(0,1,0)),[(0,s*.42,s*.42),(L*.8-s*4,s*.36,s*.36)],s*.18,PLATE2)
        for i in range(5): P.box(f,(0,s*.55,s*4.6+(L*.8-s*4.9)*i/4.6),(s*.6,s*.14,(L*.8-s*4)*.055),0,DARK,0,sub=True)
        P.lathe(f.g((0,s*.55,s*3)),f.g((0,s*.55,L)),[(0,s*.19),(.80,s*.19),(.80,s*.30),(.86,s*.30),(.86,s*.24),(.9,s*.24),(.9,s*.31),(1,s*.31)],METAL); P.cyl(f,(0,s*.55,L),(0,0,1),s*.13,s*.5,0,DARK,sub=True)
        P.box(f,(0,s*1.36,s*1.0),(s*.17,s*.12,s*2.4),s*.04,METAL,0)
        for i in range(12): P.box(f,(0,s*1.47,-s*1.2+i*s*.38),(s*.3,s*.05,s*.07),0,DARK,0,sub=True)
        P.beam(Fr(f.g((0,s*1.95,-s*.3)),f.g((0,s*1.95,s*2.1)),(0,1,0)),[(0,s*.34,s*.34),(s*.7,s*.27,s*.27),(s*1.8,s*.27,s*.27),(s*2.4,s*.38,s*.38)],s*.14,DARK,0); P.cyl(f,(0,s*1.95,s*2.12),(0,0,1),s*.24,s*.05,0,GLOW); P.box(f,(0,s*1.55,s*.9),(s*.16,s*.18,s*.4),s*.04,METAL,0)
        P.box(f,(-s*.45,s*.62,s*1.6),(s*.05,s*.20,s*.9),0,METAL,0); P.box(f,(s*.45,s*.62,s*1.6),(s*.05,s*.20,s*.9),0,METAL,0)
    if kind=='launcher':
        P.lathe(f.g((s*0,s*.95,-s*3.6)),f.g((0,s*.95,L)),[(0,s*.95),(.05,s*1.05),(.10,s*.80),(.30,s*.80),(.30,s*.95),(.46,s*.95),(.46,s*.82),(.84,s*.82),(.86,s*1.05),(.97,s*1.10),(1,s*1.0)],PLATE); P.cyl(f,(0,s*.95,L),(0,0,1),s*.72,s*1.2,0,DARK,sub=True); P.cyl(f,(0,s*.95,-s*3.6),(0,0,1),s*.66,s*.8,0,DARK,sub=True)
        P.lathe(f.g((0,s*.95,L-s*1.4)),f.g((0,s*.95,L-s*.2)),[(0,s*.55),(.5,s*.5),(1,s*.06)],ACC)
        P.side(f,[(-s*.6,s*.1),(s*.2,s*.1),(-s*.1,-s*1.3),(-s*.75,-s*1.2)],-s*.28,s*.28,s*.1,DARK,0); P.side(f,[(s*2.6,s*.1),(s*3.2,s*.1),(s*3.1,-s*.95),(s*2.7,-s*.95)],-s*.25,s*.25,s*.08,DARK,0); P.side(f,[(-s*1.6,s*.35),(-s*1.3,-s*.1),(s*3.4,-s*.1),(s*3.8,s*.35)],-s*.5,s*.5,s*.14,PLATE2)
        P.box(f,(s*.75,s*1.75,s*1.2),(s*.34,s*.42,s*.75),s*.12,METAL,.6); P.cyl(f,(s*.75,s*1.80,s*2.0),(0,0,1),s*.22,s*.05,0,GLOW); P.box(f,(s*.45,s*1.5,s*1.2),(s*.2,s*.2,s*.3),s*.05,DARK,0)
        for t in(-1.6,2.1): P.lathe(f.g((0,s*.95,s*t-s*.2)),f.g((0,s*.95,s*t+s*.2)),[(0,s*1.08),(1,s*1.08)],METAL)
    if kind=='minigun':
        n=6
        for i in range(n): t=np.pi*2*i/n; c=(np.cos(t)*s*.48,s*.45+np.sin(t)*s*.48); P.rod(f.g((c[0],c[1],s*2.4)),f.g((c[0],c[1],L)),s*.17,METAL); P.cyl(f,(c[0],c[1],L),(0,0,1),s*.10,s*.4,0,DARK,sub=True)
        for z in(s*3.2,L*.62,L-s*.75): P.cyl(f,(0,s*.45,z),(0,0,1),s*.74,s*.17,col=PLATE2 if z>s*4 else METAL)
        P.lathe(f.g((0,s*.45,-s*2.3)),f.g((0,s*.45,s*2.9)),[(0,s*.6),(.05,s*.85),(.30,s*.95),(.32,s*.80),(.36,s*.80),(.38,s*1.0),(.82,s*1.0),(.88,s*.78),(1,s*.78)],PLATE,.7); P.side(f,[(-s*1.7,s*1.1),(-s*1.5,s*1.65),(s*1.4,s*1.65),(s*1.9,s*1.1)],-s*.55,s*.55,s*.16,PLATE)
        P.side(f,[(-s*1.4,s*1.6),(-s*1.1,s*2.15),(s*.9,s*2.15),(s*1.2,s*1.6)],-s*.18,s*.18,s*.08,DARK,0); P.box(f,(0,s*1.85,-s*.1),(s*.3,s*.14,s*.7),0,DARK,0,sub=True); P.box(f,(0,-s*1.15,-s*.2),(s*.62,s*.75,s*.95),s*.2,PLATE); P.box(f,(0,-s*.35,s*.3),(s*.35,s*.35,s*.7),s*.1,METAL,0); P.box(f,(0,s*2.2,s*1.0),(s*.12,s*.08,s*.16),0,GLOW)
