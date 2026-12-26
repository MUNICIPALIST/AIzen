exec(open('lm_common.py',encoding='utf8').read())  # RENAME
# восьмая часть кольца: балка и три опоры. Ось Y блендера — минус Z в Godot
RR=124.0; H=13.0; k=K('Skyrail'); A0,A1=0,PI/4; n=18
def sweep(m,prof,seg=n):
    b=bmesh.new(); L=[]
    for i in range(seg+1):
        a=A0+(A1-A0)*i/seg; L.append([b.verts.new(((RR+x)*math.cos(a),(RR+x)*math.sin(a),z)) for x,z in prof])
    for i in range(seg):
        for j in range(len(prof)): b.faces.new((L[i][j],L[i+1][j],L[i+1][(j+1)%len(prof)],L[i][(j+1)%len(prof)]))
    b.faces.new(L[0][::-1]); b.faces.new(L[-1]); bmesh.ops.recalc_face_normals(b,faces=b.faces); k.put(b,m)
r=lambda x0,x1,z0,z1:[(x0,z0),(x1,z0),(x1,z1),(x0,z1)]
sweep('t_paint',[(-.55,H-1.5),(.55,H-1.5),(.75,H-1.1),(.75,H-.3),(.55,H),(-.55,H),(-.75,H-.3),(-.75,H-1.1)]); sweep('t_steel',r(-.2,.2,H,H+.18)); sweep('t_accent',r(.75,.8,H-.85,H-.6)); sweep('t_accent',r(-.8,-.75,H-.85,H-.6)); sweep('t_metal',r(-1.0,-.86,H-1.35,H-1.2)); sweep('t_metal',r(.86,1.0,H-1.35,H-1.2))
for i in range(36): a=(i+.5)/36*PI/4; k.box('t_metal',RR*math.cos(a),RR*math.sin(a),H-.7,1.62,.22,1.0,.03,(0,0,a))
for q in(7.5,22.5,37.5):
    a=math.radians(q); c,s=math.cos(a),math.sin(a); P=lambda x,z,t=0:(( RR+x)*c-t*s,(RR+x)*s+t*c,z)
    k.box('trim',*P(0,.35),3.4,3.4,.7,.1,(0,0,a)); k.box('t_accent',*P(0,.74),2.6,2.6,.1,.02,(0,0,a)); k.cyl('t_paint',*P(0,5.6),.95,9.8,20,.7); [k.cyl('t_metal',*P(0,z),1.02-.02*z,.3,20) for z in(1.3,4,7,9.6)]
    k.box('t_metal',*P(0,10.9),2.6,1.5,1.3,.2,(0,0,a)); [k.tube('t_metal',[P(e*.5,9.4),P(e*1.15,10.7)],.16,8) for e in(-1,1)]; k.box('glow_white',*P(-1.32,10.9),.06,.7,.16,.01,(0,0,a)); k.box('glow_white',*P(1.32,10.9),.06,.7,.16,.01,(0,0,a)); k.box('t_metal',*P(.95,1.9),.4,.8,1.5,.05,(0,0,a))
k.done(.6)
# вагоны: вперёд смотрит +Y блендера
def bogie(k):
    for y in(-3.2,3.2): k.box('m_dark',0,y,.35,2.0,1.6,.5,.08); [k.box('m_dark',s*.98,y,-.35,.3,1.5,1.2,.06) for s in(-1,1)]
