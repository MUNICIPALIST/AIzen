"""out/имя.pkl -> имя.glb и карты: -- имя размер треугольники папка_проекта потоки"""
import bpy,sys,pickle,time,json,math,os
import numpy as np
from mathutils import Matrix
a=sys.argv[sys.argv.index('--')+1:]; name=a[0]; size=int(a[1]); budget=int(a[2]); DST=a[3]; thr=int(a[4]); T0=time.time(); sys.path.insert(0,os.getcwd())
def log(*x): print('BK %4.0f'%(time.time()-T0),name,*x,flush=True)
D=pickle.load(open('out/%s.pkl'%name,'rb')); vox=D['vox']; RIG=json.load(open('rig.json'))[name]; NODES={q['name']:q for q in RIG['nodes']}
SK=bool(RIG['bones']); bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
def mesh(nm,V,Q):
    m=bpy.data.meshes.new(nm); P=np.stack([V[:,0],-V[:,2],V[:,1]],1).astype(np.float32); m.vertices.add(len(P)); m.vertices.foreach_set('co',P.ravel()); m.loops.add(Q.size); m.loops.foreach_set('vertex_index',Q.astype(np.int32).ravel()); m.polygons.add(len(Q)); m.polygons.foreach_set('loop_start',np.arange(len(Q),dtype=np.int32)*Q.shape[1]); m.polygons.foreach_set('use_smooth',np.ones(len(Q),bool)); m.update(calc_edges=True); m.validate(); o=bpy.data.objects.new(nm,m); s.collection.objects.link(o); return o
def act(o): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
def corners(o): c=np.empty(len(o.data.vertices)*3,np.float32); o.data.vertices.foreach_get('co',c); c=c.reshape(-1,3); return c.min(0),c.max(0)
def dec(o,want):
    """Упрощает сетку. Blender иногда «съедает» целый край детали, поэтому размер сверяется, и при потере попытка повторяется помягче."""
    act(o); d=o.modifiers.new('t','TRIANGULATE'); bpy.ops.object.modifier_apply(modifier='t'); d=o.modifiers.new('w','WELD'); d.merge_threshold=1e-5; bpy.ops.object.modifier_apply(modifier='w'); keep=o.data.copy(); b0=corners(o); size=float((b0[1]-b0[0]).max())
    for _ in range(6):
        for _ in range(3):
            n=len(o.data.polygons)
            if n<=want*1.08: break
            d=o.modifiers.new('d','DECIMATE'); d.ratio=want/n; bpy.ops.object.modifier_apply(modifier='d')
        b1=corners(o); off=max(np.abs(b1[0]-b0[0]).max(),np.abs(b1[1]-b0[1]).max())
        if off<max(size*.03,vox*1.5): break
        print('ПОТЕРЯ',name,o.name,'%.3f'%off,'треугольников',len(o.data.polygons)); o.data=keep.copy(); want*=1.45
P=D['parts']; ar=[]
for p in P: V,Q,_=p['main']; q=V[Q]; ar.append(float(np.linalg.norm(np.cross(q[:,2]-q[:,0],q[:,3]-q[:,1]),axis=1).sum()/2)**.8*(p['tris'] or 1.))
low=[]; glow=[]; tot=sum(ar)
for i,p in enumerate(P):
    l=mesh('l%d'%i,*p['low']); dec(l,max(budget*ar[i]/tot,350)); g=l.data.attributes.new('part','INT','POINT'); g.data.foreach_set('value',np.full(len(l.data.vertices),i,np.int32)); low.append(l)
    if p['glow']: g=mesh('g%d'%i,*p['glow'][:2]); dec(g,min(260,len(g.data.polygons))); glow.append(g)
    else: glow.append(None)
