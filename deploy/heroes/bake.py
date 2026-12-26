"""Черновая лепка -> лёгкая модель, развёртка, запечённые текстуры, веса. -- имя [размер] [треугольников]"""
import bpy,sys,pickle,time
import numpy as np
from mathutils.kdtree import KDTree
a=sys.argv[sys.argv.index('--')+1:]; name=a[0]; size=int(a[1]); budget=int(a[2]); D=a[3]; T0=time.time()
def log(*x): print('BK %5.0f'%(time.time()-T0),name,*x,flush=True)
parts=pickle.load(open(D+'/out/%s.pkl'%name,'rb'))
bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
def mesh(nm,V,Q):
    m=bpy.data.meshes.new(nm); P=np.stack([V[:,0],-V[:,2],V[:,1]],1).astype(np.float32); n=Q.shape[1]
    m.vertices.add(len(P)); m.vertices.foreach_set('co',P.ravel()); m.loops.add(Q.size); m.loops.foreach_set('vertex_index',Q.astype(np.int32).ravel()); m.polygons.add(len(Q)); m.polygons.foreach_set('loop_start',np.arange(len(Q),dtype=np.int32)*n); m.polygons.foreach_set('use_smooth',np.ones(len(Q),bool)); m.update(calc_edges=True); m.validate()
    o=bpy.data.objects.new(nm,m); s.collection.objects.link(o); return o
def act(o): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
# площадь решает, сколько треугольников достанется детали
def area(V,Q): p=V[Q]; return float(np.linalg.norm(np.cross(p[:,2]-p[:,0],p[:,3]-p[:,1]),axis=1).sum()/2)
W8={'helmet':3.,'visor':1.6,'rim':2.6,'suit':.75,'horn':2.,'mask':1.6,'cap':1.8,'nvg':4.,'respirator':3.,'hood':1.3,'crest':2.,'chest':1.3,'pauldron':1.4,'earfin':2.,'cape':1.1,'scarf':1.2,'hilt':1.6,'tsuba':1.5,'hose':.8,'hose2':1.,'sole':.6,'soletoe':.6,'lumbar0':.8,'ham':.8,'glute':.8}
MIN={'rim':1700,'visor':900,'helmet':3600,'hood':2200,'mask':2200,'cap':1800,'nvg':1500,'respirator':900,'horn':700,'core':300}
ar=[area(p[1],p[2])*W8.get(p[0],1.)**1 for p in parts]; tot=sum(ar)
high=[];low=[]
for i,(nm,V,Q,C,W,mid,_) in enumerate(parts):
    h=mesh('h%d'%i,V,Q); at=h.data.color_attributes.new('Col','FLOAT_COLOR','POINT'); at.data.foreach_set('color',np.concatenate([C,np.ones((len(C),1))],1).astype(np.float32).ravel()); high.append(h)
    l=h.copy(); l.data=h.data.copy(); l.name='l%d'%i; s.collection.objects.link(l)
    want=max(ar[i]/tot*budget,MIN.get(nm,160)); d=l.modifiers.new('d','DECIMATE'); d.ratio=min(1.,want/(len(Q)*2)); act(l); bpy.ops.object.modifier_apply(modifier='d')
    if nm=='suit':
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.bisect(plane_co=(0,0,0),plane_no=(1,0,0),clear_inner=True); bpy.ops.object.mode_set(mode='OBJECT')
    g=l.data.attributes.new('part','INT','POINT'); g.data.foreach_set('value',np.full(len(l.data.vertices),i,np.int32)); low.append(l)
log('уменьшено',sum(len(l.data.polygons) for l in low))
bpy.ops.object.select_all(action='DESELECT')
for l in low: l.select_set(True)
bpy.context.view_layer.objects.active=low[0]; bpy.ops.object.join(); L=low[0]; L.data.color_attributes.remove(L.data.color_attributes[0]) if L.data.color_attributes else None
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.mesh.set_sharpness_by_angle(angle=1.0) if False else None
bpy.ops.uv.smart_project(angle_limit=1.13,island_margin=.0016,area_weight=.3,correct_aspect=False,scale_to_bounds=False); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0022,rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
L.data.polygons.foreach_set('use_smooth',np.ones(len(L.data.polygons),bool))
bpy.ops.object.modifier_add(type='WEIGHTED_NORMAL') if False else None
log('развёртка',len(L.data.polygons))
# зеркальные части для правильных теней AO
sm2=[p[5] for p in parts]
act(high[0]); [h.select_set(True) for h in high if not sm2[high.index(h)]]
def joined(sel,nm):
    V=[];Q=[];n=0
    for p in sel: V.append(p[1]); Q.append(p[2]+n); n+=len(p[1])
    o=mesh(nm,np.concatenate(V),np.concatenate(Q)); return o
