extends RefCounted
const ROOT:="res://assets/v21e2/"
const ASSEMBLIES:=[preload("res://assets/v21e2/hinoki-bridge-hq.glb"),preload("res://assets/kiri/approach.glb"),preload("res://assets/v21e4/haiden-roof-hq.glb"),preload("res://assets/v21e5/okunohokora-hq.glb")]
const RETIRED:=["Stream | timber footbridge","Haiden | copper drip edges","Haiden | karahafu entrance","Haiden | sweeping hip","Haiden | folded copper"]
const OLD_ROOFS:=["Compound | west residential","Compound | heiden passage","Precinct | ema prayer","Temizuya | water pavilion","Haiden | chidori hafu"]
const COVER:=["roof","roof_moss","landmark patina","b14_pavilionbronze"]

static func verdigris(fold:bool,baked:bool=true)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://rokusho.gdshader")
	mat.set_shader_parameter("bloom",preload("res://assets/court-ground-packed.png"))
	mat.set_shader_parameter("patina_albedo",preload("res://assets/v21d/v21d_shrine_patina_albedo.jpg"))
	mat.set_shader_parameter("patina_normal",preload("res://assets/v21d/v21d_shrine_patina_normal.jpg"))
	mat.set_shader_parameter("patina_rough",preload("res://assets/v21d/v21d_shrine_patina_rough.png"))
	mat.set_shader_parameter("raised_fold",fold)
	mat.set_shader_parameter("baked_copper",baked)
	return mat

static func finish(tag:String,original:Material)->Material:
	if tag in ["HinokiDeck","HinokiFrame","OiledSoffit","BargeCypress"]:
		if tag=="HinokiDeck":
			var timber:=ShaderMaterial.new()
			timber.shader=preload("res://landmark_wood.gdshader")
			timber.set_shader_parameter("bridge_boards",true)
			timber.set_shader_parameter("wood",preload("res://assets/landmark-finish/bridge-hinoki-color.jpg"))
			timber.set_shader_parameter("relief",preload("res://assets/landmark-finish/bridge-hinoki-normal.jpg"))
			timber.set_shader_parameter("pores",preload("res://assets/landmark-finish/bridge-hinoki-rough.png"))
			return timber
	var mat:=original.duplicate() as StandardMaterial3D
	if not mat:return original
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if tag=="OkuGranite":
		var oku_g:=ShaderMaterial.new();oku_g.shader=preload("res://bridge_bank.gdshader")
		oku_g.set_shader_parameter("mineral",preload("res://assets/v21d/tone-granite-graded.png"))
		oku_g.set_shader_parameter("grain",preload("res://assets/v21d/v21d_mikage_granite_normal.jpg"))
		oku_g.set_shader_parameter("uv_scale",1.69)
		oku_g.set_shader_parameter("tint_mul",Vector3(0.92,0.88,0.81))
		return oku_g
	if tag in ["OkuCedar","OkuSmoked"]:
		var key:="shrine_cedar" if tag=="OkuCedar" else "shrine_darkwood"
		mat.albedo_texture=load("res://assets/v21d/v21d_"+key+"_albedo.jpg")
		mat.normal_enabled=true
		mat.normal_texture=load("res://assets/v21d/v21d_"+key+"_normal.jpg")
		mat.metallic=0.
		mat.metallic_specular=.24
		mat.normal_scale=.26
		mat.albedo_color=Color("ffe9cc") if tag=="OkuCedar" else Color("ffe0bb")
		mat.roughness=.74 if tag=="OkuCedar" else .765
	elif tag=="OkuWashi":
		mat.albedo_texture=preload("res://assets/v21d/tone-paper.png")
		mat.albedo_color=Color("f1e2bf")
		mat.roughness=.86
	elif tag.ends_with("champleve"):
		var slug:=tag.get_slice(" ",0)
		mat.ao_enabled=true
		mat.ao_texture=load(ROOT+slug+"-ao.png")
		mat.normal_enabled=true
		mat.normal_texture=load(ROOT+slug+"-normal.png")
		mat.albedo_color=Color("755331")
		mat.metallic=.72
		mat.roughness=.35 if tag.begins_with("hinoki-rivet") else .42
	elif tag=="BankGranite":
		var bank:=ShaderMaterial.new();bank.shader=preload("res://bridge_bank.gdshader")
		bank.set_shader_parameter("mineral",preload("res://assets/v21d/v21d_mikage_granite_albedo.jpg"))
		bank.set_shader_parameter("grain",preload("res://assets/v21d/v21d_mikage_granite_normal.jpg"))
		return bank
	elif tag in ["SmokedBronze","AgedBronze"]:
		mat.metallic=.84;mat.metallic_specular=.52
		mat.roughness=.32 if tag=="AgedBronze" else .40
		mat.albedo_color=Color("6e553b") if tag=="AgedBronze" else Color("3e3228")
		mat.normal_enabled=true
		mat.normal_texture=preload("res://assets/v21d/v21d_shrine_patina_normal.jpg")
		mat.normal_scale=.24
	elif tag in ["HinokiFrame","OiledSoffit","BargeCypress"]:
		mat.albedo_texture=preload("res://assets/landmark-finish/bridge-hinoki-color.jpg")
		mat.normal_enabled=true
		mat.normal_scale=.96 if tag=="HinokiFrame" else .72
		mat.roughness_texture=preload("res://assets/landmark-finish/bridge-hinoki-rough.png")
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.roughness=.68 if tag=="HinokiFrame" else .76
		mat.normal_texture=preload("res://assets/landmark-finish/bridge-hinoki-normal.jpg")
		mat.albedo_color=Color("6f503b") if tag=="HinokiFrame" else Color("543b2a")
	return mat

