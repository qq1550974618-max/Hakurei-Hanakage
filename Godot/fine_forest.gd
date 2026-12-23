extends RefCounted
const FORMS=preload("res://assets/v22c/fine-trees-hq.glb")
const FORMS_HIGH=preload("res://assets/v23d/fine-trees-high.glb")
const CROWNS=preload("res://assets/v22b/sakura-trimmed-hq.glb")
const SIZES=[7.5,10.3,14.,19.,25.5]
const RIND=preload("res://tree_rind.gdshader")
const C07=preload("res://carved_garden.gd")

static func load_layout_zones() -> Dictionary:
	var trail:=PackedVector2Array()
	var bamboo:=PackedVector2Array()
	var txt:=FileAccess.get_file_as_string("res://assets/layout.json")
	if not txt.is_empty():
		var data=JSON.parse_string(txt)
		if data is Dictionary:
			if data.has("backtrail"):
				for a:Array in data.backtrail:
					trail.append(Vector2(float(a[0]),-float(a[1])))
			if data.has("bamboo_stems"):
				for s:Array in data.bamboo_stems:
					bamboo.append(Vector2(float(s[0]),-float(s[1])))
	return {"trail":trail,"bamboo":bamboo}

static func bamboo_overlap(p:Vector2,stems:PackedVector2Array) -> Vector2:
	var best_sq:=INF
	var near:=0
	for s in stems:
		var dsq:=p.distance_squared_to(s)
		if dsq<best_sq:best_sq=dsq
		if dsq<30.25:near+=1
	return Vector2(sqrt(best_sq),float(near))

static func backtrail_gap(p:Vector2,trail:PackedVector2Array) -> float:
	if trail.size()<2:return INF
	var best:=INF
	var a:=trail[0]
	for i in range(1,trail.size()):
		var b:=trail[i]
		best=minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
		a=b
	return sqrt(best)

static func library(scene:PackedScene) -> Dictionary:
	var root:=scene.instantiate()
	var meshes:={}
	for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		meshes[String(part.name)]=part.mesh
	root.free()
	return meshes

