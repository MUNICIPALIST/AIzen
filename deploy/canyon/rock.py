"""Скалы каньона: numpy лепит форму, Blender упрощает и режет на куски. blender -b -P rock.py -- размер_ячейки треугольники"""
import sys,os,time,math
sys.path.insert(0,os.getcwd())
import numpy as np, bpy
from plan import *
from sdf import ss
a=sys.argv[sys.argv.index('--')+1:]; vox=float(a[0]); want=int(a[1]); T0=time.time(); F=np.float32
def log(*x): print('R %4.0f'%(time.time()-T0),*x,flush=True)
exec(open('../mobz/mkit.py',encoding='utf8').read().split('def netsD')[1].join(['def netsD','']).split('\nclass Mob')[0])
E_=134; ax=np.arange(-E_,E_+vox,vox); ay=np.arange(-2.4,40,vox); az=ax; n=(len(ax),len(ay),len(az)); rs=np.random.RandomState(7)
def lat(freq,seed,yf=1.):
    """гладкий объёмный шум −1..1; freq — волн на метр"""
    r=np.random.RandomState(seed); out=None; A=[ax*freq,ay*freq*yf,az*freq]; I=[np.floor(q-q.min()).astype(int) for q in A]; T=[(lambda t:t*t*(3-2*t))((q-q.min())%1) for q in A]; G=r.rand(*(i.max()+2 for i in I))*2-1; G=G.astype(F)
    G=G[I[0]]*(1-T[0])[:,None,None].astype(F)+G[I[0]+1]*T[0][:,None,None].astype(F); G=G[:,I[1]]*(1-T[1])[None,:,None].astype(F)+G[:,I[1]+1]*T[1][None,:,None].astype(F); return G[:,:,I[2]]*(1-T[2])[None,None].astype(F)+G[:,:,I[2]+1]*T[2][None,None].astype(F)
X,Z=np.meshgrid(ax,az,indexing='ij'); w=lat(1/17.,1)[:,0]*2.2+lat(1/7.,2)[:,0]*1.0; f0=floor(X,Z); sh=shelf(X,Z); isl=isles(X,Z); rmp=ramps(X,Z)
near=np.min([d for d,_ in rmp],0); calm=ss(1.5,6.,near); w=w*calm                                # у подъёмов стена ровнее
dF=np.maximum(f0+w,-isl)                                                                      # >0 внутри скалы
d2=np.minimum(np.minimum(f0+w,sh+w*.35),near-.3)                                              # >0 там, где скала высокая
Y=ay[None,:,None]; n1=lat(1/5.5,3)*.6+lat(1/2.6,4)*.32; n2=lat(1/1.4,5)*.5+lat(1/9.,6,.35)*.9
wave=(ay/6.1+0)[None,:,None]+lat(1/40.,8)[:,:1]*.8+lat(1/14.,9)*.10; fr=wave%1; ledge=1.5*ss(.0,.16,fr)*(1-ss(.16,1,fr)*.85)            # слои: каждый нависает над нижним
chim=np.abs(lat(1/6.,10,.06)); chim=np.maximum(0,.22-chim)*6.5                                 # вертикальные трещины
lake=ss(47,40,line(X,Z,[(0,64),(0,140)])+w*1.6); far=ss(4,30,d2); top=(23+lat(1/30.,11)[:,0]*6+lat(1/11.,12)[:,0]*2.4+far*9)*(1-lake)+17*lake; strip=(Z>DAMZ-8)&(Z<DAMZ+14)&(np.abs(X)<47); top=np.where(strip,np.minimum(top,12),top)
d2=np.where((Z>DAMZ+3)&(Z<DAMZ+20)&(np.abs(X)<46),np.maximum(d2,3),d2)
tall=np.maximum(-(d2[:,None]-.20*Y-ledge+.9*np.exp(-np.maximum(Y,0)/1.1)*0)+n1*1.5+n2*.5+chim-1.2,Y-top[:,None]-n1*1.3-n2)
low=np.maximum(-(dF[:,None]-.09*Y+.55*np.exp(-np.maximum(Y,0)/.8))+(n1*.75+n2*.35+chim*.5)*ss(TOP+.2,TOP-1.5,Y),Y-TOP)
D=np.minimum(tall,low).astype(F); D=np.minimum(D,np.maximum((sh+w*.25)[:,None]+.09*Y+(n1*.6+n2*.3)*ss(TOP+.2,TOP-1.5,Y),Y-TOP)).astype(F)     # уступы стоят и там, где иначе был бы пол
# перед плотиной чисто: скала начинается по бокам от неё
rr=np.hypot(X,Z+48)-98; aa=np.arctan2(X,Z+48)*98; D=np.where(((rr>-22)&(rr<-7)&(np.abs(aa)<44))[:,None],np.maximum(D,np.minimum(np.minimum(rr+22,44-np.abs(aa)),-7-rr)[:,None]),D).astype(F)
for d,h in rmp: D=np.minimum(D,np.maximum(d[:,None]+.12*Y+n1*.35*ss(-1.6,.2,d)[:,None],Y-h[:,None]))
# каменные арки поперёк ущелий и столбы на островках
def torus(c,ang,rad,tube,flat=1.):
    ca,sa=math.cos(ang),math.sin(ang); u=(X-c[0])*ca+(Z-c[2])*sa; v=-(X-c[0])*sa+(Z-c[2])*ca; q=np.sqrt(u[:,None]**2+((Y-c[1])*1.12)**2)-rad; return np.sqrt(q*q+(v[:,None]*flat)**2)-tube
