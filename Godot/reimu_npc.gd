extends CharacterBody3D

const POINTS=[Vector2(-1.03,-4.88),Vector2(-.97,-7.30),Vector2(.76,-7.79),Vector2(1.08,-4.95),Vector2(.42,-2.39)]
const APPROACH=Vector2(1.17,-7.99)
const TOP_LANDING=Vector2(1.18,-13.13)
const PORCH=Vector2(1.65,-13.05)
const STEP_MASK=1<<22
const PERSONAL_SPACE=.65
var game
var model:Node3D
var animation=preload("res://reimu_pose.gd").new()
var state:="walk"
var target_index:=0
var path:Array[Vector2]=[]
var time_left:=0.
var local_shelter:=0.
var actual_roof:=-16.
var speed:=0.
var turn_speed:=0.
var acceleration:=0.
var sweep_phase:=0.
var sweep_period:=1.62
var sweep_yaw:=0.
var sheltering:=false
var rng:=RandomNumberGenerator.new()
var pose_elapsed:=0.
var floor_query:=PhysicsRayQueryParameters3D.new()
var leaf_batch:MultiMesh
var leaf_origin:=Vector3.ZERO
var leaf_direction:=Vector3.RIGHT
var leaf_t:=2.
var leaf_count:=0
var strokes:=0
var model_initialized:=false
var last_floor:Dictionary={}
var sidestep:=0.
var shared_porch:=false
var cleaned:=0

func setup(host) -> void:
	game=host;rng.seed=429899
	collision_layer=1<<9;collision_mask=0
	# A soft steering radius takes effect before Marisa reaches the narrow blocking capsule.
	game.body.collision_mask|=collision_layer
	var collider:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new();capsule.radius=.222;capsule.height=1.51
	collider.shape=capsule;collider.position.y=.755;add_child(collider)
	floor_query.exclude=[get_rid(),game.body.get_rid()]
	var board:=StaticBody3D.new()
	board.name="ReimuFootTreads";board.collision_layer=STEP_MASK;board.collision_mask=0
	game.add_child(board)
	var shape:=CollisionShape3D.new()
	shape.shape=game.previous_steps.mesh.create_trimesh_shape()
	board.add_child(shape)
	shape.global_transform=game.previous_steps.global_transform
	position=Vector3(-.70,.05,-3.37);rotation.y=-.35
	model=preload("res://assets/reimu.glb").instantiate();add_child(model)
	animation.setup(self,model)
	prepare_leaves()
	path.assign([POINTS[0]])
	model_initialized=true
	reset_physics_interpolation()

func on_stairs() -> bool:
	return position.z< -9.12 and position.z> -11.1 and absf(position.x)<2.23

func floor_at(point:Vector3) -> float:
	# Sweep and ankle contacts query the drawn tread. The player keeps the original traversable ramp.
	var cell:=Vector2(point.x,point.z)
	if last_floor.has(cell):return last_floor[cell]
	var space:=get_world_3d().direct_space_state
	floor_query.from=Vector3(point.x,position.y+1.35,point.z);floor_query.to=Vector3(point.x,position.y-1.55,point.z)
	var hit:Dictionary={}
	if point.z< -9.1 and point.z> -11.26 and absf(point.x)<2.20:
		floor_query.collision_mask=STEP_MASK
		hit=space.intersect_ray(floor_query)
	elif game.air.physics_cloth.stairs.bounds.grow(.04).has_point(Vector3(point.x,position.y,point.z)):
		floor_query.collision_mask=1<<24
		hit=space.intersect_ray(floor_query)
	if hit.is_empty():
		floor_query.collision_mask=(1<<14)|(1<<25)
		hit=space.intersect_ray(floor_query)
	var height:float=hit.position.y if not hit.is_empty() else .0
	last_floor[cell]=height
	return height

func rain_route() -> void:
	sheltering=true;shared_porch=false;state="seek_shelter";time_left=0.;path.clear()
	if position.z>APPROACH.y+.12 or absf(position.x-PORCH.x)>1.05:path.append(APPROACH)
	if position.z>TOP_LANDING.y+.12:path.append(TOP_LANDING)
	path.append(PORCH)

func resume_work() -> void:
	sheltering=false;shared_porch=false;state="walk";path.clear()
	if position.z<TOP_LANDING.y-.12:path.append(TOP_LANDING)
	if position.z<APPROACH.y-.15:path.append(APPROACH)
	path.append(POINTS[target_index])

func arrive() -> void:
	if not path.is_empty():path.pop_front()
	if not path.is_empty():return
	if sheltering:
		state="shelter_idle"
	else:
		state="sweep";time_left=rng.randf_range(7.,12.);sweep_period=rng.randf_range(1.45,1.77)
		sweep_yaw=choose_sweep_heading()
		sweep_phase=0.

