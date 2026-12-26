exec(open('lm_common.py',encoding='utf8').read())  # RENAME
R=random.Random(21); SOL=[]
# сечение корпуса: от левого низа через крышу к правому низу; w — половина ширины, h — высота
PR=[(-.93,-.2),(-1,.18),(-1,.5),(-.82,.76),(-.5,.94),(-.18,1.0),(.18,1.0),(.5,.94),(.82,.76),(1,.5),(1,.18),(.93,-.2)]
def section(k,X,W,H,cut_a,cut_b,holes,turn,at):
    n=len(X); T=Matrix.Translation(at)@turn
    def ring(i,off): return [Vector((X[i],p[0]*(W[i]-off),p[1]*(H[i]-off))) for p in PR]
    J={}
    def jag(i,j,v):
        if (cut_a and i==0) or (cut_b and i==n-1):
            q=J.setdefault((i,j),(R.uniform(-.2,2.6))*(1 if i==0 else -1)); return v+Vector((-q if i==0 else q,0,0))*(-1 if i==0 else -1)*(-1)
        return v
    for off,m in((0,'t_paint'),(.42,'t_metal')):
        for part in(0,1):
            b=bmesh.new(); L=[[b.verts.new(T@jag(i,j,v)) for j,v in enumerate(ring(i,off))] for i in range(n)]
            for i in range(n-1):
                for j in range(len(PR)-1):
                    if (i,j) in holes: continue
                    is_b=(off==0 and ((i*7+j*3)%9==0 or (cut_a and i==0) or (cut_b and i==n-2)))
                    if is_b!=bool(part): continue
                    f=(L[i][j],L[i][j+1],L[i+1][j+1],L[i+1][j]); b.faces.new(f if off else f[::-1])
            k.put(b,m if not part else 'burnt') if len(b.faces) else b.free()
    # кромки дыр и разлома: полоса между обшивками
    b=bmesh.new()
    def strip(p,q,i,j):
        a=[T@jag(p[0],p[1],ring(p[0],o)[p[1]]) for o in(0,.42)]; c=[T@jag(q[0],q[1],ring(q[0],o)[q[1]]) for o in(0,.42)]
        b.faces.new([b.verts.new(v) for v in(a[0],c[0],c[1],a[1])])
    for j in range(len(PR)-1):
        for i,c in((0,1),(n-1,1)): strip((i,j),(i,j+1),i,j)
    for (i,j) in holes: strip((i,j),(i,j+1),i,j); strip((i+1,j),(i+1,j+1),i,j); strip((i,j),(i+1,j),i,j); strip((i,j+1),(i+1,j+1),i,j)
    k.put(b,'burnt')
    # рёбра жёсткости внутри, пояса и плиты снаружи
    for i in range(0,n):
        x=X[i]+(.5 if i==0 else -.5 if i==n-1 else 0); P=[T@Vector((x,p[0]*(W[i]-.62),p[1]*(H[i]-.62))) for p in PR]
        if any((i,j) in holes for j in(0,1,9,10)): P=P[3:-3]
        k.tube('t_steel',P,.2,5)
    for j in(3,5,6,8):
        k.tube('t_steel',[T@Vector((X[i],PR[j][0]*(W[i]-.55),PR[j][1]*(H[i]-.55))) for i in range(n)],.11,5)
    E=turn.to_euler()
    for i in range(n-1):
        for j in range(len(PR)-1):
            if (i,j) in holes or R.random()<.38 or j in(0,10): continue
            a,c=ring(i,0)[j],ring(i+1,0)[j+1]; m=(a+c)/2; d=ring(i,0)[j+1]-a; an=math.atan2(d.z,d.y); l=X[i+1]-X[i]
            for _ in range(R.randint(1,2)):
                u=R.uniform(-.25,.25)*l; v=R.uniform(-.2,.2)*d.length; o=Vector((m.x+u,m.y+math.cos(an)*v,m.z+math.sin(an)*v)); q=bmesh.new(); bmesh.ops.create_cube(q,size=1); bmesh.ops.scale(q,vec=(R.uniform(.35,.7)*l,R.uniform(.35,.75)*d.length,R.uniform(.1,.34)),verts=q.verts); bmesh.ops.bevel(q,geom=q.edges[:],offset=.05,segments=1,affect='EDGES'); bmesh.ops.transform(q,matrix=T@Matrix.Translation(o)@Matrix.Rotation(an,4,'X'),verts=q.verts); k.put(q,R.choice(('t_paint','t_paint','t_metal','trim','t_rust')))
    for s in(-1,1):
        P=[T@Vector((X[i],s*(W[i]+.05),H[i]*.5)) for i in range(n)]; k.tube('t_accent',P,.16,6)
    return T