log('уменьшено',sum(len(l.data.polygons) for l in low)); bpy.ops.object.select_all(action='DESELECT'); [l.select_set(True) for l in low]; bpy.context.view_layer.objects.active=low[0]; bpy.ops.object.join(); L=low[0]
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.0014,area_weight=.4,correct_aspect=False,scale_to_bounds=False); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0018,rotate=True); bpy.ops.object.mode_set(mode='OBJECT'); L.data.polygons.foreach_set('use_smooth',np.ones(len(L.data.polygons),bool)); log('развёртка')
V=[];Q=[];n=0
for p in P: V.append(p['main'][0]); Q.append(p['main'][1]+n); n+=len(p['main'][0])
C=np.concatenate([p['main'][2] for p in P]); Va=np.concatenate(V); H=mesh('H',Va,np.concatenate(Q)); at=H.data.color_attributes.new('Col','FLOAT_COLOR','POINT'); at.data.foreach_set('color',np.concatenate([C[:,:3],np.ones((len(C),1))],1).astype(np.float32).ravel()); lo,hi=Va.min(0),Va.max(0)
pos=np.concatenate([Va,np.ones((len(Va),1))],1); A2=H.data.color_attributes.new('Pos','FLOAT_COLOR','POINT'); A2.data.foreach_set('color',pos.astype(np.float32).ravel()); A3=H.data.color_attributes.new('Tone','FLOAT_COLOR','POINT'); A3.data.foreach_set('color',np.repeat(np.concatenate([C[:,3:4]],1),4,1).astype(np.float32).ravel())
hid=np.concatenate([np.full(len(p['main'][0]),i,np.float32) for i,p in enumerate(P)]); lid=np.empty(len(L.data.vertices),np.int32); L.data.attributes['part'].data.foreach_get('value',lid)
span=float((hi-lo).max())*1.3
def spread(o,ids,k): m=o.data; c=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',c); c=c.reshape(-1,3); c[:,1]+=k*ids*span; m.vertices.foreach_set('co',c.ravel()); m.update()
s.render.engine='CYCLES'; s.cycles.device='CPU'; s.render.threads_mode='FIXED'; s.render.threads=thr; s.cycles.use_denoising=False
mat=bpy.data.materials.new('h'); mat.use_nodes=True; N=mat.node_tree; N.nodes.clear(); O=N.nodes.new('ShaderNodeOutputMaterial'); E=N.nodes.new('ShaderNodeEmission'); geo=N.nodes.new('ShaderNodeNewGeometry'); H.data.materials.append(mat); N.links.new(E.outputs[0],O.inputs[0]); vc={}
for k in('Col','Pos','Tone'): vc[k]=N.nodes.new('ShaderNodeVertexColor'); vc[k].layer_name=k
lm=bpy.data.materials.new('g_atlas'); lm.use_nodes=True; L.data.materials.clear(); L.data.materials.append(lm); im=lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active=im
def run(kind,samples,nm,src=None):
    if src is not None:
        for l in list(E.inputs[0].links): N.links.remove(l)
        N.links.new(src,E.inputs[0])
    img=bpy.data.images.new(nm,size,size,alpha=False,float_buffer=True); img.colorspace_settings.name='Non-Color'; im.image=img; s.cycles.samples=samples; bpy.ops.object.select_all(action='DESELECT'); H.select_set(True); L.select_set(True); bpy.context.view_layer.objects.active=L
    kw=dict(type=kind,use_selected_to_active=True,cage_extrusion=vox*3.2,max_ray_distance=vox*8,margin=6,margin_type='EXTEND')
    if kind=='NORMAL': kw.update(normal_space='TANGENT')
    bpy.ops.object.bake(**kw); r=np.empty(size*size*4,np.float32); img.pixels.foreach_get(r); log(nm); return r.reshape(size,size,4)[...,:3]
