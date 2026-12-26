"""Собирает уровень «Плотина» из круглой карты: правила боя те же, местность своя. python level.py папка_проекта"""
import re,math,sys,random
sys.path.insert(0,'.'); from plan import PORTALS
G=sys.argv[1]+'/'; P=G+'scenes/defense/'; s=open(P+'defense_level.tscn',encoding='utf8').read().replace('\r\n','\n'); random.seed(4)
i=s.index('[node '); head=s[:i]; bl=[b.strip('\n') for b in re.split(r'\n(?=\[(?:node|editable|connection))',s[i:])]
f=lambda v:('%.3f'%v).rstrip('0').rstrip('.') if abs(v)>1e-4 else '0'
def nm(b): m=re.match(r'\[node name="([^"]+)"(?:[^\]]*? parent="([^"]*)")?',b); return (m[1],m[2]) if m else (None,None)
def put(name,parent,res,x,z,deg=0,y=0,extra='',group=False): return '[node name="%s" parent="%s"%s instance=ExtResource("%s")]\nposition = Vector3(%s, %s, %s)\nrotation = Vector3(0, %s, 0)%s'%(name,parent,' groups=["navigation_source"]' if group else '',res,f(x),f(y),f(z),f(math.radians(deg)),extra and '\n'+extra)
CON=('Geometry','Covers','Gadgets','Decor','Crystals','Buildings','Field'); out=[]; ed=[]
SLUICE=['[node name="Flood" type="Node3D" parent="."]\nscript = ExtResource("flood")']
VEH={'Helicopter1':(-29,1,-90),'Helicopter2':(-31,46+0,0),'Jet1':(29,1,90),'Tank1':(-10,27,20),'Tank2':(10,27,-20),'Hoverbike1':(-3,26,0),'Hoverbike2':(3,26,0),'Rover1':(-9,-23,0),'Rover2':(9,-23,0)}
def pad(name,x,z,tx,ty,tz,arc=3.):
    a=math.atan2(-(tx-x),-(tz-z)); d=math.hypot(tx-x,tz-z); ed.append('[editable path="Gadgets/%s"]'%name); return ['[node name="%s" parent="Gadgets" instance=ExtResource("g_jump")]\nposition = Vector3(%s, 0, %s)\nrotation = Vector3(0, %s, 0)\narc = %s'%(name,f(x),f(z),f(a),f(arc)),'[node name="Target" parent="Gadgets/%s" index="3"]\nposition = Vector3(0, %s, %s)'%(name,f(ty),f(-d))]
def pad_up(name,x,y,z,tx,ty,tz,arc): q=pad(name,x,z,tx,ty-y,tz,arc); q[0]=q[0].replace('Vector3(%s, 0, %s)'%(f(x),f(z)),'Vector3(%s, %s, %s)'%(f(x),f(y),f(z))); return q
IN={}
IN['Buildings']=[put('Hangar','Buildings','b_hangar',52,-84,20),put('Command','Buildings','b_command',-45,-86,-20),put('Power','Buildings','b_power',-76,41,200),put('Lab','Buildings','b_lab',76,41,160),
 put('Post1','Buildings','b_post',-96,-42,90),put('Post2','Buildings','b_post',97,-45,-90),put('Post3','Buildings','b_post',-8,-101,0)]
# укрытия стоят попарно по бокам дорог
C=[]; n=0
def cov(k,x,z,deg):
    global n; n+=1; C.append(put({'cov_low':'CoverLow','cov_high':'CoverHigh','cov_crates':'Crates'}.get(k,'Bunker')+str(n),'Covers',k,x,z,deg,group=True))
have=set(re.findall(r'instance=ExtResource\("(cov_\w+)"\)',s)); print('укрытия',have)
LOW,HIGH='cov_low','cov_high'; CR='cov_crates' if 'cov_crates' in have else LOW
for x,z,d,k in [(-6,-32,0,LOW),(5,-35,0,HIGH),(-15,-42,30,LOW),(15,-43,-30,LOW),(-17,-60,60,HIGH),(17,-60,-60,HIGH),(-3,-70,0,LOW),(8,-76,0,LOW),(-10,-92,0,HIGH),(4,-94,0,LOW),(-4,-105,0,LOW),
 (-38,-6,80,LOW),(-52,-20,60,HIGH),(-60,-14,75,LOW),(-72,-32,60,LOW),(-88,-36,80,HIGH),(-86,-18,90,LOW),(38,-5,-80,LOW),(52,-19,-60,HIGH),(62,-13,-70,LOW),(73,-33,-55,LOW),(88,-40,-80,HIGH),(86,-22,-90,LOW),
 (-40,24,70,LOW),(-54,33,70,HIGH),(-92,28,50,LOW),(-106,2,0,LOW),(40,24,-70,LOW),(54,33,-70,HIGH),(92,28,-50,LOW),(106,-1,0,LOW),(-24,-80,90,LOW),(-34,-74,100,HIGH),(24,-80,90,LOW),(34,-74,80,HIGH),(-62,-93,60,LOW),(64,-93,-60,LOW),
 (-12,-26,20,LOW),(12,-26,-20,LOW),(-25,-10,75,LOW),(25,-9,-75,LOW)]: cov(k,x,z,d)
