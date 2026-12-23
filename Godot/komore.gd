extends Node3D

const LIBRARY = preload("res://assets/komore/miyako.glb")
const SURFACE = preload("res://komore_surface.gdshader")
const OBJECTS = ["Gneiss0","Gneiss1","Gneiss2","Gneiss3","Moss0","Moss1","Moss2","Grain0","Grain1","Grain2","Giboshi0","Giboshi1","Giboshi2","Satsuki0","Satsuki1","Satsuki2","Satsuki3","Fubuki0","Fubuki1"]

static func ground_parameters(sand:ShaderMaterial) -> void:
	sand.set_shader_parameter("kg_bed",preload("res://assets/komore/garden-bed.png"))
	sand.set_shader_parameter("kg_rake",preload("res://assets/komore/haku-emit.png"))
	sand.set_shader_parameter("kg_rake_ao",preload("res://assets/komore/haku-ao.png"))
	sand.set_shader_parameter("kg_rake_n",preload("res://assets/komore/haku-normal.png"))

static func finish(kind:int) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=SURFACE
	mat.set_shader_parameter("family",kind)
	if kind<=2:
		mat.set_shader_parameter("fold",preload("res://assets/komore/koke-normal.png"))
		mat.set_shader_parameter("ink",preload("res://assets/komore/koke-emit.png"))
		mat.set_shader_parameter("cavity",preload("res://assets/komore/koke-ao.png"))
	else:
		mat.set_shader_parameter("fold",preload("res://assets/komore/sasa-normal.png"))
		mat.set_shader_parameter("ink",preload("res://assets/komore/sasa-emit.png"))
		mat.set_shader_parameter("cavity",preload("res://assets/komore/sasa-ao.png"))
	return mat

func _ready() -> void:
	# Imported, immutable Blender meshes. The placement file contains only
	# the observed world transforms of the linked objects in the layout.
	var models:=LIBRARY.instantiate()
	var rows:=FileAccess.get_file_as_bytes("res://assets/komore/sets.bin").to_float32_array()
	assert(rows.size()%13==0)
	var groups:Dictionary={}
	for i in range(0,rows.size(),13):
		var id:=int(rows[i])
		var p:=Vector3(rows[i+1],rows[i+2],rows[i+3])
		var bx:=Vector3(rows[i+4],rows[i+5],rows[i+6])
		var by:=Vector3(rows[i+7],rows[i+8],rows[i+9])
		var bz:=Vector3(rows[i+10],rows[i+11],rows[i+12])
		var key:=Vector2i(id,0 if p.z<15. else 1)
		if not groups.has(key):groups[key]=[]
		groups[key].append(Transform3D(Basis(bx,by,bz),p))
	var mats:Array[ShaderMaterial]=[]
	for family in 6:mats.append(finish(family))
	var tally:=0
	for k:Vector2i in groups:
		var id:=k.x
		var tag:String=OBJECTS[id]
		var model:=models.find_child(tag,true,false) as MeshInstance3D
		var family:=0 if id<4 else 1 if id<7 else 2 if id<10 else 3 if id<13 else 4 if id<17 else 5
		var instances:Array=groups[k]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=model.mesh
		mm.instance_count=instances.size()
		for j in instances.size():mm.set_instance_transform(j,instances[j])
		var patch:=MultiMeshInstance3D.new()
		patch.name="%s_%d"%[tag,k.y]
		patch.multimesh=mm
		patch.material_override=mats[family]
		patch.layers=1<<18
		patch.extra_cull_margin=.25
		patch.visibility_range_end=44. if family in [2,5] else 72.
		patch.visibility_range_end_margin=9.
		patch.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if family in [1,2,3,5]:patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)
		tally+=instances.size()
	models.free()
	set_meta("planted_count",tally)
	print("KOMORE_LAYOUT ",tally," instances, ",groups.size()," batches")
