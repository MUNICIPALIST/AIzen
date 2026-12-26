"""Плотина, мост и вода. blender -b -P dam.py"""
import bpy,math,os
import numpy as np
from mathutils import Vector
[bpy.data.objects.remove(o) for o in list(bpy.data.objects)]; S=bpy.context.scene; MAT={}
def mat(n):
    if n not in MAT: MAT[n]=bpy.data.materials.new(n)
    return MAT[n]
class M:
    def __init__(s,n): s.n=n; s.v=[]; s.f=[]; s.m=[]; s.uv=[]
    def add(s,V,F,k,uv=None):
        i=len(s.v); s.v+= [tuple(map(float,p)) for p in V]; s.f+=[tuple(i+q for q in f) for f in F]; s.m+=[k]*len(F); s.uv+=(uv or [(0,0)]*len(V))
    def box(s,c,h,k,fr=None,b=0.):
        X,Y,Z=h; V=[(x,y,z) for x in(-X,X) for y in(-Y,Y) for z in(-Z,Z)]; F=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]; V=[Vector(c)+Vector(q) for q in V]; s.add([fr(p) if fr else p for p in V],F,k)
    def beam(s,a,b,w,h,k,up=(0,1,0)):
        a,b=Vector(a),Vector(b); d=(b-a).normalized(); r=d.cross(Vector(up)).normalized(); u=r.cross(d); V=[p+r*x*w+u*y*h for p in(a,b) for x,y in((-1,-1),(1,-1),(1,1),(-1,1))]; s.add(V,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],k)
    def tube(s,P,r,k,n=14,cap=True,rr=None):
        V=[];F=[]
        for i,p in enumerate(P):
            p=Vector(p); d=(Vector(P[min(i+1,len(P)-1)])-Vector(P[max(i-1,0)])).normalized(); q=d.cross(Vector((0,1,0))) if abs(d.y)<.95 else d.cross(Vector((1,0,0))); q.normalize(); u=q.cross(d); R=rr[i] if rr else r; V+=[p+(q*math.cos(t)+u*math.sin(t))*R for t in(2*math.pi*j/n for j in range(n))]
        for i in range(len(P)-1):
            for j in range(n): a=i*n+j; b=i*n+(j+1)%n; F.append((a,b,b+n,a+n))
        if cap: F+=[tuple(range(n))[::-1],tuple(range((len(P)-1)*n,len(P)*n))]
        s.add(V,F,k)
    def make(s,smooth=()):
        m=bpy.data.meshes.new(s.n); m.from_pydata([(x,-z,y) for x,y,z in s.v],[],s.f); ks=sorted(set(s.m)); [m.materials.append(mat(k)) for k in ks]; uv=m.uv_layers.new(name='UVMap')
        for p,k in zip(m.polygons,s.m):
            p.material_index=ks.index(k); p.use_smooth=k in smooth
            for l in p.loop_indices: uv.data[l].uv=s.uv[m.loops[l].vertex_index]
        o=bpy.data.objects.new(s.n,m); S.collection.objects.link(o)
        import bmesh; b=bmesh.new(); b.from_mesh(m); bmesh.ops.recalc_face_normals(b,faces=b.faces) if s.n not in('Lake','Flow') else None; b.to_mesh(m); b.free(); return o
# --- плотина: дуга, выгнутая к озеру. a — вдоль гребня (метры), r — наружу к озеру, y — вверх
RAD=98.; CZ=50-RAD; HALF=52.; TOPY=31.
def arc(p): a,y,r=p[0],p[1],p[2]; t=a/RAD; q=RAD+r; return Vector((math.sin(t)*q,y,CZ+math.cos(t)*q))
D=M('Dam'); prof=[(3.2,-1),(3.2,TOPY),(-3.2,TOPY),(-3.2,27.2),(-4.2,24.5),(-6.4,16),(-9.2,7),(-11.6,1.2),(-12.2,-1)]
def sweep(o,prof,a0,a1,k,step=2.):
    n=max(int(round((a1-a0)/step)),1); V=[arc((a0+(a1-a0)*i/n,y,r)) for i in range(n+1) for r,y in prof]; c=len(prof); F=[(i*c+j,i*c+(j+1)%c,(i+1)*c+(j+1)%c,(i+1)*c+j) for i in range(n) for j in range(c)]+[tuple(range(c))[::-1],tuple(range(n*c,n*c+c))]; o.add(V,F,k)
