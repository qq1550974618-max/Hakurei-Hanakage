extends RefCounted

# Three occupied depth intervals reconstructed from sixteen views of each detailed tree.
# The sheets separate in 3D across the crown. Only the remote range uses this mesh.
static func build(species:int,centre:Vector3,radius:float,half_height:float) -> ArrayMesh:
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://depth_crown.gdshader")
	for layer in 3:
		var atlas=load("res://assets/valley-%d-depth-%d.png"%[species,layer])
		paint.set_shader_parameter(["back_slices","middle_slices","front_slices"][layer],atlas)
	paint.set_shader_parameter("centre",centre)
	paint.set_shader_parameter("radius_height",Vector2(radius,half_height))
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Valley depth slices %d"%species
	var positions:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var layer_id:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for s in 3:
		var start:=positions.size()
		for corner in [Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]:
			positions.append(centre+Vector3((corner.x*2.-1.)*radius,(1.-corner.y*2.)*half_height,(s-1)*radius*.67))
			uv.append(corner);layer_id.append(Vector2(s,0))
		indices.append_array(PackedInt32Array([start,start+1,start+2,start,start+2,start+3]))
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions;arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=layer_id;arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,paint)
	var extent:=Vector3(radius,half_height,radius)*1.03
	mesh.custom_aabb=AABB(centre-extent,extent*2.)
	return mesh