spread(H,hid,1); spread(L,lid.astype(np.float32),1)
col=run('EMIT',2,'краска',vc['Col'].outputs[0]); ps=run('EMIT',1,'место',vc['Pos'].outputs[0]); tone=run('EMIT',2,'тон',vc['Tone'].outputs[0])[...,0]; nor=run('NORMAL',4,'нормали'); cur=run('EMIT',3,'кромки',geo.outputs['Pointiness'])[...,0]
spread(H,hid,-1); spread(L,lid.astype(np.float32),-1); w=bpy.data.worlds.new('w'); s.world=w; w.light_settings.distance=vox*34; ao=run('AO',20,'тени')[...,0]
np.savez('out/%s_maps.npz'%name,col=col.astype(np.float16),pos=ps.astype(np.float16),tone=tone.astype(np.float16),nor=nor.astype(np.float16),cur=cur.astype(np.float16),ao=ao.astype(np.float16),lo=lo,hi=hi)
# --- сборка узлов: имена и места прежние
def bmesh(o,G,flip,keep=None):
    """сетка в местных координатах узла; G — 3x4 в осях игры"""
    m=o.data; m.calc_loop_triangles(); nl=len(m.loops); vi=np.empty(nl,np.int32); m.loops.foreach_get('vertex_index',vi); co=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',co); co=co.reshape(-1,3); vn=np.empty(nl*3,np.float32); m.corner_normals.foreach_get('vector',vn); vn=vn.reshape(-1,3); tr=np.empty(len(m.loop_triangles)*3,np.int32); m.loop_triangles.foreach_get('loops',tr); tr=tr.reshape(-1,3)
    uv=np.zeros((nl,2),np.float32)
    if m.uv_layers: q=np.empty(nl*2,np.float32); m.uv_layers.active.data.foreach_get('uv',q); uv=q.reshape(-1,2)
    if keep is not None: tr=tr[keep[vi[tr[:,0]]]]
    g=np.stack([co[:,0],co[:,2],-co[:,1]],1); n=np.stack([vn[:,0],vn[:,2],-vn[:,1]],1)
    if flip: g[:,0]*=-1; n[:,0]*=-1; tr=tr[:,::-1]
    k=RIG['scale']; g=g*np.array((1/k,1/abs(k),1/k),np.float32); n=n*np.array((np.sign(k),1,np.sign(k)),np.float32)
    R=np.array(G[:9]).reshape(3,3); g=(g-np.array(G[9:]))@np.linalg.inv(R); n=n@R.T if False else n@np.linalg.inv(R).T.T if False else n@np.linalg.inv(R)*1.; 
    # Rows of R are the basis vectors: point = local @ R + origin
    n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; return g,n,uv,vi,tr
def build(nm,sets):
    """sets: [(g,n,uv,vi,tr,материал)] -> один объект Blender"""
    Vv=[];Nn=[];U=[];T=[];Mi=[];n0=0
    for g,n,uv,vi,tr,mi in sets:
        u=tr.ravel(); key,inv=np.unique(vi[u],return_inverse=True); Vv.append(g[key]); T.append(inv.reshape(-1,3)+n0); Nn.append(n[u]); U.append(uv[u]); Mi.append(np.full(len(tr),mi,np.int32)); n0+=len(key)
    Vv=np.concatenate(Vv); T=np.concatenate(T); m=bpy.data.meshes.new(nm); m.vertices.add(len(Vv)); m.vertices.foreach_set('co',np.stack([Vv[:,0],-Vv[:,2],Vv[:,1]],1).astype(np.float32).ravel()); m.loops.add(T.size); m.loops.foreach_set('vertex_index',T.astype(np.int32).ravel()); m.polygons.add(len(T)); m.polygons.foreach_set('loop_start',np.arange(len(T),dtype=np.int32)*3)
    MM=np.concatenate(Mi); used=sorted(set(MM.tolist())); [m.materials.append(MATS[k]) for k in used]; m.polygons.foreach_set('material_index',np.array([used.index(k) for k in MM],np.int32)); m.polygons.foreach_set('use_smooth',np.ones(len(T),bool)); ul=m.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv',np.concatenate(U).astype(np.float32).ravel()); m.update(calc_edges=True); nn=np.concatenate(Nn); m.normals_split_custom_set(np.stack([nn[:,0],-nn[:,2],nn[:,1]],1).tolist()); o=bpy.data.objects.new(nm,m); s.collection.objects.link(o); return o