IN['Covers']=C
# на уступах бруствер у края: стрелять вниз удобно
for x,z,d in [(-25.5,-41,90),(-25.5,-58,90),(25.5,-41,90),(25.5,-57,90)]: n+=1; C.append(put('CoverLow%d'%n,'Covers',LOW,x,z,d,7,group=True))
B=[(-8,-38),(9,-52-13),(-3,-88),(-46,-9),(-68,-24),(-95,-28),(47,-15),(70,-30),(96,-32),(-48,20),(-101,14),(48,21),(101,12),(-28,-79),(29,-80),(-57,-77),(59,-79)]
IN['Gadgets']=['[node name="Barrel%d" parent="Gadgets" groups=["navigation_source"] instance=ExtResource("g_barrel")]\nposition = Vector3(%s, 0, %s)'%(k+1,f(x),f(z)) for k,(x,z) in enumerate(B)]
IN['Gadgets']+=[put('HealStation1','Gadgets','g_heal',-18,10,60),put('HealStation2','Gadgets','g_heal',18,10,-60),put('HealStation3','Gadgets','g_heal',5,-81,0),put('HealStation4','Gadgets','g_heal',-34,-46,90,7),put('HealStation5','Gadgets','g_heal',34,-46,-90,7)]
IN['Gadgets']+=pad('JumpPad1',-8,-15,-31,7,-44)+pad('JumpPad2',8,-15,31,7,-44)+pad('JumpPad3',-34,22,-36.5,31,42.6,7)+pad('JumpPad4',34,22,36.5,31,42.6,7)+pad_up('JumpPad5',-14.5,31,48.6,0,7,-50,5)
IN['Field']=[put('Rock','Field','canyon',0,0)]
fld=set(re.findall(r'instance=ExtResource\("(f_\w+)"\)',s)); print('поле',fld)
def fl(name,k,x,z,d,y=0):
    if k in fld: IN['Field'].append(put(name,'Field',k,x,z,d,y,group=True))
fl('Pillbox1','f_pillbox',-20,-49.5,-70); fl('Pillbox2','f_pillbox',19,-66,110); fl('Tank1F','f_tank',-101,-40,0); fl('Tank2F','f_tank',100,-46,0); fl('Mast1','f_mast',-34,-58,0,7); fl('Mast2','f_mast',35,-57,0,7); fl('Mast3','f_mast',-47,8,0,7); fl('Mast4','f_mast',47,10,0,7)
def side(b):
    p=[float(q) for q in re.search(r'position = Vector3\((.*)\)',b)[1].split(',')]; k=124/179; return re.sub(r'position = .*','position = Vector3(%s, 45, %s)'%(f(p[0]*k),f(p[2]*k)),b)