def bx(k,T,m,x,y,z,sx,sy,sz,bev=.08,rot=None):
    q=bmesh.new(); bmesh.ops.create_cube(q,size=1); bmesh.ops.scale(q,vec=(sx,sy,sz),verts=q.verts); bmesh.ops.bevel(q,geom=q.edges[:],offset=min(bev,min(sx,sy,sz)*.3),segments=1,affect='EDGES'); bmesh.ops.transform(q,matrix=T@Matrix.Translation((x,y,z))@(rot or Matrix()),verts=q.verts); k.put(q,m)
def cy(k,T,m,x,y,z,r,h,r2=None,seg=24,rot=None):
    q=bmesh.new(); bmesh.ops.create_cone(q,cap_ends=True,segments=seg,radius1=r,radius2=r if r2 is None else r2,depth=h); bmesh.ops.transform(q,matrix=T@Matrix.Translation((x,y,z))@(rot or Matrix()),verts=q.verts); k.put(q,m)
k=K('Wreck'); RY=Matrix.Rotation(PI/2,4,'Y')
# корма: ангарный отсек насквозь видно с разлома
X=[0,3.6,7.2,10.8,14.4,18,21.6,25.2]; W=[7.2,7.2,7.3,7.3,7.2,7,6.6,6]; H=[8.6,8.7,8.8,8.9,8.9,8.7,8.2,7.4]
T=section(k,X,W,H,True,False,{(3,0),(3,1),(4,9),(4,10),(2,4),(5,6),(1,7)},Matrix.Rotation(math.radians(4),4,'X'),(5,0,-.7))
bx(k,T,'trim',25.4,0,3.4,.8,11.2,7.4,.2)
for y,z,r in((-3.1,2.3,1.75),(3.1,2.3,1.75),(-2.2,5.6,1.35),(2.2,5.6,1.35)):
    cy(k,T,'t_metal',26.6,y,z,r*.8,2.2,r*.75,28,RY); cy(k,T,'t_steel',28.6,y,z,r*.72,2.6,r*1.12,28,RY); cy(k,T,'burnt',29.93,y,z,r*1.0,.1,r*.98,28,RY); [cy(k,T,'t_rust',27.8+.55*i,y,z,r*(.86+.09*i),.14,None,28,RY) for i in range(4)]
for s in(-1,1): # кили и пилоны
    bx(k,T,'t_paint',20,s*10.2,3.6,9,7,.55,.15,Matrix.Rotation(s*math.radians(-14),4,'X')); bx(k,T,'t_accent',23.6,s*10.4,3.65,1.0,6.4,.6,.1,Matrix.Rotation(s*math.radians(-14),4,'X')); bx(k,T,'t_metal',20.5,s*13.6,2.8,11,1.0,1.3,.25); cy(k,T,'glow_red',15.2,s*13.6,2.8,.2,.5,None,12,RY)
