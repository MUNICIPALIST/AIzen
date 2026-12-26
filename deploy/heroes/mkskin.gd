extends SceneTree
# bin + png из Blender -> модель, кожа и текстуры в проекте
const OUT="res://assets/models/hero/skins/"
const WR=.767
func hx(x): return WR+(x-WR)*.8
func hz(z): return -.041+(z+.041)*.86
const CUR={"R":{"f_index":[22,45,30],"f_middle":[70,75,45],"f_ring":[74,78,45],"thumb":[62,30]},"L":{"f_index":[38,62,42],"f_middle":[38,62,42],"f_ring":[38,62,42],"thumb":[58,20]}}
const YUP=Basis(Vector3(1,0,0),Vector3(0,0,-1),Vector3(0,1,0))
func rows(a,b,c): return Basis(a,b,c).transposed()
func bl(b:Basis): return YUP*b*YUP.inverse()
func eul(x,y,z): return Basis(Vector3.BACK,deg_to_rad(z))*Basis(Vector3.UP,deg_to_rad(y))*Basis(Vector3.RIGHT,deg_to_rad(x))
# руки от первого лица: предплечья с кистями, пальцы сжаты на рукояти
func arms(name,s:Skeleton3D,place,order,P,N,U,B,W,I):
	for sd in ["R","L"]:
		var turns={}; var k=-1.0 if sd=="R" else 1.0
		for f in CUR[sd]:
			if f!="thumb":
				for i in 3: turns["%s.0%d.%s"%[f,i+1,sd]]=Quaternion(YUP*Vector3.UP,deg_to_rad(CUR[sd][f][i]*k))
		turns["thumb.01."+sd]=Quaternion(Vector3.RIGHT,deg_to_rad(CUR[sd].thumb[0])); turns["thumb.02."+sd]=Quaternion(YUP*Vector3.BACK,deg_to_rad(-k*CUR[sd].thumb[1]))
		for t in turns: if not place.has(t): print("нет кости ",t)
		var pose={}
		var solve=func(n,me):
			if pose.has(n): return pose[n]
			var p=s.get_bone_parent(s.find_bone(n)); while p>=0 and not place.has(s.get_bone_name(p)): p=s.get_bone_parent(p)
			var g:Transform3D=place[n]
			if p>=0: var pn=s.get_bone_name(p); g=me.call(pn,me)*place[pn].affine_inverse()*place[n]
			if turns.has(n): var q=Basis(turns[n]); var r:Basis=place[n].basis; g=g*Transform3D(r.inverse()*q*r,Vector3.ZERO)
			pose[n]=g; return g
		for n in order: solve.call(n,solve)
		var a=.55 if sd=="R" else .75; var c:Vector3=pose["f_middle.01."+sd].origin*a+pose["palm."+sd].origin*(1-a)-Vector3(0,.046,0)
		var M:Basis=bl(eul(-10,0,8)*rows(Vector3(0,0,1),Vector3(-1,0,0),Vector3(0,-1,0))) if sd=="R" else bl(eul(0,-34,30)*Basis.from_scale(Vector3(1,-1,-1)))
		var X=Transform3D(M,Vector3.ZERO)*Transform3D(Basis.IDENTITY,-c)
		var mats=order.map(func(n): return X*pose[n]*place[n].affine_inverse())
		var keep=order.map(func(n): return ("."+sd) in n and ["forearm","hand","palm","thumb","f_","fa-mod"].any(func(x): return n.begins_with(x)))
		var V=P.size(); var ok=PackedByteArray(); ok.resize(V); var per=B.size()/V
		for i in V:
			var best=0
			for j in per: if W[i*per+j]>W[i*per+best]: best=j
			ok[i]=1 if keep[B[i*per+best]] else 0
		var ids=PackedInt32Array(); ids.resize(V); ids.fill(-1); var p2=PackedVector3Array(); var n2=PackedVector3Array(); var u2=PackedVector2Array(); var c2=PackedFloat32Array(); var i2=PackedInt32Array()
		for t in range(0,I.size(),3):
			if not (ok[I[t]] and ok[I[t+1]] and ok[I[t+2]]): continue
			for j in 3:
				var v=I[t+j]
				if ids[v]<0:
					ids[v]=p2.size(); var x=Vector3.ZERO; var y=Vector3.ZERO
					for q in per: var w=W[v*per+q]; if w>0: var m:Transform3D=mats[B[v*per+q]]; x+=(m*P[v])*w; y+=(m.basis*N[v])*w
					p2.append(x); n2.append(y.normalized()); u2.append(U[v]); c2.append_array([P[v].x,P[v].y,P[v].z])
				i2.append(ids[v])
		var arr=[]; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX]=p2; arr[Mesh.ARRAY_NORMAL]=n2; arr[Mesh.ARRAY_TEX_UV]=u2; arr[Mesh.ARRAY_INDEX]=i2; arr[Mesh.ARRAY_CUSTOM0]=c2
		var fl=Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT; var am=ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},fl)
		var st=SurfaceTool.new(); st.create_from(am,0); st.generate_tangents(); var out=ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays(),[],{},fl)
		ResourceSaver.save(out,OUT+name+"_arm_"+sd.to_lower()+".res",ResourceSaver.FLAG_COMPRESS); print("ARM ",name," ",sd," t ",i2.size()/3," ",out.get_aabb())