static func plant(tr:Transform3D,source:GeometryInstance3D,mesh:Mesh,pine:bool,forms:Dictionary,cells:Dictionary,tally:Dictionary,trail:PackedVector2Array,bamboo:PackedVector2Array,kept_bt:Array[Vector2],pruned:Array[Vector2]) -> void:
	var height:=mesh.get_aabb().end.y*tr.basis.y.length()
	var slot:=0
	while slot<(4 if pine else 3) and height>sqrt(SIZES[slot]*SIZES[slot+1]):slot+=1
	var scale_factor:float=height/SIZES[slot]
	if height<6.38:
		slot=5 if pine else 4
		scale_factor=height/5.45
	var foot:=Vector2(tr.origin.x,tr.origin.z)
	var xz_mul:=1.0
	var y_mul:=1.0
	var use_high:=false
	# 1. Remove forest trees growing inside / overlapping the southern bamboo grove.
	if foot.y>=40.2 and foot.y<=80.5 and foot.x>=-34. and foot.x<=26. and not bamboo.is_empty():
		var ov:=bamboo_overlap(foot,bamboo)
		if ov.x<2.6 or (ov.x<3.8 and ov.y>=6.):
			pruned.append(foot)
			tally["pruned_bamboo"]+=1
			return
		elif ov.x<6.0 and ov.y>=3.:
			xz_mul=minf(xz_mul,lerpf(0.72,0.96,smoothstep(3.4,6.0,ov.x)))
	# 2. Backtrail corridor: tall clean high-clearance trunks (no low horizontal branches blocking the camera!)
	#    while keeping Haiden's central rear backdrop wall dense (zero sky slit behind Haiden roof).
	if foot.y< -23.5 and foot.y> -78.0 and not trail.is_empty():
		var haiden_wall:=(foot.x>= -13.5 and foot.x<= 2.2 and foot.y>= -43.5 and foot.y<= -19.0)
		var gap:=backtrail_gap(foot,trail)
		if gap<=15.5 and not haiden_wall:
			var too_tight:=gap<3.35
			var crowd_r:=6.8 if gap<9.0 else 5.2
			var crowded:=false
			for prev in kept_bt:
				if foot.distance_squared_to(prev)<crowd_r*crowd_r:
					crowded=true;break
			# Protect the landmark framing trunk left of 山の泉 at ~(3.2, -40) by upgrading it to SugiHigh instead of deleting it!
			var near_spring_left:=foot.distance_to(Vector2(3.2,-40.0))<1.8
			if not near_spring_left and (too_tight or (crowded and gap<10.5)):
				pruned.append(foot)
				tally["pruned_bt"]+=1
				return
			kept_bt.append(foot)
			use_high=true
			var t_gap:=smoothstep(2.8,15.5,gap)
			xz_mul=lerpf(0.74 if pine else 0.68,0.96,t_gap)
			y_mul=lerpf(1.16,1.02,t_gap)
		elif haiden_wall and gap<6.5:
			xz_mul=0.88
			y_mul=1.08
	# 3. Close stair-flank trees: lift low overhanging skirts off the 60 stairs so rain light & sun reach the meadow.
	elif foot.y>=14.0 and foot.y<=41.0 and absf(foot.x)<=11.5:
		use_high=true
		xz_mul=0.90
		y_mul=1.06
	# Break up the rigid screen of low crowns specifically at the southern bridge exit.
	if foot.y>89. and foot.y<112. and absf(foot.x+6.4)<14.:
		var edge:=absf(foot.x+6.4)
		var curl:=.5+.5*sin(foot.x*1.92+foot.y*1.53)
		if edge<6.8 and (foot.y<96.5 or curl>.51):
			use_high=slot in [0,2,3] if pine else slot in [2,3]
			xz_mul*=.85+.08*curl
		else:
			xz_mul*=.936+.118*curl
		y_mul*=.97+.094*curl
	var hi_slot:=mini(slot,4 if pine else 3)
	var hi_key:=("SugiHigh" if pine else "KonaraHigh")+str(hi_slot)
	var type:=hi_key if (use_high and forms.has(hi_key+"_L0")) else (("Sugi" if pine else "Konara")+str(slot))
	if use_high and type==hi_key:
		scale_factor=height/SIZES[hi_slot]
		tally["high_bole"]+=1
	tr.basis=tr.basis.orthonormalized().scaled(Vector3(scale_factor*xz_mul,scale_factor*y_mul,scale_factor*xz_mul))
	if type.begins_with("Sugi") and (slot==2):
		if foot.distance_squared_to(Vector2(-6.2,31.))<.0001:tr.origin.x-=.35
		elif foot.distance_squared_to(Vector2(7.1,20.))<.0001:tr.origin.x+=.16
	var cell:=Vector2i(floori(tr.origin.x/19.),floori(tr.origin.z/19.))
	var id:=[type,cell,source.layers,source.cast_shadow]
	if not cells.has(id):cells[id]=[]
	cells[id].append(tr)
	tally["fir" if pine else "oak"]+=1
	tally.min_scale=minf(tally.min_scale,scale_factor);tally.max_scale=maxf(tally.max_scale,scale_factor)

static func remove_pruned_colliders(land:Node3D,pruned:Array[Vector2],pruned_sakura:Array[Vector2]=[]) -> int:
	if pruned.is_empty() and pruned_sakura.is_empty():return 0
	var game:=land.get_parent()
	if not game or not ("hull" in game):return 0
	var hull:StaticBody3D=game.hull
	if not is_instance_valid(hull):return 0
	var removed:=0
	for child in hull.get_children():
		var col:=child as CollisionShape3D
		if not col or not (col.shape is CylinderShape3D):continue
		var cyl:=col.shape as CylinderShape3D
		if col.transform.basis.y.y<.98:continue
		var cp:=Vector2(col.position.x,col.position.z)
		var hit:=false
		if cyl.height>=6.5:
			for pf in pruned:
				if cp.distance_squared_to(pf)<.45*.45:
					hit=true;break
		if not hit and cyl.height>=2.5:
			# Tight 0.28 m radius removes only the colliding sakura's trunk collider, preserving the maple 0.55 m away!
			for sf in pruned_sakura:
				if cp.distance_squared_to(sf)<.28*.28:
					hit=true;break
		if hit:
			col.queue_free()
			removed+=1
	return removed

