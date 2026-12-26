# Детали стилей карты: город, военная база, пустыня. Выход: g15/assets/models/style/style_kit.glb
import bpy,bmesh,math,random,sys
from mathutils import Matrix,Vector,noise as N
OUT=sys.argv[-1]; bpy.ops.wm.read_factory_settings(use_empty=True); D=bpy.data; PI=math.pi; R=random.Random(4)
M={}
def mat(n):
    if n not in M: M[n]=D.materials.new(n)
    return M[n]
class K:
    def __init__(s,n): s.n=n; s.bm=bmesh.new(); s.ms=[]
    def put(s,b,m):
        if m not in s.ms: s.ms.append(m)
        i=s.ms.index(m); 
        for f in b.faces: f.material_index=i
        me=D.meshes.new('t'); b.to_mesh(me); b.free(); s.bm.from_mesh(me); D.meshes.remove(me); return s
    def box(s,m,x,y,z,sx,sy,sz,bev=.03,rot=(0,0,0)):
        b=bmesh.new(); bmesh.ops.create_cube(b,size=1); bmesh.ops.scale(b,vec=(sx,sy,sz),verts=b.verts)
        if bev: bmesh.ops.bevel(b,geom=b.edges[:],offset=min(bev,min(sx,sy,sz)*.3),segments=1,affect='EDGES')
        for a,r in zip('XYZ',rot):
            if r: bmesh.ops.rotate(b,cent=(0,0,0),matrix=Matrix.Rotation(r,3,a),verts=b.verts)
        bmesh.ops.translate(b,vec=(x,y,z),verts=b.verts); return s.put(b,m)
    def cyl(s,m,x,y,z,r,h,seg=12,r2=None,rot=(0,0,0)):
        b=bmesh.new(); bmesh.ops.create_cone(b,cap_ends=True,segments=seg,radius1=r,radius2=r if r2 is None else r2,depth=h)
        for a,q in zip('XYZ',rot):
            if q: bmesh.ops.rotate(b,cent=(0,0,0),matrix=Matrix.Rotation(q,3,a),verts=b.verts)
        bmesh.ops.translate(b,vec=(x,y,z),verts=b.verts); return s.put(b,m)
    def tube(s,m,P,r,seg=6,ends=None):
        P=[Vector(p) for p in P]; b=bmesh.new(); L=[]
        for i,p in enumerate(P):
            d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); u=d.cross(Vector((.13,.21,.97))).normalized(); v=d.cross(u); q=r if ends is None else r+(ends-r)*i/(len(P)-1)
            L.append([b.verts.new(p+q*(math.cos(2*PI*j/seg)*u+math.sin(2*PI*j/seg)*v)) for j in range(seg)])
        for i in range(len(L)-1):
            for j in range(seg): b.faces.new((L[i][j],L[i][(j+1)%seg],L[i+1][(j+1)%seg],L[i+1][j]))
        b.faces.new(L[0][::-1]); b.faces.new(L[-1]); bmesh.ops.recalc_face_normals(b,faces=b.faces); return s.put(b,m)
    def blob(s,m,x,y,z,sx,sy,sz,rough=.12,sub=2,rot=0,square=0):
        b=bmesh.new(); bmesh.ops.create_icosphere(b,subdivisions=sub,radius=1); o=Vector((R.random()*50,R.random()*50,R.random()*50))
        for v in b.verts:
            c=v.co.copy()
            if square: c=Vector([math.copysign(abs(q)**(1-square),q) for q in c])
            v.co=c*(1+rough*N.noise(v.co*1.7+o)*2)
        bmesh.ops.scale(b,vec=(sx,sy,sz),verts=b.verts); bmesh.ops.rotate(b,cent=(0,0,0),matrix=Matrix.Rotation(rot,3,'Z'),verts=b.verts); bmesh.ops.translate(b,vec=(x,y,z),verts=b.verts); return s.put(b,m)
    def done(s,smooth=.6):
        me=D.meshes.new(s.n); s.bm.normal_update(); s.bm.to_mesh(me); s.bm.free()
        for m in s.ms: me.materials.append(mat(m))
        for p in me.polygons: p.use_smooth=True
        me.set_sharp_from_angle(angle=smooth); u=me.uv_layers.new(name='UVMap'); o=D.objects.new(s.n,me); bpy.context.scene.collection.objects.link(o); print(s.n,sum(len(p.vertices)-2 for p in me.polygons)); return o