# секции с глубокими швами между ними
W=8.; e=[-52,-44,-36,-28,-20,-11.5,11.5,20,28,36,44,52]
for i in range(len(e)-1):
    if e[i]==-11.5: continue
    d=.0 if i%2 else -.35; sweep(D,[(r+(d if r<0 else 0),y) for r,y in prof],e[i]+.12,e[i+1]-.12,'concrete')
sweep(D,[(2.2,-1),(2.2,24.0),(-2.4,24.0),(-3.6,22),(-6,13.5),(-9.4,5.2),(-12.5,2.6),(-15.2,2.9),(-15.2,-1)],-11.4,11.4,'concrete')      # водослив
for a in(-11.5,-5.75,0,5.75,11.5): sweep(D,[(4.2,18),(4.2,33.2),(-4.4,33.2),(-5.4,27),(-7.2,18.5),(-10.6,8),(-15.6,4.6),(-15.6,-1),(0,-1)],a-.75,a+.75,'concrete',1)
fr=arc
for i in range(4):
    c=-8.625+5.75*i; sweep(D,[(1.7,24.0),(2.3,27),(2.3,30.2),(1.9,30.2),(1.9,27.2),(1.2,24.0)],c-2.0,c+2.0,'t_orange',1); [D.box((c,25.2+j*1.5,1.15),(2.0,.12,.18),'t_metal',fr) for j in range(4)]; [D.beam(arc((c+x,30.4,1.6)),arc((c+x,34.5,-.6)),.09,.09,'t_steel') for x in(-1.5,1.5)]; D.box((c,34.6,-.6),(2.1,.35,.5),'t_paint',fr)
sweep(D,[(3.6,33.2),(3.6,33.9),(-3.8,33.9),(-3.8,33.2)],-12.2,12.2,'concrete')
# гребень: дорога, парапеты, фонари
for e_,x0,x1 in((1,12.3,51.5),(-1,-51.5,-12.3)):
    for r in(2.95,-2.95): sweep(D,[(r+.22,TOPY),(r+.18,TOPY+1.05),(r-.18,TOPY+1.05),(r-.22,TOPY)],x0,x1,'concrete')
    sweep(D,[(3.9,TOPY-1.2),(3.9,TOPY-.05),(-4.0,TOPY-.05),(-4.0,TOPY-1.2)],x0,x1,'concrete')
    for i in range(5): a=x0+4+i*8.2; D.tube([arc((a,TOPY,2.6)),arc((a,TOPY+5,2.6)),arc((a,TOPY+5.6,1.6))],.07,'t_metal',8); D.box((a,TOPY+5.55,1.2),(.18,.07,.42),'t_metal',fr); D.box((a,TOPY+5.46,1.2),(.13,.03,.34),'lampw',fr)
    for i in range(3): sweep(D,[(3.9,TOPY-1.2),(3.9,TOPY-2.6),(3.2,TOPY-3.4),(-3.3,TOPY-3.4),(-4.0,TOPY-2.4),(-4.0,TOPY-1.2)],x0+3+i*13,x0+4.2+i*13,'concrete',1)
# башни водоприёмников и пульт
for a,h in((-30,9.5),(30,9.5)):
    D.box((a,TOPY+h/2-6,6.2),(3.3,h/2+6,2.9),'concrete',fr); D.box((a,TOPY+h+.3,6.2),(3.8,.35,3.4),'concrete',fr); D.box((a,TOPY+h-1.7,6.2),(3.36,.75,2.96),'dark',fr); [D.box((a+x,TOPY+h-1.7,6.2),(.12,.8,3.04),'t_metal',fr) for x in(-2.4,-.8,.8,2.4)]; D.box((a+1.2,TOPY+h+1.5,6.2),(1.2,.9,1.),'t_paint',fr); D.tube([arc((a-2,TOPY+h,6.2)),arc((a-2,TOPY+h+7,6.2))],.06,'t_metal',6); D.box((a-2,TOPY+h+7.1,6.2),(.14,.14,.14),'beacon',fr); D.box((a,TOPY+1.25,3.2),(.7,1.25,.12),'t_metal',fr)
# козловой кран на гребне
g=-19.
for r in(-2.5,2.5):
    for x in(-2.4,2.4): D.beam(arc((g+x*1.3,TOPY,r)),arc((g+x*.75,TOPY+8,r*.9)),.17,.17,'t_orange')
    D.beam(arc((g-3.1,TOPY+2.6,r)),arc((g+3.1,TOPY+2.6,r)),.12,.12,'t_orange'); D.beam(arc((g-3.3,TOPY+.35,r)),arc((g+3.3,TOPY+.35,r)),.25,.3,'t_metal'); D.beam(arc((g-2.4,TOPY+8,r*.9)),arc((g+2.4,TOPY+8,r*.9)),.2,.25,'t_orange')