func choose_sweep_heading() -> float:
	# At the torii the stone and the compacted earth meet inside a brush width.
	# Inspect the whole fan's stroke and turn towards one continuous surface.
	var best:=rotation.y
	var lowest_score:=INF
	var base:=floor_at(position)
	for i in 12:
		var yaw:=rotation.y+float(i)*TAU/12.
		var orientation:=Basis(Vector3.UP,yaw)
		var low:=INF;var high:=-INF
		for x in [-.80,-.68,-.56,-.44,-.32,-.20,-.07,.02]:
			for z in [.42,.50,.57,.63,.70,.76]:
				var height:=floor_at(position+orientation*Vector3(x,0,z))
				low=minf(low,height);high=maxf(high,height)
		var score:=16.*(high-low)+2.*absf((high+low)*.5-base)+.035*absf(angle_difference(rotation.y,yaw))
		if score<lowest_score:
			best=yaw;lowest_score=score
		if score<.001:break
	return best

func face_heading(target:float,dt:float,limit:float) -> void:
	var remaining:=angle_difference(rotation.y,target)
	var request:=clampf(remaining*8.5,-limit,limit)
	turn_speed=move_toward(turn_speed,request,18.*dt)
	var turn:=turn_speed*dt
	if turn*remaining>=0. and absf(turn)>=absf(remaining):
		turn=remaining
		turn_speed=0.
	rotation.y+=turn

func _physics_process(dt:float) -> void:
	if not model_initialized:return
	last_floor.clear()
	var raining:bool=game.lighting.weather==1 or game.lighting.precipitation.x>.15
	if raining and not sheltering:rain_route()
	elif sheltering and game.lighting.weather!=1 and game.lighting.precipitation.x<.08:resume_work()
	var player2:=Vector2(game.body.position.x,game.body.position.z)
	if shared_porch and state=="shelter_idle" and player2.distance_to(PORCH)>.90:
		state="seek_shelter";shared_porch=false;path.assign([PORCH])
	var before:=position
	if not path.is_empty():
		var here:=Vector2(position.x,position.z)
		var dest:=path[0]
		if here.distance_to(dest)<1.55 and player2.distance_to(dest)<PERSONAL_SPACE and absf(game.body.position.y-position.y)<1.35:
			# Yield the occupied spot. Reclaim the sheltered mark once the visitor moves on.
			if sheltering and dest==PORCH:
				shared_porch=true
				dest=Vector2(1.76,-13.97) if player2.y>=dest.y else Vector2(1.81,-12.16)
			else:
				var clear:=here-player2
				dest=player2+(clear.normalized() if clear.length()>.01 else Vector2.RIGHT)*.85
			if not sheltering and here.y>=-8.2:dest=dest.clamp(Vector2(-3.8,-8.2),Vector2(3.8,-1.6))
			path[0]=dest
		var direction:=here.direction_to(dest)
		var distance:=here.distance_to(dest)
		var away:=here-player2
		if absf(game.body.position.y-position.y)<1.35 and away.length()<1.15 and direction.dot(-away)>-.16:
			var lateral:=Vector2(-direction.y,direction.x)
			if absf(sidestep)<.01:sidestep=1. if lateral.dot(away)>=0 else -1.
			if here.y< -9. and absf(lateral.x)>.15 and absf(here.x+lateral.x*sidestep*.9)>2.03:
				sidestep=-signf(here.x*lateral.x)
			var strength:=1.-smoothstep(.47,1.15,away.length())
			direction=(direction*(1.-.62*strength)+lateral*sidestep*1.28*strength+away.normalized()*.26*strength).normalized()
		else:sidestep=0.
		var desired_yaw:=atan2(direction.x,direction.y)
		face_heading(desired_yaw,dt,3.15)
		var turn_err:=absf(angle_difference(rotation.y,desired_yaw))
		# Transfer weight in place on a reversal. Ease into forward motion once the new foot can land ahead.
		var turn_gate:=1.-smoothstep(.14,1.13,turn_err)
		var patrol_speed:=(.82 if on_stairs() else (1.34 if sheltering else 1.16))*turn_gate
		var stop_distance:=distance
		if path.size()>1:
			var continuation:=maxf(0.,direction.dot(dest.direction_to(path[1])))
			stop_distance+=.21*continuation
		var target_speed:=minf(patrol_speed,sqrt(2.*2.45*stop_distance))
		var desired_accel:=clampf((target_speed-speed)*10.,-3.8,3.45)
		acceleration=move_toward(acceleration,desired_accel,dt*29.)
		speed=clampf(speed+acceleration*dt,0.,1.34)
		var advance:=minf(distance,speed*dt)
		var step:=here+direction*advance
		if away.length()<PERSONAL_SPACE and absf(game.body.position.y-position.y)<1.35 and step.distance_to(player2)<away.length():
			step=here+direction.slide(away.normalized())*advance
		# Keep the whole foot pair on the porch when yielding to a visitor at the shelter mark.
		if step.y< -9. and (sheltering or here.y< -9.):step.x=clampf(step.x,-2.00,2.00)
		if not sheltering and here.y>=-8.2:
			step=step.clamp(Vector2(-3.8,-8.2),Vector2(3.8,-1.6))
		position.x=step.x;position.z=step.y
		if step.distance_to(dest)<.00005:
			if here.distance_to(player2)>PERSONAL_SPACE or absf(game.body.position.y-position.y)>1.35:
				position.x=dest.x;position.z=dest.y;arrive()
	else:
		speed=move_toward(speed,0.,dt*4.8)
		acceleration=0.
		if state=="shelter_idle":face_heading(-.21,dt,2.05)
		elif state=="sweep":face_heading(sweep_yaw,dt,2.32)
		else:turn_speed=0.
		if state in ["sweep","idle"]:
			time_left-=dt
			if time_left<=0. and state=="sweep":
				state="idle";time_left=rng.randf_range(3.,6.);cleaned+=1
			elif time_left<=0.:
				state="walk";target_index=(target_index+1)%POINTS.size();path.assign([POINTS[target_index]])
	var floor_y:=floor_at(position)
	if animation.planted.size()==2 and animation.last_root.distance_to(global_position)<.46:
		# Transfer body weight after the trailing shoe leaves its tread. On the way down the swing
		# foot lowers the body before landing, leaving the knee enough travel to absorb the riser.
		var low_foot:=minf(animation.planted[0].y,animation.planted[1].y)
		floor_y=minf(floor_y,low_foot+.006)
	position.y=move_toward(position.y,floor_y,dt*2.8)
	var delta_pos:=position-before;delta_pos.y=0.
	velocity=delta_pos/maxf(dt,.0001)
	var prev_phase:=sweep_phase
	if state=="sweep":sweep_phase+=TAU*dt/sweep_period
	actual_roof=game.weather_fx.roof_height(position+Vector3.UP*1.53)
	var shadow:=smoothstep(.10,.70,actual_roof-position.y-1.55)
	local_shelter=lerpf(local_shelter,shadow,1.-exp(-dt*4.))
	var distant:float=position.distance_squared_to(game.body.position)
	var camera:=get_viewport().get_camera_3d()
	if camera:distant=minf(distant,position.distance_squared_to(camera.global_position))
	pose_elapsed+=dt
	var interval:=.15 if distant>6400. else .066 if distant>2025. else 0.
	if pose_elapsed>=interval:
		animation.update(pose_elapsed,velocity,state=="sweep",state in ["idle","shelter_idle"],local_shelter,game.body.position,sweep_phase)
		pose_elapsed=0.
	if state=="sweep" and floori((prev_phase+.5*PI)/PI)!=floori((sweep_phase+.5*PI)/PI) and game.lighting.weather==0 and game.lighting.wetness<.25 and game.lighting.coating<.25:
		leaf_origin=animation.brush_tip
		leaf_direction=basis.x*(1. if cos(prev_phase)>0. else -1.);leaf_count=rng.randi_range(2,4)
		leaf_t=0.;strokes+=1
	update_leaves(dt)

