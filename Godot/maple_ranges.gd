extends RefCounted

# Use the same twigs, UVs, bark and leaf pigments as the close tree. Only subpixel leaves are combined at a distance.
const LIBRARY:=preload("res://assets/maple-distance.glb")
static func install(forest:Node3D,maple_transforms:Dictionary,wind_materials:Array[ShaderMaterial]) -> void:
	var library:=LIBRARY.instantiate()
	var variants:Dictionary={}
	var pigments:Dictionary={}
	for stand:MultiMeshInstance3D in maple_transforms:
		var batch:=stand.multimesh
		var full:=batch.mesh
		var label:=full.resource_name
		var kind:=3 if label.contains("bronze") else int(label.right(1))
		if not variants.has(full):
			var sun:=full.surface_get_material(2) as ShaderMaterial
			var shade:=full.surface_get_material(3) as ShaderMaterial
			var pair:=[sun,shade]
			if not pigments.has(pair):
				var leaves:=ShaderMaterial.new()
				leaves.shader=preload("res://maple_distance.gdshader")
				leaves.set_shader_parameter("sunward",sun.get_shader_parameter("tint"))
				leaves.set_shader_parameter("sheltered",shade.get_shader_parameter("tint"))
				pigments[pair]=leaves
				wind_materials.append(leaves)
			var levels:Array[Mesh]=[]
			for tier in range(1,4):
				var source:=library.get_node("Acer%dLOD%d"%[kind,tier]) as MeshInstance3D
				var mesh:=source.mesh.duplicate() as ArrayMesh
				mesh.surface_set_material(0,full.surface_get_material(0))
				mesh.surface_set_material(1,pigments[pair])
				levels.append(mesh)
			variants[full]=levels
		var tier_nodes:Array=[stand]
		stand.visibility_range_end=18.;stand.visibility_range_end_margin=1.6
		stand.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		for j in 3:
			var low:=MultiMesh.new();low.transform_format=MultiMesh.TRANSFORM_3D
			low.mesh=variants[full][j];low.instance_count=batch.instance_count
			for n in batch.instance_count:
				low.set_instance_transform(n,maple_transforms[stand][n])
			var group:=MultiMeshInstance3D.new();group.multimesh=low;group.transform=stand.transform
			group.layers=stand.layers;group.cast_shadow=stand.cast_shadow
			group.visibility_range_begin=[18.,36.,76.][j];group.visibility_range_end=[36.,76.,270.][j]
			group.visibility_range_begin_margin=[1.6,2.2,3.4][j];group.visibility_range_end_margin=[2.2,3.4,10.][j]
			group.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			group.name="MapleDistance"+str(j+1);forest.add_child(group,true)
			tier_nodes.append(group)
		preload("res://woodland_shading.gd").align_ranges(tier_nodes)
		if full.has_meta("spring_bole"):
			preload("res://spring_maple.gd").install(stand,full,maple_transforms[stand][0])
	library.free()
	# Conifers and oaks now use the same per-species branch hierarchy across the whole map.
