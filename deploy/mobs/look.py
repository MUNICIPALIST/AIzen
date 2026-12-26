"""Быстрый взгляд: -- имена файл углы"""
import bpy,sys,pickle,math,numpy as np
from mathutils import Matrix,Vector
a=sys.argv[sys.argv.index('--')+1:]; names=a[0].split(','); hide=set(a[3].split(',')) if len(a)>3 else set(); s=bpy.context.scene; bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
B={0:(.05,.052,.058),.5:(.20,.20,.21),1:(.30,.33,.30)}
def add(V,Q,c,mir):
    V=V.copy()
    if mir: V[:,0]*=-1; Q=Q[:,::-1]
    P=np.stack([V[:,0],-V[:,2],V[:,1]],1).astype(np.float32); m=bpy.data.meshes.new('m'); m.vertices.add(len(P)); m.vertices.foreach_set('co',P.ravel()); m.loops.add(Q.size); m.loops.foreach_set('vertex_index',Q.astype(np.int32).ravel()); m.polygons.add(len(Q)); m.polygons.foreach_set('loop_start',np.arange(len(Q),dtype=np.int32)*4); m.update(calc_edges=True); at=m.color_attributes.new('Col','FLOAT_COLOR','POINT'); at.data.foreach_set('color',np.concatenate([c,np.ones((len(c),1))],1).astype(np.float32).ravel()); m.polygons.foreach_set('use_smooth',np.ones(len(Q),bool)); o=bpy.data.objects.new('m',m); s.collection.objects.link(o); return o
def col(C):
    t=C[:,:1]; z=np.where(t<.5,np.array(B[0])+(np.array(B[.5])-B[0])*t*2,np.array(B[.5])+(np.array(B[1])-B[.5])*(t*2-1)); z=np.where((t>.7)&(C[:,2:3]>.3),z*.55,z); z=np.where(C[:,1:2]>.5,np.where(t>.7,(.45,.22,.05),(.6,.6,.62)),z); return z*(.75+.5*C[:,3:4])
allo=[]; X=0
for n in names:
    d=pickle.load(open('out/%s.pkl'%n,'rb')); obs=[]
    for p in d['parts']:
        if p['node'] in hide: continue
        J=[(False,)]+[(m,) for b,m in d['mir'].get(p['node'],[]) if m]
        for (mi,) in J:
            obs.append(add(*p['main'][:2],col(p['main'][2]),mi))
            if p['glow']: V,Q,_=p['glow']; obs.append(add(V,Q,np.tile((1.,.25,.08),(len(V),1)),mi))
    allo.append(obs)
s.render.engine='BLENDER_WORKBENCH'; sh=s.display.shading; sh.light='STUDIO'; sh.color_type='VERTEX'; sh.show_cavity=True; sh.cavity_type='BOTH'; sh.show_shadows=True; sh.show_specular_highlight=True; s.display.render_aa='8'; w=bpy.data.worlds.new('w'); s.world=w; w.color=(.42,.44,.47); s.view_settings.view_transform='Standard'
c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); s.collection.objects.link(co); s.camera=co; c.type='ORTHO'; ang=[float(q) for q in a[2].split(',')]; k=0
for ni,obs in enumerate(allo):
    for g in allo:
        for o in g: o.hide_render=g is not obs
    P=np.concatenate([np.array([o.matrix_world@Vector(b) for b in o.bound_box]) for o in obs]); lo,hi=P.min(0),P.max(0); m=(lo+hi)/2; R=np.linalg.norm(hi-lo); c.ortho_scale=max(R*.86,.1); c.clip_end=500
    for an in ang:
        t=math.radians(an); e=math.radians(14); d=Vector((math.sin(t)*math.cos(e),math.cos(t)*math.cos(e),math.sin(e))); co.location=Vector(m)+d*R*3; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); s.render.resolution_x=s.render.resolution_y=900; s.render.image_settings.file_format='JPEG'; s.render.filepath=a[1]+'_%s_%d.jpg'%(names[ni],k%len(ang)); k+=1; bpy.ops.render.render(write_still=True)