k=0
for b in bl:
    n_,p=nm(b); 
    if n_ is None or (p and p.split('/')[0] in CON): continue
    if p=='HeroBounds': b=side(b)
    if p=='WaveManager' and n_.startswith('Portal'):
        if n_=='Portal1':
            for q,((x,z),d,t) in enumerate(PORTALS): out.append(put('Portal%d'%(q+1),'WaveManager','portal',x,z,-d,extra='title = "%s"'%t))
        continue
    if n_ in VEH:
        x,z,d=VEH[n_]
        if n_=='Helicopter2': x,z=36,-88+0; x,z=44,-66
        b=re.sub(r'position = .*','position = Vector3(%s, 0.06, %s)'%(f(x),f(z)),b); b=re.sub(r'rotation = .*','rotation = Vector3(0, %s, 0)'%f(math.radians(d)),b)
    if n_=='Jet2': continue
    if n_=='WaveManager': b=re.sub(r'area = .*','area = Rect2(-124, -124, 248, 248)\nportals_per_wave = Array[int]([1, 2, 3, 3, 4, 5, 6, 7])',b)
    if n_=='Commander': b=b.replace('limits = Rect2(-172, -172, 344, 344)','limits = Rect2(-118, -118, 236, 176)').replace('max_height = 215.0','max_height = 150.0')
    if n_=='Dressing': b=re.sub(r'\ncables = .*','',b); b=re.sub(r'half_size = .*','half_size = Vector2(122, 122)',b); b=re.sub(r'stones = .*','stones = 1500',b); b=re.sub(r'snowy = .*','snowy = [NodePath("../Covers")]',b)
    out.append(b)
    if n_=='Geometry':
        out.append('[node name="Walk" type="StaticBody3D" parent="Geometry"]\ncollision_layer = 524288\ncollision_mask = 0'); out.append('[node name="Shape" type="CollisionShape3D" parent="Geometry/Walk"]\nshape = ExtResource("dam_walk")')
        for q,x in enumerate((-16.4,16.4)): out.append('[node name="Deck%d" type="CSGBox3D" parent="Geometry"]\nvisible = false\nposition = Vector3(%s, 6.88, -52)\nuse_collision = true\nsize = Vector3(18, 0.24, 3.7)'%(q+1,f(x)))
        for q,x in enumerate((-16.4,16.4)):
            for e in(-1,1): out.append('[node name="Rail%d%s" type="CSGBox3D" parent="Geometry"]\nvisible = false\nposition = Vector3(%s, 7.75, %s)\nuse_collision = true\nsize = Vector3(17.4, 1.6, 0.14)'%(q+1,'AB'[e>0],f(x),f(-52+e*1.85)))
    if n_=='Snowfall': # земля и скалы — вне карты проходов: для неё есть Walk
        out.append('[node name="Terrain" type="Node3D" parent="."]')
        for t in('rock','dam'): out.append('[node name="%sBody" type="StaticBody3D" parent="Terrain"]\ncollision_mask = 0'%t.title()); out.append('[node name="Shape" type="CollisionShape3D" parent="Terrain/%sBody"]\nshape = ExtResource("dam_%s")'%(t.title(),t))
        out.append('[node name="LakeBed" type="StaticBody3D" parent="Terrain"]\ncollision_mask = 0'); out.append('[node name="Shape" type="CollisionShape3D" parent="Terrain/LakeBed"]\nposition = Vector3(0, 25.9, 98)\nshape = SubResource("lake_bed")')
    if n_ in CON: out+=IN.get(n_,[])
    if n_=='Gadgets': out+=SLUICE
# земля: имя «Ground» ищут другие скрипты, поэтому она остаётся в Geometry, но в карту проходов не входит
head=head.replace('res://scenes/defense/snow_ground_center.tres','res://scenes/canyon/ground_dam.tres')
add='[ext_resource type="Script" path="res://scenes/canyon/flood.gd" id="flood"]\n'+'\n'.join('[ext_resource type="Shape3D" path="res://scenes/canyon/%s_shape.res" id="dam_%s"]'%(t,t) for t in('rock','dam','walk'))+'\n[ext_resource type="PackedScene" path="res://scenes/canyon/canyon.tscn" id="canyon"]\n'
head=head.replace('[ext_resource',add+'[ext_resource',1); head=head.replace('[sub_resource','[sub_resource type="BoxShape3D" id="lake_bed"]\nsize = Vector3(124, 2, 104)\n\n[sub_resource',1)
j=next(k for k,b in enumerate(out) if '"Walk"' in b); out.insert(j,'[node name="Ground" type="CSGBox3D" parent="Geometry"]\nposition = Vector3(0, -0.25, 0)\nuse_collision = true\nsize = Vector3(300, 0.5, 300)\nmaterial = ExtResource("e1")')
ed_all=ed+[b for b in bl if b.startswith('[editable') and not re.search(r'path="(%s)/'%'|'.join(CON),b)]
body='\n\n'.join(out+ed_all)+'\n'
for l in re.findall(r'\[ext_resource[^\n]*\n',head):
    if 'ExtResource("%s")'%re.search(r' id="([^"]*)"',l)[1] not in body+head: head=head.replace(l,'')
head=head.replace('agent_max_climb = 0.1','agent_max_climb = 0.2'); assert 'agent_max_climb = 0.2' in head
head=re.sub(r'^\[gd_scene[^\]]*\]','[gd_scene format=3]',head)
for n_,g_ in(('Geometry',''),('Walk',' groups=["navigation_source"]'),('Deck1',' groups=["navigation_source"]'),('Deck2',' groups=["navigation_source"]')): body=re.sub(r'(\[node name="%s"[^\]]*?)( groups=\[[^\]]*\])?\]\n'%n_,lambda m:m[1]+g_+']\n',body,count=1)
open(P+'dam_level.tscn','w',encoding='utf8',newline='\n').write(head+body); print('узлов',len(out))