bx(k,T,'t_paint',21,0,11.4,6.5,.6,6,.15,Matrix.Rotation(math.radians(24),4,'Y')); bx(k,T,'t_accent',23.2,0,13.6,1.3,.66,2.6,.1,Matrix.Rotation(math.radians(24),4,'Y'))
# рубка
bx(k,T,'t_paint',12.5,0,10.2,8,6.4,2.8,.35); bx(k,T,'t_metal',11.5,0,12.2,5,4.6,1.5,.3); bx(k,T,'burnt',8.4,0,10.7,.3,5.4,.9,.05); [bx(k,T,'t_steel',8.35,-2.4+.8*i,10.7,.4,.12,1.0,.02) for i in range(7)]; cy(k,T,'t_steel',12.4,1.2,14.6,.08,4,None,8); cy(k,T,'t_steel',11,-1.3,14,.06,2.8,None,8); cy(k,T,'glow_red',12.4,1.2,16.7,.16,.24,None,10)
# внутри кормы: ящики, трубы, лампы
for x,y,z,a in((7,-4.4,1.9,1.5),(8.8,-4.6,1.8,1.2),(7.2,-4.5,3.2,1.1),(20,3.9,1.9,1.6),(20.2,-3.6,1.7,1.4),(22.2,3.6,2.2,2.2)): bx(k,T,R.choice(('t_paint','t_accent','trim')),x,y,z-.4,a,a,a,.06)
[bx(k,T,'glow_white' if i in(1,3) else 't_metal',3+4.6*i,0,7.75,1.8,.4,.12,.03) for i in range(5)]
for y in(-2.6,2.6,-3.2): k.tube('t_metal',[T@Vector((.6+R.uniform(-1.6,0)+3*i,y,7.0)) for i in range(9)],.13,6)
# нос: завалился набок, зарылся в землю
X=[-26,-23,-19.6,-16,-12.4,-8.6,-4.6,-.8]; W=[1.5,3.2,4.6,5.7,6.5,7,7.2,7.2]; H=[2.0,4.2,5.8,7,7.8,8.3,8.6,8.6]
T2=section(k,X,W,H,False,True,{(5,9),(5,10),(4,3),(5,5),(3,7),(6,2)},Matrix.Rotation(math.radians(-13),4,'Z')@Matrix.Rotation(math.radians(-9),4,'X')@Matrix.Rotation(math.radians(-2.5),4,'Y'),(-4.6,1.4,-1.0))
bx(k,T2,'trim',-26.2,0,.9,.6,2.6,2.4,.2); [cy(k,T2,'t_metal',-14+6*i,0,H[3+i]+.5 if i<2 else 9,1.3,.9,1.0,20) for i in range(2)]; [cy(k,T2,'t_steel',-15.6+6*i,s*.45,H[3+i]+.65,.17,3.4,None,10,RY) for i in range(2) for s in(-1,1)]
for y in(-2.4,2.8): k.tube('t_metal',[T2@Vector((-.4-3*i+R.uniform(0,1.4)*(i==0),y,6.6-.35*max(0,i-3))) for i in range(6)],.13,6)
bx(k,T2,'t_accent',-7,-4.3,1.7,1.6,1.4,1.4,.06); bx(k,T2,'trim',-9.6,4.2,1.7,1.8,1.6,1.6,.06)
# обломки между половинами и борозда за кормой
for i in range(34):
    a=R.uniform(0,2*PI); r=R.uniform(3,17); x,y=r*math.cos(a)*.7+.5,r*math.sin(a)
    if abs(y)<3.2: continue
    q=R.uniform(.4,1.9); bx(k,Matrix(),R.choice(('burnt','t_paint','t_metal','t_rust')),x,y,q*.12,q*R.uniform(.8,1.8),q,q*R.uniform(.12,.4),.05,Matrix.Rotation(R.uniform(0,6),4,'Z')@Matrix.Rotation(R.uniform(-.5,.5),4,'X'))
for i in range(5): k.tube('t_metal',[(R.uniform(-2,3),R.uniform(4,7)*(-1)**i,7.2-1.0*j-R.uniform(0,.3)) if j<5 else (R.uniform(-2,3),R.uniform(4,7)*(-1)**i,1.6) for j in range(3)],.07,5)
import json
B=[]
for (XX,WW,TT,skip) in((X,W,T2,{(5,1),(6,1)}),([0,3.6,7.2,10.8,14.4,18,21.6,25.2],[7.2,7.2,7.3,7.3,7.2,7,6.6,6],T,{(3,-1),(4,1)})):
    for i in range(len(XX)-1):
        for s in(-1,1):
            if (i,s) in skip: continue
            a=TT@Vector((XX[i],s*(WW[i]-.2),2)); b=TT@Vector((XX[i+1],s*(WW[i+1]-.2),2)); m=(a+b)/2; B.append((m.x,m.y,(b-a).length+.3,1.0,math.atan2(b.y-a.y,b.x-a.x)))
a=T@Vector((26.6,0,2)); B.append((a.x,a.y,4,11.5,0)); a=T2@Vector((-26.5,0,1)); B.append((a.x,a.y,2.4,3,math.radians(-13)))
open('lmk/wreck.json','w').write(json.dumps(B))
k.done(.5); glow('glow_red',(1,.08,.03),6); glow('glow_white',(1,.85,.6),4); out('wreck',('Wreck',))
shots('wreck',(((-34,-46,22),(0,0,3)),((38,38,16),(4,0,4)),((1.5,-17,3),(8,2,4)),((4,0,2.6),(20,0,4)),((0,0,95),(0,.01,0)),((-20,30,9),(-8,0,4))))
