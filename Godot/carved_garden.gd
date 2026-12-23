extends RefCounted
const Nursery=preload("res://woodland_forms.gd")

const FORMS=preload("res://assets/carved-forms.glb")
const CANOPY=preload("res://carved_canopy.gdshader")
const HERB=preload("res://carved_herb.gdshader")
const STONE=preload("res://quarried_surface.gdshader")
static var meshes:Dictionary={}
static var finishes:Dictionary={}

static func material(source:Material) -> Material:
	if not source:return source
	var tag:=source.resource_name
	var start:=tag.find("B14_")
	if start<0:return source
	tag=tag.substr(start+4)
	if finishes.has(tag):return finishes[tag]
	var m:=ShaderMaterial.new()
	if tag in ["SakuraBloom","SakuraBole","SugiNeedles","SugiBole","OakLeaves","OakBole"]:
		m.shader=CANOPY
		var pink:=tag.begins_with("Sakura")
		m.set_shader_parameter("species",0 if pink else 1 if tag.begins_with("Sugi") else 2)
		m.set_shader_parameter("canopy",not tag.ends_with("Bole"))
		m.set_shader_parameter("pigment",preload("res://assets/canopy-plum.jpg") if pink else preload("res://assets/canopy-leaf.jpg"))
		m.set_shader_parameter("micro",preload("res://assets/canopy-plum-normal.png") if pink else preload("res://assets/canopy-leaf-normal.png"))
		m.set_shader_parameter("bark_colour",preload("res://assets/hakurei_fir_tree_01_bark_diff_1k.jpg"))
		m.set_shader_parameter("bark_detail",preload("res://assets/tree-rind-finish.png"))
	elif tag=="Frond" or tag=="Blade":
		m.shader=HERB;m.set_shader_parameter("frond",tag=="Frond")
	elif tag in ["RippleWater","FallingWater"]:
		m.shader=preload("res://temizu_water.gdshader")
	else:
		m.shader=STONE
		var finish:=0 if tag=="Granite" else 1 if tag=="Chiselled" else 2 if tag=="BasinGranite" else 4 if tag=="PavilionBronze" else 5 if tag=="Waterline" else 3
		m.set_shader_parameter("finish",finish)
		m.set_shader_parameter("surface_micro",preload("res://assets/detail-mineral.png") if finish<=2 else preload("res://assets/detail-wood.png"))
		m.set_shader_parameter("mineral",preload("res://assets/v11-rock-base.jpg") if finish==0 else preload("res://assets/v11-granite-base.jpg"))
		m.set_shader_parameter("quarry_normal",preload("res://assets/quarry-normal.png"))
		m.set_shader_parameter("curvature",preload("res://assets/quarry-curvature.png"))
		m.set_shader_parameter("grain",preload("res://assets/hinoki-grain-finish.png"))
		if source is BaseMaterial3D:m.set_shader_parameter("tint",source.albedo_color)
	m.resource_name="Carved "+tag
	finishes[tag]=m;return m

static func cape_material(tag:String) -> ShaderMaterial:
	if finishes.has(tag):return finishes[tag]
	var mat:=ShaderMaterial.new()
	if tag in ["Cane","Bine","BambooLeaf","Sward","Awn"]:
		mat.shader=preload("res://cape_flora.gdshader")
		mat.set_shader_parameter("form",["Cane","Bine","BambooLeaf","Sward","Awn"].find(tag))
		mat.set_shader_parameter("on_ground",tag in ["Sward","Awn"])
		mat.set_shader_parameter("fibre",preload("res://assets/detail-wood.png"))
	else:
		mat.shader=preload("res://cape_finish.gdshader")
		mat.set_shader_parameter("kind",5 if tag=="WeatheredGranite" else 1 if tag in ["Basalt","StoneCliff"] else 2 if tag=="Iron" else 3 if tag=="Washi" else 4 if tag=="Rope" else 0)
		mat.set_shader_parameter("timber",preload("res://assets/hakurei_darkwood.jpg"))
		mat.set_shader_parameter("grain",preload("res://assets/hinoki-grain-finish.png"))
		mat.set_shader_parameter("slate",preload("res://assets/v11-rock-base.jpg"))
		mat.set_shader_parameter("faults",preload("res://assets/detail-mineral.png"))
	mat.resource_name=tag
	finishes[tag]=mat
	return mat

