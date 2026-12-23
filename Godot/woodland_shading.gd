extends RefCounted
# Per-tree coordinates are local to the original meshes, including single trees in forest batches.
# No mesh copies, material substitutions, or changes to the distance tiers.
const RIND = preload("res://tree_rind.gdshader")
const GROUPS = [preload("res://foliage.gdshader"), preload("res://maple_distance.gdshader"),
	preload("res://fine_crown.gdshader"), preload("res://carved_canopy.gdshader")]
const RELIEF = preload("res://assets/v21e3/rhytidome-normal.png")
const OCCLUSION = preload("res://assets/v22a/rhytidome-ao.png")
const FIR = preload("res://assets/hakurei_fir_tree_01_bark_diff_1k.jpg")

# Distance is evaluated at AABB centres. Geometry with different asymmetry must
# share a centre and hysteresis or two crowns can draw (or disappear) at one seam.
static func align_ranges(levels:Array) -> void:
	if levels.size()<2:return
	var common:AABB=levels[0].get_aabb()
	for i in range(1,levels.size()):
		common=common.merge(levels[i].get_aabb())
	if not common.has_volume():return
	common=common.grow(.42)
	for i in levels.size():
		var tier:GeometryInstance3D=levels[i]
		tier.custom_aabb=common
		tier.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if i>0:
			var previous:GeometryInstance3D=levels[i-1]
			tier.visibility_range_begin=previous.visibility_range_end
			tier.visibility_range_begin_margin=previous.visibility_range_end_margin

static func install(root:Node) -> void:
	var bound:Dictionary={}
	for node:GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		if node.is_queued_for_deletion():continue
		var mesh:Mesh
		if node is MeshInstance3D:mesh=node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:mesh=node.multimesh.mesh
		if not mesh:continue
		var leaves:=false
		var bark:=false
		for index in mesh.get_surface_count():
			var mat:ShaderMaterial=(node.get_active_material(index) if node is MeshInstance3D else mesh.surface_get_material(index)) as ShaderMaterial
			if not mat:continue
			if mat.shader==RIND:
				bark=true
				if not bound.has(mat):
					mat.set_shader_parameter("fluted",RELIEF)
					mat.set_shader_parameter("cavity",OCCLUSION)
					mat.set_shader_parameter("fir_scan",FIR)
					bound[mat]=true
			elif mat.shader in GROUPS:
				if mat.shader!=GROUPS[0] or mat.get_shader_parameter("crown"):leaves=true
		if not (leaves or bark):continue
		var id:=mesh.resource_name.to_lower()
		var sakura:="sakura" in id or "blossom" in id or "sakura" in String(node.name).to_lower()
		var fir:="fir_tree" in id or "sugi" in id or "cryptomeria" in id
		if bark:
			node.set_instance_shader_parameter("wood_kind",1 if sakura else (0 if fir and not id.begins_with("root flare") else -1))
		if not leaves:continue
		var box:=mesh.get_aabb()
		var center:=box.get_center()
		var ratio:=.651 if sakura else (.617 if fir else .624)
		center.y=box.position.y+box.size.y*ratio
		node.set_instance_shader_parameter("crown_box",Vector4(center.x,center.y,center.z,1.0/maxf(.5,box.size.y*(1.-ratio))))
		node.set_instance_shader_parameter("crown_xz",Vector2(2./maxf(.5,box.size.x),2./maxf(.5,box.size.z)))