# The fir next to the path behind the sanctuary presented a backlit sheet to the torii.
# Change its placement before batching so bark and both crown LODs share the same yaw.
static func align_rear_fir(land:Node3D)->void:
	const ROOT:=Vector3(3.190408,.992792,-40.)
	for ob:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		if ob.mesh==null or ob.global_position.distance_squared_to(ROOT)>.0001:continue
		if not ob.mesh.resource_name.contains("fir_tree_01") and not "fir" in String(ob.name).to_lower():continue
		ob.global_basis=Basis(Vector3.UP,.62)*ob.global_basis
		ob.set_meta("rear_fir_yaw",.62);land.set_meta("rear_fir_yaw",.62)

# Shared stone and timber slots contain old trail details beyond A05.
# The shader masks a surveyed region with 7.8 cm of clearance to the nearest lantern.
static func retire_sanctum(ob:MeshInstance3D)->void:
	var hidden:=ShaderMaterial.new()
	hidden.shader=preload("res://retired_fence.gdshader")
	var mixed:=preload("res://summit_holdout.gdshader")
	var retired:=0
	var partial:=0
	for i in ob.mesh.get_surface_count():
		if i in [2,4,7,8,9,10,11,12,14,15,16,17,18]:
			ob.set_surface_override_material(i,hidden)
			retired+=1
		elif i in [0,1,3,5,6,13]:
			var src:=ob.get_active_material(i) as ShaderMaterial
			if src==null or src.shader!=preload("res://mountain_finish.gdshader"):
				push_error("Missing mixed mountain slot "+str(i))
				continue
			var m:=ShaderMaterial.new()
			m.shader=mixed
			for u in src.shader.get_shader_uniform_list():
				var key:StringName=u.name
				var value:Variant=src.get_shader_parameter(key)
				if value!=null:m.set_shader_parameter(key,value)
			ob.set_surface_override_material(i,m)
			partial+=1
	ob.set_meta("sanctum_isolation",Vector2i(retired,partial))

static func install(game:Node3D,land:Node3D)->void:
	var unbaked:=verdigris(false,false)
	var finishes:={"Rokusho":verdigris(false),"CopperFold":verdigris(true)}
	for ob:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		var label:=String(ob.name)
		if label.begins_with("Backtrail | stopping places"):
			retire_sanctum(ob)
		elif RETIRED.any(func(prefix):return label.begins_with(prefix)):
			ob.hide()
			ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif OLD_ROOFS.any(func(prefix):return label.begins_with(prefix)):
			for i in ob.mesh.get_surface_count():
				var old:=ob.mesh.surface_get_material(i)
				if old and (old.resource_name.to_lower() in COVER or (label.begins_with("Haiden | chidori") and old.resource_name.to_lower() in ["patina","copper"])):
					ob.set_surface_override_material(i,unbaked)
	var slope:=land.find_child("Terrain*forest floor*",true,false) as MeshInstance3D
	if slope:finishes.AlluvialSoil=slope.get_active_material(0)
	for scene:PackedScene in ASSEMBLIES:
		var assembly:=scene.instantiate() as Node3D
		game.add_child(assembly)
		var shrine:=scene.resource_path.ends_with("/okunohokora-hq.glb")
		var roof:=scene.resource_path.ends_with("/haiden-roof-hq.glb")
		var foundation:StaticBody3D
		if shrine:
			# A05 has its own material instances. Never write to the prayer hall instances.
			finishes=finishes.duplicate()
			for copper_tag in ["Rokusho","CopperFold"]:
				var patina:=verdigris(copper_tag=="CopperFold")
				patina.shader=preload("res://oku_rokusho.gdshader")
				patina.set_shader_parameter("bloom",preload("res://assets/court-ground-packed.png"))
				patina.set_shader_parameter("patina_albedo",preload("res://assets/v21d/v21d_shrine_patina_albedo.jpg"))
				patina.set_shader_parameter("patina_normal",preload("res://assets/v21d/v21d_shrine_patina_normal.jpg"))
				patina.set_shader_parameter("patina_rough",preload("res://assets/v21d/v21d_shrine_patina_rough.png"))
				patina.set_shader_parameter("raised_fold",copper_tag=="CopperFold")
				patina.set_shader_parameter("baked_copper",true)
				patina.set_shader_parameter("mountain_tint",Vector3(1.28,1.21,.92))
				finishes[copper_tag]=patina
			assembly.name="Okunohokora"
			foundation=StaticBody3D.new()
			foundation.name="SanctumSurfaces"
			foundation.collision_layer=1|(1<<14)
			assembly.add_child(foundation)
		if roof:assembly.name="Ichimonji"
		for ob:MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
			if shrine or roof:
				ob.gi_mode=GeometryInstance3D.GI_MODE_STATIC
				ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if shrine:
				var fit:=CollisionShape3D.new()
				fit.shape=ob.mesh.create_trimesh_shape()
				foundation.add_child(fit)
				fit.global_transform=ob.global_transform
			if ob.name=="WalkingSurface":
				ob.hide()
				var floor_body:=StaticBody3D.new()
				floor_body.name="SouthernApproach"
				floor_body.collision_layer=1|(1<<14)
				var collider:=CollisionShape3D.new()
				collider.shape=ob.mesh.create_trimesh_shape()
				floor_body.add_child(collider)
				assembly.add_child(floor_body)
				floor_body.global_transform=ob.global_transform
				continue
			for i in ob.mesh.get_surface_count():
				var original:=ob.mesh.surface_get_material(i)
				if original==null:continue
				var tag:=original.resource_name
				if not finishes.has(tag):finishes[tag]=finish(tag,original)
				ob.set_surface_override_material(i,finishes[tag])