static func prepare(land:Node3D,wind:Array) -> void:
	if meshes.is_empty():
		var library:Node=FORMS.instantiate()
		for model:MeshInstance3D in library.find_children("*","MeshInstance3D",true,false):
			if String(model.name).begins_with("Sakura") or String(model.name).begins_with("Sugi") or String(model.name).begins_with("Oak"):continue
			var mesh:Mesh=model.mesh
			for i in mesh.get_surface_count():mesh.surface_set_material(i,material(mesh.surface_get_material(i)))
			meshes[String(model.name)]=mesh
		library.free()
		var planting:Node=preload("res://assets/court-planting.glb").instantiate()
		var rock:=ShaderMaterial.new();rock.shader=preload("res://footstone.gdshader")
		rock.set_shader_parameter("granite",preload("res://assets/v11-granite-base.jpg"))
		rock.set_shader_parameter("weathering",preload("res://assets/detail-mineral.png"))
		var shrub:=ShaderMaterial.new();shrub.shader=preload("res://camellia.gdshader")
		for form:MeshInstance3D in planting.find_children("*","MeshInstance3D",true,false):
			var geometry:=form.mesh
			geometry.surface_set_material(0,rock if String(form.name).begins_with("Footstone") else shrub)
			meshes[String(form.name)]=geometry
		planting.free()
		var cuts:Node = preload("res://assets/v23j/backtrail-cut.glb").instantiate()
		for cut:MeshInstance3D in cuts.find_children("*", "MeshInstance3D", true, false):
			assert(meshes.has(String(cut.name)))
			cut.mesh.surface_set_material(0, rock)
			meshes[String(cut.name)] = cut.mesh
		cuts.free()
		var flora:=preload("res://assets/cape-flora.glb").instantiate()
		for form:MeshInstance3D in flora.find_children("*","MeshInstance3D",true,false):
			var shape:=form.mesh
			for j in shape.get_surface_count():
				var original:=shape.surface_get_material(j)
				shape.surface_set_material(j,material(original) if original.resource_name=="B14_Frond" else cape_material(original.resource_name))
			meshes[String(form.name)]=shape
		flora.free()
	for model:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		if not model.mesh:continue
		var tree:=tree_key(model.mesh)
		if not tree.is_empty():model.mesh.set_meta("tree_form",tree)
		for i in model.mesh.get_surface_count():
			var source:=model.mesh.surface_get_material(i)
			var finish:=material(source)
			if finish!=source:model.set_surface_override_material(i,finish)
	for m:ShaderMaterial in finishes.values():
		if (m.shader==CANOPY or m.shader==HERB or m.shader==preload("res://cape_flora.gdshader")) and not wind.has(m):wind.append(m)

static func group(owner:Node3D,rows:Array,mesh:Mesh,origin:Vector3,near:float,far:float,title:String) -> MultiMeshInstance3D:
	var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh;batch.instance_count=rows.size()
	for i in rows.size():
		var pose:Transform3D=rows[i];pose.origin-=origin;batch.set_instance_transform(i,pose)
	var node:=MultiMeshInstance3D.new();node.name=title;node.multimesh=batch
	node.visibility_range_begin=near;node.visibility_range_end=far
	node.visibility_range_begin_margin=2.5 if near>0. else 0.;node.visibility_range_end_margin=2.5 if near<30. else 4.
	node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner.add_child(node);node.global_position=origin
	return node

# Only a stalk entering the 55 cm basin may change orientation. Read all live LODs, never edit a mesh.
static func bowl_clearance(tr:Transform3D,forms:Array)->float:
	var nearest:=INF
	for vertices:PackedVector3Array in forms:
		for v:Vector3 in vertices:
			var p:=tr*v
			if p.y<1.51:continue
			nearest=minf(nearest,Vector2(p.x,p.z).distance_squared_to(Nursery.BASIN))
	return sqrt(nearest)