# разносим детали, чтобы лучи не цепляли соседей
def spread(o,ids,k):
    m=o.data; c=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',c); c=c.reshape(-1,3); c[:,1]+=k*ids*1.5; m.vertices.foreach_set('co',c.ravel()); m.update()
H=joined(parts,'H'); at0=H.data.color_attributes.new('Col','FLOAT_COLOR','POINT'); CC=np.concatenate([p[3] for p in parts]); at0.data.foreach_set('color',np.concatenate([CC,np.ones((len(CC),1))],1).astype(np.float32).ravel())
MM=joined([p for p in parts if not p[5]],'M'); MM.scale=(-1,1,1); mirr=[MM]
for h in high: bpy.data.objects.remove(h)
high=[H]; log('склеено')
s.render.engine='CYCLES'; s.cycles.device='CPU'; s.render.threads_mode='FIXED'; s.render.threads=int(a[4]) if len(a)>4 else 4; s.cycles.use_denoising=False
mat=bpy.data.materials.new('h'); mat.use_nodes=True; N=mat.node_tree; N.nodes.clear(); O=N.nodes.new('ShaderNodeOutputMaterial'); E=N.nodes.new('ShaderNodeEmission'); at=N.nodes.new('ShaderNodeVertexColor'); at.layer_name='Col'; geo=N.nodes.new('ShaderNodeNewGeometry')
for h in high: h.data.materials.clear(); h.data.materials.append(mat)
N.links.new(E.outputs[0],O.inputs[0])
lm=bpy.data.materials.new('l'); lm.use_nodes=True; L.data.materials.clear(); L.data.materials.append(lm); im=lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active=im
def run(kind,samples,nm,src=None):
    if src is not None: 
        for l in list(E.inputs[0].links): N.links.remove(l)
        N.links.new(src,E.inputs[0])
    img=bpy.data.images.new(nm,size,size,alpha=False,float_buffer=True); img.colorspace_settings.name='Non-Color'; im.image=img; s.cycles.samples=samples
    bpy.ops.object.select_all(action='DESELECT')
    for h in high: h.select_set(True)
    L.select_set(True); bpy.context.view_layer.objects.active=L
    kw=dict(type=kind,use_selected_to_active=True,cage_extrusion=.0045,max_ray_distance=.011,margin=6,margin_type='EXTEND')
    if kind=='NORMAL': kw.update(normal_space='TANGENT')
    bpy.ops.object.bake(**kw); log(nm); r=np.empty(size*size*4,np.float32); img.pixels.foreach_get(r); return r.reshape(size,size,4)[...,:3]
for m in mirr: m.hide_render=True
hid=np.concatenate([np.full(len(p[1]),i,np.float32) for i,p in enumerate(parts)]); lid=np.empty(len(L.data.vertices),np.int32); L.data.attributes['part'].data.foreach_get('value',lid); lid=lid.astype(np.float32)
spread(H,hid,1); spread(L,lid,1)
col=run('EMIT',2,'краска',at.outputs[0]); nor=run('NORMAL',4,'нормали'); cur=run('EMIT',4,'кромки',geo.outputs['Pointiness'])[...,0]
spread(H,hid,-1); spread(L,lid,-1)
for m in mirr: m.hide_render=False
w=bpy.data.worlds.new('w'); s.world=w; w.light_settings.distance=.11; ao=run('AO',24,'тени')[...,0]
edge=np.clip((cur-.5)*3.2+.5,0,1)
def save(px,fn):
    ch=px.shape[2]; i=bpy.data.images.new(fn,size,size,alpha=ch==4); i.colorspace_settings.name='Non-Color'; i.alpha_mode='CHANNEL_PACKED'; q=np.ones((size,size,4),np.float32); q[...,:ch]=px; i.pixels.foreach_set(q.ravel()); i.filepath_raw=D+'/out/%s_%s.png'%(name,fn); i.file_format='PNG'; i.save()
