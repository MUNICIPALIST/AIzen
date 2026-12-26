exec(open('lm_common.py',encoding='utf8').read())  # RENAME
k=K('Spire'); DK=16.0
k.cyl('trim',0,0,.25,5.2,.5,48); k.cyl('t_metal',0,0,.9,3.4,.9,36,3.0); k.cyl('t_accent',0,0,.56,4.9,.14,48)
# три ферменные ноги
for i in range(3):
    a=PI/2+2*PI*i/3; e=Vector((math.cos(a),math.sin(a),0)); t=Vector((-e.y,e.x,0)); P=lambda z:e*(10.2*(1-z/30)**1.5+1.9)
    k.cyl('trim',*(e*12.1+Vector((0,0,.45))),2.3,.9,24,1.9); k.box('t_accent',*(e*12.1+Vector((0,0,1.05))),2.2,2.6,.3,.06,(0,0,a))
    n=14; Z=[1+28*j/n for j in range(n+1)]; w=lambda z:1.15*(1-.62*z/29); C=lambda z,s,q:P(z)+e*(q*w(z))+t*(s*w(z))+Vector((0,0,z))
    for s in(-1,1):
        for q in(-1,1): k.tube('t_paint',[C(z,s,q) for z in Z],.2,8,.13)
    for j in range(n):
        z0,z1=Z[j],Z[j+1]
        for (s0,q0),(s1,q1) in(((-1,-1),(1,-1)),((1,-1),(1,1)),((1,1),(-1,1)),((-1,1),(-1,-1))):
            k.tube('t_steel',[C(z0,s0,q0),C(z1,s1,q1)],.075,5); k.tube('t_steel',[C(z1,s0,q0),C(z1,s1,q1)],.075,5)
    k.tube('t_metal',[P(z)+Vector((0,0,z)) for z in Z],.22,8,.14)
    [k.cyl('glow_blue',*(P(z)+e*(w(z)+.12)+Vector((0,0,z))),.13,.5,8) for z in(6,13,21)]
# ствол
k.cyl('t_metal',0,0,17,1.55,33,28,1.35); k.cyl('t_paint',0,0,45,1.35,24,28,1.0); k.cyl('t_metal',0,0,64,1.0,14,24,.62)
for z in(4,8,12,20,24,28,33,37,41,45,49,53): k.cyl('t_steel',0,0,z,1.75 if z<33 else 1.5,.34,28)
for i in range(6): a=PI/3*i+PI/6; k.box('glow_blue',1.5*math.cos(a),1.5*math.sin(a),17,.1,.07,31,.02,(0,0,a)); k.box('t_paint',1.45*math.cos(a+PI/6),1.45*math.sin(a+PI/6),45,.35,.5,23,.05,(0,0,a+PI/6))
# палуба с ограждением: сюда закидывает платформа
def ringp(m,r0,r1,z,h,seg=48):
    b=bmesh.new(); V=[[b.verts.new((r*math.cos(2*PI*i/seg),r*math.sin(2*PI*i/seg),y)) for i in range(seg)] for r,y in((r0,z),(r1,z),(r1,z+h),(r0,z+h))]
    for i in range(seg):
        for p in range(4): b.faces.new((V[p][i],V[p][(i+1)%seg],V[(p+1)%4][(i+1)%seg],V[(p+1)%4][i]))
    bmesh.ops.recalc_face_normals(b,faces=b.faces); k.put(b,m)
def deck(z,r,rail):
    ringp('t_metal',1.5,r,z-.45,.45); ringp('trim',1.7,r-.35,z,.05); ringp('t_accent',r-.3,r+.08,z-.3,.4)
    for i in range(12): a=PI/6*i; k.box('t_steel',(r*.55)*math.cos(a),(r*.55)*math.sin(a),z-.75,r*.9,.22,.5,.03,(0,0,a)); k.tube('t_steel',[(1.5*math.cos(a),1.5*math.sin(a),z-3),(r*.85*math.cos(a),r*.85*math.sin(a),z-.6)],.1,6)
    if rail:
        for y in(.55,1.05): k.tube('t_steel',[((r-.08)*math.cos(2*PI*i/48),(r-.08)*math.sin(2*PI*i/48),z+y) for i in range(49)],.045,6)
        [k.cyl('t_steel',(r-.08)*math.cos(PI/12*i),(r-.08)*math.sin(PI/12*i),z+.55,.05,1.1,6) for i in range(24)]
deck(DK,8.0,True); deck(33,4.6,True); deck(52,3.4,False)
for i in range(3): a=PI/6+2*PI*i/3; k.box('t_paint',6.4*math.cos(a+.5),6.4*math.sin(a+.5),DK+.7,1.1,1.8,1.3,.08,(0,0,a+.5)); k.box('glow_blue',6.0*math.cos(a+.5)-.0,6.0*math.sin(a+.5),DK+1.38,.1,1.0,.06,.01,(0,0,a+.5))
for i in range(6): a=PI/3*i; k.box('t_metal',4.7*math.cos(a),4.7*math.sin(a),31.2,2.2,.8,1.4,.12,(0,0,a)); k.cyl('glow_red' if i%2 else 'glow_blue',5.7*math.cos(a),5.7*math.sin(a),33.3,.14,.24,10)
for i in range(3):
    a=PI/2+2*PI*i/3; k.tube('t_steel',[(1.2*math.cos(a),1.2*math.sin(a),51),(11.8*math.cos(a+PI/3)*1.55,11.8*math.sin(a+PI/3)*1.55,.4)],.06,5); k.cyl('trim',11.8*math.cos(a+PI/3)*1.55,11.8*math.sin(a+PI/3)*1.55,.4,1.1,.8,16)
# верхушка
k.cyl('t_metal',0,0,72,2.6,1.2,32,1.4); [k.box('t_paint',2.4*math.cos(PI/2*i),2.4*math.sin(PI/2*i),75,.5,.9,6,.12,(0,.22,PI/2*i)) for i in range(4)]; k.cyl('glow_blue',0,0,73.4,.95,2.4,24,.5); k.done(.6)
k=K('SpireSpinA'); 
def rg(k,R0,z,th,n,tilt):
    ringm=[(R0*math.cos(2*PI*i/64),R0*math.sin(2*PI*i/64),z) for i in range(65)]; k.tube('t_paint',ringm,th,8); [k.box('t_metal',R0*math.cos(2*PI*i/n),R0*math.sin(2*PI*i/n),z,1.1,1.5,1.0,.15,(0,0,2*PI*i/n)) for i in range(n)]; [k.box('glow_blue',(R0+.6)*math.cos(2*PI*i/n),(R0+.6)*math.sin(2*PI*i/n),z,.08,.9,.3,.02,(0,0,2*PI*i/n)) for i in range(n)]
rg(k,6.2,0,.34,6,0); k.done(.6); k=K('SpireSpinB'); rg(k,4.4,0,.26,4,0); k.done(.6)
D.objects['SpireSpinA'].location=(0,0,60); D.objects['SpireSpinB'].location=(0,0,65.5)
glow('glow_red',(1,.08,.03),6); glow('glow_blue',(.3,.8,1),5); out('spire',('Spire','SpireSpinA','SpireSpinB'))
shots('spire',(((-60,-75,30),(0,0,36)),((20,-24,3),(0,0,16)),((0,-7,17.8),(0,20,17)),((14,-10,24),(0,0,16))))