static func face_away(tr:Transform3D,name_prefix:String,detail:String)->Transform3D:
	var away:=Vector2(tr.origin.x,tr.origin.z)-Nursery.BASIN
	if away.length_squared()>2.25:return tr
	var forms:Array=[]
	for lod in 3:
		var key:=detail if lod==0 else name_prefix+"L"+str(lod)
		var model:Mesh=meshes[key]
		for j in model.get_surface_count():
			forms.append(model.surface_get_arrays(j)[Mesh.ARRAY_VERTEX])
	if bowl_clearance(tr,forms)>=.55:return tr
	var best:=tr
	var closest:=0.
	for step in 12:
		var pose:=Transform3D(Basis(Vector3.UP,PI*step/6.)*tr.basis,tr.origin)
		var distance:=bowl_clearance(pose,forms)
		if distance>closest:
			closest=distance
			best=pose
		if distance>.645:break
	# Keep the roots at their original grade. Only slide if every heading still overlaps the rim.
	if closest<.62:
		var dir:=away.normalized()
		best.origin+=Vector3(dir.x,0.,dir.y)*(.625-closest)
	Nursery.note("rim_redirect",1)
	return best

static func plant(owner:Node3D,name_prefix:String,rows:Array,origin:Vector3) -> void:
	var kept:Array=[]
	for tr:Transform3D in rows:
		if Nursery.exclude(tr.origin.x,tr.origin.z,name_prefix):continue
		kept.append(tr)
	if kept.is_empty():return
	rows=kept
	var trail_frond:=name_prefix.begins_with("Fern") and origin.z< -22. and origin.z> -96. and absf(origin.x)<30.
	var detail_key:="Backtrail-"+name_prefix
	if trail_frond and not meshes.has(detail_key):
		meshes[detail_key]=preload("res://trail_fern.gd").build(name_prefix.right(1).to_int())
	for slot in rows.size():
		var stem:Transform3D=rows[slot]
		if absf(stem.origin.z+37.86)<1.5 and absf(stem.origin.x-9.96)<1.5:
			rows[slot]=face_away(stem,name_prefix,detail_key if trail_frond else name_prefix+"L0")
	for i in 3:
		var key:=detail_key if i==0 and trail_frond else name_prefix+"L"+str(i)
		var n:=group(owner,rows,meshes[key],origin,[0.,11.,29.][i],[11.,29.,76.][i],"Woodland herb colony")
		n.layers=1<<18

static func dress(owner:Node3D) -> void:
	var sites:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/carved-sites.json"))
	var patches:Dictionary={}
	for a:Array in sites:
		var pos:=Vector3(a[1],a[2],a[3])
		var name_key:String=a[0]
		if name_key.begins_with("Stone") and Nursery.exclude(pos.x,pos.z,name_key,true):continue
		if name_key.begins_with("Camellia") and Nursery.exclude(pos.x,pos.z,name_key):continue
		if name_key.begins_with("Footstone") and pos.z< -31.:
			name_key="Footstone-cut-"+name_key.trim_prefix("Footstone")
		if name_key.begins_with("Culm"):
			var axis:float=-6.4*smoothstep(43.,68.,pos.z)
			if absf(pos.x-axis)>7.5:name_key="Outer"+name_key
		var id:Array=[name_key,floori(pos.x/14.),floori(pos.z/14.)]
		if not patches.has(id):patches[id]=[]
		var rotation:=Basis(Vector3.UP,a[4]).scaled_local(Vector3(a[5],a[6],a[7]))
		if name_key.begins_with("Cliff") and a.size()==12:
			rotation=Basis(Quaternion(a[8],a[9],a[10],a[11]).normalized())*rotation
		patches[id].append(Transform3D(rotation,pos))
	for id:Array in patches:
		var rows:Array=patches[id]
		var origin:Vector3=rows[0].origin
		if String(id[0]).begins_with("Grass") or String(id[0]).begins_with("Fern"):
			plant(owner,id[0],rows,origin)
		else:
			var outer:=String(id[0]).begins_with("OuterCulm")
			var cane:=outer or String(id[0]).begins_with("Culm")
			var cliff:=String(id[0]).begins_with("Cliff")
			var node:=group(owner,rows,meshes[id[0]],origin,0.,112. if cane else 102.,"Madake grove" if cane else "Quarried stone")
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if outer else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if not cane and not cliff:node.layers=1<<18
			if outer:node.name="Outer bamboo canopy"
			if cliff:node.lod_bias=64.

