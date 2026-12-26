"""Карты -> цвет, шероховатость, нормали. Настоящая военная краска: сколы, грязь, подтёки, выцветание."""
import numpy as np
# основная, вторая, металл, вставка, камуфляж 0..1, износ
PAL=dict(trooper=((.115,.125,.105),(.055,.060,.058),(.30,.15,.03),.5,1.),sniper=((.19,.165,.12),(.085,.078,.062),(.32,.10,.04),.9,.9),phantom=((.030,.031,.036),(.016,.016,.020),(.10,.09,.12),0,.7),reaper=((.050,.052,.060),(.022,.022,.026),(.22,.03,.025),0,1.1),
 ravager=((.135,.075,.055),(.060,.050,.046),(.34,.22,.06),0,1.5),mender=((.24,.245,.235),(.085,.09,.09),(.32,.20,.04),0,1.),jammer=((.095,.105,.115),(.045,.050,.058),(.25,.18,.05),.5,.9),siege=((.13,.13,.105),(.065,.062,.050),(.33,.19,.04),.9,1.3),charger=((.16,.115,.075),(.062,.052,.044),(.33,.22,.05),0,1.7),
 oracle=((.27,.275,.27),(.065,.068,.075),(.28,.21,.10),0,.6),titan=((.115,.105,.095),(.050,.046,.044),(.36,.19,.035),.6,1.2),arachna=((.050,.055,.052),(.024,.026,.027),(.24,.05,.03),0,1.),dread=((.105,.115,.125),(.050,.054,.060),(.33,.17,.04),0,.9),
 robot=((.16,.055,.040),(.055,.050,.050),(.34,.20,.05),0,1.3),spider=((.105,.110,.108),(.042,.044,.047),(.34,.19,.03),.3,1.1),drone=((.14,.145,.15),(.040,.042,.046),(.32,.18,.03),0,.8),strider=((.125,.13,.115),(.052,.054,.052),(.34,.19,.03),.8,1.1))
DEC=dict()
def hsh(i,j,k,s):
    n=(i*374761393+j*668265263+k*2147483647+s*974711)&0xffffffff; n=((n^(n>>13))*1274126177)&0xffffffff; return ((n^(n>>16))&0xffff)/65535.
