extends RefCounted

const TIERS:=preload("res://assets/valley-canopies.glb")
const MAPLE:=preload("res://assets/hakurei_maple-spray.png")
const NEEDLES:=preload("res://assets/hakurei_sugi-spray.png")
const MAPLE_CROWN:=preload("res://assets/hakurei_tree_small_02_0.png")
const HEMLOCK:=preload("res://assets/hakurei_fir_tree_01_2.png")
const CEDAR:=preload("res://assets/hakurei_fir_tree_01_1.png")

static func install(forest:Node3D) -> void:
	var assets:=TIERS.instantiate()
	var variants:Dictionary={}
	var tree_count:=0
	for item in forest.get_children():
		if not item is MultiMeshInstance3D or not item.multimesh:continue
		var batch:MultiMesh=item.multimesh
		var full:=batch.mesh
		var title:=full.resource_name
		if not title.contains("Valley | layered "):continue
		tree_count+=batch.instance_count
		var kind:=0 if title.ends_with("broadleaf") else (1 if title.ends_with("167") else 2)
		if not variants.has(kind):
			var leaves:=ShaderMaterial.new()
			leaves.shader=preload("res://valley_crown.gdshader")
			leaves.set_shader_parameter("ink",MAPLE if kind==0 else NEEDLES)
			var distant:=leaves.duplicate() as ShaderMaterial
			distant.set_shader_parameter("ink",[MAPLE_CROWN,HEMLOCK,CEDAR][kind])
			distant.set_shader_parameter("sliced_crown",true)
			var levels:Array[Mesh]=[]
			var mid:Mesh=assets.get_node('Valley%dTier0'%kind).mesh.duplicate()
			mid.surface_set_material(0,full.surface_get_material(0 if kind==0 else 1))
			mid.surface_set_material(1,leaves)
			mid.surface_set_material(2,distant)
			levels.append(mid)
			var centres:=[Vector3(.24699,2.25468,.54064),Vector3(.38599,7.05766,.10066),Vector3(.15849,6.83336,-.14794)]
			var widths:=[2.89536,4.52367,4.29840]
			var heights:=[2.40210,7.52362,7.28492]
			levels.append(preload('res://distant_crown.gd').build(kind,centres[kind],widths[kind],heights[kind]))
			variants[kind]=levels
		var tier_nodes:Array=[item]
		item.visibility_range_end=18.
		item.visibility_range_end_margin=2.
		item.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		for tier in 2:
			var lod:=MultiMesh.new();lod.transform_format=MultiMesh.TRANSFORM_3D
			lod.mesh=variants[kind][tier];lod.instance_count=batch.instance_count
			for i in batch.instance_count:lod.set_instance_transform(i,batch.get_instance_transform(i))
			var stand:=MultiMeshInstance3D.new()
			stand.multimesh=lod;stand.transform=item.transform;stand.layers=item.layers;stand.cast_shadow=item.cast_shadow
			stand.visibility_range_begin=[18.,49.][tier];stand.visibility_range_end=[49.,270.][tier]
			stand.visibility_range_begin_margin=2.;stand.visibility_range_end_margin=4.
			forest.add_child(stand)
			tier_nodes.append(stand)
		preload("res://woodland_shading.gd").align_ranges(tier_nodes)
	assets.free()
	forest.set_meta("valley_trees_with_lod",tree_count)