for x in(-1.4,1.4): D.beam(arc((g+x,TOPY+8.4,-8.2)),arc((g+x,TOPY+8.4,8.2)),.18,.42,'t_orange')
for i in range(9): r=-8+i*2; D.beam(arc((g-1.4,TOPY+8.4,r)),arc((g+1.4,TOPY+8.4,r+(1 if i%2 else -1))),.07,.07,'t_orange')
D.box((g,TOPY+9.4,-3.),(1.4,.75,1.3),'t_paint',fr); D.box((g+2.2,TOPY+7.1,1.4),(.8,.85,.9),'t_paint',fr); D.box((g+2.2,TOPY+7.25,.5),(.62,.42,.05),'dark',fr); [D.tube([arc((g+x,TOPY+9,-6.4)),arc((g+x,TOPY-3,-6.4))],.025,'t_metal',5) for x in(-.25,.25)]; D.box((g,TOPY-3.3,-6.4),(.4,.35,.25),'t_orange',fr)
# лестницы зигзагом по лицу
for sgn in(-1,1):
    n=8; y=27.; a=sgn*40.
    def face(y): return np.interp(y,[-1,1.2,7,16,24.5,27.2],[-12.2,-11.6,-9.2,-6.4,-4.2,-3.2])
    for i in range(n):
        y1=y-3.1; a1=a+(4.8 if i%2 else -4.8); r0,r1=face(y)-1.0,face(y1)-1.0
        for z in(-.45,.45): D.beam(arc((a,y,r0+z)),arc((a1,y1,r1+z)),.05,.14,'t_metal'); D.beam(arc((a,y+1.,r0+z)),arc((a1,y1+1.,r1+z)),.025,.025,'t_orange')
        for j in range(12): t=(j+.5)/12; D.box((a+(a1-a)*t,y+(y1-y)*t,r0+(r1-r0)*t),(.17,.02,.45),'t_metal',fr)
        D.box((a1,y1,(r1+face(y1))/2-.2),(.75,.05,.85),'t_metal',fr); D.beam(arc((a1,y1-.05,face(y1)+.3)),arc((a1,y1-1.,face(y1-1)+.3)),.05,.05,'t_metal'); a,y=a1,y1
# два водовода у подножия, затвор и бассейн с решёткой
F=M('Flow'); 
for x in(-24.5,24.5):
    o=arc((x,4.2,-8)); d=(arc((x,4.2,-16))-o).normalized(); D.tube([o,o+d*4.6],1.75,'t_metal',26); D.tube([o+d*4.2,o+d*4.9],2.05,'t_steel',26); D.tube([o+d*1.6,o+d*2.2],2.0,'t_steel',26); D.tube([o+d*4.91,o+d*4.93],1.45,'dark',26); r=d.cross(Vector((0,1,0)))
    for sg in(-1,1): D.beam(o+d*3+r*sg*2.1+Vector((0,-4.6,0)),o+d*3+r*sg*2.1+Vector((0,.2,0)),.35,.5,'concrete')
    p=o+d*4.9; T=[(p+d*(t*5.6)+Vector((0,-4.6*t*t,0))) for t in np.linspace(0,1,11)]; n=14; V=[];U=[];Q=[]
    for i,q in enumerate(T):
        tn=(T[min(i+1,10)]-T[max(i-1,0)]).normalized(); up=r.cross(tn); w=1.35+.5*i/10
        for j in range(n+1): t=2*math.pi*j/n; V.append(q+(r*math.cos(t)+up*math.sin(t))*w*(1 if abs(math.sin(t))<.1 else 1)); U.append((j/n*3,i/10*2.4))
    for i in range(10):
        for j in range(n): a=i*(n+1)+j; Q.append((a,a+1,a+n+2,a+n+1))
    F.add(V,Q,'flow',U); c=o+d*10.2
    fr2=lambda q,c=c,r=r,d=d:c+r*q[0]+Vector((0,q[1],0))+d*q[2]
    for h,b in(((3.6,.45,.35),(0,.0,3.4)),((3.6,.45,.35),(0,.0,-3.4)),((.35,.45,3.4),(3.3,.0,0)),((.35,.45,3.4),(-3.3,.0,0))): D.box(b,h,'concrete',fr2)
    F.add([fr2(q) for q in((-3,.22,-3.1),(3,.22,-3.1),(3,.22,3.1),(-3,.22,3.1))],[(3,2,1,0)],'foam',[(0,0),(1,0),(1,1),(0,1)])