gm=bpy.data.materials.new('t_glow'); MATS=[lm,gm]; bpy.data.objects.remove(H); tris=0
if not SK:
    objs={}; src={}
    for i,p in enumerate(P):
        src[p['node']]=(i,False)
        for b,mi in D['mir'].get(p['node'],[]): src[b]=(i,mi)
    root=RIG['nodes'][0]['name']
    for q in RIG['nodes']:
        nm=q['name']
        if nm in src:
            i,fl=src[nm]; G=q['g']
            if (nm,'same') and any(b==nm and not mi for b,mi in D['mir'].get(P[i]['node'],[])): G=NODES[P[i]['node']]['g']
            sets=[bmesh(L,G,fl,lid==i)+(0,)]
            if glow[i]: sets.append(bmesh(glow[i],G,fl)+(1,))
            o=build(nm,sets); tris+=len(o.data.polygons)
        else: o=bpy.data.objects.new(nm,None); s.collection.objects.link(o); (print('НЕТ ДЕТАЛИ',nm) if 'surf' in q else None)
        objs[nm]=o
    Cc=np.array([[1,0,0],[0,0,-1],[0,1,0]],float)
    for q in RIG['nodes']:
        o=objs[q['name']]; l=np.array(q['l']); B=l[:9].reshape(3,3).T; M4=np.eye(4); M4[:3,:3]=Cc@B@Cc.T; M4[:3,3]=Cc@l[9:]
        if q['parent'] in objs: o.parent=objs[q['parent']]
        o.matrix_basis=Matrix(M4.tolist())
    for o in [L]+[g for g in glow if g]: bpy.data.objects.remove(o)
    assert all(q['name']==objs[q['name']].name for q in RIG['nodes']),[o.name for o in objs.values()]
    bpy.ops.export_scene.gltf(filepath=DST+'/%s.glb'%name,export_format='GLB',export_yup=True,export_animations=False,export_materials='EXPORT',export_image_format='NONE',export_tangents=False,export_normals=True)
else:
    # куски по костям: RigidParts соберёт mkrig.gd
    out=[]
    for i,p in enumerate(P):
        J=[(p['node'],False)]+D['mir'].get(p['node'],[])
        for nm,fl in J:
            G=next(b[2] for b in RIG['bones'] if b[0]==nm); r=bmesh(L,G,fl,lid==i); e=bmesh(glow[i],G,fl) if glow[i] else None; tris+=len(r[4]); out.append((nm,r,e))
    pickle.dump(out,open('out/%s_rig.pkl'%name,'wb'),4)
    import struct
    with open('out/%s_rig.bin'%name,'wb') as f:
        f.write(struct.pack('<I',len(out)))
        for nm,r,e in out:
            b=nm.encode(); f.write(struct.pack('<I',len(b))+b)
            for z in(r,e):
                if z is None: f.write(struct.pack('<I',0)); continue
                g,n,uv,vi,tr=z; u=tr.ravel(); k=np.concatenate([vi[u][:,None].astype(float),np.round(uv[u]*8192),np.round(n[u]*200)],1); _,fi,inv=np.unique(k,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); w_=u[fi]; f.write(struct.pack('<II',len(fi),len(tr))); f.write(g[vi[w_]].astype('<f4').tobytes()+n[w_].astype('<f4').tobytes()+np.stack([uv[w_][:,0],1-uv[w_][:,1]],1).astype('<f4').tobytes()+inv.reshape(-1,3)[:,::-1].astype('<i4').tobytes())
log('готово: треугольников',tris)
import paint; paint.run(name,DST); log('краска готова')