for c,ang,rad,tube in (((-63,1.5,-21.5),math.radians(-65+0),16.5,4.),((64,1.5,-22.5),math.radians(57),16.5,3.7)): D=np.minimum(D,(torus(c,ang,rad,tube)+n1*1.3+n2*.7).astype(F))
for c,r in ISLE[1:]:
    q=np.hypot(X-c[0],Z-c[1])[:,None]; hh=15+3*math.sin(c[0]); D=np.minimum(D,np.maximum(q-r*(1.05-.030*Y)+n1*1.0+n2*.5+ledge*.45,Y-hh-n1).astype(F))
log('форма',D.shape)
# где пусто на уровне героя и как высоко камень: для расстановки вещей и полёта врагов
low_=D[:,(ay>.3)&(ay<2.2)].min(1); in_=D<0; topy=np.where(in_.any(1),ay[len(ay)-1-np.argmax(in_[:,::-1],1)],0); np.savez('out/grid.npz',low=low_,top=topy,ax=ax)
solid=(D<0).astype(F)
def blur(A,k):
    for x in range(3):
        c=np.cumsum(np.concatenate([np.repeat(A.take([0],x),k+1,x),A,np.repeat(A.take([-1],x),k,x)],x),x); m=A.shape[x]; A=(c.take(range(2*k+1,m+2*k+1),x)-c.take(range(0,m),x))/(2*k+1)
    return A
occ=blur(blur(solid,int(2.2/vox)),int(2.2/vox)); fine=blur(solid,max(int(.8/vox),1)); V,Q=netsD(D,np.array([ax[0],ay[0],az[0]]),vox); log('сетка',len(V),len(Q))
m=bpy.data.meshes.new('r'); P=np.stack([V[:,0],-V[:,2],V[:,1]],1).astype(F); m.vertices.add(len(P)); m.vertices.foreach_set('co',P.ravel()); m.loops.add(Q.size); m.loops.foreach_set('vertex_index',Q.astype(np.int32).ravel()); m.polygons.add(len(Q)); m.polygons.foreach_set('loop_start',np.arange(len(Q),dtype=np.int32)*4); m.update(calc_edges=True); m.validate()
[bpy.data.objects.remove(o) for o in list(bpy.data.objects)]; o=bpy.data.objects.new('r',m); s=bpy.context.scene; s.collection.objects.link(o); bpy.context.view_layer.objects.active=o; o.select_set(True)
# низ под землёй и край карты не нужны
import bmesh
b=bmesh.new(); b.from_mesh(m); bmesh.ops.delete(b,geom=[v for v in b.verts if v.co.z<-1.3 or max(abs(v.co.x),abs(v.co.y))>E_-1.5],context='VERTS'); b.to_mesh(m); b.free(); log('обрезано',len(m.polygons))
t=o.modifiers.new('t','TRIANGULATE'); bpy.ops.object.modifier_apply(modifier='t')
for _ in range(3):
    if len(m.polygons)<=want*1.06: break
    d=o.modifiers.new('d','DECIMATE'); d.ratio=want/len(m.polygons); bpy.ops.object.modifier_apply(modifier='d')
