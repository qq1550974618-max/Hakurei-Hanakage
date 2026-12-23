extends RefCounted
const ROCK:=preload("res://assets/v21e5/yotsume.glb")
const FieldLayout=preload("res://field_layout.gd")
const BASIN:=FieldLayout.BASIN
static var clipped:Dictionary={}
static var placed:Dictionary={}
static var backtrail_pts:PackedVector2Array=PackedVector2Array()
static var backtrail_loaded:=false
static func distance_to_backtrail(x:float,z:float)->float:
	if z> -23. or z< -71.:return INF
	if not backtrail_loaded:
		backtrail_loaded=true
		var raw:=FileAccess.get_file_as_string("res://assets/layout.json")
		if not raw.is_empty():
			var d=JSON.parse_string(raw)
			if d is Dictionary and d.has("backtrail"):
				for a:Array in d.backtrail:backtrail_pts.append(Vector2(float(a[0]),-float(a[1])))
	if backtrail_pts.size()<2:return INF
	var p:=Vector2(x,z)
	var best:=INF
	var a:=backtrail_pts[0]
	for i in range(1,backtrail_pts.size()):
		var b:=backtrail_pts[i]
		best=minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
		a=b
	return sqrt(best)
static func distance_to_path(x:float,z:float)->float:
	return FieldLayout.distance_to_path(x,z)
static func exclude(x:float,z:float,tag:String,stone:bool=false)->bool:
	# Keep a small clear rim around high-poly Tsukubai spring basin so tall grass never buries it.
	var basin:=not stone and Vector2(x,z).distance_squared_to(BASIN)<.78*.78
	var on_tread:=not stone and (tag.begins_with("Grass") or tag.begins_with("Fern")) and distance_to_backtrail(x,z)<1.32
	if not basin and not on_tread and distance_to_path(x,z)>=1.38:return false
	var reason:="basin" if basin else ("backtrail_stone" if on_tread else tag)
	clipped[reason]=int(clipped.get(reason,0))+1
	return true
static func note(key:String,count:int)->void:
	placed[key]=int(placed.get(key,0))+count
static func stone()->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://verge_inlay.gdshader")
	m.set_shader_parameter("granite",preload("res://assets/v11-granite-base.jpg"))
	m.set_shader_parameter("weathering",preload("res://assets/detail-mineral.png"))
	m.set_shader_parameter("schist",preload("res://assets/v21e3/schist-normal.png"))
	m.set_shader_parameter("cavity",preload("res://assets/v21e3/schist-ao.png"))
	return m
static func rails(land:Node3D)->void:
	# Distinct from Sando. Hide low-poly (~22 tri/stone) embedded river gravel lumps along bamboo road verge
	# so they never poke through the seamlessly tapered Lower road shoulder (smooth 480-tri pebbles come from bamboo_verge.gd).
	var inset:=land.find_child("Approach | embedded river gravel along the verge*",true,false) as MeshInstance3D
	if inset:
		inset.visible=false
	var retired:=ShaderMaterial.new();retired.shader=preload("res://retired_fence.gdshader")
	var sign:=land.find_child("Backtrail | cedar guideposts*",true,false) as MeshInstance3D
	assert(sign)
	# Remove '山の泉' (z~-35.84) and '奥の祠' (z~-63.59) guidepost boards, caps, rivets & cedar posts; keep '後山道 →' (z~-25.75).
	if sign.mesh is ArrayMesh:
		var src_mesh:ArrayMesh=sign.mesh
		var rebuilt:=ArrayMesh.new()
		var saved_ov:Array=[]
		for si in src_mesh.get_surface_count():
			saved_ov.append(sign.get_surface_override_material(si))
			var mat_orig:Material=src_mesh.surface_get_material(si)
			var mtag:String=mat_orig.resource_name if mat_orig else ""
			var arrays:=src_mesh.surface_get_arrays(si)
			var prim:Mesh.PrimitiveType=src_mesh.surface_get_primitive_type(si)
			if mtag in ["springsign","summitsign"]:
				rebuilt.add_surface_from_arrays(prim,arrays)
				rebuilt.surface_set_material(si,mat_orig)
				saved_ov[si]=retired
				continue
			if mtag not in ["bamboo","strawdark"] and arrays.size()>Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX]!=null:
				var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var inds:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				var keep_i:=PackedInt32Array()
				for k in range(0,inds.size(),3):
					var mid:=(verts[inds[k]]+verts[inds[k+1]]+verts[inds[k+2]])/3.
					var is_spring:=mid.z< -32. and mid.z> -40. and mid.x>7.2 and mid.x<10.5
					var is_summit:=mid.z< -60. and mid.z> -67. and mid.x< -7.2 and mid.x> -11.5
					if is_spring or is_summit:continue
					keep_i.append(inds[k]);keep_i.append(inds[k+1]);keep_i.append(inds[k+2])
				if keep_i.is_empty():
					rebuilt.add_surface_from_arrays(prim,arrays)
					rebuilt.surface_set_material(si,mat_orig)
					saved_ov[si]=retired
					continue
				arrays[Mesh.ARRAY_INDEX]=keep_i
			rebuilt.add_surface_from_arrays(prim,arrays)
			rebuilt.surface_set_material(si,mat_orig)
		sign.mesh=rebuilt
		for si in saved_ov.size():
			if saved_ov[si]:sign.set_surface_override_material(si,saved_ov[si])
	var kept:=[];var removed:=0
	for i in sign.mesh.get_surface_count():
		var tag:=sign.mesh.surface_get_material(i).resource_name
		if tag in ["bamboo","strawdark","springsign","summitsign"]:
			sign.set_surface_override_material(i,retired);removed+=1
		if tag in ["mountsign","springsign","summitsign"]:
			var src:=sign.mesh.surface_get_material(i) as BaseMaterial3D
			kept.append([tag,src.albedo_texture.get_width(),src.albedo_texture.get_height(),sign.get_active_material(i)!=retired])
	land.set_meta("timber_letters",kept);land.set_meta("retired_rail_surfaces",removed)
	var assembly:=ROCK.instantiate()
	var shuro:=ShaderMaterial.new();shuro.shader=preload("res://shuro.gdshader")
	for form:MeshInstance3D in assembly.find_children("Yotsume*","MeshInstance3D",true,false):
		form.owner=null;assembly.remove_child(form)
		land.add_child(form);form.global_transform=sign.global_transform
		form.material_override=shuro
		note("Yotsume",1)
	assembly.free()