func _initialize():
	var m=load("res://assets/models/hero/hero.glb").instantiate(); var s:Skeleton3D=m.find_children("*","Skeleton3D",true,false)[0]
	var src:Skin=s.find_children("*","MeshInstance3D",true,false)[0].skin; var skin=Skin.new(); var place={}; var was={}
	var bname=func(i): return src.get_bind_name(i) if src.get_bind_name(i) else s.get_bone_name(src.get_bind_bone(i))
	for i in src.get_bind_count(): place[bname.call(i)]=src.get_bind_pose(i).affine_inverse()
	was=place.duplicate()
	var J={"forearm":Vector3(.455,1.3475,-.052),"forearm.%s.003":Vector3(.560,1.3475,-.048)}
	for n in place.keys():
		if not n.ends_with(".L") and not n.ends_with(".L.003"): continue
		var o:Vector3=place[n].origin; var t=null
		if n=="forearm.L": t=J["forearm"]
		elif n=="forearm.L.003": t=J["forearm.%s.003"]
		elif n.begins_with("palm") or n.begins_with("f_"): t=Vector3(hx(o.x),1.347,hz(o.z))
		elif n.begins_with("thumb.0"): t=Vector3(hx(o.x),1.344,hz(o.z)*.92)
		if t==null: continue
		place[n].origin=t; var r=n.replace(".L",".R"); if place.has(r): place[r].origin=Vector3(-t.x,t.y,t.z)
	var rest={}
	for n in place:
		var b=s.find_bone(n); var p=s.get_bone_parent(b)
		while p>=0 and not place.has(s.get_bone_name(p)): p=-1
		if p<0: continue
		var pn=s.get_bone_name(p); var a=(was[pn].affine_inverse()*was[n]).origin; var c=(place[pn].affine_inverse()*place[n]).origin
		if a.distance_to(c)>1e-4: rest[n]=c; if a.distance_to(s.get_bone_rest(b).origin)>.02: print("REST differs ",n,a,s.get_bone_rest(b).origin)
	var ap:AnimationPlayer=m.find_children("*","AnimationPlayer",true,false)[0]; var pos={}
	for an in ap.get_animation_list():
		var A=ap.get_animation(an)
		for t in A.get_track_count():
			var n=str(A.track_get_path(t)).get_slice(":",1); if rest.has(n) and A.track_get_type(t)==Animation.TYPE_POSITION_3D: pos[n]=pos.get(n,0)+1
	print("RESTS ",rest.size()," позиционные дорожки ",pos)
	var order=[]
	for i in src.get_bind_count(): var n=bname.call(i); order.append(n); skin.add_named_bind(n,place[n].affine_inverse())
	skin.set_meta("rest",rest); ResourceSaver.save(skin,OUT+"suit_skin.res")
	for name in OS.get_cmdline_user_args():
		var f=FileAccess.open("../hero/out/%s.bin"%name,FileAccess.READ); var n=f.get_32(); var h=JSON.parse_string(f.get_buffer(n).get_string_from_utf8()); var V=int(h.v); var T=int(h.t)
		var v3=func(): return f.get_buffer(V*12).to_vector3_array()
		var P=v3.call(); var N=v3.call(); var ua=f.get_buffer(V*8).to_float32_array(); var U=PackedVector2Array(); U.resize(V); for i in V: U[i]=Vector2(ua[i*2],ua[i*2+1])
		var B=f.get_buffer(V*16).to_int32_array(); var W=f.get_buffer(V*16).to_float32_array(); var I=f.get_buffer(T*12).to_int32_array()
		var map=h.bones.map(func(x): return order.find(x)); assert(not -1 in map,str(h.bones)); for i in B.size(): B[i]=map[B[i]]
		arms(name,s,place,order,P,N,U,B,W,I)
		var C=PackedFloat32Array(); C.resize(V*3); for i in V: C[i*3]=P[i].x; C[i*3+1]=P[i].y; C[i*3+2]=P[i].z
		var arr=[]; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX]=P; arr[Mesh.ARRAY_NORMAL]=N; arr[Mesh.ARRAY_TEX_UV]=U; arr[Mesh.ARRAY_BONES]=B; arr[Mesh.ARRAY_WEIGHTS]=W; arr[Mesh.ARRAY_INDEX]=I; arr[Mesh.ARRAY_CUSTOM0]=C
		var fl=Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var am=ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},fl); var st=SurfaceTool.new(); st.create_from(am,0); st.generate_tangents(); arr=st.commit_to_arrays()
		var im=ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},null,"suit",fl); im.generate_lods(25.0,60.0,[]); var out=im.get_mesh(); ResourceSaver.save(out,OUT+name+".res",ResourceSaver.FLAG_COMPRESS)
		var a=Image.load_from_file("../hero/out/%s_m.png"%name); var e=Image.load_from_file("../hero/out/%s_e.png"%name); a.convert(Image.FORMAT_RGBA8); e.convert(Image.FORMAT_L8); var D=a.get_data(); var E=e.get_data()
		for i in E.size(): D[i*4+3]=E[i]
		a=Image.create_from_data(a.get_width(),a.get_height(),false,Image.FORMAT_RGBA8,D); a.save_webp(OUT+name+"_mask.webp",true,.93); var q=Image.load_from_file("../hero/out/%s_n.png"%name); q.save_webp(OUT+name+"_normal.webp",true,.95)
		print("SKIN ",name," v ",V," t ",T," lods ",im.get_surface_lod_count(0)," ",out.get_aabb())
	print("DONE"); quit()