# ================= ГОРОД
def roof(k,x,y,z,sx,sy,n):
    k.box('trim',x,y-sy/2+.15,z+.35,sx,.3,.7); k.box('trim',x,y+sy/2-.15,z+.35,sx,.3,.7); k.box('trim',x-sx/2+.15,y,z+.35,.3,sy,.7); k.box('trim',x+sx/2-.15,y,z+.35,.3,sy,.7)
    for i in range(n):
        a,b=R.uniform(-.32,.32)*sx,R.uniform(-.32,.32)*sy; w=R.uniform(1,2.4); h=R.uniform(.8,2)
        if R.random()<.3: k.cyl('t_steel',x+a,y+b,z+h*.8,w*.45,h*1.6,14)
        else: k.box('t_metal',x+a,y+b,z+h/2,w,w*.8,h); k.cyl('t_steel',x+a,y+b,z+h+.06,w*.3,.12,12)
def shaft(k,x,y,z,sx,sy,h,fin=2.4,band=4.2):
    k.box('facade',x,y,z+h/2,sx,sy,h,0)
    n=int(sx//fin); 
    for i in range(n+1):
        q=-sx/2+i*sx/n
        for s in(-1,1): k.box('trim',x+q,y+s*sy/2,z+h/2,.26,.3,h,0)
    n=int(sy//fin)
    for i in range(n+1):
        q=-sy/2+i*sy/n
        for s in(-1,1): k.box('trim',x+s*sx/2,y+q,z+h/2,.3,.26,h,0)
    j=band
    while j<h: k.box('trim',x,y,z+j,sx+.5,sy+.5,.28,0); j+=band
def mast(k,x,y,z,h):
    k.cyl('t_steel',x,y,z+h/2,.16,h,6,.05); k.box('beacon',x,y,z+h,.3,.3,.3,0)
    for i in range(3): k.box('t_steel',x,y,z+h*(.4+i*.18),1.4-i*.3,.07,.07,0)
k=K('Tower0'); shaft(k,0,0,0,17,13,9); shaft(k,0,0,9,13,10,16); shaft(k,1,0,25,8.5,8,13); roof(k,1,0,38,8.5,8,4); roof(k,0,0,25,13,10,3); mast(k,1.5,0,38,9)
k.box('neon',-3,-6.9,17,.5,.3,14,0); k.box('neon2',6.6,-5.1,17,.3,.3,16,0); k.box('screen',1.4,-5.3,18.5,6.6,.35,4.6,0); k.box('t_metal',1.4,-5.1,18.5,7.1,.3,5.1); k.done()
k=K('Tower1'); shaft(k,0,0,0,14,14,7)
b=.0
for i in range(5):
    r=6.4-i*.55; k.cyl('facade',0,0,7+i*7+3.4,r,6.8,8); k.cyl('trim',0,0,7+i*7+6.95,r+.45,.5,8); k.cyl('neon' if i%2 else 'neon2',0,0,7+i*7+6.5,r+.12,.16,8)
    for j in range(8): a=PI/4*j; k.box('trim',r*math.cos(a),r*math.sin(a),7+i*7+3.5,.4,.4,7,0,(0,0,a))
k.cyl('t_metal',0,0,43,2.6,2.4,8,1.6); mast(k,0,0,44,12); roof(k,0,0,7,14,14,3); k.done()
k=K('Tower2'); shaft(k,-3.5,0,0,10,12,17); roof(k,-3.5,0,17,10,12,4)
for i in range(3):
    y=-4+i*4; k.cyl('concrete',5,y,14,1.7,28,16,1.15); k.cyl('t_accent',5,y,25.5,1.32,1.2,16,1.27); k.cyl('beacon',5,y,28.1,1.2,.2,16)
for i in range(4): k.cyl('t_steel',1.9+.5*i,-6.3,5+i*2.4,.28,10+i*4.8,10); k.box('t_metal',1.9+.5*i,-6.2,4+i*3,.7,.5,.25)
k.box('neon',-3.5,-6.35,15.2,8.5,.25,.35,0); k.box('screen',-4.2,-6.4,10,5.5,.3,3.4,0); k.box('t_metal',-4.2,-6.25,10,6,.3,3.9); k.done()
k=K('Tower3'); shaft(k,0,0,0,20,11,14); shaft(k,-5,0,14,8,9,20); shaft(k,5.5,0,14,7.5,9,12); k.box('t_metal',.3,0,22,5,3,2.4); k.box('neon2',.3,-1.55,22,4.4,.12,.3,0); roof(k,-5,0,34,8,9,3); roof(k,5.5,0,26,7.5,9,3); mast(k,-5,1,34,7)
k.box('neon',5.5,-4.75,20,.6,.3,9,0); k.box('neon2',-5,-4.75,30,6,.3,.5,0); k.box('screen',0,-5.8,9.5,8,.35,4.4,0); k.box('t_metal',0,-5.6,9.5,8.6,.3,5); k.done()
# низкий дом ровно по размеру препятствия 6.5 x 6 x 27 (длина по Y), начало внизу в середине
k=K('Block'); k.box('concrete',0,0,.45,6.5,27,.9,.05); k.box('facade',0,0,3.1,6.1,26.6,4.6,0); k.box('trim',0,0,5.6,6.5,27,.45,.06); k.box('trim',0,0,3.0,6.4,26.9,.22,.03)
for i in range(10):
    y=-13.2+i*26.4/9
    for s in(-1,1): k.box('trim',s*3.1,y,2.9,.32,.42,5,.04)
for i in range(9):
    y=-13.2+(i+.5)*26.4/9
    for s in(-1,1):
        t=(i*7+(s>0)*3)%5
        if t==0: k.box('t_paint',s*3.08,y,1.6,.14,2.1,2.4,.02); [k.box('t_metal',s*3.16,y,.7+j*.27,.05,2,.06,0) for j in range(8)]; k.box('neon',s*3.2,y,2.86,.08,2,.09,0)
        elif t==1: k.box('t_metal',s*3.15,y,4.2,.45,1.3,.9); k.cyl('t_steel',s*3.38,y,4.2,.34,.08,12,rot=(0,PI/2,0))
        elif t==2: k.box('screen',s*3.2,y,4.2,.12,2,1.3,0); k.box('t_metal',s*3.14,y,4.2,.12,2.2,1.5)
        elif t==3: k.box('t_accent',s*3.3,y,3.25,.7,2.2,.08,.01,(0,s*.35,0)); k.box('neon2',s*3.15,y,2.6,.1,1.6,.08,0)
for s in(-1,1): [k.tube('t_steel',[(s*3.24,-13,5.1-j*.22),(s*3.24,-4,5.1-j*.22),(s*3.24,4,5.1-j*.22),(s*3.24,13,5.1-j*.22)],.07,8) for j in range(2)]; k.box('neon' if s>0 else 'neon2',s*3.27,0,5.62,.05,26,.07,0)
for s in(-1,1): k.box('t_paint',0,s*13.45,1.7,2.6,.14,2.6,.02); k.box('neon',0,s*13.5,3.2,2.8,.1,.12,0); k.box('screen',0,s*13.5,4.4,3.6,.1,1.4,0)
roof(k,0,-7,5.8,5.6,10,3); roof(k,0,7,5.8,5.6,10,3); k.done()
k=K('Hut'); k.box('concrete',0,0,.15,4.2,4.2,.3,.04); k.box('t_paint',0,0,1.35,3.8,3.8,2.1,.08); k.box('t_metal',0,0,2.5,4.1,4.1,.2,.05)
for s in(-1,1): k.box('neon',s*1.93,0,2.2,.06,3,.08,0); [k.box('t_metal',s*1.93,-1+j*.4,1.2,.08,.22,1.3,.01) for j in range(6)]; k.box('t_metal',0,s*1.93,1.3,1.5,.1,1.6,.02); k.box('neon2',0,s*1.99,2.18,1.5,.06,.08,0)
k.cyl('t_steel',1,.9,2.62,.5,.12,14); k.cyl('t_steel',-1,-.8,2.62,.5,.12,14); k.done()
k=K('CityFence')
for s in(-1,0,1): k.box('concrete',s*1.42,0,.22,1.38,.7,.44,.06); k.box('concrete',s*1.42,0,.68,1.36,.34,.72,.05); k.box('t_metal',s*1.42,0,1.12,1.38,.42,.12,.03); [k.box('neon',s*1.42,q*.19,.93,1.1,.05,.07,0) for q in(-1,1)]; [k.box('t_accent',s*1.42-.4+j*.4,q*.18,.6,.14,.04,.4,.0,(0,.5,0)) for j in range(3) for q in(-1,1)]
k.done()
k=K('Sign'); k.cyl('t_metal',0,0,.12,.4,.24,10); k.cyl('t_steel',0,0,2.6,.09,5.2,8); k.box('t_metal',.62,0,4.1,1.0,.18,2.3); k.box('screen',.62,-.11,4.1,.86,.06,2.1,0); k.box('neon',.62,0,5.33,1.1,.2,.07,0); k.box('neon2',.62,0,2.88,1.1,.2,.07,0); k.done()
k=K('Cone'); k.box('t_metal',0,0,.03,.4,.4,.05,.01); k.cyl('t_orange',0,0,.32,.15,.56,12,.03); k.cyl('t_steel',0,0,.36,.107,.1,12,.085); k.done()
k=K('Trash'); [k.blob('cloth_dark',R.uniform(-.4,.4),R.uniform(-.3,.3),.2,R.uniform(.22,.34),R.uniform(.2,.3),R.uniform(.2,.3),.25,2) for _ in range(4)]; k.box('t_paint',.55,.2,.18,.5,.4,.36,.01,(0,0,.4)); k.done()
# ================= ВОЕННАЯ БАЗА
def bag(k,x,y,z,r=0): k.blob('cloth',x,y,z,.27,.165,.105,.1,2,r+R.uniform(-.1,.1),.35)
k=K('Sandbags')
for j in range(6):
    n=9 if j%2 else 8
    for i in range(n):
        for q in ((-1,1) if j<4 else (0,)): bag(k,(i-(n-1)/2)*.485,q*.17,.1+j*.185+R.uniform(-.01,.01))
for x in(-1.1,.9): k.box('wood',x,-.36,.75,.09,.06,1.5,.01,(.12,0,R.uniform(-.1,.1)))
k.done()
k=K('Hedgehog')
def beam(k,ax,L=2.1):
    q=Vector((0,0,1)).rotation_difference(Vector(ax)); 
    for a,b,c,d in((0,0,.16,.025),(0,.09,.17,.025),(0,-.09,.17,.025)):
        m=bmesh.new(); bmesh.ops.create_cube(m,size=1); bmesh.ops.scale(m,vec=((.025 if b==0 else c),(.18 if b==0 else d),L),verts=m.verts); bmesh.ops.translate(m,vec=(a,b,0),verts=m.verts); bmesh.ops.rotate(m,cent=(0,0,0),matrix=q.to_matrix(),verts=m.verts); bmesh.ops.translate(m,vec=(0,0,.62),verts=m.verts); k.put(m,'t_rust')
for a in range(3): beam(k,(math.cos(a*2*PI/3)*.8,math.sin(a*2*PI/3)*.8,.58))
k.done()
k=K('Wire')
P=[(-2.2+4.4*i/150,.42*math.cos(i*.52),.46+.42*math.sin(i*.52)) for i in range(151)]; k.tube('t_steel',P,.012,4)
for i in range(4,150,5): p=P[i]; k.box('t_steel',*p,.012,.012,.12,0,(R.random()*3,R.random()*3,0))
for x in(-2.1,0,2.1): k.box('wood',x,0,.55,.08,.08,1.15,.01,(R.uniform(-.1,.1),0,0))
k.done()
k=K('Wreck') # подбитый танк, длина по Y
k.box('burnt',0,0,.95,2.2,5.6,.7,.08); k.box('burnt',0,.1,1.35,3.2,5.2,.35,.08); k.box('burnt',0,-2.75,1.05,3,.8,.5,.06,(.5,0,0))
for s in(-1,1):
    k.box('t_rust',s*1.45,0,1.22,.62,5.9,.1,.02); [k.cyl('burnt',s*1.42,-2.3+i*.92,.5,.42,.5,16,rot=(0,PI/2,0)) for i in range(6)]; [k.cyl('t_rust',s*1.7,-2.3+i*.92,.5,.2,.1,10,rot=(0,PI/2,0)) for i in range(6)]
    for i in range(15): k.box('t_rust',s*1.42,-2.7+i*.386,.05,.56,.3,.08,.01); 
    for i in range(11 if s>0 else 14): k.box('t_rust',s*1.42,-2.6+i*.386,.99,.56,.3,.08,.01)
    for a in range(4): [k.box('t_rust',s*1.42,q*(2.75+.42*math.sin((a+.7)*PI/4.6)),.52-.44*math.cos((a+.7)*PI/4.6),.56,.08,.3,.01,(q*(PI/2-(a+.7)*PI/4.6),0,0)) for q in(-1,1)]
k.box('burnt',.35,.35,1.95,2.3,2.7,.75,.2,(.05,.13,.4)); k.box('burnt',.35,.5,2.32,1.6,1.9,.2,.05,(.05,.13,.4)); k.cyl('t_rust',.75,.9,2.45,.36,.16,14,rot=(.05,.13,0)); k.cyl('burnt',.2,.95,2.75,.36,.07,14,rot=(1.1,0,.4))
k.tube('t_rust',[(-.15,-.9,1.95),(-.9,-2.6,1.75),(-1.55,-4.1,1.42)],.12,12,.1); k.cyl('burnt',-1.55,-4.12,1.42,.16,.4,12,rot=(PI/2-.1,0,-.41)); k.box('t_metal',-1.2,2.2,1.62,.5,.9,.3,.03); k.done()
k=K('DeadTree')
def branch(p,d,L,r,n):
    q=[Vector(p)]; 
    for i in range(4): d=(d+Vector((R.uniform(-.25,.25),R.uniform(-.25,.25),R.uniform(-.05,.18)))).normalized(); q.append(q[-1]+d*L/4)
    k.tube('wood',q,r,6 if r>.04 else 4,r*.45)
    if n: 
        for i in range(3): a=R.uniform(0,2*PI); branch(q[R.randint(2,4)],(d*.6+Vector((math.cos(a),math.sin(a),.35))).normalized(),L*R.uniform(.4,.6),r*.5,n-1)
branch((0,0,-.1),Vector((.05,0,1)),4.2,.17,3); k.done()
k=K('Ammo'); k.box('t_green',0,0,.17,.8,.36,.34,.015); k.box('wood',0,0,.36,.82,.38,.03,.005); k.box('t_green',.25,.5,.15,.7,.34,.3,.015,(0,0,.5)); [k.cyl('t_brass',-.4+i*.11,-.4,.05,.04,.42,10,rot=(PI/2,0,.1*i)) for i in range(4)]; k.done()
def tuft(n,mt,c,h,sp,w):
    k=K(n)
    for i in range(c):
        a=R.uniform(0,2*PI); r=R.uniform(0,.12); l=R.uniform(.5,1)*h; b=bmesh.new(); s=R.uniform(.4,1)*sp; dx,dy=math.cos(a),math.sin(a); px,py=-dy*w,dx*w
        v=[b.verts.new((dx*r+px*t,dy*r+py*t,0)) for t in(-1,1)]+[b.verts.new((dx*(r+s*.35)+px*t*.8,dy*(r+s*.35)+py*t*.8,l*.65)) for t in(1,-1)]; e=b.verts.new((dx*(r+s),dy*(r+s),l)); b.faces.new(v); b.faces.new((v[3],v[2],e)); k.put(b,mt)
    k.done(3)
tuft('Grass','grass',34,.42,.3,.012)
# ================= ПУСТЫНЯ
k=K('StoneWall')
for j in range(4):
    n=7-j%2
    for i in range(n): k.blob('stone',(i-(n-1)/2)*.62+R.uniform(-.05,.05),R.uniform(-.05,.05),.17+j*.3,.36,.32-j*.02,.2,.3,2,R.uniform(-.2,.2),.3)
k.box('t_rust',1.2,-.3,.75,.9,.05,1.3,.01,(.15,.1,.0)); k.tube('t_rust',[(-1.6,.1,1.0),(-1.5,.0,1.5),(-1.3,-.1,1.75)],.03,6); k.done()
k=K('Ribs') # скелет великана, длина по Y
k.tube('bone',[(.25*math.sin(i*.35),-6+i*.75,.35+.22*math.sin(i*.4)) for i in range(17)],.3,10,.12)
for i in range(16): k.blob('bone',.25*math.sin(i*.35),-6+i*.75,.55+.22*math.sin(i*.4),.2,.24,.4,.2,1)
for i in range(8):
    y=-4.6+i*1.05; h=4.6*math.sin((i+1.6)/9.5*PI); w=2.7*math.sin((i+1.8)/9.5*PI)
    for s in(-1,1):
        if (i,s) in((2,1),(6,-1)): h2=.45
        else: h2=1
        k.tube('bone',[(s*w*math.sin(t*2.35)*1.0+.1,y+t*.5,.4+h*(1-math.cos(t*2.35))/1.7) for t in [q/9*h2 for q in range(10)]],.17,7,.05)
k.blob('bone',0,-7.6,.75,.85,1.25,.8,.2,3); k.blob('bone',0,-9,.45,.5,.9,.42,.15,2); [k.blob('dark',s*.52,-8,1.0,.24,.28,.24,.05,2) for s in(-1,1)]; [k.cyl('bone',s*.28,-9.5+j*.25,.12,.05,.35,6,.01,rot=(PI,0,0)) for s in(-1,1) for j in range(4)]; k.done()
tuft('Shrub','dry',60,.62,.62,.011)
k=K('Solar'); k.cyl('t_metal',0,0,.9,.09,1.8,8); k.box('t_metal',0,0,1.85,2.9,1.75,.07,.01,(.55,0,0)); k.box('panel',0,-.02,1.9,2.75,1.6,.05,0,(.55,0,0)); k.box('concrete',0,0,.1,.9,.9,.2,.03); k.done()
k=K('Spire')
for i,(r,h) in enumerate(((2.6,3),(2.2,3.2),(1.5,3),(1.9,2.2),(2.5,1.7))): z=[0,2.6,5.2,7.6,9.4][i]; k.blob('stone',R.uniform(-.2,.2),R.uniform(-.2,.2),z+h*.45,r,r*.9,h*.62,.22,3,R.random()*3,.3)
k.done()
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_animations=False)
