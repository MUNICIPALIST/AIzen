"""Грунты карты: настоящие камешки, листья и комья разложены на плитке 4x4 м и сняты сверху.
blender -b --factory-startup -P soil.py -- имя размер папка"""
import bpy,sys,os,time,math
import numpy as np
from mathutils import noise as mn
a=sys.argv[sys.argv.index('--')+1:]; name=a[0]; size=int(a[1]); DST=a[2]; T0=time.time(); S=4.0
rs=np.random.RandomState({'mud':3,'clay':5,'forest':8,'basalt':13,'alien':21}[name])
def log(*x): print('S %4.0f'%(time.time()-T0),name,*x,flush=True)
# --- бесшовный шум из случайных волн
def fbm(n,lo,hi,p,seed):
    r=np.random.RandomState(seed); k=np.fft.fftfreq(n,1/n); kx,ky=np.meshgrid(k,k); q=np.hypot(kx,ky); q[0,0]=1; amp=np.where((q>=lo)&(q<=hi),q**-p,0); z=np.fft.ifft2(amp*np.exp(2j*np.pi*r.rand(n,n))).real; return (z/z.std())
def worley(n,m,seed,jit=.9):
    """плитка с ячейками: расстояние до ближайшей и до второй, номер ячейки"""
    r=np.random.RandomState(seed); P=(np.stack(np.meshgrid(np.arange(m),np.arange(m)),-1)+.5+(r.rand(m,m,2)-.5)*jit)/m; g=(np.arange(n)+.5)/n; X,Y=np.meshgrid(g,g); cx=(X*m).astype(int); cy=(Y*m).astype(int); f1=np.full((n,n),9.); f2=np.full((n,n),9.); idx=np.zeros((n,n),int)
    for dx in(-2,-1,0,1,2):
        for dy in(-2,-1,0,1,2):
            ix,iy=(cx+dx)%m,(cy+dy)%m; q=P[iy,ix]; ex=X-q[...,0]; ey=Y-q[...,1]; ex-=np.round(ex); ey-=np.round(ey); d=np.hypot(ex,ey)*m; n1=d<f1; f2=np.where(n1,f1,np.minimum(f2,d)); idx=np.where(n1,iy*m+ix,idx); f1=np.where(n1,d,f1)
    return f1,f2,idx
sm=lambda lo,hi,x:(lambda t:t*t*(3-2*t))(np.clip((x-lo)/(hi-lo),0,1))
mix=lambda a_,b_,t:np.asarray(a_)*(1-t[...,None])+np.asarray(b_)*t[...,None]
VV=[];QQ=[];CC=[];nv=0
def add(V,Q,C):
    global nv
    VV.append(V.astype(np.float32)); QQ.append(Q+nv); CC.append(np.broadcast_to(C,(len(V),4)).astype(np.float32)); nv+=len(V)
N=1024
def field(h,col,rough):
    # края заходят за плитку, чтобы шов не был виден
    e=40; ix=np.arange(-e,N+e+1); H=h[np.ix_(ix%N,ix%N)]; C=np.concatenate([col,rough[...,None]],-1)[np.ix_(ix%N,ix%N)]; X,Y=np.meshgrid((ix+.5)/N*S,(ix+.5)/N*S); n=len(ix); V=np.stack([X,Y,H],-1).reshape(-1,3); i=np.arange(n*n).reshape(n,n); Q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); add(V,Q,C.reshape(-1,4)); return h
def hgt(h,x,y): return h[(y/S*N).astype(int)%N,(x/S*N).astype(int)%N]
bpy.ops.wm.read_factory_settings(use_empty=True)
def ico(sub):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1); o=bpy.context.object; V=np.array([v.co[:] for v in o.data.vertices]); Q=np.array([p.vertices[:] for p in o.data.polygons]); bpy.data.objects.remove(o); return V,np.concatenate([Q,Q[:,2:]],1)
ICO=ico(3); ICO2=ico(2)
def stones(sharp,k):
    out=[]
    for i in range(k):
        V=ICO[0].copy(); off=rs.rand(3)*50
        for _ in range(9 if sharp else 5): n=rs.normal(size=3); n/=np.linalg.norm(n); d=V@n; lim=rs.uniform(.45,.8) if sharp else rs.uniform(.7,.95); V-=np.maximum(d-lim,0)[:,None]*n*(.96 if sharp else .7)
        f=np.array([mn.fractal((v*1.7+off).tolist(),1,2,4) for v in V]); V*=(1+f*.09)[:,None]; V*=np.array([1,rs.uniform(.6,.95),rs.uniform(.45,.75)]); out.append(V)
    return out
