extends RefCounted

# This one near stand owns its bark mesh. Its original twig/leaf surfaces and its three distant models still use the forest pipeline.
static func install(stand:MultiMeshInstance3D, full:Mesh, local_pose:Transform3D) -> void:
	
	var mask:=StandardMaterial3D.new()
	mask.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mask.alpha_scissor_threshold=.5
	mask.albedo_color=Color(1,1,1,0)
	full.surface_set_material(0,mask)
	var wood:=ShaderMaterial.new()
	wood.shader=preload("res://spring_bark.gdshader")
	wood.set_shader_parameter("bark_photo",preload("res://assets/hakurei_bark-graded.jpg"))
	wood.set_shader_parameter("bake_normal",preload("res://assets/v23n2/spring-bark-normal.png"))
	wood.set_shader_parameter("bake_ao",preload("res://assets/v23n2/spring-bark-ao.png"))
	wood.set_shader_parameter("bark_micro",preload("res://assets/v21e3/rhytidome-normal.png"))
	wood.set_shader_parameter("moss_photo",preload("res://assets/v11-moss-base.jpg"))
	var limb=ShaderMaterial.new()
	limb.shader=preload("res://rain_bark.gdshader")
	limb.set_shader_parameter("bake_normal",preload("res://assets/kaze/bough_hikari-bark-normal.png"))
	limb.set_shader_parameter("bake_ao",preload("res://assets/kaze/bough_hikari-bark-ao.png"))
	limb.set_shader_parameter("own_grain",preload("res://assets/kaze/bough_hikari-bark-emit.png"))
	for prop in ["bark_photo","bark_micro","moss_photo"]:
		limb.set_shader_parameter(prop,wood.get_shader_parameter(prop))
	var detail:Node3D=preload("res://assets/v23n2/spring-oak.glb").instantiate()
	detail.name="SpringTreeDetail"
	stand.add_child(detail)
	detail.transform=local_pose
	detail.add_child(preload("res://assets/kaze/bough.glb").instantiate())
	for part:MeshInstance3D in detail.find_children("*","MeshInstance3D",true,false):
		if part.name=="SpringForks":
			part.hide()
			continue
		if part.name=="SpringBole":part.material_override=wood
		elif part.name=="Boughs" or part.name.begins_with("RainBranch"):part.material_override=limb
		part.layers=stand.layers
		part.cast_shadow=stand.cast_shadow
		part.gi_mode=stand.gi_mode
		part.visibility_range_end=stand.visibility_range_end
		part.visibility_range_end_margin=stand.visibility_range_end_margin
		part.visibility_range_fade_mode=stand.visibility_range_fade_mode
		part.custom_aabb=(part.global_transform.affine_inverse()*stand.global_transform)*stand.get_aabb()
