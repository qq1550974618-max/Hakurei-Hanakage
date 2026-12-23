extends StaticBody3D

# A query-only copy of the upper facets. The ordinary ramp still handles movement.
const QUERY_LAYER:=1<<28
var game
var bridge_bounds:AABB
var tread_bounds:AABB
var ray:=PhysicsRayQueryParameters3D.new()

func install(owner) -> void:
	game=owner
	collision_layer=QUERY_LAYER|(1<<25)
	collision_mask=0
	var bridge:=game.land.find_child("*timber footbridge*",true,false) as MeshInstance3D
	var treads:=game.land.find_child("*inset stone treads*",true,false) as MeshInstance3D
	bridge_bounds=add_upper_faces(bridge,true)
	tread_bounds=add_upper_faces(treads,false)
	var bedding:=game.land.find_child("*packed earth crown*",true,false) as MeshInstance3D
	if bedding and bedding.mesh:
		var earth:=CollisionShape3D.new()
		earth.shape=bedding.mesh.create_trimesh_shape();add_child(earth);earth.global_transform=bedding.global_transform
	add_quarried_tops()
	ray.hit_back_faces=true

func add_quarried_tops() -> void:
	var triangles:=PackedVector3Array()
	var forms:Dictionary=preload("res://carved_garden.gd").meshes
	var sites:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/carved-sites.json"))
	for site:Array in sites:
		var title:=str(site[0])
		if not title.begins_with("Footstone") or float(site[3])>= -31.:continue
		var mesh:Mesh=forms["Footstone-cut-"+title.trim_prefix("Footstone")]
		var faces:=mesh.get_faces()
		var basis:=Basis(Vector3.UP,site[4]).scaled_local(Vector3(site[5],site[6],site[7]))
		var tr:=Transform3D(basis,Vector3(site[1],site[2],site[3]))
		for j in range(0,faces.size(),3):
			var a:=tr*faces[j];var b:=tr*faces[j+1];var c:=tr*faces[j+2]
			if (c-a).cross(b-a).normalized().y>.64:triangles.append_array(PackedVector3Array([a,b,c]))
	if not triangles.is_empty():
		var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(triangles)
		var child:=CollisionShape3D.new();child.shape=shape;add_child(child)

func add_upper_faces(ob:MeshInstance3D,bridge:bool) -> AABB:
	if not ob or not ob.mesh:return AABB()
	var vertices:=PackedVector3Array()
	for i in ob.mesh.get_surface_count():
		var material:=ob.mesh.surface_get_material(i)
		if not material:continue
		if material.resource_name!=("Bridge deck | silvery worn hinoki" if bridge else "Hand split valley granite"):continue
		var arrays:=ob.mesh.surface_get_arrays(i)
		var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for f in range(0,indices.size(),3):
			var a:=ob.to_global(points[indices[f]])
			var b:=ob.to_global(points[indices[f+1]])
			var c:=ob.to_global(points[indices[f+2]])
			var normal:=(c-a).cross(b-a).normalized()
			if absf(normal.y)<.68:continue
			var mid:=(a+b+c)/3.
			if bridge and absf(mid.y-game.bridge_surface(-mid.z))>.035:continue
			vertices.append_array(PackedVector3Array([a,b,c]))
	if vertices.is_empty():return AABB()
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(vertices)
	var child:=CollisionShape3D.new()
	child.shape=shape;add_child(child)
	var bounds:=AABB(vertices[0],Vector3.ZERO)
	for p in vertices:bounds=bounds.expand(p)
	return bounds.grow(.15)

func near_landmark(p:Vector3) -> bool:
	return bridge_bounds.grow(.34).has_point(p) or tread_bounds.grow(.30).has_point(p)

func height(p:Vector3) -> float:
	ray.from=p+Vector3.UP*.62
	ray.to=p-Vector3.UP*.85
	ray.collision_mask=QUERY_LAYER
	var space:=get_world_3d().direct_space_state
	var hit:=space.intersect_ray(ray)
	if not hit.is_empty():return hit.position.y
	ray.collision_mask=(1<<14)|(1<<25)
	hit=space.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y>.45:return hit.position.y
	return -INF