static func reflections(owner:Node3D) -> void:
	var zones:Array=[
		["Veranda",Vector3(0.,2.15,-12.08),Vector3(12.5,4.6,4.5),.49,Vector3(.3,1.13,-11.5),.21,5.1],
		["Prayer hall",Vector3(-.15,2.65,-17.9),Vector3(10.6,5.2,7.7),.46,Vector3(-1.5,1.76,-16.4),.24,5.6],
		["Temizuya",Vector3(-9.,1.46,.82),Vector3(4.42,3.52,3.28),.54,Vector3(-8.6,.98,1.45),.17,2.8]]
	for z:Array in zones:
		var probe:=ReflectionProbe.new();probe.name=z[0]+" reflection"
		probe.box_projection=true;probe.size=z[2];probe.max_distance=24.
		probe.intensity=z[3];probe.cull_mask=1;probe.enable_shadows=z[0] in ["Prayer hall","Veranda"]
		probe.update_mode=ReflectionProbe.UPDATE_ONCE;probe.mesh_lod_threshold=3.
		owner.add_child(probe);probe.position=z[1]
		var light:=OmniLight3D.new();light.name=z[0]+" wood bounce"
		light.light_color=Color(.99,.80,.63);light.light_energy=z[5];light.omni_range=z[6]
		light.omni_attenuation=1.5;light.shadow_enabled=false
		owner.add_child(light);light.position=z[4]


static func tree_key(mesh:Mesh) -> String:
	if not mesh:return ""
	if mesh.has_meta("tree_form"):return String(mesh.get_meta("tree_form"))
	for species in ["Sakura","Oak","Sugi"]:
		for i in (3 if species=="Sakura" else 2):
			var key:String=species+str(i)
			if mesh.resource_name.ends_with(key):return key
	return ""

static func tree_ranges(world:Node3D) -> void:
	for item:GeometryInstance3D in world.find_children("*","GeometryInstance3D",true,false):
		if item.is_queued_for_deletion() or not item.is_visible_in_tree():continue
		var stand:=item as MultiMeshInstance3D
		var single:=item as MeshInstance3D
		if not stand and not single:continue
		var mesh:Mesh=stand.multimesh.mesh if stand and stand.multimesh else single.mesh if single else null
		var key:=tree_key(mesh)
		if key.is_empty():continue
		var tier_nodes:Array=[item]
		var far_limit:=item.visibility_range_end if item.visibility_range_end>0. else 260.
		var detail:=42. if key.begins_with("Sakura") else 38.
		var middle:=71. if key.begins_with("Sakura") else 64.
		item.visibility_range_end=detail;item.visibility_range_end_margin=2.4
		item.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		for tier in [1,2]:
			var next:GeometryInstance3D
			if stand:
				var lower:=MultiMeshInstance3D.new()
				var batch:=MultiMesh.new()
				batch.transform_format=MultiMesh.TRANSFORM_3D
				batch.mesh=meshes[key+"L"+str(tier)]
				batch.instance_count=stand.multimesh.instance_count
				for idx in batch.instance_count:
					batch.set_instance_transform(idx,stand.multimesh.get_instance_transform(idx))
				lower.multimesh=batch;next=lower
			else:
				var lower:=MeshInstance3D.new()
				lower.mesh=meshes[key+"L"+str(tier)];next=lower
			next.name=key+" woodland LOD"+str(tier)
			next.transform=item.transform;next.layers=item.layers
			next.cast_shadow=item.cast_shadow if tier==1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			next.visibility_range_begin=detail if tier==1 else middle
			next.visibility_range_begin_margin=2.0 if tier==1 else 4.0
			next.visibility_range_end=middle if tier==1 else maxf(middle+8.,far_limit)
			next.visibility_range_end_margin=4.0 if tier==1 else 10.0
			next.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			item.get_parent().add_child(next)
			tier_nodes.append(next)
		preload("res://woodland_shading.gd").align_ranges(tier_nodes)