k=K('TrainHead'); bogie(k)
b=bmesh.new(); S=[(-4.6,1.35,.6,3.2),(1.6,1.35,.6,3.2),(3.4,1.25,.62,2.7),(4.8,.95,.7,1.75),(5.5,.5,.85,1.25)]; L=[]
for y,w,z0,z1 in S: L.append([b.verts.new(v) for v in((-w,y,z0),(w,y,z0),(w,y,z0+(z1-z0)*.7),(w*.7,y,z1),(-w*.7,y,z1),(-w,y,z0+(z1-z0)*.7))])
for p,q in zip(L,L[1:]): [b.faces.new((p[j],p[(j+1)%6],q[(j+1)%6],q[j])) for j in range(6)]
b.faces.new(L[0][::-1]); b.faces.new(L[-1]); bmesh.ops.recalc_face_normals(b,faces=b.faces); k.put(b,'m_white')
k.box('m_glass',0,3.55,2.22,1.5,1.5,.5,.08,(-.62,0,0)); [k.box('m_dark',s*1.36,-1.4,1.7,.04,5,.5,.01) for s in(-1,1)]; [k.box('m_glow',s*1.385,-1.4,1.25,.03,5.6,.07,0) for s in(-1,1)]; [k.box('m_lamp',s*.55,5.25,1.08,.36,.3,.16,.03) for s in(-1,1)]; [k.box('m_dark',0,-3.6+1.2*i,3.25,1.5,.8,.18,.04) for i in range(4)]; k.done(.6)
k=K('TrainCar'); bogie(k); k.box('m_dark',0,0,.75,2.7,8.8,.35,.08); k.box('m_paint',0,0,2.15,2.55,8.2,2.5,.1); [k.box('m_dark',s*1.29,-3.6+.9*i,2.15,.08,.16,2.3,.02) for i in range(9) for s in(-1,1)]; [k.box('m_glow',s*1.36,0,.95,.03,8.4,.06,0) for s in(-1,1)]; k.box('m_lamp_red',0,-4.42,.9,1.2,.05,.1,.01); k.done(.6)
# грузовой корабль в небе
k=K('Freighter'); 
b=bmesh.new(); S=[(-14,3.2,-1.6,2.2),(-6,3.8,-2,2.8),(6,3.6,-2,2.6),(12,2.5,-1.5,1.7),(16,.9,-.7,.5)]; L=[]
for y,w,z0,z1 in S: L.append([b.verts.new(v) for v in((-w*.7,y,z0),(w*.7,y,z0),(w,y,(z0+z1)/2-.3),(w*.75,y,z1),(-w*.75,y,z1),(-w,y,(z0+z1)/2-.3))])
for p,q in zip(L,L[1:]): [b.faces.new((p[j],p[(j+1)%6],q[(j+1)%6],q[j])) for j in range(6)]
b.faces.new(L[0][::-1]); b.faces.new(L[-1]); bmesh.ops.recalc_face_normals(b,faces=b.faces); k.put(b,'m_white')
for s in(-1,1):
    [k.box('m_paint',s*4.6,-7.5+5.2*i,-.9,3.0,4.8,3.0,.12) for i in range(3)]; k.box('m_dark',s*3.8,-2,1.0,2.6,16.5,.6,.1); k.cyl('m_dark',s*7.6,-9,.9,1.7,8,20,1.5,(PI/2,0,0)); k.cyl('m_white',s*7.6,-8,.9,1.85,3.2,20,None,(PI/2,0,0)); k.box('m_dark',s*5.6,-8.5,1.0,3.4,3.2,.7,.1); k.box('m_white',s*2.2,-12.4,4.2,.35,4,4.2,.08,(.35,0,0)); k.box('m_glow',s*3.62,1,.55,.05,9,.12,0)
k.box('m_glass',0,12.3,1.35,2.2,2.4,.7,.1,(-.3,0,0)); k.box('m_dark',0,-2,2.9,3.4,12,.7,.15); [k.box('m_dark',0,-6+3.5*i,-2.2,3.4,2.2,.6,.1) for i in range(4)]; k.box('m_glow',0,3,-2.12,1.2,3,.1,.01); k.done(.6)
for n,c in(('m_dark',(.05,.055,.065)),('m_white',(.6,.63,.67)),('m_paint',(.3,.32,.35)),('m_glass',(.01,.015,.02))):
    m=mat(n); m.use_nodes=True; q=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'); q.inputs['Base Color'].default_value=(*c,1); q.inputs['Roughness'].default_value=.12 if n=='m_glass' else .55; q.inputs['Metallic'].default_value=.3; VIEW[n]=c
glow('glow_white',(1,.85,.6),4); glow('m_glow',(.35,.8,1),4); glow('m_lamp',(1,.93,.8),10); glow('m_lamp_red',(1,.08,.03),6)
out('skyrail',('Skyrail',)); out('sky_life',('TrainHead','TrainCar','Freighter'))
for n,p in(('TrainHead',(124+6,-14,13)),('TrainCar',(136,-14,13)),('Freighter',(150,-20,14))): D.objects[n].location=p
shots('rail',(((90,-40,10),(120,30,8)),((122,-2,16),(136,-14,14)),((165,10,20),(150,-20,14))))
