extends RefCounted

# Coordinates and toe weights of the two finished shoe meshes, in rest space.
const SHOES=preload("res://shoe_envelopes.gd")
const CLEARANCE:=.0034
var dense:Array
var terrain_support:Array[Vector4]=[]
var small_shoe:bool
var envelope:Array
var foot:int
var toe:int
var foot_inverse:Transform3D
var toe_inverse:Transform3D
var lowest:=INF
var heel_height:=0.
var toe_height:=0.
var ground_pitch:=0.
var floor_point:=Vector3.ZERO
var surface_origin:=Vector3.INF
var patches:Array[Dictionary]=[{}, {}, {}]

# Within a coplanar patch the height of the actual collision surface is linear.
# At a riser, refine the cell and use exact rays at the edge.
func contact_height(point:Vector3,surface:Callable) -> float:
	var width:=.08
	for level in patches.size():
		var cell:=Vector2i(floori(point.x/width),floori(point.z/width))
		var cache:=patches[level]
		var plane:Vector3
		if cache.has(cell):
			plane=cache[cell]
		else:
			var origin:=Vector3(cell.x*width,point.y,cell.y*width)
			var a:float=surface.call(origin)
			var b:float=surface.call(origin+Vector3.RIGHT*width)
			var c:float=surface.call(origin+Vector3.BACK*width)
			var d:float=surface.call(origin+Vector3(1,0,1)*width)
			plane=Vector3.INF
			if is_finite(a) and is_finite(b) and is_finite(c) and is_finite(d) and absf(b+c-a-d)<.00015 and maxf(absf(b-a),absf(c-a))<width*.95:
				var mid:float=surface.call(origin+Vector3(.5,0,.5)*width)
				if absf(mid-(b+c)*.5)<.00015:
					plane=Vector3(a,(b-a)/width,(c-a)/width)
			cache[cell]=plane
		if is_finite(plane.x):
			return plane.x+(point.x-cell.x*width)*plane.y+(point.z-cell.y*width)*plane.z
		width*=.25
	return surface.call(point)

func setup(rig:Skeleton3D,foot_id:int,toe_id:int,reimu:bool,side:int) -> void:
	foot=foot_id
	small_shoe=reimu
	toe=toe_id
	foot_inverse=rig.get_bone_global_rest(foot).affine_inverse()
	toe_inverse=rig.get_bone_global_rest(toe).affine_inverse()
	if reimu:envelope=SHOES.REIMU_0 if side==0 else SHOES.REIMU_1
	else:envelope=SHOES.MARISA_0 if side==0 else SHOES.MARISA_1

	if reimu:
		dense=SHOES.REIMU_DENSE_0 if side==0 else SHOES.REIMU_DENSE_1
	else:
		dense=SHOES.MARISA_SUPPORT_0 if side==0 else SHOES.MARISA_SUPPORT_1
		var bottoms:Dictionary={}
		for v:Vector4 in dense:
			var cell:=Vector2i(floori(v.x/.023),floori(v.z/.023))
			if not bottoms.has(cell) or v.y<bottoms[cell].y:bottoms[cell]=v
		terrain_support.assign(bottoms.values())

func measure(rig:Skeleton3D,surface:Callable,all_points:bool=false) -> float:
	var f:=rig.global_transform*rig.get_bone_global_pose(foot)*foot_inverse
	var t:=rig.global_transform*rig.get_bone_global_pose(toe)*toe_inverse
	var center:=rig.to_global(rig.get_bone_global_pose(foot).origin)
	if center.distance_squared_to(surface_origin)>1. or absf(center.y-surface_origin.y)>.32:
		for cache in patches:cache.clear()
		surface_origin=center
	var back:=Vector3.ZERO
	var front:=Vector3.ZERO
	var last:=envelope.size()-1
	var low:=INF
	var high:=-INF
	lowest=INF
	for j in envelope.size():
		var v:Vector4=envelope[j]
		var rest:=Vector3(v.x,v.y,v.z)
		var point:Vector3=(f*rest).lerp(t*rest,v.w)
		var floor_y:float=surface.call(point)
		if not is_finite(floor_y):continue
		low=minf(low,floor_y);high=maxf(high,floor_y)
		if point.y-floor_y<lowest:
			lowest=point.y-floor_y
			floor_point=Vector3(point.x,floor_y,point.z)
		if j==0:back=Vector3(point.x,floor_y,point.z)
		if j==last:front=Vector3(point.x,floor_y,point.z)
	# At a riser or curb the support plane is discontinuous. Check the entire
	# underside there; level ground needs only the heel, ball and toe envelope.
	if small_shoe or all_points or high-low>.012:
		# The full tread outline includes the raised lip of the toe. Ordinary
		# terrain uses the lower surface of heel, forefoot and flexing toe.
		var points:Array=dense if small_shoe or all_points else terrain_support
		for v:Vector4 in points:
			var rest:=Vector3(v.x,v.y,v.z)
			var point:Vector3=(f*rest).lerp(t*rest,v.w)
			var h:=contact_height(point,surface)
			if is_finite(h) and point.y-h<lowest:
				lowest=point.y-h
				floor_point=Vector3(point.x,h,point.z)
	var rise:=front.y-back.y
	var span:=Vector2(front.x-back.x,front.z-back.z).length()
	# A discontinuous riser supports one end of the sole; it is not a pitched plane.
	ground_pitch=clampf(-atan2(rise,span),-.29,.29) if span>.10 and absf(rise)<.068 else 0.
	return lowest