m.polygons.foreach_set('use_smooth',np.ones(len(m.polygons),bool)); log('треугольников',len(m.polygons))
nv=len(m.vertices); co=np.empty(nv*3,F); m.vertices.foreach_get('co',co); co=co.reshape(-1,3); no=np.empty(nv*3,F); m.vertex_normals.foreach_get('vector',no); no=no.reshape(-1,3); g=np.stack([co[:,0],co[:,2],-co[:,1]],1); gn=np.stack([no[:,0],no[:,2],-no[:,1]],1)
def samp(A,p): i=[np.clip(np.round((p[:,k]-q[0])/vox).astype(int),0,A.shape[k]-1) for k,q in enumerate((ax,ay,az))]; return A[i[0],i[1],i[2]]
ground=np.clip((1.5-g[:,1])/3,0,1)*.0; ao=np.clip(1.25-1.35*samp(occ,g+gn*2.0),0,1); edge=np.clip((.52-samp(fine,g))*3+.5,0,1); c=np.stack([ao,edge,ao*0,ao*0+1],1)
at=m.color_attributes.new('Color','FLOAT_COLOR','POINT'); at.data.foreach_set('color',c.astype(F).ravel()); m.color_attributes.active_color=at
mat=bpy.data.materials.new('cliff'); m.materials.append(mat)
tr=np.empty(len(m.polygons)*3,np.int32); m.loops.foreach_get('vertex_index',tr); tr=tr.reshape(-1,3); np.savez('out/rock.npz',v=g,t=tr,c=c)
# куски 45x45 м: за спиной не рисуем
cell=45.; mid=g[tr].mean(1); key=np.floor((mid[:,0]+E_)/cell).astype(int)*10+np.floor((mid[:,2]+E_)/cell).astype(int); parts=[]
for k in np.unique(key):
    T=tr[key==k]; u,inv=np.unique(T,return_inverse=True); q=bpy.data.meshes.new('Cliff%02d'%k); q.vertices.add(len(u)); q.vertices.foreach_set('co',co[u].ravel()); q.loops.add(T.size); q.loops.foreach_set('vertex_index',inv.astype(np.int32).ravel()); q.polygons.add(len(T)); q.polygons.foreach_set('loop_start',np.arange(len(T),dtype=np.int32)*3); q.polygons.foreach_set('use_smooth',np.ones(len(T),bool)); q.materials.append(mat); at=q.color_attributes.new('Color','FLOAT_COLOR','POINT'); at.data.foreach_set('color',c[u].astype(F).ravel()); q.update(calc_edges=True); q.normals_split_custom_set_from_vertices(no[u].tolist()); z=bpy.data.objects.new('Cliff%02d'%k,q); s.collection.objects.link(z); parts.append(z)
bpy.data.objects.remove(o); log('кусков',len(parts)); bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.abspath('out/canyon_rock.glb'),export_format='GLB',export_yup=True,export_animations=False,export_materials='EXPORT',export_vertex_color='ACTIVE',export_normals=True,export_tangents=False)
# вид сверху и сбоку
s.render.engine='BLENDER_WORKBENCH'; sh_=s.display.shading; sh_.light='STUDIO'; sh_.color_type='VERTEX'; sh_.show_cavity=True; sh_.show_shadows=True; cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera=cam; s.render.resolution_x=1400; s.render.resolution_y=1000; cam.data.clip_end=900
from mathutils import Vector
for i,(p,t_,l) in enumerate((((0,215,200),(0,0,0),30),((-6,3,34),(0,8,-40),20),((-70,60,70),(0,0,-40),28),((-20,2.5,-12),(-80,8,-30),20))):
    cam.location=(p[0],-p[2],p[1]); d=Vector((t_[0]-p[0],-(t_[2]-p[2]),t_[1]-p[1])); cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler(); cam.data.lens=l; s.render.filepath=os.path.abspath('out/v%d.jpg'%i); s.render.image_settings.file_format='JPEG'; bpy.ops.render.render(write_still=True)
log('готово')
