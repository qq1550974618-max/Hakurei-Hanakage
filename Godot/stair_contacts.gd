extends RefCounted

const SIXTY_MASK := 1 << 24
const FRONT_MASK := 1 << 22
var game
var active:=false
var bounds:=AABB()
var lift_y:=0.0
var tread_body:StaticBody3D
var query:=PhysicsRayQueryParameters3D.new()

func setup(owner) -> void:
	game=owner
	var tread:=game.land.find_child("*sixty stone treads*",true,false) as MeshInstance3D
	if tread and tread.mesh:
		bounds=tread.global_transform*tread.get_aabb()
		tread_body=StaticBody3D.new()
		tread_body.name="SixtyVisualTreads"
		tread_body.collision_layer=SIXTY_MASK
		tread_body.collision_mask=0
		var col:=CollisionShape3D.new()
		col.shape=tread.mesh.create_trimesh_shape()
		tread_body.add_child(col)
		game.add_child(tread_body)
		col.global_transform=tread.global_transform

func sample_tread_y(space:PhysicsDirectSpaceState3D,xz:Vector2,ref_y:float,mask:int) -> float:
	query.collision_mask=mask
	query.from=Vector3(xz.x,ref_y+0.65,xz.y)
	query.to=Vector3(xz.x,ref_y-0.55,xz.y)
	var hit:=space.intersect_ray(query)
	if hit.is_empty():return -INF
	if Vector3(hit.normal).y<0.55:return -INF
	return float(hit.position.y)

func apply(_rig:Skeleton3D,driver,dt:float) -> void:
	if not game or not is_instance_valid(game.figure):return
	var p:Vector3=game.body.position
	var front:=absf(p.x)<2.25 and p.z> -11.35 and p.z< -8.90
	var sixty:=bounds.grow(.26).has_point(p) and absf(p.x)<3.1
	var grounded:bool=game.body.is_on_floor() and not game.air.mounted and game.seat_phase==""
	active=grounded and driver.motion in ["Walk","Run"] and (front or sixty)
	var target_lift:=0.0
	if grounded and (front or sixty):
		var space:PhysicsDirectSpaceState3D=game.body.get_world_3d().direct_space_state
		if space:
			var mask:=FRONT_MASK if front else SIXTY_MASK
			var fwd:Vector3=game.figure.global_basis.z
			var fwd2:=Vector2(fwd.x,fwd.z)
			if fwd2.length_squared()>0.001:fwd2=fwd2.normalized()
			else:fwd2=Vector2(0.,-1.)
			var right2:=Vector2(-fwd2.y,fwd2.x)
			var base2:=Vector2(p.x,p.z)
			var moving_up:bool=(fwd2.y < -0.15) and driver.motion in ["Walk","Run"]
			var reach_fwd:=0.14 if moving_up else 0.08
			var best_y:=sample_tread_y(space,base2,p.y,mask)
			for off:Vector2 in [fwd2*reach_fwd, -fwd2*0.06, right2*0.085, -right2*0.085, fwd2*0.10+right2*0.075, fwd2*0.10-right2*0.075]:
				var sy:=sample_tread_y(space,base2+off,p.y,mask)
				if sy>best_y and sy-p.y<0.19:
					best_y=sy
			if is_finite(best_y):
				var snow_pad:=0.020*clampf(game.lighting.coating,0.0,1.0) if game.lighting else 0.0
				# Keep shoes cleanly resting above drawn granite nosings (visual treads sit ~4-7 cm above ramp collider).
				var gap:=best_y-p.y+0.011+snow_pad
				target_lift=clampf(maxf(gap, 0.024 if moving_up else 0.010), 0.0, 0.125)
			elif sixty:
				target_lift=0.062 if moving_up else 0.035
	var rate:=18.0 if target_lift>lift_y else 12.0
	lift_y=lerpf(lift_y,target_lift,1.-exp(-maxf(dt,0.001)*rate))
	if absf(lift_y)<0.0005 and target_lift==0.0:lift_y=0.0
	game.figure.position.y=lift_y

# The gait, landings, sitting and dashes already own their leg poses.
# Only pin an actual resting stance, after the longest walk-to-idle blend.
var still_time:=0.
var anchors:Array[Transform3D]=[]

func constrain_soles(rig:Skeleton3D,driver,dt:float) -> void:
	if game.playing not in ["Idle","HatIdle"] or game.seated or game.air.mounted or game.air.jump_phase!="" or not game.body.is_on_floor() or game.wheel.active==game.wheel.FEINT or Vector2(game.body.velocity.x,game.body.velocity.z).length_squared()>.001:
		still_time=0.
		anchors.clear()
		return
	still_time+=dt
	if still_time<.25:return
	# Use the floor frame, independent of animated hips. The existing tread
	# height, snow lift and a deliberate first-person pivot carry both feet.
	var from_floor:Transform3D=rig.global_transform.affine_inverse()*game.figure.global_transform
	if anchors.is_empty():
		for side in [".l",".r"]:
			var contact:Transform3D=from_floor.affine_inverse()*rig.get_bone_global_pose(driver.joints["foot"+side])
			contact.origin.y=.122
			anchors.append(contact)
	var blend:=smoothstep(.25,.35,still_time)
	for i in 2:
		var side:String=".l" if i==0 else ".r"
		var target:Transform3D=from_floor*anchors[i]
		if blend<1.:
			target=rig.get_bone_global_pose(driver.joints["foot"+side]).interpolate_with(target,blend)
		driver.plant_falling_foot(rig,side,target)
