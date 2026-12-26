src=open('stylekit.py',encoding='utf8').read(); exec(src[:src.index('# ================= ГОРОД')])
OUT='g15/assets/models/landmarks/'
def glow(n,c,e):
    m=mat(n); m.use_nodes=True; q=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'); q.inputs['Base Color'].default_value=(*c,1); q.inputs['Emission Color'].default_value=(*c,1); q.inputs['Emission Strength'].default_value=e
VIEW={'t_paint':(.6,.62,.65),'t_metal':(.16,.17,.2),'t_steel':(.45,.47,.5),'t_accent':(.8,.45,.08),'t_orange':(.8,.3,.08),'trim':(.25,.26,.3),'t_rust':(.35,.17,.1),'burnt':(.08,.07,.065),'glow_white':(1,.9,.6),'glow_blue':(.3,.8,1),'glow_red':(1,.1,.05),'colossus':(.4,.33,.3)}
def look():
    for n,m in M.items(): m.diffuse_color=(*VIEW.get(n,(.5,.5,.5)),1)
def shots(name,views):
    look(); sc=bpy.context.scene; c=D.objects.new('c',D.cameras.new('c')); sc.collection.objects.link(c); sc.camera=c; sc.render.engine='BLENDER_WORKBENCH'; s=sc.display.shading; s.light='STUDIO'; s.color_type='MATERIAL'; s.show_cavity=True; s.show_shadows=True; sc.render.resolution_x=960; sc.render.resolution_y=640; sc.render.image_settings.file_format='JPEG'; c.data.clip_end=1000; c.data.lens=30
    for i,(a,b) in enumerate(views):
        c.location=a; c.rotation_euler=(Vector(b)-Vector(a)).to_track_quat('-Z','Y').to_euler(); sc.render.filepath='//'+name; sc.render.filepath=bpy.path.abspath(__import__('os').getcwd()+'/lmk/%s%d.jpg'%(name,i)); bpy.ops.render.render(write_still=True)
def out(f,names):
    for a,b in(('t_paint','hull'),('t_metal','hull_dark'),('t_rust','hull_rust'),('trim','hull_base')):
        if a in D.materials and f!='sky_life': D.materials[a].name=b
    if f=='spire':
        for o in D.objects:
            if 'Spin' in o.name:
                for i,m in enumerate(o.data.materials):
                    if m.name in('hull','hull_dark'): q=D.materials.get('ring_'+m.name) or m.copy(); q.name='ring_'+m.name; o.data.materials[i]=q
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(o.name in names) for o in D.objects]
    bpy.ops.export_scene.gltf(filepath=OUT+f+'.glb',export_format='GLB',export_yup=True,export_animations=False,use_selection=True)
