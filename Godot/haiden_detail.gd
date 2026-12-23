extends RefCounted

const TRIM=preload("res://assets/haiden-joinery.glb")
const FINISH=preload("res://haiden_finish.gdshader")
const FINISHES=["SmokedCedar","PlanedHinoki","OldGilt","ForgedIron","CloudedGlass","CutGranite","TwistedHemp","WashiFold"]
static var finishes:Dictionary={}

static func finish(kind:int) -> ShaderMaterial:
	if finishes.has(kind):return finishes[kind]
	var mat:=ShaderMaterial.new()
	mat.shader=FINISH
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("wood",preload("res://assets/v11-cedar-base.jpg"))
	mat.set_shader_parameter("mineral",preload("res://assets/detail-mineral.png"))
	mat.set_shader_parameter("fibres",preload("res://assets/hinoki-grain-finish.png"))
	finishes[kind]=mat
	return mat

static func install(land:Node3D) -> void:
	for node:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		var label:=String(node.name).to_lower()
		if "folded copper" in label:
			node.visible=false
			continue
		var hall:=label.begins_with("haiden") or "west residential" in label
		if not hall and not "ishidoro" in label:continue
		if not node.mesh:continue
		for i in node.mesh.get_surface_count():
			var source:=node.mesh.surface_get_material(i)
			if not source:continue
			var tag:=source.resource_name.to_lower()
			var kind:=-1
			if tag=="plaster":kind=9
			elif tag in ["brass","gold"]:kind=2
			elif tag=="iron" and "saisen" in label:kind=3
			elif "folded white" in label and tag=="paper":kind=7
			elif tag=="polished" and "worship bay" in label:kind=8
			elif tag in ["cedar","darkwood"] and "raised engawa" in label and tag=="cedar":kind=8
			elif tag in ["patina","copper"] and ("folded copper" in label or "drip edges" in label):kind=10
			if kind>=0:node.set_surface_override_material(i,finish(kind))
			var original:=node.get_surface_override_material(i) as ShaderMaterial
			if original and original.shader==preload("res://shrine_stone.gdshader"):
				var detailed:=original.duplicate() as ShaderMaterial
				detailed.set_shader_parameter("hall_relief",1.)
				node.set_surface_override_material(i,detailed)
	var details:Node3D=TRIM.instantiate()
	details.name="Haiden close carving";land.add_child(details)
	for node:MeshInstance3D in details.find_children("*","MeshInstance3D",true,false):
		var lamp:=String(node.name).begins_with("Pierced")
		node.visibility_range_end=145. if lamp else 85.
		node.visibility_range_end_margin=12.;node.lod_bias=.83
		node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		for i in node.mesh.get_surface_count():
			var index:=FINISHES.find(node.mesh.surface_get_material(i).resource_name)
			if index>=0:node.set_surface_override_material(i,finish(index))

