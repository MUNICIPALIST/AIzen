import bpy,sys,pickle,math
import numpy as np
from mathutils import Vector
sys.path.insert(0,'.')
a=sys.argv[sys.argv.index('--')+1:]; mode=a[0]; names=a[1].split(','); out=a[2]
bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
COL={(1,0,0):(.42,.45,.50),(1,1,0):(.75,.32,.06),(.5,0,0):(.12,.125,.14),(.5,0,1):(.1,.9,1.),(0,0,0):(.045,.05,.06),(.25,0,0):(.02,.02,.03)}
def add(V,Q,C,mir,dx):
    W=V.copy(); 
    if mir: W[:,0]*=-1; Q=Q[:,::-1]
    P=np.stack([W[:,0]+dx,-W[:,2],W[:,1]],1); m=bpy.data.meshes.new('m'); m.from_pydata(P.tolist(),[],Q.tolist()); at=m.color_attributes.new('Col','FLOAT_COLOR','POINT')
    z=C[:,0:1]; L=lambda q:np.array(q,np.float32)[None]; b=np.where(z<.5,L((.045,.05,.06))*(1-z*2)+L((.12,.125,.14))*z*2,L((.12,.125,.14))*(2-z*2)+L((.42,.45,.5))*(z*2-1)); b=b*(1-C[:,1:2])+L((.75,.32,.06))*C[:,1:2]; b=b*(1-C[:,2:3])+L((.1,.9,1))*C[:,2:3]; c=np.concatenate([b,np.ones((len(C),1))],1).astype(np.float32); at.data.foreach_set('color',c.ravel()); m.polygons.foreach_set('use_smooth',[True]*len(m.polygons)); o=bpy.data.objects.new('m',m); s.collection.objects.link(o)
for i,n in enumerate(names):
    dx=(i-(len(names)-1)/2)*(1.15 if mode!='head' else .42)
    for nm,V,Q,C,W,mid,t in pickle.load(open('out/%s.pkl'%n,'rb')):
        if mode=='head' and V[:,1].max()<1.45: continue
        add(V,Q,C,False,dx)
        if not mid: add(V,Q,C,True,dx)
s.render.engine='BLENDER_WORKBENCH'; sh=s.display.shading; sh.light='STUDIO'; sh.color_type='VERTEX'; sh.show_cavity=True; sh.cavity_type='BOTH'; sh.show_shadows=True; sh.show_specular_highlight=True; s.display.render_aa='8'
w=bpy.data.worlds.new('w'); s.world=w; w.color=(.35,.37,.4); s.view_settings.view_transform='Standard'
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); s.collection.objects.link(co); s.camera=co; cam.type='ORTHO'
an=math.radians(float(a[3]) if len(a)>3 else 25); z=1.62 if mode=='head' else .98; n=len(names)
# каждого бойца поворачиваем к камере отдельно: сдвигаем ряд вдоль экрана
for o in list(s.collection.objects):
    if o.type!='MESH': continue
pv={}
import mathutils
k=0
for o in [o for o in s.collection.objects if o.type=='MESH']:
    pass
co.rotation_euler=(math.radians(86),0,0); co.location=(0,-10*math.cos(math.radians(4)),z+10*math.sin(math.radians(4)))
# поворот вокруг своей оси
i0=0
for i,nm in enumerate(names): pass
objs=[o for o in s.collection.objects if o.type=='MESH']
st=1.15 if mode!='head' else .42
for o in objs:
    c=[0,0]; xs=[v.co.x for v in o.data.vertices[:1]]
for o in objs:
    pass
R=mathutils.Matrix.Rotation(an,4,'Z')
j=0
for i,n_ in enumerate(names):
    dx=(i-(n-1)/2)*st; cnt=0
    data=pickle.load(open('out/%s.pkl'%n_,'rb'))
    for d in data:
        if mode=='head' and d[1][:,1].max()<1.45: continue
        for r in range(1 if d[5] else 2): objs[j].matrix_world=mathutils.Matrix.Translation((dx,0,0))@R@mathutils.Matrix.Translation((-dx,0,0)); j+=1
if mode=='head': cam.ortho_scale=.42*n; s.render.resolution_x=430*n; s.render.resolution_y=480
else: cam.ortho_scale=1.15*n+.5; s.render.resolution_x=int(560*n+243); s.render.resolution_y=1010
s.render.filepath=bpy.path.abspath('//')+out if False else out; s.render.image_settings.file_format='JPEG'; bpy.ops.render.render(write_still=True)