func prepare_leaves() -> void:
	var leaf:=ArrayMesh.new()
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.034,0,0),Vector3(0,.004,-.013),Vector3(.030,0,0),Vector3(0,.004,.016)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
	leaf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var paint:=StandardMaterial3D.new();paint.cull_mode=BaseMaterial3D.CULL_DISABLED;paint.albedo_color=Color("#ae8060");paint.roughness=.94
	leaf.surface_set_material(0,paint)
	leaf_batch=MultiMesh.new();leaf_batch.transform_format=MultiMesh.TRANSFORM_3D;leaf_batch.mesh=leaf;leaf_batch.instance_count=4;leaf_batch.visible_instance_count=0
	var batch:=MultiMeshInstance3D.new();batch.name="SweptLeaves";batch.multimesh=leaf_batch
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(batch);batch.top_level=true;batch.global_transform=Transform3D.IDENTITY

func update_leaves(dt:float) -> void:
	leaf_t+=dt
	if leaf_t>.74:
		leaf_batch.visible_instance_count=0;return
	leaf_batch.visible_instance_count=leaf_count
	var t:=leaf_t/.74
	for i in leaf_count:
		var point:=leaf_origin+leaf_direction*((.18+.048*i)*(1.-pow(1.-t,2.)))+basis.z*(.025*i+.035*t)
		point.y=floor_at(point)+.009+sin(PI*t)*(.046+.017*i)
		var q:=Basis.from_euler(Vector3(t*3.2+i,t*3.+i,1.9*sin(PI*t)))
		leaf_batch.set_instance_transform(i,Transform3D(q.scaled(Vector3.ONE*(1.-smoothstep(.72,1.,t))),point))