static func install(land:Node3D,wind:Array) -> void:
	var forms:=library(FORMS)
	var high_forms:=library(FORMS_HIGH)
	for hk:String in high_forms:
		forms[hk]=high_forms[hk]
	var canopies:=measure_canopies(forms)
	var cherry:=library(CROWNS)
	var zones:=load_layout_zones()
	var trail:PackedVector2Array=zones["trail"]
	var bamboo:PackedVector2Array=zones["bamboo"]
	var kept_bt:Array[Vector2]=[]
	var pruned:Array[Vector2]=[]
	var pruned_sakura:Array[Vector2]=[]
	var tally:={"fir":0,"oak":0,"high_bole":0,"sakura":0,"pruned_sakura":0,"rocks":0,"pruned_bt":0,"pruned_bamboo":0,"pruned_col":0,"min_scale":1.,"max_scale":1.}
	var pine_ink:=preload("res://assets/hakurei_sugi-spray.png")
	var oak_ink:=preload("res://assets/hakurei_leaf_deep.png")
	var crown_shader:=preload("res://fine_crown.gdshader")
	var species_dyes:Dictionary={}
	for pine:bool in [true,false]:
		var bark:=ShaderMaterial.new();bark.shader=RIND
		bark.set_shader_parameter("rind",preload("res://assets/tree-rind-finish.png"))
		bark.set_shader_parameter("original_bark",preload("res://assets/hakurei_fir_tree_01_bark_diff_1k.jpg") if pine else preload("res://assets/hakurei_bark-graded.jpg"))
		bark.set_shader_parameter("species",0 if pine else 2)
		bark.set_shader_parameter("has_ink",true)
		for key:String in forms:
			if key.begins_with("Sugi")!=pine:continue
			var master:=key.get_slice("_L",0)
			if not species_dyes.has(master):
				var dye:=ShaderMaterial.new();dye.shader=crown_shader
				dye.set_shader_parameter("needle",pine)
				dye.set_shader_parameter("ink",pine_ink if pine else oak_ink)
				if canopies.has(master):
					var cs:Array=canopies[master]
					dye.set_shader_parameter("crown_box_u",cs[0])
					dye.set_shader_parameter("crown_xz_u",cs[1])
				wind.append(dye)
				species_dyes[master]=dye
			var mesh:Mesh=forms[key]
			mesh.surface_set_material(0,bark);mesh.surface_set_material(1,species_dyes[master])
	var cells:={}
	var inverse:=land.global_transform.affine_inverse()
	for tree:MeshInstance3D in land.get_parent().find_children("*","MeshInstance3D",true,false):
		if not tree.mesh or tree.is_queued_for_deletion():continue
		var tag:=tree.mesh.resource_name
		var name:=String(tree.name)
		var low_name:=name.to_lower()
		var low_tag:=tag.to_lower()
		# Remove colliding sakura 'Yamazakura | grove 003' at (13.20, 0, -22.20), merged 0.55 m into east-rear maple!
		if ("grove 003" in low_name and ("yamazakura" in low_name or "sakura" in low_name)) or (
			("yamazakura" in low_name or "sakura" in low_name or "sakura" in low_tag or "blossom" in low_tag)
			and Vector2(tree.global_position.x,tree.global_position.z).distance_to(Vector2(13.2,-22.2))<0.95):
			pruned_sakura.append(Vector2(tree.global_position.x,tree.global_position.z))
			tally["pruned_sakura"]+=1
			tree.hide();tree.queue_free()
			continue
		if name.begins_with("Trail | rounded stone"):
			var index:=int(tag.right(1))
			var cut:Mesh=C07.meshes["Stone"+str(index)]
			var dims:=tree.mesh.get_aabb().size/cut.get_aabb().size
			tree.material_override=null
			for s in tree.mesh.get_surface_count():tree.set_surface_override_material(s,null)
			tree.mesh=cut
			tree.scale*=dims
			tree.name="Trail incision %03d"%tally.rocks
			tree.add_to_group("trail_granite")
			tally.rocks+=1
			continue
		if "Yamazakura | ascending blossom branches" in tag:
			# Remove colliding sakura 'Yamazakura | grove 003' at (13.20, 0, -22.20), only 0.55 m from east-rear maple!
			if "grove 003" in name.to_lower() or Vector2(tree.global_position.x,tree.global_position.z).distance_to(Vector2(13.2,-22.2))<0.9:
				pruned_sakura.append(Vector2(tree.global_position.x,tree.global_position.z))
				tally["pruned_sakura"]+=1
				tree.hide();tree.queue_free()
				continue
			var part:Mesh=cherry["Yamazakura"+tag.right(1)]
			for i in part.get_surface_count():part.surface_set_material(i,tree.get_active_material(i))
			tree.mesh=part
			tally.sakura+=1
			continue
		var pine:bool="fir_tree_01_" in tag or "Sugi | evergreen" in tag or "Valley | layered fir" in tag
		if not pine and not ("tree_small_02_0" in tag or "Valley | layered broadleaf" in tag):continue
		var tr:=inverse*tree.global_transform
		plant(tr,tree,tree.mesh,pine,forms,cells,tally,trail,bamboo,kept_bt,pruned)
		tree.hide();tree.queue_free()
	for stand:MultiMeshInstance3D in land.get_parent().find_children("*","MultiMeshInstance3D",true,false):
		if not stand.multimesh or not stand.multimesh.mesh or stand.is_queued_for_deletion():continue
		var mesh:=stand.multimesh.mesh
		var tag:=mesh.resource_name
		if ("sakura" in tag.to_lower() or "yamazakura" in tag.to_lower() or "sakura" in String(stand.name).to_lower()):
			var keep_s:Array[Transform3D]=[]
			for sj in stand.multimesh.instance_count:
				var st:=stand.multimesh.get_instance_transform(sj)
				var wp:=(stand.global_transform*st).origin
				if Vector2(wp.x,wp.z).distance_to(Vector2(13.2,-22.2))<0.95:
					pruned_sakura.append(Vector2(wp.x,wp.z))
					tally["pruned_sakura"]+=1
				else:
					keep_s.append(st)
			if keep_s.size()<stand.multimesh.instance_count:
				stand.multimesh.instance_count=keep_s.size()
				for sj in keep_s.size():stand.multimesh.set_instance_transform(sj,keep_s[sj])
			continue
		var pine:bool="fir_tree_01_" in tag or "Sugi | evergreen" in tag or "Valley | layered fir" in tag
		if not pine and not ("tree_small_02_0" in tag or "Valley | layered broadleaf" in tag):continue
		var tr:=inverse*stand.global_transform
		for j in stand.multimesh.instance_count:
			plant(tr*stand.multimesh.get_instance_transform(j),stand,mesh,pine,forms,cells,tally,trail,bamboo,kept_bt,pruned)
		stand.hide();stand.queue_free()
	tally["pruned_col"]=remove_pruned_colliders(land,pruned,pruned_sakura)
	var batches:Array[MultiMeshInstance3D]=[]
	for key:Array in cells:
		var rows:Array=cells[key]
		var origin:=Vector3.ZERO
		for tr:Transform3D in rows:origin+=tr.origin
		origin/=float(rows.size())
		var tier_nodes:Array=[]
		for tier in 3:
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=forms[key[0]+"_L"+str(tier)];mm.instance_count=rows.size()
			for i in rows.size():
				var tr:Transform3D=rows[i];tr.origin-=origin;mm.set_instance_transform(i,tr)
			var group:=MultiMeshInstance3D.new()
			group.name="Dense"+key[0]+"_L"+str(tier);group.multimesh=mm
			group.layers=key[2];group.cast_shadow=key[3]
			# The normal forest's furthest tier is beyond both close cascades.
			# Retain model, crown density and aligned handoffs, including in flight.
			if tier==2 and not String(key[0]).contains("High"):
				group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.visibility_range_begin=[0.,34.,78.][tier]
			group.visibility_range_end=[34.,78.,270.][tier]
			group.visibility_range_begin_margin=[0.,2.5,5.][tier]
			group.visibility_range_end_margin=[2.5,5.,16.][tier]
			group.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			group.position=origin;land.add_child(group)
			group.set_meta("crown_master",key[0])
			batches.append(group)
			tier_nodes.append(group)
		preload("res://woodland_shading.gd").align_ranges(tier_nodes)
	bind_crowns.call_deferred(batches,canopies)
	land.set_meta("fine_forest",tally)
	print("FINE_FOREST ",JSON.stringify(tally))
	settle_rocks.call_deferred(land)