def rot(n):
    t=rs.rand(n)*2*np.pi; ax=rs.normal(size=(n,2))*.35; c,s=np.cos(t),np.sin(t); Rz=np.zeros((n,3,3)); Rz[:,0,0]=c;Rz[:,0,1]=-s;Rz[:,1,0]=s;Rz[:,1,1]=c;Rz[:,2,2]=1
    Rx=np.zeros((n,3,3)); Rx[:,0,0]=1; Rx[:,1,1]=np.cos(ax[:,0]);Rx[:,1,2]=-np.sin(ax[:,0]);Rx[:,2,1]=np.sin(ax[:,0]);Rx[:,2,2]=np.cos(ax[:,0]); return Rz@Rx
def scatter(shapes,Q,count,smin,smax,power,h,sink,colors,rough,mask=None,tilt=1.,shade=None):
    """кладёт копии на землю; у края повторяет их с другой стороны"""
    n=count; xy=rs.rand(n*3,2)*S
    if mask is not None: xy=xy[rs.rand(len(xy))<hgt(mask,xy[:,0],xy[:,1])]
    xy=xy[:n]; n=len(xy); sz=smin*(smax/smin)**(rs.rand(n)**power); R=rot(n); z=hgt(h,xy[:,0],xy[:,1]); cols=np.asarray(colors)[rs.randint(len(colors),size=n)]*rs.uniform(.72,1.25,(n,1)); which=rs.randint(len(shapes),size=n)
    for w in range(len(shapes)):
        i=np.nonzero(which==w)[0]
        if not len(i): continue
        B=shapes[w]; V=np.einsum('nij,vj->nvi',R[i],B)*sz[i][:,None,None]; V[...,:2]+=xy[i][:,None]; V[...,2]+=(z[i]-sink*sz[i])[:,None]; C=np.repeat(cols[i][:,None],len(B),1)
        if shade is not None: C=C*shade[None,:,None]
        C=np.concatenate([C,np.full(C.shape[:2]+(1,),rough)],-1)
        for dx in(-S,0,S):
            for dy in(-S,0,S):
                m=(V[...,0].max(1)+dx>-.15)&(V[...,0].min(1)+dx<S+.15)&(V[...,1].max(1)+dy>-.15)&(V[...,1].min(1)+dy<S+.15)
                if not m.any(): continue
                v=V[m]+np.array([dx,dy,0]); k=len(v); add(v.reshape(-1,3),(Q[None]+np.arange(k)[:,None,None]*len(B)).reshape(-1,4),C[m].reshape(-1,4))
def leaf(l,w,curl,lobes):
    """лист: сетка с прожилкой, загнутая чашкой"""
    nu,nv_=13,7; u=np.linspace(0,1,nu); v=np.linspace(-1,1,nv_); U,W=np.meshgrid(u,v,indexing='ij'); prof=np.sin(np.pi*np.clip(U*.96+.02,0,1)**.8)*(1+.28*lobes*np.sin(U*np.pi*7)*np.abs(W)); X=(U-.5)*l; Y=W*w*prof; Z=curl*(W**2*w*.7*prof+(U-.5)**2*l*.8)+.02*l*np.sin(U*17)*np.abs(W); V=np.stack([X,Y,Z],-1).reshape(-1,3); i=np.arange(nu*nv_).reshape(nu,nv_); Q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4); sh=(1.1-.32*np.exp(-(W*9)**2)-.12*np.abs(W)).reshape(-1); return V,Q,sh
def stick(bend,n=9,k=6,r0=.03,r1=.018):
    t=np.linspace(-.5,.5,n); c=np.cumsum(rs.normal(size=(n,2))*bend/n,0); c-=c.mean(0); A=np.linspace(0,2*np.pi,k,endpoint=False); V=np.stack([np.repeat(t,k),(c[:,:1]+np.linspace(r0,r1,n)[:,None]*np.cos(A)).ravel(),(c[:,1:]*.4+np.linspace(r0,r1,n)[:,None]*np.sin(A)).ravel()],1); i=np.arange(n*k).reshape(n,k); j=np.roll(i,-1,1); return V,np.stack([i[:-1],j[:-1],j[1:],i[1:]],-1).reshape(-1,4)