def noise(P,f,s=0):
    q=P*f; i=np.floor(q).astype(np.int64); t=q-i; t=t*t*(3-2*t); r=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1): r=r+hsh(i[...,0]+a,i[...,1]+b,i[...,2]+c,s)*(t[...,0] if a else 1-t[...,0])*(t[...,1] if b else 1-t[...,1])*(t[...,2] if c else 1-t[...,2])
    return r.astype(np.float32)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def run(name,DST):
    import bpy
    m=np.load('out/%s_maps.npz'%name); g=lambda k:m[k].astype(np.float32); C=g('col'); P=g('pos'); tone=g('tone'); cur=g('cur'); ao=g('ao'); H=float(m['hi'][1]-m['lo'][1]); lo=float(m['lo'][1]); k=2.0/H if name not in('arachna','dread') else .8/H*3; Pn=P*k   # всё как у солдата ростом 2 м
    main,second,acc,camo,wear=PAL[name]; main,second,acc=[np.array(q,np.float32) for q in(main,second,acc)]
    typ=C[...,0:1]; plate=ss(.55,.95,typ); dark=ss(.45,.05,typ); metal=np.clip(1-plate-dark,0,1); ac=C[...,1:2]; sub=C[...,2:3]
    n1=noise(Pn,3.1,1); n2=noise(Pn,9.,2); n3=noise(Pn,31.,3); n4=noise(Pn,95.,4); st=noise(Pn*np.array((42.,3.5,42.),np.float32),1.,5)
    base=main*(1-sub)+second*sub
    if camo: b=ss(.50,.55,noise(Pn,4.6,7)*.75+n2*.25)[...,None]*camo; base=base*(1-b*(1-sub))+(main*.45+second*.4)*b*(1-sub); b=ss(.60,.64,noise(Pn,6.,9)*.8+n2*.2)[...,None]*camo; base=base*(1-b*(1-sub))+main*1.55*b*(1-sub)
    t=(.72+.56*tone)[...,None]*(.88+.24*n2)[...,None]; col=base*t*plate+acc*(.8+.3*n2)[...,None]*0
    col=col*(1-ac*plate)+acc*(.75+.35*n3)[...,None]*ac*plate
    gun=np.array((.085,.087,.092),np.float32)*(.75+.5*tone)[...,None]*(.85+.3*n3)[...,None]; chrome=np.array((.42,.42,.41),np.float32); col+=metal*(gun*(1-ac)+chrome*ac*(.8+.3*n4)[...,None]); col+=dark*np.array((.022,.023,.025),np.float32)*(.8+.5*n3)[...,None]
    edge=np.clip((cur-.5)*3.4+.5,0,1); chip=ss(.38,.66,n3*.55+n2*.45); worn=ss(.63,.80,edge+(n4-.5)*.42)*(.22+.78*chip)*min(wear,1.6); spots=ss(.735,.77,n3*.6+n4*.4)*ss(.45,.7,n2)*.8*wear; worn=np.clip(np.maximum(worn,spots),0,1)[...,None]
    prim=ss(0,.35,worn); bare=ss(.35,.8,worn); col=col*(1-prim*plate*.6)+np.array((.10,.075,.055),np.float32)*prim*plate*.6; steel=np.array((.33,.325,.315),np.float32)*(.8+.4*n4)[...,None]; hard=bare*(plate*.85+metal*.55); col=col*(1-hard)+steel*hard
    cav=ss(.5,.28,cur)*.6+ss(.85,.35,ao)*.55; grime=np.clip(cav+ss(.58,.9,st)*.30*ss(.3,.7,n1+.15)+ss(.62,.8,n1)*.18,0,1)[...,None]; col*=1-grime*.68
    rust=(ss(.52,.75,n2*.5+n3*.5)*cav)[...,None]*min(wear,1.3)*.55*(1-dark); col=col*(1-rust)+np.array((.16,.065,.025),np.float32)*rust
    low=ss(lo+H*.30,lo,P[...,1])*(.35+.65*n2)
    if name in('dread','drone','oracle'): low=low*0
    low=low[...,None]*.62; col=col*(1-low)+np.array((.17,.145,.115),np.float32)*low
    col*=(.62+.38*ao)[...,None]
    rough=(plate[...,0]*(.56+.12*n3+.08*st)+metal[...,0]*(.40+.18*n4-.12*ac[...,0])+dark[...,0]*(.74+.1*n4)); rough=rough*(1-hard[...,0]*.5)+.34*hard[...,0]*.5+grime[...,0]*.16+low[...,0]*.25+rust[...,0]*.2
    met=plate[...,0]*.30+metal[...,0]*.85; met=met*(1-hard[...,0])+.95*hard[...,0]; met*=(1-rust[...,0]*.8)*(1-low[...,0]*.8)*(1-grime[...,0]*.35)
    N=g('nor'); fine=(noise(Pn,150.,11)-.5)
    gx=np.diff(fine,axis=1,append=fine[:,-1:])*.10; gy=np.diff(fine,axis=0,append=fine[-1:])*.10; same=(np.abs(gx)<.05)&(np.abs(gy)<.05); N=N.copy(); N[...,0]+=gx*same; N[...,1]+=gy*same
    def srgb(x): x=np.clip(x,0,1); return np.where(x<.0031308,x*12.92,1.055*x**(1/2.4)-.055)
    def save(px,fn):
        h,w=px.shape[:2]; i=bpy.data.images.new(fn,w,h,alpha=False); i.colorspace_settings.name='Non-Color'; q=np.ones((h,w,4),np.float32); q[...,:3]=np.clip(px,0,1); i.pixels.foreach_set(q.ravel()); i.filepath_raw=DST+'/%s_%s.jpg'%(name,fn); i.file_format='JPEG'; bpy.context.scene.render.image_settings.quality=93; i.save(quality=93)
    save(srgb(col),'albedo'); save(np.stack([ao,np.clip(rough,.05,1),np.clip(met,0,1)],2),'orm'); save(N,'normal')