static func measure_canopies(forms:Dictionary) -> Dictionary:
	var canopies:={}
	for key:String in forms:
		if not key.ends_with("_L0"):continue
		var crown:Mesh=forms[key]
		var points:PackedVector3Array=crown.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var bounds:=AABB(points[0],Vector3.ZERO)
		for p in points:bounds=bounds.expand(p)
		var half_size:=bounds.size*.5
		canopies[key.trim_suffix("_L0")]=[
			Vector4(0.,bounds.get_center().y,0.,1./maxf(half_size.y,.5)),
			Vector2(1./maxf(half_size.x,.5),1./maxf(half_size.z,.5))]
	return canopies

static func bind_crowns(batches:Array[MultiMeshInstance3D],canopies:Dictionary) -> void:
	for group in batches:
		if not is_instance_valid(group):continue
		var settings:Array=canopies[group.get_meta("crown_master")]
		group.set_instance_shader_parameter("crown_box",settings[0])
		group.set_instance_shader_parameter("crown_xz",settings[1])

static func settle_rocks(land:Node3D) -> void:
	await land.get_tree().physics_frame
	var space:=land.get_world_3d().direct_space_state
	for rock:MeshInstance3D in land.get_tree().get_nodes_in_group("trail_granite"):
		var p:=rock.global_position
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*3.,p-Vector3.UP*4.,1<<14))
		if hit.is_empty():continue
		var bbox:=rock.global_transform*rock.mesh.get_aabb()
		var y:float=hit.position.y
		rock.global_position.y+=y-bbox.position.y-bbox.size.y*.51
		rock.set_meta("soil",y)
	var rng:=RandomNumberGenerator.new();rng.seed=2202067
	var amount:=0
	for i in 46:
		var z:=rng.randf_range(11.2,36.5) if i<27 else rng.randf_range(-63.,-28.)
		var x:=(1. if i%2==0 else -1.)*rng.randf_range(5.5 if z>0 else 11.6,19.5)
		var bunch:=[]
		for k in rng.randi_range(4,10):
			var p:=Vector3(x+rng.randfn(0.,.74),0.,z+rng.randfn(0.,.58))
			if absf(p.x)<4.8 or (p.z<0 and absf(p.x)<10.5) or p.z>39.:continue
			var soil:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*22.,p-Vector3.UP*25.,1<<14))
			if soil.is_empty() or soil.normal.y<.73:continue
			var size:=rng.randf_range(.36,.67)
			var frame:=Basis(Quaternion(Vector3.UP,soil.normal))*Basis(Vector3.UP,rng.randf_range(-PI,PI))
			bunch.append(Transform3D(frame.scaled_local(Vector3(size,.80*size,size)),soil.position-Vector3.UP*.014))
			amount+=1
		if bunch.is_empty():continue
		var key:=("Fern" if i%3 else "Grass")+str(i%3)
		for tier in 3:
			var herb:=C07.group(land,bunch,C07.meshes[key+"L"+str(tier)],bunch[0].origin,[0.,11.,29.][tier],[11.,29.,76.][tier],"Forest duff")
			herb.layers=1<<18
	land.set_meta("understorey",amount)