big=fbm(N,1,5,1.2,1); mid=fbm(N,4,40,1.5,2); fine=fbm(N,20,400,1.35,3); grit=fbm(N,90,500,.6,4)
if name=='mud':
    cl1,cl2,_=worley(N,34,6); clump=np.clip(1-cl1*1.25,0,1)**.6; wet=sm(-.1,-1.1,big*.7+mid*.5)
    h=big*.022+mid*.011*(1-wet*.7)+fine*.0035*(1-wet*.8)+clump*.020*(1-wet)*sm(-.5,1,fbm(N,3,12,1,9)); lvl=np.quantile(h,.10); h=np.maximum(h,lvl)+0
    base=mix([.15,.108,.070],[.245,.185,.125],sm(-1.3,1.5,mid+fine*.5)); base=mix(base,[.085,.062,.042],wet*.75); base*=(1+grit*.07)[...,None]; rough=np.clip(.92-wet*.45-(h<=lvl+1e-4)*.3,.16,1); field(h,base,rough)
    st=stones(0,5); sc=[(.30,.27,.23),(.22,.20,.18),(.36,.31,.25)]; scatter(st,ICO[1],420,.012,.055,2.2,h,.15,sc,.8); scatter([v for v in stones(0,3)],ICO[1],1500,.004,.011,1,h,.1,sc,.85)
    for _ in range(4): v,q=stick(.12,7,4,.012,.006); scatter([v],q,170,.05,.17,1,h,-.03,[(.40,.32,.19),(.31,.24,.14)],.85)
elif name=='clay':
    warp=fbm(N,2,14,1.4,7); f1,f2,idx=worley(N,17,5,.95); g1,g2,jd=worley(N,41,15); e=(f2-f1)+fine*.022+mid*.03; e2=(g2-g1)+fine*.03; crack=sm(.10,.02,e); crack2=sm(.08,.02,e2)*.4*sm(-.3,.7,warp); r=np.random.RandomState(4); tone=r.rand(17*17)[idx]; lift=(1-np.exp(-np.clip(e,0,1)*5))*.016+(1-sm(0,.5,e))*.004*0; sand=sm(.15,1.0,fbm(N,2,9,1.3,11)+big*.4)
    g=np.arange(N)/N*2*np.pi; X,Y=np.meshgrid(g,g); rip=np.sin(X*9+Y*22+warp*1.3+big*.7)*.5+.5; hs=.018+rip**1.4*.013+fine*.0009; hc=lift-crack*.026-crack2*.010+tone*.006+fine*.0011; h=np.maximum(hc,hs*sand+(sand-1)*.045)+big*.012; on=sm(-.004,.006,hs*sand+(sand-1)*.045-hc)
    cl=mix([.47,.285,.175],[.60,.40,.26],np.clip(tone*.8+mid*.12,0,1)); cl=mix(cl,[.20,.105,.065],np.maximum(crack,crack2)); sd=mix([.56,.345,.20],[.72,.49,.31],np.clip(rip*.7+fine*.08+.1,0,1)); base=cl*(1-on[...,None])+sd*on[...,None]; base*=(1+grit*.055)[...,None]; field(h,base,np.full((N,N),.93)); sc=[(.42,.24,.16),(.55,.38,.27),(.30,.17,.12),(.62,.50,.40)]; scatter(stones(1,6),ICO[1],330,.010,.060,2.6,h,.12,sc,.85); scatter(stones(0,4),ICO[1],1900,.0035,.010,1,h,.05,sc,.9)
    for _ in range(3): v,q=stick(.2,8,4,.013,.005); scatter([v],q,16,.08,.22,1,h,-.03,[(.42,.33,.22)],.85)
elif name=='forest':
    moss=sm(.1,.95,fbm(N,2,10,1.2,12)+fine*.12); g1,_,_=worley(N,120,8); tuft=np.clip(1-g1*1.1,0,1)
    h=big*.020+mid*.010+fine*.004+moss*(.012+tuft*.013); base=mix([.085,.058,.036],[.175,.122,.076],sm(-1.2,1.6,mid+fine*.7)); mc=mix([.040,.052,.018],[.118,.140,.045],np.clip(tuft*.9+fine*.10,0,1)); base=base*(1-moss[...,None])+mc*moss[...,None]; base*=(1+grit*.09)[...,None]; field(h,base,np.full((N,N),.93)); bare=1-moss*.72
    scatter(stones(0,4),ICO[1],90,.015,.075,2,h,.25,[(.24,.23,.20),(.17,.165,.15)],.8,bare)
    v,q=stick(.02,3,3,.011,.004); scatter([v],q,15000,.045,.10,1,h,-.03,[(.30,.165,.070),(.225,.120,.052),(.37,.235,.110),(.16,.10,.05)],.85,bare)
    for _ in range(4): v,q=stick(.3,12,6,.022,.010); scatter([v],q,30,.10,.42,1.4,h,-.035,[(.17,.125,.085),(.24,.185,.13)],.85)
    for lo in(0,0,1,1): v,q,s_=leaf(1,.30+.1*lo,rs.uniform(.25,.9),lo); scatter([v],q,430,.040,.095,1,h,-.08,[(.36,.185,.060),(.28,.130,.045),(.42,.265,.085),(.20,.105,.050),(.23,.20,.060)],.62,bare,shade=s_)
    v,q,s_=leaf(1,.36,.3,0); scatter([v],q,1500,.012,.026,1,h,-.25,[(.085,.125,.032),(.12,.165,.045)],.6,moss*.8+.1,shade=s_)