# тонкая вода по водосливу
for i in range(4):
    c=-8.625+5.75*i; P=[(2.0,24.12),(-2.4,24.1),(-3.75,22.1),(-6.15,13.6),(-9.55,5.4),(-12.55,2.8),(-15.1,3.1)]; V=[];U=[];L=0
    for k,(r,y) in enumerate(P):
        L+=math.hypot(r-P[k-1][0],y-P[k-1][1]) if k else 0
        for j in range(5): a=c-2.05+4.1*j/4; V.append(arc((a,y,r))); U.append((a/4.,L/9))
    F.add(V,[(k*5+j,k*5+j+1,k*5+j+6,k*5+j+5) for k in range(len(P)-1) for j in range(4)],'flow',U)
D.make(smooth=('t_steel',)); F.make(smooth=('flow','foam'))
L=M('Lake'); L.add([(-49,27.2,44),(49,27.2,44),(62,27.2,150),(-62,27.2,150)],[(3,2,1,0)],'lake'); L.make()
# --- мост: 18 м, настил на нуле, вдоль Z
B=M('Bridge'); H=9.
for i in range(18): B.box((0,-.06,-H+.5+i),(1.75,.06,.485),'t_metal')
for x in(-1.85,1.85):
    B.beam((x,-.35,-H),(x,-.35,H),.13,.32,'t_paint'); B.beam((x,1.55,-H),(x,1.55,H),.08,.10,'t_paint')
    for i in range(7): z=-H+i*3; B.beam((x,-.3,z),(x,1.55,z),.07,.07,'t_paint',(0,0,1)); (B.beam((x,-.2,z),(x,1.5,z+3),.045,.045,'t_paint',(1,0,0)) if i<6 else 0); (B.beam((x,-.2,z+3),(x,1.5,z),.03,.03,'t_metal',(1,0,0)) if i<6 else 0)
    B.beam((x*.94,.75,-H),(x*.94,.75,H),.03,.03,'t_orange')
for i in range(7): B.beam((-1.85,-.5,-H+i*3),(1.85,-.5,-H+i*3),.1,.18,'t_paint')
for z in(-H,H):
    B.box((0,-.75,z*.96),(2.4,.65,.75),'concrete')
    for x in(-2.15,2.15): B.box((x,.9,z*.97),(.32,1.5,.4),'concrete'); B.box((x,2.46,z*.97),(.14,.07,.14),'lampw')
B.make()
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.abspath('out/canyon_works.glb'),export_format='GLB',export_yup=True,export_animations=False,export_materials='EXPORT',export_image_format='NONE',export_normals=True)
print('ТРЕУГ',{o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.data.objects})
C={'concrete':(.45,.45,.43),'t_orange':(.7,.3,.05),'t_metal':(.12,.13,.14),'t_steel':(.4,.4,.42),'t_paint':(.3,.35,.3),'lampw':(1,1,.8),'dark':(.01,.01,.02),'flow':(.6,.75,.85),'foam':(.8,.9,.95),'lake':(.02,.07,.09),'beacon':(1,0,0)}
for k,m in MAT.items(): m.diffuse_color=C[k]+(1,)
S.render.engine='BLENDER_WORKBENCH'; h=S.display.shading; h.light='STUDIO'; h.color_type='MATERIAL'; h.show_cavity=True; h.show_shadows=True; cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); S.collection.objects.link(cam); S.camera=cam; S.render.resolution_x=1400; S.render.resolution_y=800; S.render.image_settings.file_format='JPEG'; cam.data.clip_end=900
for i,(p,t,l) in enumerate((((-20,4,-34),(4,17,40),22),((12,40,24),(-20,31,46),28),((-30,3,10),(-24,6,34),26),((14,5,12),(0,0,0),30))):
    if i<3: bpy.data.objects['Bridge'].hide_render=True
    else: [setattr(bpy.data.objects[n],'hide_render',True) for n in('Dam','Flow','Lake')]; bpy.data.objects['Bridge'].hide_render=False
    cam.location=(p[0],-p[2],p[1]); d=Vector((t[0]-p[0],-(t[2]-p[2]),t[1]-p[1])); cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler(); cam.data.lens=l; S.render.filepath=os.path.abspath('out/d%d.jpg'%i); bpy.ops.render.render(write_still=True)
