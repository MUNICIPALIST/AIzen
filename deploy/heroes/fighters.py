"""Шесть бойцов. Общие части с настройками и свой шлем, грудь и плечи у каждого."""
from kit import *
import sys
from body import WR,EL
R4=lambda x0,y0,x1,y1:[(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
def sh(k=.012): return Shape(k)
def solid(S,*cut):
    def f(X,Y,Z):
        d=S.ev(X,Y,Z)
        for c in cut: d=np.maximum(d,-c(X,Y,Z))
        return d
    return f
HD={'head.001':1.}
# ---------- кисть: четыре пальца по костям, сжатым к запястью ----------
K=.80
def hx(x): return WR+(x-WR)*K
def hz(z): return -.041+(z+.041)*.86
def hands(h,claw=False,big=1.):
    p=sh(.012); y=1.352
    p.box((hx(.875),y,hz(-.043)),(.052,.019*big,.047*big),.016); p.ell((hx(.80),y,-.041),(.035,.027*big,.036*big))
    h.part(solid(p),(.755,1.30,-.12),(.93,1.40,.05),'palm.L',SUIT,vox=.0022,name='palm')
    q=sh(.004); q.box((hx(.865),y+.022,hz(-.043)),(.044,.010,.040*big),.006); q.box((hx(.865),y+.031,hz(-.043)),(.024,.005,.020),.003)
    h.part(solid(q),(.79,1.35,-.11),(.93,1.40,.03),'palm.L',PLATE,[(lambda X,Y,Z:Y*-1+y+.030,TRIM)],vox=.0018,name='backhand')
    for nm,x,z in(('f_index',(.969,1.014,1.062,1.103),.013),('f_middle',(.966,1.011,1.059,1.108),-.045),('f_ring',(.961,1.006,1.054,1.096),-.102)):
        r=[.0145*big,.0135*big,.0125*big]
        for i in range(3):
            a,b=hx(x[i]),hx(x[i+1]); zz=hz(z); c=sh(.004); c.cone((a,y-.005,zz),(b-.003,y-.005,zz),r[i],r[i]*.93); c.box(((a+b)/2+.001,y+.0065*big,zz),((b-a)*.40,.0085*big,.0105*big),.003,.001,(0,0,-4))
            if claw and i==2: c.cone((b-.004,y-.004,zz),(b+.020,y-.012,zz),.009,.0015,.003)
            h.part(solid(c),(a-.02,y-.03,zz-.02),(b+.03,y+.03,zz+.02),'%s.0%d.L'%(nm,i+1),SUIT,[(lambda X,Y,Z:y+.004-Y,PLATE)],vox=.0017,name=nm+str(i))
    t=[v(.876,1.342,.017),v(.901,1.342,.086),v(.938,1.342,.115),v(.985,1.342,.135)]
    t=[v(hx(q[0]),y-.008,hz(q[2])*(.92)) for q in t]
    for i in range(3):
        c=sh(.004); c.cone(t[i],t[i+1],.0175-.002*i,.0155-.002*i); m=(t[i]+t[i+1])/2; c.box(m+v(0,.009,0),(.014,.008,.012),.004,.001)
        lo=np.minimum(t[i],t[i+1])-.025; h.part(solid(c),lo,np.maximum(t[i],t[i+1])+.025,'thumb.0%d.L'%(i+1),SUIT,[(lambda X,Y,Z:y+.003-Y,PLATE)],vox=.0018,name='thumb%d'%i)
# ---------- ботинок ----------
def boots(h,heavy=1.,toe=0):
    w=heavy; S=sh(.022)
    S.cone((.111,.165,-.012),(.111,.085,-.018),.047*w,.045*w); S.ell((.111,.055,-.050),(.043*w,.050,.046)); S.cone((.111,.112,.000),(.111,.050,.092),.044*w,.034*w,flat=((1,0,0),1.12)); S.ell((.111,.044,.108),(.047*w,.033,.044)); S.ell((.111,.042,.030),(.040*w,.034,.075))
    box=((.02,.0,-.13),(.20,.20,.115)); up=lambda X,Y,Z:-(Y-.016)
    h.part(lambda X,Y,Z:np.maximum(np.maximum(S.ev(X,Y,Z),up(X,Y,Z)),Z-.106),*box,'foot.L',SUIT,vox=.0026,name='boot')
    # носок: два слоя
    h.part(lambda X,Y,Z:np.maximum(np.maximum(cham(S.ev(X,Y,Z)-.007,.107-Z,.003),up(X,Y,Z)),-np.maximum(np.abs(Z-.124+.10*np.abs(X-.111))-.0018,-(S.ev(X,Y,Z)-.0035))),(.02,.0,.09),(.20,.12,.18),'toe.L',PLATE,[(lambda X,Y,Z:Y-.028,METAL)],vox=.0022,name='toecap')
    # подъём: пластины внахлёст
    def lap(X,Y,Z):
        B=S.ev(X,Y,Z); t=Z*.72-Y*.70; d=np.maximum(cham(B-.0075-.0035*((t*1.0+.12)%.026)/.026,np.maximum(np.abs(X-.111)-.034*w,np.maximum(-.075-t,t-.028)),.003),-(B+.004)); return np.maximum(d,-np.maximum(np.abs((t+.12)%.026-.001)-.0012,-(B-.006)))
    h.part(lap,*box,'foot.L',PLATE,[(lambda X,Y,Z:np.abs(X-.111)-.008,TRIM)],vox=.0022,name='instep')
    # задник и щиколотка
    hc=lambda X,Y,Z:np.maximum(cham(S.ev(X,Y,Z)-.0085,np.maximum(np.maximum(Z+.022-.35*(Y-.06),Y-.118),.022-Y),.003),-(S.ev(X,Y,Z)+.004))
    h.part(lambda X,Y,Z:np.maximum(hc(X,Y,Z),-np.maximum(np.abs(Y-.074)-.0018,-(S.ev(X,Y,Z)-.005))),*box,'foot.L',PLATE,[(lambda X,Y,Z:np.maximum(np.abs(X-.111)-.012,Z+.05),TRIM)],vox=.0024,name='heel')
    d=lambda X,Y,Z:np.minimum(cyl(np.abs(X-.111),Y,Z,(.046*w,.108,-.012),(1,0,0),.0185,.010,.003),cyl(np.abs(X-.111),Y,Z,(.055*w,.108,-.012),(1,0,0),.009,.006,.002)); h.part(d,*box,'foot.L',METAL,vox=.002,name='ankle')
    cf=lambda X,Y,Z:np.maximum(cham(S.ev(X,Y,Z)-.012-.0022*(np.abs((Y%.013)-.0065)<.0035),np.abs(Y-.150)-.016,.003),-(S.ev(X,Y,Z)+.004)); h.part(cf,(.02,.12,-.10),(.20,.19,.09),{'foot.L':.5,'shin.L':.5},SUIT,vox=.0024,name='bootcuff')
    for yy,zz in((.092,.030),):
        st=lambda X,Y,Z:np.maximum(np.maximum(S.ev(X,Y,Z)-.0125,np.abs((Y-.078)*.80-(Z-.030)*.55)-.0085),np.maximum(-(S.ev(X,Y,Z)+.004),np.maximum(-.05-Z,Y-.14))); h.part(st,*box,'foot.L',SUIT,[(lambda X,Y,Z:.150-X,METAL)],vox=.0022,name='bootstrap')
    def sole(a,b):
        def f(X,Y,Z):
            o=poly([(.111-.038*w,-.088),(.111+.038*w,-.088),(.111+.045*w,.06),(.111+.036*w,.136),(.111-.018*w,.150),(.111-.043*w,.10)],X,Z,.012); hh=.017+.004*ss(.0,-.03,Z); e=cham(o,np.abs(Y-.012)-hh,.003)
            e=np.maximum(e,-np.maximum(np.maximum(np.abs((Z+.5)%.024-.012)-.0038,Y-.009),-(o+.014))); return np.maximum(np.maximum(e,a-Z),Z-b)
        return f
    h.part(sole(-1,.108),(.03,-.010,-.125),(.20,.045,.115),'foot.L',METAL,vox=.0024,name='sole'); h.part(sole(.111,1),(.03,-.010,.10),(.20,.045,.185),'toe.L',METAL,vox=.0024,name='soletoe')
# ---------- голень, колено, бедро ----------
def legs(h,t=.014,knee=0,shin=0,thigh=0,glow=True):
    f=h.form; B='shin.L'
    P=[(-.075,.205),(.068,.205),(.088,.30),(.078,.425),(.030,.445),(-.040,.445),(-.085,.40),(-.090,.28)]
    ly=[([(-.026,.215),(.022,.215),(.034,.43),(-.036,.43)],.008)]
    if shin==1: ly=[([(-.030,.20),(.026,.20),(.034,.30),(.0,.345),(-.036,.30)],.010),([(-.036,.35),(0,.375),(.032,.35),(.036,.44),(-.040,.44)],.010)]
    if shin==2: ly=[([(-.012,.20),(.008,.20),(.010,.45),(-.014,.45)],.018)]
    gl=[([(.050,.31),(.060,.31),(.060,.40),(.050,.385)])]
    h.part(plate(f,P,SHIN,t,.008,.005,layers=ly,grooves=[(.013,.0042,.0045)]+([(ly[0][0],.0042,.0035)] if shin!=2 else []),cuts=gl),(.02,.18,-.10),(.21,.47,.13),B,PLATE,[(region(gl[0],SHIN),GLOW if glow else METAL),(region(ly[0][0],SHIN,-.004),TRIM)],name='shin')
    P=[(.125,.24),(.31,.24),(.31,.40),(.27,.43),(.17,.43),(.125,.39)]; Q=[(-a,b) for a,b in P]
    both=lambda X,Y,Z:(np.abs(SHIN(X,Y,Z)[0]),Y)
    h.part(plate(f,P,both,t*.8,.008,.004,grooves=[(.012,.0040,.0035)],layers=[([(.17,.27),(.30,.27),(.30,.33),(.19,.33)],.004)]),(.02,.21,-.13),(.21,.46,.06),B,PLATE,[(lambda X,Y,Z:np.maximum(np.abs(Y-.375)-.006,Z+.02),METAL)],name='calf')
    # колено
    k=sh(.008)
    if knee==0: k.box((.111,.525,.088),(.036,.045,.014),.012); k.box((.111,.500,.094),(.022,.030,.016),.008); k.box((.111,.570,.074),(.026,.018,.012),.006,None,(-18,0,0))
    elif knee==1: k.box((.111,.525,.092),(.050,.052,.018),.010); k.box((.111,.525,.108),(.034,.034,.012),.006); k.box((.111,.585,.080),(.040,.022,.016),.008,None,(-20,0,0))
    else: k.cone((.111,.485,.085),(.111,.600,.090),.030,.006); k.box((.111,.505,.092),(.030,.030,.014),.006,None,(0,0,45))
    h.part(solid(k,lambda X,Y,Z:np.maximum(np.abs(Y-.548)-.002,.07-Z)),(.04,.44,.04),(.19,.64,.16),'knee.L',PLATE,[(lambda X,Y,Z:np.maximum(np.abs(X-.111)-.012,np.abs(Y-.508)-.016),TRIM)],vox=.0024,name='knee')
    j=lambda X,Y,Z:np.minimum(cyl(np.abs(X-.111),Y,Z,(.052,.520,.018),(1,0,0),.030,.014,.005),cyl(np.abs(X-.111),Y,Z,(.066,.520,.018),(1,0,0),.015,.008,.003))
    h.part(j,(.02,.47,-.03),(.20,.57,.07),'knee.L',METAL,[(lambda X,Y,Z:np.maximum((Y-.52)**2+(Z-.018)**2-.009**2,.060-np.abs(X-.111)),GLOW if glow else TRIM)],vox=.0024,name='kneejoint')
    # бедро
    P=[(-.052,.630),(.045,.615),(.105,.640),(.135,.735),(.120,.815),(.060,.795),(.0,.765),(-.060,.735)]
    if thigh==1: P=[(-.075,.625),(.050,.610),(.125,.625),(.175,.720),(.165,.830),(.080,.815),(.0,.775),(-.080,.745)]
    if thigh==2: P=[(.02,.640),(.125,.640),(.150,.720),(.135,.820),(.060,.800),(.030,.730)]
    ly=[([(.045,.650),(.095,.660),(.112,.740),(.100,.785),(.058,.765)],.007)]
    h.part(plate(f,P,THIGH,t,.008,.005,layers=ly,grooves=[(.012,.0042,.0045),([(-.2,.700),(.3,.725),(.3,.728),(-.2,.703)],.0016,.0045)]),(.01,.58,-.13),(.22,.86,.14),'thigh.L',PLATE,[(region(ly[0][0],THIGH,-.003),TRIM)],name='thigh')
    b=lambda X,Y,Z:np.maximum(f.ev(X,Y,Z)-.007,np.abs(Y-.600-.10*(X-.11))-.011)
    h.part(b,(.0,.56,-.12),(.21,.64,.13),'thigh.L',METAL,[(lambda X,Y,Z:np.maximum(Z-9,-(X-.15)),SUIT)],vox=.003,name='strap')
# ---------- пояс и таз ----------
def belt(h,style=0,pouch=True,skirt=0):
    f=h.form
    h.part(lambda X,Y,Z:np.maximum(cham(f.ev(X,Y,Z)-.021,np.abs(Y-.935)-.021,.004),-(f.ev(X,Y,Z)+.006)),(-.24,.90,-.19),(.24,.97,.19),'hips',METAL,[(lambda X,Y,Z:np.abs(Y-.935)-.006,SUIT)],mid=True,vox=.003,name='belt')
    b=sh(.004); b.box((0,.935,.108),(.036,.026,.012),.006); b.box((0,.935,.119),(.022,.014,.006),.003)
    h.part(solid(b),(-.05,.90,.08),(.05,.975,.135),'hips',PLATE,[(lambda X,Y,Z:np.maximum(np.abs(X)-.014,np.abs(Y-.935)-.0045),GLOW)],mid=True,vox=.0018,name='buckle')
    P=[(0,.755),(.030,.780),(.066,.870),(.072,.915),(0,.915)]
    h.part(plate(f,P,FRONT,.012,.006,.004,clip=lambda X,Y,Z:-Z,sym=True,layers=[([(0,.79),(.020,.81),(.036,.90),(0,.90)],.006)],grooves=[(.010,.0038,.0035)]),(-.09,.73,-.01),(.09,.93,.16),'hips',PLATE,mid=True,name='codpiece')
    P=[(-.045,.79),(.040,.79),(.062,.85),(.050,.917),(-.050,.917),(-.060,.85)]
    if style!=2: h.part(plate(f,P,SIDE,.013,.008,.005,clip=lambda X,Y,Z:.09-X,layers=[([(-.030,.81),(.026,.81),(.038,.85),(.030,.90),(-.032,.90)],.007)],grooves=[(.009,.0038,.0035)]),(.08,.77,-.09),(.25,.94,.09),{'hips':.55,'thigh.L':.45},PLATE,[(region([(-.030,.81),(.026,.81),(.038,.85),(.030,.90),(-.032,.90)],SIDE,-.003,clip=lambda X,Y,Z:.1-X),TRIM)],name='hipplate')
    if pouch:
        p=sh(.003)
        for x,z,a in((.085,.098,18),(.140,.062,48)): p.box((x,.925,z),(.022,.028,.016),.006,None,(0,a,0)); p.box((x+.002*(a>30),.943,z+.003),(.023,.010,.018),.004,None,(0,a,0))
        h.part(solid(p),(.05,.88,.03),(.18,.97,.13),'hips',SUIT,[(lambda X,Y,Z:.934-Y,METAL)],vox=.0024,name='pouch')
    if skirt:
        for i,(x,z,a) in enumerate(((.075,.112,14),(.165,.045,66))):
            q=sh(.002)
            for j in range(3): q.box((x+.010*j*np.sin(np.radians(a)),.890-.052*j,z+.010*j*np.cos(np.radians(a))),(.040-.002*j,.031,.0055),.004,None,(-9,a,0))
            h.part(solid(q),(x-.09,.72,z-.09),(x+.09,.94,z+.09),{'thigh.L':.7,'hips':.3},PLATE,[(lambda X,Y,Z:np.abs((Y-.862)%.052-.0)-.005,TRIM)],vox=.0024,name='skirt%d'%i)
# ---------- руки ----------
def arms(h,t=.013,elbow=0,fore=0,upper=0,bigf=1.):
    f=h.form
    P=[(-.075,.275),(.045,.275),(.060,.33),(.050,.395),(-.060,.400),(-.085,.34)]
    h.part(plate(f,P,UARM,t*.9,.008,.004,layers=[([(-.045,.295),(.018,.295),(.028,.33),(.018,.38),(-.040,.38)],.006)],grooves=[(.010,.0040,.0035)]),(.25,1.25,-.15),(.42,1.45,.06),'upper_arm.L',PLATE,[(region([(-.045,.295),(.018,.295),(.028,.33),(.018,.38),(-.040,.38)],UARM,-.003),TRIM)],name='bicep')
    e=sh(.006); e.box((.455,1.352,-.108),(.034*bigf,.030,.013),.010)
    if elbow: e.cone((.455,1.352,-.108),(.450,1.356,-.165),.020,.004)
    else: e.box((.455,1.352,-.118),(.020,.018,.009),.005)
    h.part(solid(e),(.38,1.29,-.18),(.53,1.41,-.07),'forearm.L',PLATE,[(lambda X,Y,Z:Z+.119,TRIM)],vox=.0022,name='elbow')
    a,b=.500,.752; g=limb('x',(.455,1.347,-.052),(.767,1.347,-.041))
    P=[(-.085,a+.03),(-.040,a),(.045,a+.01),(.085,a+.06),(.078,b-.03),(.050,b),(-.055,b),(-.090,b-.05)]
    ly=[([(-.032,a+.035),(.030,a+.04),(.040,b-.07),(.020,b-.025),(-.030,b-.025),(-.040,b-.09)],.009)]
    gl=[(.052,a+.09),(.061,a+.09),(.061,b-.07),(.052,b-.055)]
    h.part(plate(f,P,g,t*bigf,.008,.005,layers=ly,grooves=[(.012,.0042,.0045),(ly[0][0],.0042,.0035)],cuts=[gl]),(.48,1.26,-.14),(.78,1.45,.05),'forearm.L',PLATE,[(region(gl,g),GLOW),(region(ly[0][0],g,-.004),TRIM if fore!=1 else METAL)],name='bracer')
    g2=lambda X,Y,Z:(lambda u:(np.abs(u[0]),u[1]))(g(X,Y,Z)); P=[(.105,a+.05),(.19,a+.05),(.19,b-.03),(.105,b-.03)]
    h.part(plate(f,P,g2,t*.7,.008,.004,grooves=[(.011,.0040,.0035)]),(.48,1.26,-.14),(.78,1.40,.05),'forearm.L',PLATE,vox=.003,name='bracer2')
    w=lambda X,Y,Z:np.maximum(cham(np.sqrt((Y-1.348)**2+(Z+.041)**2)-(.047+.004*(np.abs((X-.768)*3)%.02<.008)),np.abs(X-.768)-.013,.003),-(np.sqrt((Y-1.348)**2+(Z+.041)**2)-.030))
    h.part(w,(.74,1.28,-.11),(.80,1.42,.03),'forearm.L',METAL,vox=.0022,name='cuff')
    if fore==1:
        q=sh(.003); q.box((.62,1.402,-.045),(.070,.012,.030),.005); q.box((.605,1.414,-.045),(.045,.004,.022),.002)
        h.part(solid(q),(.53,1.37,-.10),(.71,1.43,.01),'forearm.L',METAL,[(lambda X,Y,Z:np.maximum(1.4155-Y,np.maximum(np.abs(X-.605)-.038,np.abs(Z+.045)-.016)),GLOW)],vox=.002,name='wristpad')
    if fore==2:
        for s in(-1,1):
            q=sh(.001); q.add(lambda X,Y,Z,s=s:np.maximum(poly([(.56,.0),(.70,.0),(.70,.02),(.60,.062),(.53,.075)],X,-Z-.085),np.abs(Y-1.352-s*.013)-.004+.05*np.maximum(-Z-.12,0)),(.5,1.3,-.18),(.72,1.4,-.07))
            h.part(solid(q),(.51,1.32,-.18),(.72,1.39,-.075),'forearm.L',METAL,[(lambda X,Y,Z:Z+.128,TRIM)],vox=.002,name='fin%d'%s)
# ---------- второй слой: всё, что раньше было голым костюмом ----------
RIB=lambda k=.013,w=.0035,dp=.003:(lambda f,t:(lambda X,Y,Z:np.maximum(np.abs(Y%k-k/2)-w/2,-(f.ev(X,Y,Z)-t+dp))))
def ribbed(h,P,uv,lo,hi,bone,t=.007,clip=None,axis=1,k=.014,col=SUIT,name='rib2',mid=False,edge=None):
    """Мягкая простёганная вставка с кантом: ткань поверх мышц."""
    f=h.form; g=plate(f,P,uv,t,.008,.003,clip=clip,rivets=0,grooves=[(.006,.0026,.0025)])
    def F_(X,Y,Z):
        u,w=uv(X,Y,Z); d=g(X,Y,Z); c=(w if axis else u); a=(u if axis else w)
        slot=np.maximum(np.abs((c+.35*np.abs(a))%k-k/2)-.0018,poly(P,u,w,.004)+.010); return np.maximum(d,-np.maximum(slot,-(f.ev(X,Y,Z)-t+.0032)))
    h.part(F_,lo,hi,bone,col,[(edge,TRIM)] if edge else [],vox=.0024,mid=mid,name=name)
def second(h,hard=1,trap=True,glute=True):
    """hard: 0 — мягкие вставки, 1 — лёгкие плиты, 2 — полный доспех."""
    f=h.form; bk_=lambda X,Y,Z:Z+.02; t=(.008,.011,.017)[hard]
    # трицепс и внутренняя сторона руки
    tri=lambda X,Y,Z:(np.abs(UARM(X,Y,Z)[0]),X)
    P=[(.095,.245),(.175,.265),(.175,.385),(.140,.405),(.098,.385)]
    if hard==0: ribbed(h,P,tri,(.22,1.24,-.15),(.43,1.42,.07),'upper_arm.L',k=.012,name='tri')
    else: h.part(plate(f,P,tri,t*.8,.008,.003,rivets=0,grooves=[(.010,.0036,.003)],layers=[([(.115,.29),(.16,.30),(.16,.36),(.115,.365)],.004)]),(.22,1.24,-.15),(.43,1.42,.07),'upper_arm.L',METAL if hard==1 else PLATE,name='tri')
    # задняя поверхность бедра
    ham=lambda X,Y,Z:(np.abs(THIGH(X,Y,Z)[0]),Y)
    P=[(.150,.640),(.225,.640),(.225,.785),(.185,.800),(.150,.770)]
    if hard==0: ribbed(h,P,ham,(.01,.60,-.14),(.21,.82,.03),'thigh.L',name='ham')
    else: h.part(plate(f,P,ham,t,.008,.003,rivets=0,grooves=[(.010,.0040,.0035),([(0,.705),(.3,.705),(.3,.709),(0,.709)],.002,.0045)],layers=[([(.172,.655),(.225,.655),(.225,.695),(.172,.695)],.004),([(.172,.72),(.225,.72),(.225,.775),(.180,.765)],.004)]),(.01,.60,-.14),(.21,.82,.03),'thigh.L',PLATE if hard==2 else METAL,name='ham')
    # ягодица
    P=[(.022,.835),(.085,.812),(.128,.840),(.132,.900),(.030,.905)]
    if glute:
        if hard==0: ribbed(h,P,FRONT,(.0,.78,-.20),(.17,.94,-.01),{'hips':.65,'thigh.L':.35},clip=bk_,name='glute')
        else: h.part(plate(f,P,FRONT,t,.010,.0035,clip=bk_,rivets=0,grooves=[(.011,.0038,.0035)],layers=[([(.045,.845),(.085,.833),(.108,.850),(.110,.885),(.050,.888)],.005)]),(.0,.78,-.20),(.17,.94,-.01),{'hips':.65,'thigh.L':.35},PLATE,[(region([(.045,.845),(.085,.833),(.108,.850),(.110,.885),(.050,.888)],FRONT,-.002,clip=bk_),TRIM)],name='glute')
    # поясница: три сегмента, гнутся вместе с позвоночником
    for i,(y0,y1,w0,w1) in enumerate(((.972,1.022,.098,.102),(1.032,1.082,.104,.112),(1.092,1.140,.112,.108))):
        P=[(.026,y0+.006),(w0,y0-.004),(w1,y1-.006),(.026,y1+.004)]; b=[{'spine1':.8,'hips':.2},{'spine1':.5,'spine2':.5},{'spine2':.6,'chest':.4}][i]
        if hard==0: ribbed(h,P,FRONT,(.01,y0-.03,-.17),(.14,y1+.03,-.01),b,clip=bk_,k=.012,name='lumbar%d'%i)
        else: h.part(plate(f,P,FRONT,t*.9,.005,.003,clip=bk_,rivets=0,grooves=[(.008,.0034,.003)]),(.01,y0-.03,-.17),(.14,y1+.03,-.01),b,PLATE if hard==2 or i==1 else METAL,name='lumbar%d'%i)
    # косые мышцы живота
    P=[(-.040,.972),(.044,.972),(.052,1.018),(-.046,1.026)]
    h.part(plate(f,P,SIDE,t*.8,.005,.003,clip=lambda X,Y,Z:.05-X,rivets=0,grooves=[(.008,.0034,.003)]),(.05,.94,-.08),(.19,1.06,.09),{'spine1':.8,'hips':.2},METAL if hard<2 else PLATE,name='obl')
    # трапеция: между шеей и плечом
    if trap:
        P=[(.066,-.095),(.150,-.105),(.168,-.060),(.160,-.005),(.072,.004)]
        tp=lambda X,Y,Z:(X,Z)
        h.part(plate(f,P,tp,t*.85,.008,.003,clip=lambda X,Y,Z:1.375-Y,rivets=0,grooves=[(.010,.0038,.0035),([(0,-.052),(.3,-.052),(.3,-.048),(0,-.048)],.0016,.004)]),(.04,1.34,-.15),(.21,1.55,.04),{'chest':.55,'shoulder.L':.45},PLATE if hard else SUIT,[(lambda X,Y,Z:np.maximum(np.abs(Z+.050)-.012,.135-X),TRIM)],name='trap')
def hoses(h,style=0):
    """Шланги: от ранца под рёбра и от маски к вороту."""
    S,lo,hi=tube([(.050,1.235,-.135),(.105,1.190,-.128),(.142,1.150,-.070),(.140,1.125,-.010)],.0075,.0018); h.part(solid(S),lo,hi,{'chest':.6,'spine2':.4},METAL,vox=.0018,name='hose')
    if style:
        S,lo,hi=tube([(.062,1.595,.075),(.092,1.545,.060),(.098,1.480,.010),(.080,1.425,-.075),(.062,1.375,-.140)],.0085,.002); h.part(solid(S),lo,hi,lambda V:{'head.001':ss(1.50,1.57,V[:,1]),'chest':1-ss(1.50,1.57,V[:,1])},METAL,vox=.0018,name='hose2')
def straps(h,pts,w=.014,t=.012,bone='chest',buckle=None,name='strap2',mid=False):
    """Ремень по телу: полоса вдоль ломаной на груди или спине."""
    f=h.form; front=pts[0][2]
    def F_(X,Y,Z):
        d=np.full(np.broadcast_shapes(np.shape(X),np.shape(Y),np.shape(Z)),9.,F)
        for a,b in zip(pts[:-1],pts[1:]):
            e=(b[0]-a[0],b[1]-a[1]); L=e[0]**2+e[1]**2; q=clamp(((X-a[0])*e[0]+(Y-a[1])*e[1])/L); d=np.minimum(d,np.sqrt((X-a[0]-q*e[0])**2+(Y-a[1]-q*e[1])**2)-w)
        d=np.maximum(d,(-Z if front>0 else Z)+.01); B=f.ev(X,Y,Z); return np.maximum(cham(B-t,d,.002),-(B+.004))
    xs=[p[0] for p in pts]; ys=[p[1] for p in pts]; z=(-.0,.20) if front>0 else (-.20,.0)
    h.part(F_,(min(xs)-.03,min(ys)-.03,z[0]),(max(xs)+.03,max(ys)+.03,z[1]),bone,SUIT,[(lambda X,Y,Z:np.abs(Y-buckle)-.007,METAL)] if buckle else [],vox=.0026,mid=mid,name=name)
def holster(h,s=-1):
    """Кобура с пистолетом на одном бедре."""
    q=sh(.003); x=.111+.088; q.box((s*x,.735,.004),(.013,.070,.034),.006); q.box((s*(x+.006),.772,.002),(.016,.018,.038),.005); q.box((s*(x-.004),.820,-.012),(.011,.034,.016),.005,None,(18,0,0))
    h.part(solid(q),(s*x-.05 if s>0 else -x-.05,.64,-.07),(s*x+.05 if s>0 else -x+.05,.88,.07),'thigh.L' if s>0 else 'thigh.R',SUIT,[(lambda X,Y,Z:.792-Y,METAL),(lambda X,Y,Z:np.maximum(np.abs(Y-.772)-.004,-9*np.ones_like(Z)),TRIM)],mid=True,vox=.0022,name='holster')
    f=h.form; b=lambda X,Y,Z:np.maximum(np.maximum(f.ev(np.abs(X),Y,Z)-.008,np.minimum(np.abs(Y-.712)-.010,np.abs(Y-.768)-.010)),-s*X); h.part(b,(.0 if s>0 else -.23,.68,-.13),(.23 if s>0 else .0,.80,.14),'thigh.L' if s>0 else 'thigh.R',SUIT,vox=.003,mid=True,name='holsterstrap')
def bandolier(h,n=5,y=.905,shell=True):
    """Заряды на поясе сзади и сбоку."""
    q=sh(.001)
    for i in range(n):
        a=np.radians(100+i*13); x=.150*np.sin(a); z=.105*np.cos(a)-.008; q.cone((x*1.12,y-.028,z*1.18),(x*1.12,y+.020,z*1.18),.0115,.0115); q.cone((x*1.12,y+.020,z*1.18),(x*1.12,y+.032,z*1.18),.0085,.0085)
    h.part(solid(q),(.0,y-.05,-.16),(.20,y+.05,.05),'hips',METAL,[(lambda X,Y,Z:np.abs(Y-y+.012)-.004,TRIM)],vox=.002,name='shells')
def cape(h,y0=1.455,y1=.93,w0=.150,w1=.215,z0=-.135,z1=-.235,torn=5,col=SUIT,seed=3):
    """Плащ за спиной: складки, рваный низ со скосом. Нижняя часть чуть следует за тазом."""
    r=np.random.RandomState(seed); cuts=[(r.uniform(-.85,.85),r.uniform(.05,.17),r.uniform(.008,.016)) for _ in range(torn)]
    def F_(X,Y,Z):
        t=clamp((y0-Y)/(y0-y1)); w=w0+(w1-w0)*t; z=z0+(z1-z0)*t**.8+.055*(X/w)**2*(1-t*.55)+.012*t*np.cos(X*62+1.3)+.006*t*np.cos(X*121+Y*9)
        d=np.abs(Z-z)*.86-.0042; e=np.maximum(np.maximum(np.abs(X)-w,Y-y0),(y1+.16*(X/w1)*.5+.035*np.cos(X*38+2))-Y)
        for u,L,k in cuts: c=u*w1; low=y1+.16*(c/w1)*.5; e=np.maximum(e,-(np.abs(X-c-(Y-low)*.42)-k*clamp((low+L-Y)/L)))
        return np.maximum(d,e)
    h.part(F_,(-.25,y1-.12,-.27),(.25,y0+.02,-.03),lambda V:{'chest':1-.45*ss(1.2,.95,V[:,1]),'spine1':.2*ss(1.2,.95,V[:,1]),'hips':.25*ss(1.2,.95,V[:,1])},col,[(lambda X,Y,Z:np.maximum(y0-.018-Y,-9*np.ones_like(X)),METAL)],mid=True,vox=.0030,name='cape')
def scarf(h,r=.088,y=1.475,tail=True,col=TRIM):
    """Шарф-платок вокруг шеи, концы сбоку."""
    def F_(X,Y,Z):
        q=np.sqrt(X*X+(Z*.92)**2); a=np.arctan2(X,Z); yy=Y-y-.35*Z*-1*.9; d=9
        for k,(rr,dy,th) in enumerate(((r,.0,.021),(r+.007,-.024,.020),(r+.015,-.047,.017))): d=smin(d,np.sqrt((q-rr-.004*np.cos(a*3+k*2))**2+(yy-dy-.006*np.sin(a*2+k*2.1))**2)-th-.0016*np.cos(a*19+yy*160+k),.006)
        return d
    h.part(F_,(-.15,1.36,-.15),(.15,1.56,.16),{'chest':.7,'neck':.3},(0.,.5,0),mid=True,vox=.0024,name='scarf')
def pauldron(h,style=0,s=1.):
    c=v(.205,1.375,-.052); C=[(lambda X,Y,Z:Y)]; b={'upper_arm.L':.6,'shoulder.L':.4}; o=sh(.004); pt=[]
    def shell(c,r,th,lo,hi,out):
        r=v(*r)
        def f(X,Y,Z):
            x,y,z=X-c[0],Y-c[1],Z-c[2]; q=np.sqrt((x/r[0])**2+(y/r[1])**2+(z/r[2])**2); d=(q-1)*min(r)
            a=np.maximum(np.maximum(lo-y,y-hi),out-x); return np.maximum(cham(d,a,.004),-(d+th))
        return f
    box=((.10,1.20,-.22),(.42,1.58,.12))
    if style==0:   # два слоя, гладкий
        h.part(shell(c+v(.0,-.005,0),(.112*s,.098*s,.105*s),.014,-.045,.2,-.03),*box,b,PLATE,[(lambda X,Y,Z:np.abs(Y-1.352)-.006,TRIM)],name='pauldron')
        h.part(shell(c+v(.006,-.012,0),(.100*s,.105*s,.097*s),.012,-.088,-.02,.0),*box,'upper_arm.L',PLATE,[(lambda X,Y,Z:1.308-Y,METAL)],name='pauldron2')
        q=sh(.003); q.box(c+v(.055,.086,0)*s,(.030,.010,.022),.004,None,(0,0,-32)); h.part(solid(q),*box,b,TRIM,vox=.0022,name='paulcap')
    elif style==1: # угловатая громада
        h.part(shell(c+v(.0,-.005,0),(.116,.100,.110),.014,-.075,.2,-.03),*box,b,METAL,name='pauldron')
        for i in range(3):
            w=1-.10*i; q=sh(.004); q.box(c+v(.040+.028*i,.040-.062*i,0),(.088*w,.036,.102*w),.016,None,(0,0,-26-14*i)); q.box(c+v(.052+.030*i,.062-.062*i,0),(.056*w,.020,.074*w),.008,None,(0,0,-26-14*i))
            inner=c+v(-.012,-.03,0); f0=solid(q,lambda X,Y,Z,i=i:np.sqrt((X-inner[0])**2+(Y-inner[1])**2+(Z-inner[2])**2)-.082)
            h.part(f0,(.10,1.18,-.20),(.44,1.58,.10),b if i<2 else 'upper_arm.L',PLATE,[(lambda X,Y,Z,i=i:np.maximum(np.abs(Z+.052)-.012,-((Y-(1.375+.085-.062*i))+.9*(X-(.205+.05+.03*i)))-.012),TRIM if i==0 else METAL)],name='pauldron%d'%i)
    elif style==2: # самурайские ряды
        h.part(shell(c+v(.0,-.005,0),(.104*s,.092*s,.098*s),.012,-.045,.2,-.03),*box,b,PLATE,[(lambda X,Y,Z:np.abs(Z+.052)-.012,TRIM)],name='pauldron')
        for i in range(4):
            q=sh(.002); a=-30-13*i; q.box(c+v(.050+.028*i,.058-.043*i,0),(.038,.0065,.088-.004*i),.004,None,(0,0,a)); q.box(c+v(.078+.024*i,.036-.047*i,0),(.006,.009,.090-.004*i),.003,None,(0,0,a))
            h.part(solid(q),(.12,1.17,-.17),(.44,1.52,.08),b if i<2 else 'upper_arm.L',PLATE,[(lambda X,Y,Z,i=i:-(X-(.205+.071+.024*i)),TRIM)],vox=.0024,name='sode%d'%i)
    elif style==3: # клин
        def f(X,Y,Z):
            d=shell(c+v(-.002,-.004,0),(.106*s,.092*s,.098*s),.012,-.04,.2,-.03)(X,Y,Z); return d
        h.part(f,*box,b,PLATE,[(lambda X,Y,Z:np.abs(Z+.052)-.010,TRIM)],name='pauldron')
        q=sh(.004); q.cone(c+v(.075,.045,0),c+v(.175,.105,-.03),.028,.003,flat=((0,0,1),.45)); h.part(solid(q),*box,b,METAL,vox=.0022,name='spike')
    else:          # тактический: мягкий щиток с нашивкой
        P=[(-.09,.215),(.07,.215),(.085,.27),(.070,.335),(-.075,.340),(-.095,.28)]
        h.part(plate(h.form,P,UARM,.020,.012,.006,grooves=[(.012,.0040,.0035)],layers=[([(-.045,.24),(.030,.24),(.030,.31),(-.045,.31)],.004)]),(.17,1.26,-.18),(.37,1.49,.08),b,PLATE,[(region([(-.045,.24),(.030,.24),(.030,.31),(-.045,.31)],UARM,-.002),TRIM)],name='pauldron')
# ---------- корпус ----------
CH={'chest':1.}
def torso(h,style=0,t=.015,abs_=True,core=0):
    f=h.form; fr_=lambda X,Y,Z:-Z+.005; bk_=lambda X,Y,Z:Z+.005; box=((-.22,.95,-.02),(.22,1.50,.22)); bb=((-.22,.90,-.22),(.22,1.50,.01))
    P={0:[(.012,1.195),(.060,1.165),(.125,1.195),(.160,1.275),(.140,1.345),(.085,1.402),(.040,1.405),(.012,1.372)],
       1:[(.0,1.135),(.070,1.130),(.140,1.165),(.175,1.265),(.155,1.365),(.100,1.425),(.0,1.425)],
       2:[(.010,1.215),(.050,1.185),(.110,1.215),(.150,1.300),(.120,1.375),(.050,1.395),(.010,1.355)],
       3:[(.0,1.165),(.055,1.155),(.105,1.190),(.150,1.270),(.140,1.350),(.080,1.410),(.0,1.395)],
       4:[(.0,1.110),(.095,1.110),(.125,1.170),(.130,1.290),(.100,1.400),(.060,1.415),(.0,1.375)]}[style]
    ins=[(a*.80+.018,(b-1.29)*.72+1.285) for a,b in P]
    ly=[(ins,.007)]; gr=[(.011,.0042,.0045)]
    if style==1: ly=[([(.030,1.20),(.120,1.225),(.145,1.30),(.110,1.375),(.045,1.375)],.010),([(.0,1.14),(.060,1.14),(.075,1.18),(.0,1.19)],.012)]
    if style==3: ly=[([(.0,1.18),(.022,1.20),(.050,1.29),(.100,1.395),(.0,1.385)],.009)]; gr+=[([(.0,1.18),(.022,1.20),(.050,1.29),(.100,1.395),(.0,1.385)],.005,.003)]
    if style==4: ly=[([(.0,1.29),(.105,1.29),(.105,1.385),(.0,1.36)],.006)]
    h.part(plate(f,P,FRONT,t,.007,.005,clip=fr_,sym=True,layers=ly,grooves=gr),*box,CH,PLATE,[(region(ly[0][0],FRONT,-.004,True,fr_),TRIM if style in(1,3,4) else PLATE),(lambda X,Y,Z:np.maximum(np.abs(Y-(P[-2][1]-.022)-.25*(np.abs(X)-.08))-.005,-Z+.03),TRIM)],mid=True,name='chest')
    if core==0:   # вытянутое ядро
        P=[(0,1.205),(.010,1.23),(.013,1.30),(0,1.335)]; d0=.022
    elif core==1: P=[(0,1.255),(.026,1.270),(.026,1.300),(0,1.315)]; d0=.030
    else: P=[(0,1.27),(.022,1.31),(.045,1.355),(.034,1.355),(0,1.30)]; d0=.026
    if core<3:
        h.part(plate(f,P,FRONT,d0,.004,.003,clip=fr_,sym=True,grooves=[(.0045,.002,.002)]),*box,CH,METAL,[(region(P,FRONT,-.006 if core<2 else -.004,True,fr_),GLOW)],mid=True,vox=.002,name='core')
    # ключицы и воротник
    P=[(.045,1.385),(.150,1.345),(.165,1.375),(.120,1.415),(.060,1.440)]
    if style!=4: h.part(plate(f,P,FRONT,t*.8,.005,.004,clip=lambda X,Y,Z:-Z-.03,grooves=[(.009,.0038,.0035)]),(.02,1.31,-.05),(.20,1.47,.13),{'chest':.7,'shoulder.L':.3},TRIM,name='clavicle')
    def ring(r0,r1,y0,y1,th,tilt=.35):
        def g(X,Y,Z):
            y=Y-tilt*(-(Z+.01)); q=np.sqrt(X*X+((Z+.005)/1.05)**2)-(r0+(r1-r0)*clamp((y-y0)/(y1-y0))); return np.maximum(cham(q,np.abs(y-(y0+y1)/2)-(y1-y0)/2,.003),-(q+th))
        return g
    h.part(ring(.098,.082,1.415,1.468,.012),(-.13,1.36,-.14),(.13,1.55,.13),{'chest':.75,'neck':.25},PLATE if style!=4 else SUIT,[(lambda X,Y,Z:np.abs(Y+.35*(Z+.01)-1.458)-.004,TRIM)],mid=True,name='collar')
    # пресс
    if abs_:
        for i,(y0,y1,w) in enumerate(((1.085,1.150,.072),(1.030,1.078,.066),(.975,1.023,.060))):
            P=[(.0,y0-.008),(w*.7,y0),(w,y0+.012),(w+.010,y1-.006),(w*.6,y1),(.0,y1-.008)]
            h.part(plate(f,P,FRONT,t*.72,.004,.004,clip=fr_,sym=True,layers=[([(0,y0),(w*.42,y0+.006),(w*.42,y1-.010),(0,y1-.014)],.005)],grooves=[(.008,.0038,.0035)]),(-.10,y0-.03,.02),(.10,y1+.03,.16),[{'chest':.45,'spine2':.55},{'spine2':.5,'spine1':.5},{'spine1':.8,'hips':.2}][i],PLATE,[(region([(0,y0),(w*.42,y0+.006),(w*.42,y1-.010),(0,y1-.014)],FRONT,-.002,True,fr_),TRIM if i==0 else PLATE)],mid=True,name='abs%d'%i)
    # рёбра сбоку
    for i in range(2):
        y=1.150-.062*i; P=[(-.050,y-.020),(.052,y-.030),(.058,y+.012),(-.045,y+.024)]
        h.part(plate(f,P,SIDE,t*.7,.005,.004,clip=lambda X,Y,Z:.06-X,grooves=[(.008,.0038,.0035)]),(.05,y-.05,-.08),(.20,y+.05,.09),{'chest':.7-.4*i,'spine2':.3+.4*i},PLATE,name='rib%d'%i)
    # спина
    P=[(.012,1.15),(.075,1.17),(.135,1.24),(.150,1.31),(.110,1.375),(.045,1.415),(.012,1.415)]
    h.part(plate(f,P,FRONT,t*.9,.006,.005,clip=bk_,layers=[([(a*.75+.016,(b-1.3)*.7+1.3) for a,b in P],.007)],grooves=[(.010,.0042,.0045)]),(.0,1.12,-.2),(.19,1.45,.0),CH,PLATE,[(region([(a*.75+.016,(b-1.3)*.7+1.3) for a,b in P],FRONT,-.003,False,bk_),TRIM)],name='backplate')
    for i in range(8):
        y=.955+.055*i; q=sh(.003); z=-.088-.018*ss(1.0,1.25,y)-.0; q.box((0,y,z),(.017,.021,.014),.006,None,(0,0,0)); q.box((0,y,z-.012),(.008,.012,.008),.003)
        h.part(solid(q),(-.03,y-.035,z-.03),(.03,y+.035,z+.03),{'spine1':1.} if y<1.05 else {'spine2':1.} if y<1.14 else CH,METAL,[(lambda X,Y,Z,y=y,z=z:np.maximum(Z-z+.0165,np.abs(Y-y)-.007),GLOW if i%2 else METAL)],mid=True,vox=.0022,name='spine%d'%i)
def pack(h,style=0):
    q=sh(.004)
    if style==0: q.box((0,1.31,-.150),(.050,.070,.020),.010); q.box((.062,1.30,-.142),(.020,.052,.018),.008); q.box((0,1.33,-.170),(.026,.036,.008),.004)
    elif style==1: q.box((0,1.29,-.170),(.105,.110,.045),.016); q.box((.070,1.30,-.215),(.026,.080,.014),.008); q.box((0,1.36,-.215),(.030,.024,.012),.006); q.cone((.090,1.36,-.18),(.115,1.47,-.20),.024,.020)
    else: q.box((0,1.26,-.160),(.085,.115,.036),.018); q.box((0,1.24,-.196),(.060,.070,.012),.010); q.box((.094,1.22,-.150),(.018,.050,.026),.008); q.cone((.05,1.37,-.16),(.085,1.62,-.165),.004,.002)
    S=lambda X,Y,Z:q.ev(np.abs(X),Y,Z)
    gl=lambda X,Y,Z:np.maximum(np.maximum(np.abs(np.abs(X)-{0:.062,1:.07,2:.094}[style])-.005,np.abs(Y-{0:1.30,1:1.30,2:1.22}[style])-.030),Z+{0:.158,1:.226,2:.174}[style])
    gr=lambda X,Y,Z:np.maximum(np.maximum(np.abs((Y%.014)-.007)-.002,np.abs(X)-.018),Z+{0:.174,1:.222,2:.203}[style])
    h.part(lambda X,Y,Z:np.maximum(S(X,Y,Z),-gr(X,Y,Z)),(-.15,1.10,-.25),(.15,1.65,-.10),CH,PLATE if style!=2 else SUIT,[(gl,GLOW),(lambda X,Y,Z:-Z*0+Y-1.20 if style==1 else Y-1.17,METAL)],mid=True,vox=.0026,name='pack')
# ---------- шлемы ----------
C=v(0,1.672,.018)
def skull(w=.098,hh=.132,d=.118,jaw=.062,chin=.075):
    S=sh(.03); S.ell((0,1.700,.005),(w,hh*.86,d)); S.box((0,1.625,.045),(jaw,.050,.060),.030); S.ell((0,1.585,chin+.005),(jaw*.62,.032,.032)); return S
def helmet(S,visor,vd=.006,t=0,cuts=(),uv=FRONT):
    """Шлем и забрало: забрало утоплено, вокруг него кант."""
    vis=lambda X,Y,Z:np.maximum(poly(visor,np.abs(X) if uv is FRONT else uv(X,Y,Z)[0],Y,.003),-Z+.012)
    def shell(X,Y,Z):
        d=S.ev(X,Y,Z); p=vis(X,Y,Z); d=np.maximum(d,-np.maximum(p,-(d+vd+.012))); 
        for c in cuts: d=np.maximum(d,-c(X,Y,Z,S.ev(X,Y,Z)))
        return d
    def rim(X,Y,Z): d=S.ev(X,Y,Z); p=vis(X,Y,Z); return np.maximum(np.maximum(d-.004,np.abs(p-.003)-.0045),-(d+.012))
    def glass(X,Y,Z): d=S.ev(X,Y,Z)+vd; return np.maximum(np.maximum(d,vis(X,Y,Z)-.004),-(d+.010))
    return shell,rim,glass,vis
HB=((-.14,1.50,-.16),(.14,1.86,.20))
groove=lambda reg,w,dp:(lambda X,Y,Z,d:np.maximum(np.abs(reg(X,Y,Z))-w*.5,-(d+dp)))
def head(h,S,visor,paint=(),cuts=(),vd=.006,rimcol=METAL,glasscol=GLOW,glow_line=None):
    s,r,g,vis=helmet(S,visor,vd,cuts=cuts)
    h.part(s,*HB,HD,PLATE,list(paint),mid=True,vox=.0016,name='helmet'); h.part(r,*HB,HD,rimcol,mid=True,vox=.0012,name='rim')
    h.part(g,*HB,HD,glasscol if not glow_line else GLASS,[(glow_line,GLOW)] if glow_line else [],mid=True,vox=.002,name='visor')
def side_disc(h,y=1.655,z=.005,x=.098,r=.028,ant=0,col=METAL):
    f=lambda X,Y,Z:np.minimum(cyl(X,Y,Z,(x,y,z),(1,0,0),r,.012,.004),cyl(X,Y,Z,(x+.010,y,z),(1,0,0),r*.62,.008,.003))
    h.part(f,(x-.03,y-.05,z-.05),(x+.03,y+.05,z+.05),HD,col,[(lambda X,Y,Z:np.maximum((Y-y)**2+(Z-z)**2-(r*.36)**2,x+.012-X),GLOW)],vox=.0018,name='disc')
    if ant:
        q=sh(.002); q.cone((x+.006,y,z-.01),(x+.004,y+ant,z-.055),.0045,.0015); h.part(solid(q),(x-.03,y-.02,z-.09),(x+.03,y+ant+.02,z+.02),HD,METAL,vox=.0017,name='antenna')
def neckguard(h): h.part(lambda X,Y,Z:np.maximum(np.maximum(np.sqrt(X*X+(Z-.0)**2)-.074+.003*np.cos(Y*420),np.abs(Y-1.475)-.050),-(np.sqrt(X*X+Z*Z)-.055)),(-.10,1.40,-.10),(.10,1.55,.10),{'neck':.4,'neck.001':.6},SUIT,mid=True,vox=.0026,name='neckguard')

# ---------- приметы бойцов ----------
def stacks(h):
    q=sh(.002); q.cone((.060,1.36,-.205),(.074,1.545,-.225),.021,.019); q.add(lambda X,Y,Z:np.minimum(cyl(X,Y,Z,(.072,1.52,-.222),(.075,1,-.11),.0235,.006,.002),cyl(X,Y,Z,(.064,1.41,-.211),(.075,1,-.11),.0245,.008,.002)),(.03,1.38,-.26),(.11,1.56,-.18))
    bore=lambda X,Y,Z:np.maximum(np.sqrt((X-.074)**2+(Z+.225)**2)-.0145,1.50-Y); slit=lambda X,Y,Z:np.maximum(np.abs((Y-1.44)%.018-.009)-.003,np.maximum(np.abs(Y-1.468)-.027,-Z-.222+.0))
    h.part(solid(q,bore,slit),(.02,1.33,-.27),(.12,1.57,-.17),CH,METAL,[(bore,GLOW),(lambda X,Y,Z:np.abs(Y-1.41)-.006,TRIM)],vox=.0019,name='stack')
    q=sh(.003)   # баллоны под ранцем
    q.cone((.050,1.165,-.185),(.050,1.075,-.165),.027,.025); q.cone((.050,1.06,-.162),(.050,1.045,-.160),.014,.012); h.part(solid(q),(.0,1.03,-.23),(.10,1.21,-.12),{'chest':.5,'spine2':.5},PLATE,[(lambda X,Y,Z:np.abs(Y-1.13)-.006,TRIM),(lambda X,Y,Z:Y-1.068,METAL)],vox=.0022,name='tank')
def fins(h):
    # два крыла-радиатора на лопатках и датчик на левом плече
    f=lambda X,Y,Z:np.maximum(poly([(.050,1.345),(.082,1.400),(.150,1.475),(.128,1.375),(.088,1.265),(.060,1.270)],X,Y,.003),np.abs(Z+.158+.25*(X-.06))-.0065+.05*np.maximum(X-.11,0))
    h.part(lambda X,Y,Z:np.maximum(f(X,Y,Z),-np.maximum(np.maximum(np.abs((Y+X*.4)%.016-.008)-.0025,np.abs(X-.082)-.013),np.abs(Y-1.335)-.040)),(.03,1.24,-.21),(.17,1.50,-.12),CH,PLATE,[(lambda X,Y,Z:np.maximum(np.abs((X-.05)*.80-(Y-1.345)*.62-.0005+.012)-.0035,1.35-Y),GLOW)],vox=.0020,name='wing')
    q=sh(.003); q.box((.222,1.478,-.052),(.020,.014,.026),.005); q.cone((.222,1.480,-.026),(.222,1.480,-.012),.010,.011); h.part(solid(q),(.18,1.44,-.10),(.27,1.51,.0),{'shoulder.L':.6,'upper_arm.L':.4},METAL,[(lambda X,Y,Z:-.0150-Z,GLOW)],mid=True,vox=.0017,name='lamp')
def katana(h):
    a=v(-.150,1.545,-.150); b=v(.170,.900,-.165); d=(b-a)/np.linalg.norm(b-a); g=a+d*.165; n=v(0,0,1)
    q=sh(.001); q.cone(g+d*.008,b,.0205,.0165,flat=((0,0,1),.55)); h.part(solid(q),np.minimum(a,b)-.04,np.maximum(a,b)+.04,CH,PLATE,[(lambda X,Y,Z:np.abs((X-g[0])*d[0]+(Y-g[1])*d[1]-.035)-.010,TRIM),(lambda X,Y,Z:.525-((X-g[0])*d[0]+(Y-g[1])*d[1]),TRIM),(lambda X,Y,Z:np.abs((X-g[0])*d[0]+(Y-g[1])*d[1]-.17)-.012,SUIT)],mid=True,vox=.0022,name='sheath')
    q=sh(.001); q.cone(a,g-d*.004,.0125,.0125,flat=((0,0,1),.75)); al=lambda X,Y,Z:(X-a[0])*d[0]+(Y-a[1])*d[1]+(Z-a[2])*d[2]
    wrap=lambda X,Y,Z:q.ev(X,Y,Z)-.0016*(np.abs((al(X,Y,Z)%.018)-.009)<.0055); h.part(wrap,np.minimum(a,g)-.03,np.maximum(a,g)+.03,CH,SUIT,[(lambda X,Y,Z:al(X,Y,Z)-.010,TRIM)],mid=True,vox=.0017,name='hilt')
    h.part(lambda X,Y,Z:cyl(X,Y,Z,g,d,.0330,.0035,.0015),g-.045,g+.045,CH,TRIM,[(lambda X,Y,Z:np.sqrt((X-g[0])**2+(Y-g[1])**2+(Z-g[2])**2)-.019,METAL)],mid=True,vox=.0015,name='tsuba')
    straps(h,[(-.145,1.41,1),(.0,1.24,1),(.125,1.085,1)],.011,.022,{'chest':.8,'spine2':.2},1.24,'swordstrap',True)
def sash(h):
    f=h.form; fold=lambda X,Y,Z:.0022*np.cos((Y+.12*np.sin(np.arctan2(X,Z)*2))*330)
    h.part(lambda X,Y,Z:np.maximum(np.maximum(f.ev(X,Y,Z)-.019+fold(X,Y,Z),np.abs(Y-.972-.02*X)-.026),-(f.ev(X,Y,Z)+.004)),(-.22,.92,-.17),(.22,1.02,.17),{'hips':.6,'spine1':.4},(0.,.9,0),mid=True,vox=.0026,name='sash')
    # узел и два рваных конца на левом бедре
    q=sh(.010); q.ell((.128,.962,.098),(.024,.022,.018),None,(0,40,0)); h.part(solid(q),(.08,.92,.06),(.18,1.00,.14),'hips',(0.,.9,0),mid=True,vox=.0022,name='knot')
    for i,(x,z,w,y1,a) in enumerate(((.122,.118,.026,.650,34),(.165,.080,.023,.715,56))):
        R=rotm(-3,a,4-i*6); c=v(x,.955,z)
        def T(X,Y,Z,R=R,c=c,w=w,y1=y1,i=i):
            x_,y_,z_=loc(X,Y,Z,c,R); t=clamp(-y_/.3); return np.maximum(np.maximum(np.abs(z_-.010*np.cos(x_*110+i)*t-.012*np.sin(y_*22+i))-.0034,np.abs(x_)-w*(1+.35*t)),np.maximum(y_,-(y_+.955-y1)+.42*x_))
        h.part(T,(x-.10,y1-.04,z-.08),(x+.10,.98,z+.09),lambda V:{'hips':ss(.70,.95,V[:,1])*.7+.3,'thigh.L':.7-ss(.70,.95,V[:,1])*.7},(0.,.9,0),mid=True,vox=.0022,name='tail%d'%i)
def roll(h):
    # скатка под рюкзаком и верхний клапан
    r=lambda X,Y,Z:np.maximum(np.sqrt((Y-1.108)**2+(Z+.172)**2)-.040-.0016*np.cos(np.arctan2(Y-1.108,Z+.172)*3+np.sqrt((Y-1.108)**2+(Z+.172)**2)*260),np.abs(X)-.118)
    s_=lambda X,Y,Z:np.maximum(np.sqrt((Y-1.108)**2+(Z+.172)**2)-.0445,np.abs(np.abs(X)-.070)-.010); h.part(lambda X,Y,Z:np.minimum(r(X,Y,Z),s_(X,Y,Z)),(-.14,1.05,-.23),(.14,1.17,-.115),{'chest':.4,'spine2':.6},(0.,.7,0),[(lambda X,Y,Z:np.abs(np.abs(X)-.070)-.010,METAL)],mid=True,vox=.0028,name='bedroll')
    q=sh(.004); q.box((0,1.385,-.168),(.082,.020,.040),.012); q.box((.045,1.352,-.206),(.012,.030,.006),.003); q.box((-.045,1.352,-.206),(.012,.030,.006),.003); q.box((-.108,1.285,-.150),(.022,.050,.026),.008); h.part(solid(q),(-.15,1.22,-.23),(.12,1.42,-.10),CH,SUIT,[(lambda X,Y,Z:np.maximum(np.abs(Y-1.342)-.006,Z+.205),METAL),(lambda X,Y,Z:Y-9,TRIM)],mid=True,vox=.0026,name='flap')

def warden():  # Страж: ровный нанокостюм, широкое V-забрало
    h=Hero(b=1.12,arm=1.10,leg=1.07,chest=1.05,waist=1.03); hands(h); boots(h,1.06); legs(h); belt(h,pouch=False); arms(h); pauldron(h,0); torso(h,0,core=2); pack(h,0); neckguard(h); second(h,1); hoses(h,1)
    S=skull(); S.box((0,1.800,-.01),(.018,.014,.085),.010,.014); S.box((.052,1.605,.082),(.018,.026,.026),.010,.016,(0,28,10)); S.box((-.052,1.605,.082),(.018,.026,.026),.010,.016,(0,-28,-10))
    V=[(0,1.668),(.030,1.655),(.078,1.690),(.104,1.735),(.098,1.752),(.055,1.732),(0,1.724)]
    jaw=lambda X,Y,Z:Y-(1.650+.35*np.abs(X)); vent=lambda X,Y,Z,d:np.maximum(np.maximum(np.abs((Y+.25*np.abs(X))%.012-.006)-.0022,np.maximum(np.abs(np.abs(X)-.030)-.014,np.abs(Y-1.595)-.022)),np.maximum(-(d+.010),-Z+.06))
    head(h,S,V,[(lambda X,Y,Z:np.maximum(np.abs(X)-.017,1.765-Y),TRIM),(lambda X,Y,Z:np.maximum(jaw(X,Y,Z),.03-Z),METAL)],[groove(jaw,.0042,.005),groove(lambda X,Y,Z:np.abs(X)-.024+.0*Y,.0038,.0035),vent]); side_disc(h); return h
def hammer():  # Молот: громада с щелью
    h=Hero(b=1.2,arm=1.16,leg=1.12,waist=1.14,chest=1.08); hands(h,big=1.16); boots(h,1.18); legs(h,.022,1,1,1); belt(h,pouch=False); arms(h,.020,0,0,bigf=1.15); pauldron(h,1,1.2); torso(h,1,.024,core=1); pack(h,1); neckguard(h); second(h,2); hoses(h); stacks(h); bandolier(h,5)
    S=sh(.022); S.box((0,1.685,.005),(.094,.098,.106),.062); S.ell((0,1.715,-.005),(.096,.098,.108)); S.box((0,1.615,.055),(.075,.050,.062),.022); S.box((0,1.745,.095),(.078,.018,.030),.010,.008,(12,0,0)); S.box((.078,1.605,.045),(.022,.030,.040),.010,.006); S.box((-.078,1.605,.045),(.022,.030,.040),.010,.006)
    V=[(0,1.686),(.040,1.690),(.086,1.700),(.090,1.722),(0,1.716)]
    vent=lambda X,Y,Z,d:np.maximum(np.maximum(np.abs(X%.016-.008)-.003,np.maximum(np.abs(X)-.050,np.abs(Y-1.612)-.024)),np.maximum(-(d+.012),-Z+.06))
    head(h,S,V,[(lambda X,Y,Z:np.maximum(np.maximum(np.abs(X)-.056,np.abs(Y-1.612)-.031),.08-Z),METAL),(lambda X,Y,Z:np.maximum(np.abs(np.abs(X)-.040)-.010,1.762-Y),TRIM)],[vent,groove(lambda X,Y,Z:np.abs(X)-.028,.003,.004),groove(lambda X,Y,Z:Y-1.660,.0035,.005)])
    q=lambda X,Y,Z:np.minimum(cyl(X,Y,Z,(.062,1.590,.105),(.55,-.15,1),.022,.022,.005),cyl(X,Y,Z,(.068,1.588,.118),(.55,-.15,1),.016,.020,.003)); h.part(q,(.02,1.55,.05),(.12,1.64,.18),HD,METAL,[(lambda X,Y,Z:.138-Z-.3*X+.012,TRIM)],vox=.0018,name='filter')
    c=lambda X,Y,Z:np.maximum(cham(boxd(X,Y,Z,v(0,1.475,-.045),v(.150,.062,.110),.03),0*X-1,0),-boxd(X,Y,Z,v(0,1.53,-.015),v(.122,.12,.115),.03)); h.part(c,(-.18,1.38,-.18),(.18,1.56,.10),CH,PLATE,[(lambda X,Y,Z:1.525-Y,TRIM)],mid=True,name='gorget'); side_disc(h,1.70,-.005,.100,.026); return h
def shade():   # Тень: узкий, капюшон и вертикальные щели
    h=Hero(b=.92,arm=.90,leg=.93,waist=.92,chest=.95); hands(h,True,.92); boots(h,.93); legs(h,.010,2,2,2); belt(h,2,True); arms(h,.010,1,2,bigf=.95); pauldron(h,3,.92); torso(h,2,.011,core=0); neckguard(h); second(h,0,trap=False); cape(h); holster(h,-1)
    S=skull(.090,.130,.114,.050,.082); S.ell((0,1.605,.080),(.032,.040,.026))
    V=[(.014,1.688),(.030,1.672),(.074,1.704),(.080,1.722),(.040,1.712)]
    ridge=lambda X,Y,Z:np.maximum(np.abs(X)-.004,-Z+.02)
    head(h,S,V,[(lambda X,Y,Z:np.maximum(np.maximum(np.abs(X)-.030-.35*np.maximum(1.70-Y,0),Y-1.700),.03-Z),METAL)],[groove(lambda X,Y,Z:np.maximum(np.abs(X)-.034-.35*np.maximum(1.70-Y,0),.03-Z),.003,.004),groove(lambda X,Y,Z:np.abs(X)-.0,.0040,.0035)],vd=.005)
    # капюшон
    H=sh(.03); H.ell((0,1.700,-.010),(.116,.146,.138)); H.cone((0,1.77,-.05),(0,1.66,-.125),.060,.045); H.cone((0,1.56,-.03),(0,1.47,-.045),.105,.135,flat=((0,0,1),.85))
    hood=lambda X,Y,Z:np.maximum(np.maximum(np.maximum(H.ev(X,Y,Z),-(H.ev(X,Y,Z)+.010)),-np.maximum(np.sqrt((X/.098)**2+((Y-1.672)/.118)**2)-1,-(Z-.0+.35*(Y-1.8)))*.09),-(Y-1.452+.12*np.cos(X*22)*.1))
    h.part(hood,(-.18,1.43,-.22),(.18,1.87,.16),{'head.001':.6,'neck':.4},SUIT,[(lambda X,Y,Z:np.maximum(1.0*(.012-(Z+.35*(Y-1.8)))-.018,0*Z-1),TRIM)],mid=True,vox=.0021,name='hood'); return h
def spark():   # Искра: разведчица, цельное стекло
    h=Hero(b=.80,arm=.84,leg=.95,waist=.84,chest=.88,fem=True); hands(h,False,.86); boots(h,.90); legs(h,.010,0,0,2); belt(h); arms(h,.010,0,1,bigf=.92); pauldron(h,0,.84); torso(h,3,.011,core=0); pack(h,0); neckguard(h); second(h,0); hoses(h); fins(h)
    S=sh(.028); S.ell((0,1.695,.004),(.097,.122,.122)); S.ell((0,1.625,.052),(.060,.055,.060))
    V=[(0,1.628),(.030,1.632),(.070,1.668),(.093,1.715),(.088,1.752),(.050,1.776),(0,1.782)]
    head(h,S,V,[(lambda X,Y,Z:np.maximum(np.abs(np.abs(X)-.032)-.008,Z-.02),TRIM),(lambda X,Y,Z:np.maximum(Y-1.622,.03-Z),METAL)],[groove(lambda X,Y,Z:Z+.012+.3*(Y-1.7),.003,.004)],vd=.003,glow_line=lambda X,Y,Z:np.maximum(np.abs(Y-1.716-.10*np.abs(X))-.0045,np.abs(np.abs(X)-.045)-.030))
    for s,a in((0,.0),):
        q=sh(.002); q.add(lambda X,Y,Z:np.maximum(poly([(-.040,1.665),(.030,1.660),(.012,1.705),(-.085,1.800),(-.070,1.735)],Z,Y),np.abs(X-.102-.05*(Y-1.67))-.005),(.08,1.64,-.12),(.13,1.82,.05)); h.part(solid(q),(.08,1.63,-.12),(.13,1.83,.05),HD,PLATE,[(region([(-.050,1.725),(-.030,1.720),(-.075,1.785)],SIDE),TRIM)],vox=.0018,name='earfin')
    side_disc(h,1.672,.0,.100,.022); return h
def blade():   # Клинок: маска, рога, ряды пластин
    h=Hero(b=1.04,arm=1.02,leg=1.02,waist=1.0); hands(h,True,1.02); boots(h,1.02); legs(h,.015,2,1,0); belt(h,2,False,1); arms(h,.014,1,2); pauldron(h,2); torso(h,0,.016,core=1); neckguard(h); second(h,1,trap=False); katana(h); sash(h)
    S=skull(.099,.128,.120,.058,.082); S.box((.040,1.735,.108),(.044,.010,.018),.006,.008,(0,18,16)); S.box((-.040,1.735,.108),(.044,.010,.018),.006,.008,(0,-18,-16)); S.cone((0,1.66,.118),(0,1.615,.128),.010,.014,.012); S.cone((.045,1.63,.095),(.012,1.572,.118),.016,.010,.010); S.cone((-.045,1.63,.095),(-.012,1.572,.118),.016,.010,.010)
    V=[(.016,1.690),(.046,1.688),(.078,1.708),(.080,1.728),(.046,1.716),(.018,1.704)]
    teeth=lambda X,Y,Z,d:np.maximum(np.maximum(np.abs(np.abs(X)%.013-.0065)-.0028,np.maximum(np.abs(X)-.034,np.abs(Y-1.598-.6*np.abs(X))-.012)),np.maximum(-(d+.009),-Z+.05))
    head(h,S,V,[(lambda X,Y,Z:np.maximum(Y-1.722-.25*np.abs(X),.045-Z),TRIM)],[teeth,groove(lambda X,Y,Z:np.maximum(Y-1.726-.25*np.abs(X),.040-Z),.003,.004)],vd=.005)
    q=sh(.004); 
    for a,b,r0,r1 in(((.030,1.775,.095),(.075,1.830,.105),.012,.010),((.075,1.830,.105),(.098,1.900,.085),.010,.0015)): q.cone(a,b,r0,r1,.004,flat=((0,0,1),.5))
    h.part(solid(q),(.0,1.74,.05),(.13,1.93,.14),HD,TRIM,vox=.0018,name='horn')
    q=sh(.003); q.box((0,1.788,.098),(.026,.026,.008),.005,None,(-24,0,0)); q.box((0,1.788,.106),(.012,.014,.006),.003,None,(-24,0,0)); h.part(solid(q),(-.05,1.74,.06),(.05,1.84,.14),HD,METAL,[(lambda X,Y,Z:np.maximum(np.abs(X)-.009,np.abs(Y-1.79)-.010),GLOW)],mid=True,vox=.0018,name='crest')
    for i in range(3):  # назатыльник
        g=lambda X,Y,Z,i=i:np.maximum(np.maximum(np.maximum(np.abs(np.sqrt(X*X+(Z*.95)**2)-(.112+.016*i)+.35*(Y-1.615+.040*i))-.004,np.abs(Y-1.615+.040*i)-.022),Z-.030),-1)
        h.part(g,(-.18,1.48,-.18),(.18,1.66,.06),HD,PLATE,[(lambda X,Y,Z,i=i:Y-(1.615-.040*i-.013),TRIM)],mid=True,vox=.0026,name='shikoro%d'%i)
    return h
def ranger():  # Рейнджер: тактический, четыре линзы
    h=Hero(b=1.04,arm=1.0,leg=1.02,waist=1.05); hands(h); boots(h,1.06); legs(h,.014,1,0,2,False); belt(h,2,True); arms(h,.012,0,1); pauldron(h,4); torso(h,4,.022,False,3); pack(h,2); neckguard(h); second(h,0,trap=False); scarf(h); holster(h,-1); bandolier(h,4); roll(h)
    straps(h,[(.095,1.41,1),(.088,1.24,1)],.015,.026,CH,1.33,'rigstrap')
    S=skull(.096,.122,.116,.058,.070); s,r,g,vis=helmet(S,[(0,1.655),(.085,1.665),(.088,1.735),(0,1.735)],.010)
    h.part(s,*HB,HD,SUIT,mid=True,vox=.0024,name='mask'); h.part(g,*HB,HD,GLASS,mid=True,name='maskglass')
    T=lambda X,Y,Z:S.ev(X,Y,Z)-.016
    cap=lambda X,Y,Z:np.maximum(np.maximum(cham(T(X,Y,Z),np.where(Z>.03,1.735-Y,1.735-.62*np.minimum(.03-Z,.10)*(np.abs(Z)<9)-Y),.004),-(T(X,Y,Z)+.012)),-np.maximum(np.abs(np.abs(X)-.030)-.0025,-(T(X,Y,Z)+.004)))
    h.part(cap,*HB,HD,PLATE,[(lambda X,Y,Z:np.maximum(np.abs(X)-.026,1.80-Y),TRIM)],mid=True,name='cap')
    q=sh(.003); q.box((.108,1.735,.0),(.008,.012,.050),.004); q.box((.106,1.668,.0),(.016,.034,.026),.012); h.part(solid(q),(.07,1.60,-.07),(.15,1.77,.07),HD,METAL,vox=.002,name='rail')
    def nvg(X,Y,Z):
        d=boxd(X,Y,Z,v(0,1.775,.128),v(.020,.022,.016),.005); d=np.minimum(d,boxd(X,Y,Z,v(0,1.742,.146),v(.066,.007,.010),.004))
        for x,a in((.021,0),(.058,.35)): d=np.minimum(d,np.minimum(cyl(np.abs(X),Y,Z,(x,1.712,.150),(a,0,1),.0165,.030,.003),cyl(np.abs(X),Y,Z,(x+a*.02,1.712,.172),(a,0,1),.0185,.010,.003)))
        return d
    lens=lambda X,Y,Z:np.minimum((np.abs(X)-.021)**2+(Y-1.712)**2,(np.abs(X)-.070)**2+(Y-1.712)**2)-.0135**2
    h.part(nvg,(-.11,1.67,.08),(.11,1.82,.22),HD,METAL,[(lambda X,Y,Z:np.maximum(lens(X,Y,Z),.1795-Z-.33*np.maximum(np.abs(X)-.045,0)*-1-.0*X),GLOW)],mid=True,vox=.0018,name='nvg')
    b=lambda X,Y,Z:np.minimum(cyl(X,Y,Z,(0,1.605,.112),(0,-.25,1),.026,.018,.005),cyl(np.abs(X),Y,Z,(.044,1.592,.092),(.8,-.2,1),.020,.020,.004)); h.part(b,(-.10,1.55,.05),(.10,1.65,.16),HD,METAL,[(lambda X,Y,Z:np.maximum(np.abs(X)-.012,.126-Z),TRIM)],mid=True,vox=.0018,name='respirator')
    q=sh(.004)   # подсумки
    for x in(.038,.090): q.box((x,1.165,.118-.10*x),(.022,.040,.016),.006,None,(0,12 if x>.05 else 0,0)); q.box((x,1.196,.122-.10*x),(.023,.012,.018),.004,None,(0,12 if x>.05 else 0,0))
    h.part(solid(q),(.0,1.10,.07),(.14,1.23,.17),{'chest':.8,'spine2':.2},SUIT,[(lambda X,Y,Z:np.maximum(np.abs(Y-1.178)-.004,.12-Z),METAL)],vox=.0024,name='mags')
    q=sh(.004); q.box((.098,1.335,.095),(.017,.034,.013),.005); q.cone((.108,1.36,.09),(.112,1.45,.075),.0055,.0045); h.part(solid(q),(.06,1.28,.05),(.14,1.48,.13),CH,METAL,[(lambda X,Y,Z:np.maximum(np.abs(Y-1.350)-.006,.106-Z),GLOW)],vox=.002,name='radio')
    for z0 in(1,):
        f=h.form; st=lambda X,Y,Z:np.maximum(np.maximum(np.maximum(f.ev(X,Y,Z)-.016,np.abs(X-.088)-.022),1.30-Y),-(f.ev(X,Y,Z)+.004)); h.part(st,(.04,1.28,-.16),(.14,1.48,.14),{'chest':.8,'shoulder.L':.2},SUIT,vox=.003,name='strapsh')
    return h
ALL=dict(warden=warden,hammer=hammer,shade=shade,spark=spark,blade=blade,ranger=ranger)
if __name__=='__main__':
    import pickle
    n=sys.argv[1]; k=float(sys.argv[2]) if len(sys.argv)>2 else 1.
    h=ALL[n]()
    for p in h.parts: p['vox']*=k
    pickle.dump(build(h),open('out/%s.pkl'%n,'wb'))