elif name=='basalt':
    f1,f2,idx=worley(N,11,31,.95); e=f2-f1+fine*.03+mid*.05; crack=sm(.12,.02,e); r=np.random.RandomState(9); tone=r.rand(121)[idx]; g=np.arange(N)/N*2*np.pi; X,Y=np.meshgrid(g,g); w=fbm(N,1,6,1.5,17); rope=(np.sin(X*3+Y*7+w*5.2+tone*9)*.5+.5)**.6; poro=np.clip(1-worley(N,150,3)[0]*2.1,0,1)*sm(-.2,.9,fbm(N,3,20,1,22)); h=big*.026+mid*.012+rope*.016*sm(.05,.5,e)+tone*.020-crack*.045-poro*.008+fine*.0028; ash=sm(.4,1.3,fbm(N,2,12,1.2,40)-rope*.3); h=np.where(ash>0,h*(1-ash*.4),h)
    base=mix([.040,.037,.038],[.110,.103,.102],np.clip(rope*.6+tone*.3+fine*.08,0,1)); base=mix(base,[.115,.060,.042],sm(.7,1.8,mid+w*.5)*.5); base=mix(base,[.022,.018,.018],crack*.85); base=mix(base,[.155,.147,.143],ash*.65); base*=(1+grit*.09)[...,None]; field(h,base,np.clip(.62+ash*.3+poro*.2-rope*.10,.35,1)); sc=[(.075,.070,.070),(.12,.108,.105),(.15,.075,.055),(.05,.047,.048)]; scatter(stones(1,7),ICO[1],520,.010,.085,2.4,h,.12,sc,.75); scatter(stones(1,5),ICO[1],2600,.004,.012,1,h,.05,sc,.85)
else:
    pads=sm(-.2,.7,fbm(N,2,9,1.2,12)+fine*.1); f1,f2,idx=worley(N,46,3,.95); r=np.random.RandomState(2); tone=r.rand(46*46)[idx]; dome=np.sqrt(np.clip(1-(f1/np.clip(f2,.2,2)*.92)**2,0,1)); f3=worley(N,190,7)[0]; h=big*.020+mid*.010+fine*.003+pads*dome*(.010+.030*tone); base=mix([.085,.070,.092],[.155,.130,.160],sm(-1.2,1.6,mid+fine*.6)); c=mix([.040,.090,.088],[.095,.190,.172],np.clip(dome*.7+tone*.45-.15+fine*.05,0,1)); c=mix(c,[.21,.12,.24],(tone>.86).astype(float)*.7*dome); k=pads*sm(.05,.4,dome); base=base*(1-k[...,None])+c*k[...,None]; base*=(1+grit*.07-np.clip(1-f3*1.6,0,1)*.18)[...,None]; field(h,base,.88-.35*k*dome); scatter(stones(1,5),ICO[1],160,.012,.065,2.2,h,.2,[(.20,.16,.25),(.12,.10,.17)],.6); scatter([ICO2[0]*np.array([1,1,.85])],ICO2[1],900,.004,.013,1.5,h,.1,[(.10,.32,.29),(.22,.13,.27)],.28,pads)
    for _ in range(5): v,q=stick(.6,14,5,.014,.003); scatter([v],q,130,.06,.20,1,h,-.05,[(.08,.23,.20),(.16,.10,.20)],.5)