save(nor,'n'); g=np.maximum(np.clip(col[...,1],0,1)*.5,np.clip(col[...,2],0,1)); save(np.stack([col[...,0],g,ao],2),'m'); save(np.repeat(edge[...,None],3,2),'e')
# сетка с весами
m=L.data; m.calc_loop_triangles(); nl=len(m.loops); vi=np.empty(nl,np.int32); m.loops.foreach_get('vertex_index',vi); uv=np.empty(nl*2,np.float32); m.uv_layers.active.data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
co=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',co); co=co.reshape(-1,3); vn=np.empty(nl*3,np.float32); m.corner_normals.foreach_get('vector',vn); vn=vn.reshape(-1,3); pt=np.empty(len(co),np.int32); m.attributes['part'].data.foreach_get('value',pt)
tri=np.empty(len(m.loop_triangles)*3,np.int32); m.loop_triangles.foreach_get('loops',tri); tri=tri.reshape(-1,3)
g=lambda p:np.stack([p[:,0],p[:,2],-p[:,1]],1); P=g(co); Nn=g(vn); bones=[]; Wb={}
for i,p in enumerate(parts):
    ix=np.flatnonzero(pt==i); 
    if not len(ix): continue
    if p[0]=='suit' or any(np.ptp(q)>1e-4 for q in p[4].values()):
        kd=KDTree(len(p[1])); [kd.insert(q,j) for j,q in enumerate(p[1].tolist())]; kd.balance(); near=np.array([kd.find(q)[1] for q in P[ix].tolist()])
        for b,ww in p[4].items(): Wb.setdefault(b,np.zeros(len(P),np.float32))[ix]=ww[near]
    else:
        for b,ww in p[4].items(): Wb.setdefault(b,np.zeros(len(P),np.float32))[ix]=ww[0]
mid=np.array([p[5] or p[0]=='x' for p in parts])
names=sorted(Wb); WW=np.stack([Wb[b] for b in names],1); top=np.argsort(-WW,1)[:,:4]; tw=np.take_along_axis(WW,top,1); tw/=np.maximum(tw.sum(1,keepdims=True),1e-6)
# углы -> вершины: одинаковые место, развёртка и нормаль
key=np.concatenate([vi[:,None].astype(np.float64),np.round(uv*8192),np.round(vn*200)],1); _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); v=vi[fi]; T=inv[tri]; pp=pt[v]
sw=lambda b:b[:-2]+'.R' if b.endswith('.L') else b
def out(flip):
    k=np.ones(len(v),bool) if not flip else ~mid[pp]; re=np.cumsum(k)-1; t=T[k[T].all(1)]; t=re[t]; x=P[v][k].copy(); n=Nn[fi][k].copy(); 
    if flip: x[:,0]*=-1; n[:,0]*=-1
    else: t=t[:,::-1]   # в Godot лицевая сторона по часовой стрелке
    return x,n,uv[fi][k],top[v][k],tw[v][k],t
A=out(False); B=out(True); nb=len(names); allb=names+[sw(b) for b in names]
x,n,u,b,ww=[np.concatenate([A[i],B[i]+(nb if i==3 else 0)]) for i in range(5)]; t=np.concatenate([A[5],B[5]+len(A[0])])
# средний шов костюма: общая нормаль
sm=np.abs(x[:,0])<1e-4; n[sm,0]=0; n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9
import json,struct
with open(D+'/out/%s.bin'%name,'wb') as f:
    hd=json.dumps(dict(v=len(x),t=len(t),bones=allb)).encode(); f.write(struct.pack('<I',len(hd))+hd)
    for q,ty in((x,'<f4'),(n,'<f4'),(np.stack([u[:,0],1-u[:,1]],1),'<f4'),(b,'<i4'),(ww,'<f4'),(t,'<i4')): f.write(q.astype(ty).tobytes())
log('готово: вершин',len(x),'треугольников',len(t))
