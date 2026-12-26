exec(open('lm_common.py',encoding='utf8').read())  # RENAME
import numpy as np
bpy.ops.import_scene.gltf(filepath='g15/assets/models/monsters/titan.glb')
img=D.images.load(__import__('os').getcwd()+'/g15/assets/models/monsters/titan_albedo.jpg'); w,h=img.size; px=np.array(img.pixels[:],dtype=np.float32).reshape(h,w,4)[:,:,:3]
O={o.name:o for o in D.objects}
for o in D.objects: print('O',o.name,[round(x,3) for x in o.matrix_world.translation],[round(x,2) for x in o.dimensions])
cols=[]
for o in list(D.objects):
    if o.type!='MESH': continue
    me=o.data; uv=me.uv_layers.active.data; names=[m.name for m in me.materials]; old=[names[p.material_index] for p in me.polygons]
    c=np.array([px[min(h-1,int((sum(uv[l].uv.y for l in p.loop_indices)/len(p.loop_indices)%1)*h)),min(w-1,int((sum(uv[l].uv.x for l in p.loop_indices)/len(p.loop_indices)%1)*w))] for p in me.polygons]); cols.append(c)
    new=[]
    for q,n in zip(c,old):
        l=q.mean(); s=q.max()-q.min()
        new.append(('glow_red' if o.name=='Head' else 'burnt') if n=='t_glow' else 't_accent' if s>.22 and q[0]>q[2]+.2 else 't_metal' if l<.16 else 'trim' if l<.3 else 't_paint')
    # один плоский кусок брони — один цвет: иначе краски рвутся треугольниками
    b=bmesh.new(); b.from_mesh(me); b.faces.ensure_lookup_table(); bmesh.ops.remove_doubles; seen=set(); from collections import Counter
    key={}
    for f in b.faces: 
        for v in f.verts: key.setdefault(tuple(round(q,4) for q in v.co),[]).append(f.index)
    for f in b.faces:
        if f.index in seen: continue
        st=[f]; seen.add(f.index); g=[]
        while st:
            q=st.pop(); g.append(q.index)
            for v in q.verts:
                for i in key[tuple(round(u,4) for u in v.co)]:
                    if i not in seen and b.faces[i].normal.dot(q.normal)>.985: seen.add(i); st.append(b.faces[i])
        cnt=Counter()
        for i in g: cnt[new[i]]+=b.faces[i].calc_area()
        w_=cnt.most_common(1)[0][0]
        for i in g: new[i]=w_
    b.free(); new=['t_rust' if n=='t_accent' else n for n in new]
    ms=sorted(set(new)); me.materials.clear(); [me.materials.append(mat(m)) for m in ms]
    for p,n in zip(me.polygons,new): p.material_index=ms.index(n)
a=np.concatenate(cols); print('LUM',np.percentile(a.mean(1),[5,25,50,75,95]),'SAT',np.percentile(a.max(1)-a.min(1),[50,90,97]))
A={}
def turn(n,x=0,y=0,z=0):
    o=O[n]; o.rotation_mode='XYZ'; m=o.matrix_local.copy(); o.matrix_local=m@Matrix.Rotation(math.radians(x),4,'X')@Matrix.Rotation(math.radians(y),4,'Y')@Matrix.Rotation(math.radians(z),4,'Z')
import json,os
S=34.0
for n,r in json.loads(os.environ.get('POSE','{}')).items(): turn(n,*r)
bpy.context.view_layer.update()

def drop(names,at,rot):
    # оторванная часть лежит на земле рядом
    for n in names:
        o=O[n]; o.matrix_parent_inverse=Matrix(); 
bpy.context.view_layer.update()
gm=O['ArmL']; m=Matrix.Translation((-.36,.2,.075))@Matrix.Rotation(math.radians(35),4,'Z')@Matrix.Rotation(math.radians(82),4,'Y'); gm.parent=O['Titan']; gm.matrix_parent_inverse=Matrix(); gm.matrix_basis=m; g=O['GenL']; g.parent=O['Titan']; g.matrix_parent_inverse=Matrix(); g.matrix_basis=Matrix.Translation((-.27,-.12,.075))@Matrix.Rotation(1.2,4,'Z')@Matrix.Rotation(PI/2-.1,4,'X')
bpy.context.view_layer.update()
root=O['Titan']; root.scale=(S,)*3; bpy.context.view_layer.update()
lo=min((o.matrix_world@v.co).z for o in O.values() if o.type=='MESH' for v in o.data.vertices); root.location.z-=lo+float(os.environ.get('SINK','0')); bpy.context.view_layer.update()
L=[o for o in O.values() if o.type=='MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in L:
    m=o.matrix_world.copy(); o.parent=None; o.matrix_world=m; o.select_set(True)
bpy.context.view_layer.objects.active=O['Torso']; bpy.ops.object.convert(target='MESH'); bpy.ops.object.join(); o=bpy.context.object; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
d=o.modifiers.new('d','DECIMATE'); d.ratio=.45; bpy.ops.object.modifier_apply(modifier='d')
o.name='Colossus'; o.data.name='Colossus'; co=np.array([v.co[:] for v in o.data.vertices]); print('BOX',co.min(0).round(1),co.max(0).round(1),sum(len(p.vertices)-2 for p in o.data.polygons))
glow('glow_red',(1,.08,.03),6)
# короба для врагов: где у земли стоит железо
cell=2.0; G=set()
for p in o.data.polygons:
    v=[o.data.vertices[i].co for i in p.vertices]
    if min(q.z for q in v)>2.6: continue
    for a in range(5):
        for b in range(5-a): c=(v[0]*(4-a-b)+v[1]*a+v[2]*b)/4; c.z<2.6 and G.add((math.floor(c.x/cell),math.floor(c.y/cell)))
B=[]
while G:
    x,y=min(G); w=1
    while (x+w,y) in G: w+=1
    d=1
    while all((x+i,y+d) in G for i in range(w)): d+=1
    [G.discard((x+i,y+j)) for i in range(w) for j in range(d)]; B.append(((x+w/2)*cell,(y+d/2)*cell,w*cell,d*cell))
open('lmk/colossus.json','w').write(json.dumps(B)); print('BOXES',len(B))
out('colossus',('Colossus',))
shots('colossus',(((-34,-52,16),(0,0,12)),((48,-8,14),(0,0,12)),((8,-40,2.5),(0,0,14)),((0,0,90),(0,.01,0))))