V=np.concatenate(VV); Q=np.concatenate(QQ); C=np.concatenate(CC); log('вершин',len(V)); s=bpy.context.scene
m=bpy.data.meshes.new('H'); tri=Q[:,3]==Q[:,2]; T=Q[tri][:,:3]; F=Q[~tri]; lp=np.concatenate([F.ravel(),T.ravel()]).astype(np.int32); st=np.concatenate([np.arange(len(F))*4,len(F)*4+np.arange(len(T))*3]).astype(np.int32); m.vertices.add(len(V)); m.vertices.foreach_set('co',V.ravel()); m.loops.add(len(lp)); m.loops.foreach_set('vertex_index',lp); m.polygons.add(len(st)); m.polygons.foreach_set('loop_start',st); m.polygons.foreach_set('use_smooth',np.ones(len(st),bool)); m.update(calc_edges=True); H=bpy.data.objects.new('H',m); s.collection.objects.link(H)
at=m.color_attributes.new('Col','FLOAT_COLOR','POINT'); at.data.foreach_set('color',np.concatenate([C[:,:3],np.ones((len(C),1))],1).astype(np.float32).ravel()); lo,hi=float(V[:,2].min()),float(V[:,2].max()); ex=np.stack([(V[:,2]-lo)/(hi-lo),C[:,3],C[:,3]*0,C[:,3]*0+1],1); at=m.color_attributes.new('Ext','FLOAT_COLOR','POINT'); at.data.foreach_set('color',ex.astype(np.float32).ravel())
bpy.ops.mesh.primitive_plane_add(size=S,location=(S/2,S/2,hi+.02)); L=bpy.context.object
s.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences
try: pr.compute_device_type='CUDA'; pr.get_devices(); [setattr(d,'use',d.type=='CUDA') for d in pr.devices]; s.cycles.device='GPU'
except Exception as e: log('без видеокарты',e)
s.cycles.use_denoising=False; s.render.threads_mode='FIXED'; s.render.threads=2
mat=bpy.data.materials.new('h'); mat.use_nodes=True; NT=mat.node_tree; NT.nodes.clear(); O=NT.nodes.new('ShaderNodeOutputMaterial'); E=NT.nodes.new('ShaderNodeEmission'); NT.links.new(E.outputs[0],O.inputs[0]); m.materials.append(mat); vc=NT.nodes.new('ShaderNodeVertexColor'); NT.links.new(vc.outputs[0],E.inputs[0])
lm=bpy.data.materials.new('l'); lm.use_nodes=True; L.data.materials.append(lm); im=lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active=im; w=bpy.data.worlds.new('w'); s.world=w; w.light_settings.distance=.12
def run(kind,samples,layer=None):
    if layer: vc.layer_name=layer
    img=bpy.data.images.new(kind+str(layer),size,size,alpha=False,float_buffer=True); img.colorspace_settings.name='Non-Color'; im.image=img; s.cycles.samples=samples; bpy.ops.object.select_all(action='DESELECT'); H.select_set(True); L.select_set(True); bpy.context.view_layer.objects.active=L; kw=dict(type=kind,use_selected_to_active=True,cage_extrusion=.02,max_ray_distance=hi-lo+.2,margin=0)
    if kind=='NORMAL': kw.update(normal_space='TANGENT')
    bpy.ops.object.bake(**kw); r=np.empty(size*size*4,np.float32); img.pixels.foreach_get(r); log(kind,layer); return r.reshape(size,size,4)[...,:3]
col=run('EMIT',6,'Col'); ext=run('EMIT',4,'Ext'); nor=run('NORMAL',6); ao=run('AO',40)[...,0]
srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-6,1)**(1/2.4)-.055); hh=ext[...,0]; q0,q1=np.quantile(hh,.005),np.quantile(hh,.995); hh=np.clip((hh-q0)/(q1-q0),0,1); col=np.clip(col*(.55+.45*ao[...,None]),0,1)
def save(p,rgba):
    i=bpy.data.images.new(p,size,size,alpha=True); i.colorspace_settings.name='Non-Color'; i.alpha_mode='CHANNEL_PACKED'; i.pixels.foreach_set(rgba.astype(np.float32).ravel()); i.filepath_raw=DST+'/'+p+'.webp'; i.file_format='WEBP'; s.render.image_settings.quality=94; i.save(quality=94)
save('soil_%s_color'%name,np.concatenate([srgb(col),hh[...,None]],-1)); save('soil_%s_relief'%name,np.stack([nor[...,0],nor[...,1],np.clip(ext[...,1],0,1),ao],-1))
# для просмотра: свет сбоку, две плитки рядом
n=nor*2-1; n/=np.linalg.norm(n,axis=-1,keepdims=True)+1e-6; l=np.array([.55,.35,.62]); l/=np.linalg.norm(l); lit=np.clip((n*l).sum(-1),0,1); v=col*(lit*2.4+.35)[...,None]*(.4+.6*ao[...,None]); v=np.clip(srgb(v),0,1); v=np.concatenate([np.concatenate([v[::2,::2]]*2,1)]*1,0); i=bpy.data.images.new('v',size,size//2,alpha=False); i.colorspace_settings.name='Non-Color'; i.pixels.foreach_set(np.concatenate([v,np.ones(v.shape[:2]+(1,))],-1).astype(np.float32).ravel()); i.filepath_raw=os.path.abspath('out/v_%s.png'%name); i.file_format='PNG'; i.save(); log('готово')
