extends Node

var body: CharacterBody3D
var actor: Node3D
var broom: Node3D
var physics_cloth: SkeletonModifier3D
var wind_fx: Node3D
var mounted:=false
var drop_landings:=0
var drop_frames:=0
var last_drop_height:=0.0
var heading:=0.0
var dive_time:=-1.
var dive_side:=1.
var dive_next:=1.
var dive_mode := "arc"
var dive_released := false
var pull_entry_y := 0.0
var pull_speed := 0.0
var cruise_after_pull := 0.0
var orbit_offset := Vector3.ZERO
var orbit_radius := 0.0
var roll_phase := 0.0
var rider_roll_lag := 0.0
var link_queued:=false
var loop_clearance_lift:=0.
var loop_scale:=1.
var planned_loop_scale:=1.
var flight_orientation:=Quaternion.IDENTITY
var sling_release:=0.
var sling_recoil:=0.
var loop_tangent:=Vector3.ZERO
var loop_side_g:=0.
const CHARGE_SECONDS:=.16
const LAUNCH_HOLD:=.02
const SLING_SECONDS:=.52
const SLING_SPEED:=32.
const SKIM_HEIGHT:=.97
const terrain_follow:=true
var follow_engaged:=false
var follow_floor:=-INF
var follow_target:=1.13
var cruise_lift:=0.0
var terrain_rate:=0.
var dive_entry_room:=0.
var dive_entry_seconds:=.46
var charge_speed := 0.0
var charge_pose := 0.0
var dive_turn:=0.
const DIVE_ENTRY_SECONDS := .46
var dive_airspeed := 0.
var dive_entry_angle := 0.
var dive_peak_angle := 0.
var pull_seconds := .50
var pull_curvature := 1.83
var pull_entry_angle:=0.
var pull_entry_speed:=0.
var water_path
var yaw_speed:=0.0
var rudder_speed:=0.0
var mouse_yaw_left:=0.
var flight_elevation:=0.
var roll:=0.0
var pitch:=0.0
var current_speed:=0.0
var clearance:=1.2
var clock:=0.0
var max_angle_step:=0.0
var bank_peak:=0.0
var flight_velocity:=Vector3.ZERO
var jump_phase:=""
var jump_draw_time:=0.0
var jump_buffer:=0.0
var coyote:=0.0
var peak_jump:=0.0
var jump_origin:=0.0
var launch_count:=0
var touch_count:=0
var mount_mix:=0.0
var upper_limit:=32.0
var mount_clock:=1.
var dismounting:=false
const BARREL_SECONDS:=1.20
const BARREL_RADIUS:=2.26
const BARREL_SPEED:=18.0
var barrel_elapsed:=-1.
var barrel_cooldown:=0.
var barrel_scale:=1.
var barrel_axis:=Vector3.FORWARD
var barrel_side:=1.
var barrel_turn:=0.
var lowering:=false
var dash_elapsed:=-1.
var dash_cooldown:=0.
var dash_count:=0
var dash_sign:=1.
var dash_strength:=0.
var burst_speed:=0.
var dash_entry_speed:=0.
var mount_from_floor:=false
var drop_pose:=0.
var fall_wind:=0.
var fall_entry:=0.
var impact_speed:=0.
const FALL_GRAVITY:=27.8
const TERMINAL_SPEED:=24.0
var contact_pose:=0.
const JUMP_GATHER:=.07
const MOUNT_SECONDS:=.70
const SPIN_SECONDS:=1.48
const LOOP_RADIUS:=2.79
const LOOP_FORWARD_SPEED:=19.4
const DASH_COOLDOWN:=3.
const OVERDRIVE_SPEED:=21.
var rider_offset:=Vector3.ZERO
var rider_rate:=Vector3.ZERO
var slip_angle:=0.
const SEAT_PIVOT:=Vector3(0.,.82,.03)
var overdrive:=false
var overdrive_age:=0.
var overdrive_window:=0.
var link_consumed:=false
var pressure:=0.
var wave_time:=0.
var brake_time:=0.
var brake_mix:=0.
var plunge_mix:=0.
var pull_age:=-1.
var water_beat:=0.
var skimmed:=false
var floor_now:=-INF
var floor_ahead:=-INF
var safe_hover:=1.05
var broom_lead:=Vector2.ZERO
var brush_colliders:Array[CollisionShape3D]=[]
var brush_local:Array[Transform3D]=[]

func prepare_broom_collision() -> void:
	# Cover the grip, nose and bristle bundle in their actual riding coordinates.
	for segment in [[Vector3(0.,.78,-.32),Vector3(0.,.96,1.27),.047],
			[Vector3(0.,.77,-.34),Vector3(.013,.57,-1.48),.115]]:
		var start:Vector3=segment[0];var end:Vector3=segment[1]
		var shape:=CapsuleShape3D.new();shape.radius=segment[2];shape.height=start.distance_to(end)+2.*shape.radius
		var owner:=CollisionShape3D.new();owner.shape=shape;owner.disabled=true
		body.add_child(owner);brush_colliders.append(owner)
		brush_local.append(Transform3D(Basis(Quaternion(Vector3.UP,start.direction_to(end))),.5*(start+end)))

func sync_broom_collision(active:bool) -> void:
	for i in brush_colliders.size():
		var collider:=brush_colliders[i]
		if active:collider.transform=broom.transform.orthonormalized()*brush_local[i]
		if collider.disabled==active:collider.disabled=not active

func shift_tap() -> void:
	if not mounted:return
	if overdrive:
		end_overdrive()
	elif overdrive_window>0. and not link_consumed:
		link_consumed=true
		overdrive_window=0.
		if dash_elapsed>=0.:link_queued=true
		else:begin_sling()

func begin_sling() -> void:
	link_queued=false
	overdrive=true
	overdrive_age=0.
	wave_time=randf_range(1.1,1.6)
	brake_time=0.
	charge_speed=maxf(6.,current_speed)
	wind_fx.magic.draw_charge(flight_velocity)
	wind_fx.charge_intake.play()

func end_overdrive() -> void:
	if not overdrive:return
	overdrive=false
	overdrive_window=0.
	brake_time=.64
	wind_fx.release_pressure(flight_velocity)

func air_brake() -> void:
	if overdrive:end_overdrive()
	elif mounted and current_speed>9.:brake_time=.58

func clear_flight_response() -> void:
	rider_offset=Vector3.ZERO;rider_rate=Vector3.ZERO;slip_angle=0.
	barrel_elapsed=-1.;barrel_cooldown=0.;barrel_turn=0.;lowering=false
	cruise_lift=0.;terrain_rate=0.;follow_floor=-INF
	overdrive=false;overdrive_age=0.;overdrive_window=0.;link_consumed=false
	orbit_offset=Vector3.ZERO;orbit_radius=0.;roll_phase=0.;rider_roll_lag=0.
	link_queued=false;loop_tangent=Vector3.ZERO;loop_side_g=0.
	dive_released=false;cruise_after_pull=0.;charge_pose=0.
	sling_release=0.;sling_recoil=0.
	if physics_cloth:
		physics_cloth.roll_lag=0.;physics_cloth.charge_pose=0.
		physics_cloth.sling_release=0.;physics_cloth.sling_recoil=0.
	pressure=0.;brake_time=0.;brake_mix=0.;pull_age=-1.;water_beat=0.
	plunge_mix=0.;skimmed=false;broom_lead=Vector2.ZERO
	if wind_fx:wind_fx.pressure=0.;wind_fx.charge_glow=0.
	sync_broom_collision(false)
	if physics_cloth:
		physics_cloth.braking=0.;physics_cloth.head_steer=0.
		physics_cloth.trim_pressure=0.;physics_cloth.secondary=Vector3.ZERO;physics_cloth.secondary_rate=Vector3.ZERO

func tick_timers(dt:float) -> void:
	dash_cooldown=maxf(0.,dash_cooldown-dt)
	barrel_cooldown=maxf(0.,barrel_cooldown-dt)

func steer_mouse(relative:Vector2) -> void:
	mouse_yaw_left=clampf(mouse_yaw_left-relative.x*.0026,-PI,PI)
	flight_elevation=clampf(flight_elevation-relative.y*.0025,-.82,.82)

func clear_mouse_steering() -> void:
	mouse_yaw_left=0.
	flight_elevation=0.

func try_dash(_boosting:bool) -> bool:
	if not mounted or mount_clock<MOUNT_SECONDS or dash_elapsed>=0. or barrel_elapsed>=0. or dash_cooldown>.00001:return false
	if overdrive:end_overdrive()
	dash_elapsed=0.
	link_consumed=false
	overdrive_window=0.
	dash_cooldown=DASH_COOLDOWN
	dash_count+=1
	var choice:=int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	dash_sign=float(choice) if choice!=0 else (-dive_side if dive_time>=0. else (1. if yaw_speed<=.1 else -1.))
	loop_clearance_lift=clampf(3.05-flight_floor_room(),0.,2.22)
	loop_scale=1.;loop_side_g=0.;loop_tangent=flight_velocity
	link_queued=false
	var aim:=heading_vector()
	dash_entry_speed=maxf(0.,flight_velocity.dot(aim))
	planned_loop_scale=plan_loop(aim)
	loop_scale=planned_loop_scale
	wind_fx.begin_star_burst(broom,flight_velocity.normalized() if flight_velocity.length_squared()>1. else aim,dash_sign,SPIN_SECONDS)
	return true

# The aircraft enters at the bottom of the circle. Even at water level the circle opens upwards.
func roll_reach(angle:float) -> Vector3:
	return BARREL_RADIUS*(barrel_axis.cross(Vector3.UP)*barrel_side*sin(angle)+Vector3.UP*(1.-cos(angle)))

func try_barrel() -> bool:
	if not mounted or mount_clock<MOUNT_SECONDS or barrel_cooldown>0. or barrel_elapsed>=0. or dash_elapsed>=0.:return false
	barrel_axis=heading_vector()
	var steer:=int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
	barrel_side=float(steer) if steer else (-1. if yaw_speed>.1 else 1.)
	var safe:=1.
	var start:=body.position
	var last:=start
	var query:=PhysicsRayQueryParameters3D.new()
	query.collision_mask=1;query.exclude=[body.get_rid()]
	for i in range(1,33):
		var u:=i/32.
		var spine:=start+barrel_axis*(u*BARREL_SPEED*BARREL_SECONDS)
		var reach:=roll_reach(TAU*smoothstep(0.,1.,u))
		safe=minf(safe,arc_room(spine,barrel_axis,reach))
		query.from=last+Vector3.UP*.72;query.to=spine+Vector3.UP*.72
		if not body.get_world_3d().direct_space_state.intersect_ray(query).is_empty():return false
		last=spine
	if safe<.32:return false
	if overdrive:end_overdrive()
	barrel_scale=safe;barrel_elapsed=0.;barrel_cooldown=1.35;barrel_turn=0.
	dive_time=-1.;pull_age=-1.
	wind_fx.begin_star_burst(broom,barrel_axis,barrel_side,BARREL_SECONDS)
	return true

func toggle_mount() -> void:
	clear_mouse_steering()
	if overdrive:end_overdrive()
	clear_flight_response()
	dive_time=-1.
	if mounted:
		dismounting=true
		drop_pose=0.;contact_pose=0.;fall_entry=0.;impact_speed=0.
		wind_fx.cancel_star_burst()
		wind_fx.sound_contact("release")
		dash_elapsed=-1.;dash_strength=0.;wind_fx.dash_flash=0.
		last_drop_height=floor_range()
		mounted=false
		broom.hide()
		body.motion_mode=CharacterBody3D.MOTION_MODE_GROUNDED
		body.floor_snap_length=0.0
		# Reduced high-altitude dismount carryover momentum so landings stay tight & controllable.
		var carry_xz:=Vector2(flight_velocity.x,flight_velocity.z)*.46
		carry_xz=carry_xz.limit_length(7.2)
		body.velocity=Vector3(carry_xz.x,minf(-.55,flight_velocity.y),carry_xz.y)
		jump_phase="drop"
		jump_draw_time=0.0
		jump_buffer=0.
		coyote=0.
		mount_mix=0.
		return
	mounted=true
	fall_wind=0.;wind_fx.drop_wind=0.;physics_cloth.freefall=0.;physics_cloth.landing_compression=0.
	body.get_parent().pitch=deg_to_rad(15.5)
	body.get_parent().flight_distance=4.4
	follow_engaged=false
	terrain_rate=0.
	physics_cloth.jump_apex=0.
	wind_fx.sound_contact("mount")
	mount_from_floor=body.is_on_floor()
	dismounting=false;mount_clock=0.
	jump_phase=""
	jump_buffer=0.0
	heading=actor.rotation.y
	flight_orientation=actor.quaternion.normalized()
	yaw_speed=0.0
	rudder_speed=0.
	body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	body.floor_snap_length=0.0
	flight_velocity=body.velocity
	flight_velocity.y=0. if mount_from_floor else flight_velocity.y*.72
	broom.visible=true

func jump_request() -> void:
	if not mounted:jump_buffer=.145

func start_dive(steer:float, mode:String="vertical") -> void:
	if barrel_elapsed>=0.:return
	if not mounted or mount_clock<MOUNT_SECONDS or dive_time>=0. or flight_floor_room()<2.795:return
	dive_side=signf(steer) if absf(steer)>.05 else signf(yaw_speed) if absf(yaw_speed)>.15 else dive_next
	dive_airspeed=flight_velocity.length()
	dive_entry_angle=atan2(-flight_velocity.y,maxf(.05,current_speed))
	dive_entry_room=flight_floor_room()
	cruise_lift=0.
	var altitude:=smoothstep(SKIM_HEIGHT+.4,17.,dive_entry_room)
	dive_entry_seconds=lerpf(.29,.63,altitude)
	dive_peak_angle=deg_to_rad(lerpf(27.,76.,altitude)*( .80 if mode!="vertical" else 1.))
	pull_seconds=lerpf(.43,.88,altitude)
	if mode=="vertical" and current_speed>.65:
		heading=atan2(flight_velocity.x,flight_velocity.z)
	dive_mode=mode
	if mode=="left":dive_side=1.
	elif mode=="right":dive_side=-1.
	dive_released=false
	dive_next=-dive_side;dive_time=0.;dive_turn=0.
	skimmed=false;pull_age=-1.

func release_dive(mode:String) -> void:
	if dive_time>=0.0 and dive_mode==mode:dive_released=true

# Choose the pull-out curvature once, from the clearance at the first physics sample.
# Integrating positive descent also accounts for the small rising tangent at the end.
func roundout_curvature(room:float,dt:float) -> float:
	var usable:=maxf(.1,room-SKIM_HEIGHT-.5*dt*maxf(0.,-pull_entry_y))
	var lo:=.24
	var hi:=6.8
	for iteration in 7:
		var shape:=(lo+hi)*.5
		var drop:=roundout_drop(0.,shape,12)
		if drop>usable:lo=shape
		else:hi=shape
	return (lo+hi)*.5

func roundout_drop(from_fraction:float,shape:float,samples:int) -> float:
	var interval:=(1.-from_fraction)/samples
	var drop:=0.
	for i in samples:
		var t:=from_fraction+(i+.5)*interval
		var u:=1.-pow(1.-t,shape)
		var angle:=lerpf(pull_entry_angle,0.,smoothstep(0.,1.,u))
		drop+=sin(angle)*pull_entry_speed*pull_seconds*interval
	return drop

# Integrate a smooth angular-rate window. The central glide runs at 0.86 of mean angular speed.
func loop_phase(u:float) -> float:
	return 1.1178269*u-.2578269*(ramp_integral(u,.16,.25)-ramp_integral(u,.62,.704))

func loop_rate(u:float) -> float:
	return 1.1178269-.2578269*(smoothstep(.16,.25,u)-smoothstep(.62,.704,u))

func ease_rate(a:float,b:float,u:float) -> float:
	var t:=clampf((u-a)/(b-a),0.,1.)
	return 6.*t*(1.-t)/(b-a)

# Position and its closed-form derivative share the same moving, banked path.
func barrel_curve(u:float,forward:Vector3,axis:Vector3,velocity_mode:=false) -> Vector3:
	var right:=forward.cross(Vector3.UP).normalized()
	var up:=right.cross(axis).normalized()
	var a:=TAU*loop_phase(u)-PI*.25
	var sn:=maxf(.00001,sin(PI*u))
	var r:=LOOP_RADIUS*pow(sn,.78)
	var gate:=smoothstep(0.,.065,u)*(1.-smoothstep(.935,1.,u))
	var env:=smoothstep(0.,.16,u)*(1.-smoothstep(.84,1.,u))
	var lx:=1.25*cos(a)*r
	var ly:=.95*sin(a)*r
	var height:=.75*sn
	var fore:=-1.35*sin(a)*env
	var origin:=right*(dash_sign*(.88*lx-.48*ly))+up*(.35*lx+.92*ly+height)+axis*fore
	var lift:=smoothstep(0.,.28,u)*(1.-smoothstep(.86,1.,u))
	if not velocity_mode:return origin*gate+Vector3.UP*loop_clearance_lift*lift
	var da:=TAU*loop_rate(u)
	var dr:=LOOP_RADIUS*.78*pow(sn,-.22)*PI*cos(PI*u)
	var dx:=1.25*(dr*cos(a)-r*sin(a)*da)
	var dy:=.95*(dr*sin(a)+r*cos(a)*da)
	var dfore:=-1.35*(cos(a)*da*env+sin(a)*(ease_rate(0.,.16,u)-ease_rate(.84,1.,u)))
	var tangent:=right*dash_sign*(.88*dx-.48*dy)+up*(.35*dx+.92*dy+.75*PI*cos(PI*u))+axis*dfore
	var dlift:=ease_rate(0.,.28,u)-ease_rate(.86,1.,u)
	return (tangent*gate+origin*(ease_rate(0.,.065,u)-ease_rate(.935,1.,u))+Vector3.UP*loop_clearance_lift*dlift)/SPIN_SECONDS

func arc_room(spine:Vector3,axis:Vector3,reach:Vector3) -> float:
	var size:=reach.length()
	if size<.05:return 1.
	var query:=PhysicsRayQueryParameters3D.new()
	query.exclude=[body.get_rid()]
	var allowed:=1.
	for station:float in [-1.15,0.,1.32]:
		query.from=spine+Vector3.UP*.70+axis*station
		query.to=query.from+reach.normalized()*(size+.84)
		var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():allowed=minf(allowed,clampf((query.from.distance_to(hit.position)-.84)/size,0.,1.))
	return allowed

func plan_loop(forward:Vector3) -> float:
	var axis:=flight_velocity.normalized() if dive_time>=0. and flight_velocity.length_squared()>3. else forward
	var safe:=1.
	for i in range(1,33):
		var u:=float(i)/32.
		var travel:=SPIN_SECONDS*(LOOP_FORWARD_SPEED*u-(LOOP_FORWARD_SPEED-minf(dash_entry_speed,LOOP_FORWARD_SPEED))*(u-ramp_integral(u,0.,.13)))
		var spine:=body.position+axis*travel
		var reach:=barrel_curve(u,forward,axis)
		safe=minf(safe,arc_room(spine,axis,reach))
	return clampf(safe,.55,1.)

func barrel_offset(u:float,forward:Vector3,spine_step:Vector3,dt:float) -> Vector3:
	var axis:=flight_velocity.normalized() if dive_time>=0. and flight_velocity.length_squared()>3. else forward
	var spine:=body.position-orbit_offset+spine_step
	var reach:=barrel_curve(u,forward,axis)
	var allowed:=minf(planned_loop_scale,arc_room(spine,axis,reach))
	var previous:=loop_scale
	loop_scale=lerpf(previous,minf(previous,allowed),1.-exp(-dt*4.2))
	orbit_radius=LOOP_RADIUS*pow(maxf(0.,sin(PI*u)),.78)*loop_scale
	var tangent:=flight_velocity+barrel_curve(u,forward,axis,true)*loop_scale+reach*((loop_scale-previous)/maxf(dt,.001))
	var lateral:=(tangent-loop_tangent).dot(forward.cross(Vector3.UP))/maxf(dt,.001)
	loop_side_g=lerpf(loop_side_g,clampf(lateral/55.,-1.,1.),1.-exp(-dt*9.))
	loop_tangent=tangent
	var target:=reach*loop_scale
	var surface:=flight_floor(spine+target)
	if is_finite(surface):target.y=maxf(target.y,surface+.99-spine.y)
	return target

func reset_state() -> void:
	fall_wind=0.;fall_entry=0.;impact_speed=0.
	if physics_cloth:
		physics_cloth.freefall=0.;physics_cloth.landing_compression=0.
	if wind_fx:wind_fx.drop_wind=0.
	clear_mouse_steering()
	clear_flight_response()
	rudder_speed=0.
	yaw_speed=0.
	dive_time=-1.
	mounted=false
	jump_phase=""
	jump_buffer=0.0
	coyote=0.0
	flight_velocity=Vector3.ZERO
	roll=0
	pitch=0
	mount_mix=0
	current_speed=0
	dash_elapsed=-1.;dash_strength=0.;mount_clock=1.;dismounting=false
	if broom:broom.hide()
	if body:
		body.floor_snap_length=.44
		body.motion_mode=CharacterBody3D.MOTION_MODE_GROUNDED
		if actor:actor.rotation=Vector3(0,actor.rotation.y,0);actor.position=Vector3.ZERO

func floor_at(point:Vector3,headroom:float,ignore_posts:=false) -> float:
	var start:=point+Vector3.UP*headroom
	var query:=PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*96.0)
	query.exclude=[body.get_rid()]
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider is CollisionObject3D and (ignore_posts or hit.position.y>point.y+.006):
		var solid:=hit.collider as CollisionObject3D
		var owner:=solid.shape_owner_get_owner(solid.shape_find_owner(hit.shape))
		# A beam or roof ahead is a ceiling until the pilot is above it.
		if ignore_posts and owner is CollisionShape3D and owner.shape is CylinderShape3D:
			# A trunk cap is not a slope. Actual body collisions still use the complete obstacle hull.
			query.collision_mask=1<<14
			hit=body.get_world_3d().direct_space_state.intersect_ray(query)
			var hill_height:float=body.get_parent().highlands.height_at(point.x,-point.z)
			if is_finite(hill_height):
				return maxf(hill_height,water_path.level_at(point)) if water_path else hill_height
		elif owner and owner.has_meta("overhang") and hit.position.y>point.y+.006:
			query.from=point+Vector3.UP*.004
			hit=body.get_world_3d().direct_space_state.intersect_ray(query)
	var height:=float(hit.position.y) if not hit.is_empty() and hit.normal.y>.42 else -INF
	return maxf(height,water_path.level_at(point)) if water_path else height

func floor_range() -> float:
	var height:=floor_at(body.global_position,.28)
	return maxf(0.,body.global_position.y-height) if is_finite(height) else 50.

func flight_floor(point:Vector3) -> float:
	var height:float=body.get_parent().highlands.height_at(point.x,-point.z)
	if not is_finite(height):
		# Only the authored earth carries this layer. A roof, trunk or bridge is still a solid obstacle.
		var query:=PhysicsRayQueryParameters3D.create(Vector3(point.x,135.,point.z),Vector3(point.x,-95.,point.z),1<<14)
		var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():height=hit.position.y
	if water_path:height=maxf(height,water_path.level_at(point))
	return height

func flight_floor_room() -> float:
	var ground:=flight_floor(body.position)
	return body.position.y-ground if is_finite(ground) else INF

func read_clearance(planar:Vector3,dt:float) -> void:
	var pos:=body.global_position
	floor_now=flight_floor(pos)
	floor_ahead=floor_now
	follow_floor=floor_now
	clearance=pos.y-floor_now if is_finite(floor_now) else 50.
	if not is_finite(floor_now):return
	var near_rate:=0.
	for t:float in [.12,.30,.60,1.0]:
		var surface:=flight_floor(pos+planar*t) if planar.length_squared()>.05 else floor_now
		if not is_finite(surface):continue
		var rise:=surface-floor_now
		if t<.13:near_rate=rise/t
		# Anticipate abrupt uphill breaks. A constant downslope uses its own descending tangent.
		var margin:=maxf(0.,rise-maxf(near_rate,0.)*t)
		follow_floor=maxf(follow_floor,floor_now+minf(.24,margin*exp(-t*3.8)))
		floor_ahead=maxf(floor_ahead,surface-maxf(0.,t-.12)*13.)
	terrain_rate=lerpf(terrain_rate,clampf(near_rate,-24.,26.),1.-exp(-dt*25.))

func heading_vector() -> Vector3:
	return Vector3(sin(heading),0,cos(heading))

func ramp_integral(t:float,a:float,b:float) -> float:
	var u:=clampf((t-a)/(b-a),0.,1.)
	return (b-a)*(u*u*u-.5*u*u*u*u)+maxf(t-b,0.)

func fly(dt:float,throttle:float,turn:float,vertical:float,boost:bool,observing:=false) -> void:
	clock+=dt
	mount_clock+=dt
	if barrel_elapsed>=0.:
		if barrel_elapsed>=BARREL_SECONDS:
			barrel_elapsed=-1.;wind_fx.loop_trace.stop_sampling()
		else:barrel_elapsed=minf(BARREL_SECONDS,barrel_elapsed+dt)
	var corkscrew:=barrel_elapsed>=0.
	var barrel_u:=clampf(barrel_elapsed/BARREL_SECONDS,0.,1.)
	barrel_turn=TAU*smoothstep(0.,1.,barrel_u) if corkscrew else 0.
	overdrive_window=maxf(0.,overdrive_window-dt)
	if dash_elapsed>=0.:
		dash_elapsed+=dt
		if dash_elapsed>=SPIN_SECONDS*.67 and not link_consumed:overdrive_window=.45
		if dash_elapsed>=SPIN_SECONDS:
			dash_elapsed=-1.
			if link_queued:begin_sling()
	var launch_frame:=false
	var launch_at:=CHARGE_SECONDS+LAUNCH_HOLD
	if overdrive:
		var previous_age:=overdrive_age
		overdrive_age+=dt
		if overdrive_age<launch_at+.015:
			wind_fx.magic.star_nucleus(overdrive_age/CHARGE_SECONDS,flight_velocity)
		launch_frame=previous_age<launch_at and overdrive_age>=launch_at
		if launch_frame:
			wind_fx.break_sound_barrier(flight_velocity)
			for device in Input.get_connected_joypads():Input.start_joy_vibration(device,.22,.46,.16)
		wave_time-=dt
		if wave_time<=0.:
			wind_fx.magic.pressure_wave(flight_velocity,false)
			wave_time+=randf_range(1.1,1.6)
		if overdrive_age>=13.5:end_overdrive()
	var anticipation:=.54*smoothstep(.80,1.,dash_elapsed/SPIN_SECONDS) if link_queued else 0.
	var charging:=(.54+.46*smoothstep(0.,CHARGE_SECONDS,overdrive_age))*(1.-smoothstep(launch_at,launch_at+.16,overdrive_age)) if overdrive else anticipation
	charge_pose=lerpf(charge_pose,charging,1.-exp(-dt*34.))
	sling_recoil=smoothstep(launch_at-.015,launch_at+.055,overdrive_age)*(1.-smoothstep(launch_at+.06,launch_at+.26,overdrive_age)) if overdrive else 0.
	sling_release=smoothstep(launch_at,launch_at+.14,overdrive_age)*(1.-smoothstep(launch_at+.20,launch_at+.52,overdrive_age)) if overdrive else 0.
	pressure=move_toward(pressure,float(overdrive and overdrive_age>=launch_at),dt*(9.5 if overdrive else 3.6))
	cruise_after_pull=maxf(0.,cruise_after_pull-dt)
	wind_fx.pressure=pressure
	wind_fx.charge_glow=charge_pose
	brake_time=maxf(0.,brake_time-dt)
	brake_mix=lerpf(brake_mix,smoothstep(0.,.39,brake_time),1.-exp(-dt*15.))
	if pull_age>=0.:
		pull_age+=dt
		if pull_age>=1.38:pull_age=-1.
	water_beat=maxf(0.,water_beat-dt)
	var spin_t:=clampf(dash_elapsed/SPIN_SECONDS,0.,1.)
	dash_strength=smoothstep(0.,.42,spin_t)-smoothstep(.64,1.,spin_t)
	wind_fx.dash_flash=dash_strength
	read_clearance(Vector3(flight_velocity.x,0.,flight_velocity.z),dt)
	var diving:=dive_time>=0.
	var plunge:=0.
	if diving:
		dive_time+=dt
		plunge=smoothstep(.025,dive_entry_seconds,dive_time)
		var theta:=maxf(.01,atan2(-flight_velocity.y,maxf(.08,current_speed)))
		# Height needed to rotate the current velocity vector horizontal along a circular arc.
		var needed:=flight_velocity.length()*pull_seconds*(1.-cos(theta))/theta
		var predicted:=body.position.y-floor_ahead if is_finite(floor_ahead) else clearance
		if dive_mode!="vertical":
			var ahead:Vector3=body.position+heading_vector().rotated(Vector3.UP,dive_side*.38)*current_speed*pull_seconds*.48
			var bend_floor:=flight_floor(ahead)
			if is_finite(bend_floor):predicted=minf(predicted,body.position.y-bend_floor)
		var height_trigger:=predicted<=SKIM_HEIGHT+needed+.55*dt*absf(flight_velocity.y) and dive_time>.075
		if height_trigger or (dive_released and dive_time>dive_entry_seconds):
			dive_time=-1.;diving=false;pull_age=0.
			pull_entry_y=flight_velocity.y;pull_speed=maxf(15.7,current_speed)
			pull_entry_angle=atan2(-flight_velocity.y,maxf(.01,current_speed))
			pull_entry_speed=flight_velocity.length()
			pull_speed=pull_entry_speed
			pull_curvature=roundout_curvature(predicted,dt)
			cruise_after_pull=2.05
			follow_engaged=height_trigger
			water_beat=.11
			if height_trigger:wind_fx.magic.pressure_wave(flight_velocity,false)
	plunge_mix=lerpf(plunge_mix,plunge,1.-exp(-dt*10.))
	var turn_target:=turn*lerpf(1.98,1.54,clampf(current_speed/12.,0,1))
	if diving:
		turn_target=0. if dive_mode=="vertical" else dive_side*(.68+1.42*plunge+turn*dive_side*.18)
	elif pull_age>=0. and dive_mode!="vertical":
		turn_target+=dive_side*1.15*(1.-smoothstep(.02,.58,pull_age))
	if diving or pull_age>=0.:dive_turn+=turn_target*dt
	turn_target+=preload("res://highlands.gd").boundary_turn(body.position,heading)*smoothstep(2.,8.,current_speed)
	if dash_elapsed>=0. and not diving:turn_target*=1.-.94*smoothstep(0.,.14,spin_t)*(1.-smoothstep(.85,1.,spin_t))
	if observing:turn_target=0.
	rudder_speed=lerpf(rudder_speed,turn_target,1.-exp(-dt*7.7))
	var mouse_limit:=.28 if diving else 3.0
	var mouse_step:=clampf(mouse_yaw_left*(1.-exp(-dt*10.5)),-mouse_limit*dt,mouse_limit*dt)
	mouse_yaw_left-=mouse_step
	yaw_speed=rudder_speed+mouse_step/dt
	if not corkscrew:heading+=yaw_speed*dt
	max_angle_step=maxf(max_angle_step,absf(yaw_speed*dt))
	var forward:=heading_vector()
	var nose_speed:=(12.7 if boost else 5.0)*(throttle if throttle>=0 else throttle*.49)
	var x_entry:=diving
	var x_exit:=pull_age>=0. and pull_age<pull_seconds
	var tangent_angle:=0.
	if x_entry:
		var fraction:=clampf(dive_time/dive_entry_seconds,0.,1.)
		tangent_angle=lerpf(dive_entry_angle,dive_peak_angle,plunge)-deg_to_rad(4.)*sin(PI*clampf(fraction/.35,0.,1.))
		tangent_angle+=deg_to_rad(1.6)*smoothstep(dive_entry_seconds,1.7,dive_time)
		# Tangential thrust starts a dive from hover. Gravity does the work on a fast entry.
		var gravity_pull:=9.8*sin(tangent_angle)+4.8*(1.-smoothstep(4.,11.,dive_airspeed))
		if dive_mode=="vertical":
			dive_airspeed+=dt*gravity_pull*(1.-smoothstep(21.8,24.8,dive_airspeed))
		else:
			var drive:=lerpf(22.,39.,smoothstep(.025,.34,dive_time))+9.8*maxf(0.,sin(tangent_angle))
			dive_airspeed=move_toward(dive_airspeed,28.5,dt*drive)
		nose_speed=dive_airspeed*cos(tangent_angle)
	elif x_exit:
		# Most curvature is needed near the ground. Ease both ends to join the two tangents.
		var t:=clampf(pull_age/pull_seconds,0.,1.)
		var early:=1.-pow(1.-t,pull_curvature)
		tangent_angle=lerpf(pull_entry_angle,0.,smoothstep(0.,1.,early))
		dive_airspeed=pull_entry_speed if dive_mode=="vertical" else move_toward(dive_airspeed,28.5,dt*32.)
		pull_speed=dive_airspeed
		nose_speed=dive_airspeed*cos(tangent_angle)
	elif cruise_after_pull>0.:
		nose_speed=maxf(nose_speed,pull_speed*smoothstep(0.,.82,cruise_after_pull))
	var spin_speed:=lerpf(minf(dash_entry_speed,LOOP_FORWARD_SPEED),LOOP_FORWARD_SPEED,smoothstep(0.,.13,spin_t))
	var desired:=forward*(spin_speed if dash_elapsed>=0. else nose_speed)
	if overdrive:
		var coil_speed:=lerpf(charge_speed,charge_speed*.94,smoothstep(0.,CHARGE_SECONDS,overdrive_age))
		var released:=overdrive_age-launch_at
		var surge:=1.-pow(1.-clampf(released/.14,0.,1.),2.4)
		var cruise_speed:=lerpf(SLING_SPEED,OVERDRIVE_SPEED,smoothstep(SLING_SECONDS,SLING_SECONDS+.42,released))
		var drive_speed:=lerpf(charge_speed*.94,cruise_speed,surge)
		desired=forward*(coil_speed if released<0. else drive_speed)
	if diving or x_exit:desired=forward*nose_speed
	desired=preload("res://highlands.gd").guide(body.position,desired,desired.length())
	var planar:=Vector3(flight_velocity.x,0,flight_velocity.z)
	var acceleration:=48. if dash_elapsed>=0. else 22.6 if throttle!=0 else 11.2
	if overdrive:acceleration=148. if overdrive_age>=launch_at and overdrive_age<launch_at+.20 else 68.
	if dive_mode!="vertical" and (diving or pull_age>=0. and pull_age<.4):acceleration=83.
	if observing:
		desired=Vector3.ZERO
		acceleration=maxf(acceleration,29.)
	if brake_mix>.1 and not overdrive:acceleration=maxf(acceleration,29.)
	if (x_entry or x_exit) and not observing:
		planar=desired
	else:
		var axis:=desired.normalized()*signf(throttle) if throttle<0. and desired.length_squared()>.01 else desired.normalized()
		if axis.length_squared()<.1:axis=forward
		var side:=Vector3(axis.z,0.,-axis.x)
		var longitudinal:=move_toward(planar.dot(axis),desired.dot(axis),acceleration*dt)
		var transverse:=planar.dot(side)
		var angle:=atan2(absf(transverse),maxf(1.,absf(longitudinal)))
		var air_drag:=lerpf(6.5,13.5,smoothstep(3.,24.,planar.length()))
		var lift:=absf(longitudinal*yaw_speed)*smoothstep(deg_to_rad(7.0),deg_to_rad(17.0),angle)
		var resistance:=air_drag*(1.-exp(-absf(transverse)/1.3))+lift+32.*smoothstep(deg_to_rad(17.),deg_to_rad(27.),angle)
		transverse=move_toward(transverse,0.,dt*resistance)
		planar=axis*longitudinal+side*transverse
	if corkscrew and not observing:planar=barrel_axis*BARREL_SPEED
	slip_angle=atan2(planar.dot(Vector3(forward.z,0.,-forward.x)),maxf(.01,planar.dot(forward))) if planar.length()>3. and throttle>=0. else 0.
	safe_hover=.72 if diving or x_exit else .80
	var y_target:=vertical*(5.15 if boost else 3.37)
	if absf(vertical)<.01:
		var forward_speed:=spin_speed if dash_elapsed>=0. else nose_speed
		y_target=clampf(forward_speed*sin(flight_elevation),-7.,7.)+.065*sin(clock*2.38)
	if x_entry or x_exit:
		y_target=-dive_airspeed*sin(tangent_angle)
		if x_exit and is_finite(floor_now):
			var t:=clampf(pull_age/pull_seconds,0.,1.)
			var horizon:=.10
			var predicted_floor:=flight_floor(body.position+planar*horizon)
			if is_finite(predicted_floor):
				var slope_rate:=clampf((predicted_floor-floor_now)/horizon,-9.0,10.0)
				var clearance_error:=SKIM_HEIGHT+roundout_drop(t,pull_curvature,6)-(body.position.y-floor_now)
				y_target+=smoothstep(.12,.70,t)*(slope_rate+clampf(clearance_error*9.0,-8.0,8.0))

	elif terrain_follow and not observing and is_finite(floor_now):
		follow_engaged=true
		var over_water:bool=water_path and is_finite(water_path.level_at(body.position))
		var base_room:=SKIM_HEIGHT if over_water or body.position.z< -75. else 1.15
		if vertical>0.:cruise_lift=minf(52.,cruise_lift+vertical*dt*(7.4 if boost else 5.8))
		if vertical<0.:
			cruise_lift=maxf(0.,cruise_lift+vertical*dt*(6.0 if boost else 4.6))
			lowering=true
		elif lowering:
			cruise_lift=clampf(body.position.y-orbit_offset.y-floor_now-base_room,0.,52.)
			lowering=false
		follow_target=base_room+cruise_lift
		var error:=follow_floor+follow_target-(body.position.y-orbit_offset.y)
		y_target=clampf(terrain_rate+error*7.0+maxf(vertical,0.)*(7.4 if boost else 5.8),-24.,26.)
	else:
		follow_engaged=false
	var turb_y:=pressure*(.24*2.6*cos(clock*2.6)+.04*4.8*cos(clock*4.8))
	if clearance<safe_hover+.55:turb_y=maxf(0.,turb_y)
	y_target+=turb_y*(.12 if follow_engaged else 1.)
	if observing:y_target=0.
	var recovery_accel:=96. if diving or pull_age>=0. else 48.
	y_target=maxf(y_target,minf(0.,terrain_rate)-sqrt(2.*recovery_accel*maxf(0.,clearance-safe_hover)))
	if clearance<safe_hover:y_target=maxf(y_target,(safe_hover-clearance)*7.)
	var mount_t:=clampf(mount_clock/MOUNT_SECONDS,0.,1.)
	if mount_from_floor and mount_t<.54:
		y_target=lerpf(0.,maxf(3.45,y_target),smoothstep(.15,.38,mount_t))
	var ceiling:=maxf(upper_limit,floor_now+55.)
	if body.position.y>ceiling:y_target=minf(y_target,(ceiling-body.position.y)*2.0)
	var vertical_speed:=y_target if x_entry or x_exit else move_toward(flight_velocity.y,y_target,dt*(110. if dive_mode!="vertical" and (diving or pull_age>=0.) else (70. if follow_engaged else 15.2)))
	if follow_engaged and terrain_follow and not diving and not x_exit and not observing and mount_t>.85:
		# Integrate the actual upcoming terrain triangle, including a downward break at the river lip.
		var next_floor:=flight_floor(body.position+planar*dt)
		if is_finite(next_floor) and is_finite(floor_now):
			var grade_rate:=(next_floor-floor_now)/dt
			var capacity:=23. if grade_rate<0. else 25.
			if absf(grade_rate)>capacity and planar.length_squared()>1.:
				planar*=capacity/absf(grade_rate)
				next_floor=flight_floor(body.position+planar*dt)
			var lead_room:=clampf(follow_floor-floor_now,0.,.08)
			var course:=planar.normalized() if planar.length_squared()>.04 else forward
			var nose_floor:=flight_floor(body.position+course*(1.34+minf(.16,planar.length()*.017)))
			if is_finite(nose_floor):
				# Clear the physical forward capsule on steep crests even while the rider is still over the lower triangle.
				lead_room=maxf(lead_room,clampf(nose_floor-next_floor-follow_target-.67,0.,2.8))
			var correction:=(follow_target+lead_room-clearance+orbit_offset.y)*(1.-exp(-dt*10.))/dt
			var climb_input:=maxf(vertical,0.)*(7.4 if boost else 5.8)
			vertical_speed=clampf((next_floor-floor_now)/dt+correction+climb_input,-24.,26.)
	if vertical<0. and follow_engaged and not diving and not x_exit:
		vertical_speed=maxf(vertical_speed,-6.8 if boost else -4.9)
	flight_velocity=Vector3(planar.x,vertical_speed,planar.z)
	if mount_t>=.82 and (not follow_engaged or diving or x_exit):
		flight_velocity.y=maxf(flight_velocity.y,minf(0.,terrain_rate)+minf(6.,(safe_hover-clearance)/maxf(dt,.001)))
	if diving and dash_elapsed>=0. and flight_velocity.length_squared()>1.:
		wind_fx.star_direction=flight_velocity.normalized()
	var grove=body.get_parent().precinct_wind
	if grove and mount_t>.82:
		var dodge:Vector3=grove.bamboo_pressure(body.position+Vector3.UP*.8+planar*.16,.93)
		flight_velocity+=dodge*3.1
	var next_orbit:=barrel_offset(spin_t,forward,flight_velocity*dt,dt) if dash_elapsed>=0. else Vector3.ZERO
	if corkscrew:
		var spine:=body.position-orbit_offset+flight_velocity*dt
		var reach:=roll_reach(barrel_turn)
		barrel_scale=lerpf(barrel_scale,minf(barrel_scale,arc_room(spine,barrel_axis,reach)),1.-exp(-4.6*dt))
		next_orbit=reach*barrel_scale
		var terrain:=flight_floor(spine+next_orbit)
		if is_finite(terrain):next_orbit.y=maxf(next_orbit.y,terrain+.90-spine.y)
		orbit_radius=BARREL_RADIUS*barrel_scale
		var speed_turn:=TAU*6.*barrel_u*(1.-barrel_u)/BARREL_SECONDS
		loop_tangent=flight_velocity+orbit_radius*speed_turn*(barrel_axis.cross(Vector3.UP)*barrel_side*cos(barrel_turn)+Vector3.UP*sin(barrel_turn))
	var orbit_delta:=next_orbit-orbit_offset
	var sweep:=KinematicCollision3D.new()
	if orbit_delta.length_squared()>.0000001 and body.test_move(body.global_transform,orbit_delta,sweep):
		orbit_delta=sweep.get_travel()
	body.velocity=flight_velocity+orbit_delta/maxf(dt,.0001)
	var before:=body.position
	body.move_and_slide()
	orbit_offset=(orbit_offset+(body.position-before-flight_velocity*dt)) if body.get_slide_collision_count()>0 else next_orbit
	orbit_offset=orbit_offset.limit_length(6.) if dash_elapsed>=0. or corkscrew else Vector3.ZERO
	if dash_elapsed<0. and not corkscrew:orbit_radius=0.
	for index in body.get_slide_collision_count():
		var normal:=body.get_slide_collision(index).get_normal()
		if overdrive and normal.y<.55 and flight_velocity.dot(normal)<-2.:end_overdrive()
		if flight_velocity.dot(normal)<0:flight_velocity=flight_velocity.slide(normal)
	if mount_t>=.82:
		var under:=flight_floor(body.global_position)
		var safety_floor:=.96 if dash_elapsed>=0. else .68
		if is_finite(under) and body.position.y<under+safety_floor:
			body.position.y=under+safety_floor
			flight_velocity.y=maxf(0.,flight_velocity.y)
	var last_speed:=current_speed
	current_speed=Vector2(flight_velocity.x,flight_velocity.z).length()
	var side_accel:=planar.cross(forward).y
	var bank_target:=clampf(-yaw_speed*(.13+.17*clampf(current_speed/10.,0,1))-.015*side_accel,-.64,.64)
	if diving:
		if dive_mode=="vertical":
			bank_target=-dive_side*deg_to_rad(24.)*sin(PI*clampf(dive_time/dive_entry_seconds,0.,1.))
		else:bank_target=lerpf(bank_target,-dive_side*deg_to_rad(64.),smoothstep(.015,.22,dive_time))
	roll=lerpf(roll,bank_target,1.-exp(-dt*(12. if diving else 6.5)))
	var flight_angle:=-atan2(flight_velocity.y,maxf(1.6,current_speed))
	var ordinary:=-atan2(flight_velocity.y,8.5+current_speed*.45)*.62+.055*clampf(current_speed/10.,0,1)
	if x_entry or x_exit:
		pitch=lerpf(pitch,tangent_angle+.0045*plunge*sin(clock*31.),1.-exp(-dt*48.))
	else:pitch=lerpf(pitch,flight_angle if diving or pull_age>=0. and pull_age<.45 and dive_mode!="vertical" else ordinary,1.-exp(-dt*(14. if diving or pull_age>=0. else 5.)))
	bank_peak=maxf(bank_peak,absf(roll))
	if dash_elapsed<0. and not corkscrew:
		loop_tangent=flight_velocity
		loop_side_g=lerpf(loop_side_g,0.,1.-exp(-dt*9.))
	var spin_angle:=dash_sign*TAU*loop_phase(spin_t) if dash_elapsed>=0. else 0.
	if corkscrew:spin_angle=barrel_side*barrel_turn
	var spin_step:=angle_difference(roll_phase,spin_angle)
	roll_phase=spin_angle
	rider_roll_lag=lerpf(rider_roll_lag,clampf(spin_step/maxf(dt,.0001)*.062,-.68,.68),1.-exp(-dt*22.))
	physics_cloth.roll_lag=rider_roll_lag
	physics_cloth.charge_pose=charge_pose
	physics_cloth.sling_recoil=sling_recoil
	physics_cloth.sling_release=sling_release
	var nose:=(forward*cos(pitch)-Vector3.UP*sin(pitch)).normalized()
	if dash_elapsed>=0. and loop_tangent.length_squared()>1.:
		var influence:=smoothstep(0.,.09,spin_t)*(1.-smoothstep(.91,1.,spin_t))
		nose=nose.slerp(loop_tangent.normalized(),influence)
	if corkscrew:nose=nose.slerp(loop_tangent.normalized(),.82)
	var axis_right:=forward.cross(Vector3.UP)
	var frame_up:=axis_right.cross(nose).normalized()
	var level:=Basis.looking_at(nose,frame_up,true)
	var banked:=level.get_rotation_quaternion()*Quaternion(Vector3.BACK,roll+deg_to_rad(17.)*loop_side_g)
	var attitude:=banked*Quaternion(Vector3.BACK,spin_angle)
	flight_orientation=flight_orientation.slerp(attitude.normalized(),1.-exp(-dt*11.)).normalized()
	actor.basis=Basis(flight_orientation)
	var swivel:=Basis(banked)
	actor.position=swivel*SEAT_PIVOT-actor.basis*SEAT_PIVOT-actor.basis.y*.034*smoothstep(.2,.82,mount_t)
	burst_speed=maxf(burst_speed,current_speed) if dash_elapsed>=0. else burst_speed
	mount_mix=smoothstep(.065,.80,mount_t)
	var arrive:=1.-mount_mix
	broom.visible=mount_t>.055
	broom.position=actor.position+actor.basis.y*.034*mount_mix+swivel*Vector3(.65*arrive,-.31*arrive+.14*sin(PI*mount_mix),-.66*arrive)
	var lead:=Vector2(clampf((bank_target-roll)*2.2,-.22,.22),clampf((-atan2(flight_velocity.y,8.5)*.68-pitch)*1.5,-.17,.17))
	lead.x+=pressure*.039*sin(clock*8.1)
	if x_entry or x_exit:lead.y=clampf((tangent_angle-pitch)*.13,-.025,.025)
	lead.y+=pressure*.033*sin(clock*6.4-.7)-brake_mix*.415
	if diving and not x_entry and dive_time<.20:lead.y-=.11*sin(PI*dive_time/.20)
	lead.y=clampf(lead.y+deg_to_rad(7.5)*charge_pose-deg_to_rad(3.2)*sling_recoil,-.482,.30)
	broom_lead=broom_lead.lerp(lead,1.-exp(-dt*19.))
	var rig_basis:=actor.basis.orthonormalized()
	broom.basis=rig_basis*Basis(Vector3.UP,clampf(yaw_speed*.065,-.11,.11)*mount_mix)*Basis(Vector3.BACK,broom_lead.x*mount_mix)*Basis(Vector3.RIGHT,broom_lead.y*mount_mix)
	broom.position+=(rig_basis*SEAT_PIVOT-broom.basis*SEAT_PIVOT)*mount_mix
	broom.rotate_object_local(Vector3.UP,-.48*arrive)
	broom.rotate_object_local(Vector3.RIGHT,.24*arrive)
	var local_tail:=actor.basis.inverse()*planar
	broom.rotate_object_local(Vector3.BACK,-clampf(local_tail.x*.011,-.034,.034))
	broom.scale=Vector3.ONE*lerpf(.38,1.,smoothstep(.055,.40,mount_t))
	# Leave the pilot free to rotate about the saddle after the bristles have taken the turn.
	var load:=clampf((current_speed-last_speed)/(dt*21.),-1.,1.)
	var lag_target:=Vector3(-.065*load-.048*brake_mix,clampf(slip_angle*.27,-.083,.083),clampf(slip_angle*.46-rider_roll_lag*.15-loop_side_g*.075,-.16,.16))*mount_mix
	rider_rate+=((lag_target-rider_offset)*112.-rider_rate*18.)*dt
	rider_offset+=rider_rate*dt
	var old_seat:=actor.transform*SEAT_PIVOT
	actor.basis=actor.basis*Basis.from_euler(rider_offset)
	actor.position+=old_seat-actor.transform*SEAT_PIVOT
	if mount_t>=.82:
		var relative:=broom.transform.affine_inverse()*(actor.transform*SEAT_PIVOT)-SEAT_PIVOT
		var safe:=relative.clamp(Vector3(-.023,-.029,-.026),Vector3(.023,.029,.026))
		actor.position+=broom.basis*(safe-relative)
	sync_broom_collision(mount_t>=.82)
	physics_cloth.grip_mix=smoothstep(.40,.86,mount_t)
	var old_dive:float=physics_cloth.diving_weight
	physics_cloth.diving_weight=lerpf(old_dive,maxf(charge_pose,maxf(plunge,pressure)),1.-exp(-dt*10.))
	physics_cloth.braking=brake_mix
	physics_cloth.trim_pressure=pressure
	physics_cloth.head_steer=clampf(yaw_speed*.17,-.29,.29)
	physics_cloth.hat_release=lerpf(physics_cloth.hat_release,clampf((old_dive-physics_cloth.diving_weight)/dt,-.8,1.),1.-exp(-dt*8.))
	physics_cloth.cloth_air=0.
	physics_cloth.wind=clampf(.26+current_speed/16.,.23,1.05)
	physics_cloth.bank=roll+loop_side_g*.33
	physics_cloth.nod=pitch
	physics_cloth.clock=clock
	physics_cloth.set_flight_sample(dt,clampf((current_speed-last_speed)/(dt*21.),-1.,1.),clampf(current_speed/12.7,0.,1.),roll,pitch,true)
	if dash_elapsed>=0.:
		var exit_axis:=body.position-orbit_offset+forward*(LOOP_FORWARD_SPEED*(SPIN_SECONDS-dash_elapsed))
		var landing_ground:=flight_floor(exit_axis)
		if follow_engaged and is_finite(landing_ground):exit_axis.y=landing_ground+follow_target
		wind_fx.loop_trace.sample_bristles(broom.to_global(Vector3(0.,.60,-1.36)),exit_axis+Vector3.UP*.86,forward,spin_t,loop_scale,dash_sign)
	if corkscrew:
		wind_fx.loop_trace.sample_bristles(broom.to_global(Vector3(0.,.60,-1.36)),Vector3.INF,barrel_axis,barrel_u,0.,barrel_side)
	wind_fx.update(dt,body.global_position,planar.normalized() if planar.length()>2. else forward,flight_velocity,clearance,true,roll,water_path!=null and is_finite(water_path.level_at(body.position)))

func fall_speed(current:float,dt:float) -> float:
	# Constant gravity to 20 m/s, then smoothly approach terminal speed.
	var down:=-current
	var linear_time:=clampf((20.-down)/FALL_GRAVITY,0.,dt)
	down+=FALL_GRAVITY*linear_time
	if linear_time<dt:
		down=TERMINAL_SPEED-(TERMINAL_SPEED-down)*exp(-FALL_GRAVITY*(dt-linear_time)/(TERMINAL_SPEED-20.))
	return -minf(down,TERMINAL_SPEED)

func ground_begin(dt: float) -> void:
	clock+=dt
	actor.position=actor.position.lerp(Vector3.ZERO,1.-exp(-dt*22.))
	jump_buffer=maxf(0,jump_buffer-dt)
	if body.is_on_floor():coyote=.096
	else:coyote=maxf(0,coyote-dt)
	if (jump_phase=="" or jump_phase=="recover" and jump_draw_time>.10) and jump_buffer>0 and coyote>0:
		jump_phase="gather"
		physics_cloth.jump_lead=1. if launch_count%2==0 else -1.
		jump_draw_time=0.0
		jump_buffer=0
		coyote=0
	if not body.is_on_floor() and body.velocity.y < -8.2 and jump_phase in ["","air"]:
		dismounting=true;contact_pose=0.;drop_pose=.38;fall_entry=.18
		jump_phase="drop";jump_draw_time=.18
	if jump_phase=="gather":
		if jump_draw_time+dt*.5>=JUMP_GATHER:
			jump_phase="air"
			jump_draw_time=0.
			launch_count+=1
			jump_origin=body.position.y
			wind_fx.sound_contact("jump")
			body.velocity.y=7.1
			body.floor_snap_length=0.
		else:
			body.velocity.y=-.35 if body.is_on_floor() else body.velocity.y-dt*18.9
	elif jump_phase=="drop":
		drop_frames+=1
		body.velocity.y=fall_speed(body.velocity.y,dt)
		impact_speed=maxf(0.,-body.velocity.y)
		fall_entry+=dt
	elif jump_phase=="air":
		var gravity:=19.8 if body.velocity.y>0. else 22.1
		body.velocity.y-=dt*gravity
	else:
		body.velocity.y=-.35 if body.is_on_floor() else body.velocity.y-dt*18.9
	physics_cloth.jump_apex=(1.-smoothstep(.4,2.6,absf(body.velocity.y))) if jump_phase=="air" else 0.
	var falling:=jump_phase=="drop"
	var fall_target:=smoothstep(.055,.35,fall_entry) if falling else 0.
	physics_cloth.freefall=lerpf(physics_cloth.freefall,fall_target,1.-exp(-dt*(19. if falling else 27.)))
	fall_wind=lerpf(fall_wind,smoothstep(4.,22.,impact_speed) if falling else 0.,1.-exp(-dt*9.))
	wind_fx.drop_wind=fall_wind
	physics_cloth.landing_compression=0.
	physics_cloth.jump_time=jump_draw_time
	physics_cloth.jump_stage=jump_phase
	physics_cloth.jump_v=body.velocity.y
	var airborne:=jump_phase in ["air","drop"]
	physics_cloth.wind=move_toward(physics_cloth.wind,clampf(absf(body.velocity.y)*.11,.14,.76) if airborne else 0.,dt*6.)
	physics_cloth.cloth_air=lerpf(physics_cloth.cloth_air,clampf(-body.velocity.y*.09,-.55,.93) if airborne else 0.,1.-exp(-dt*8.))
	physics_cloth.diving_weight=move_toward(physics_cloth.diving_weight,0.,dt*8.)
	physics_cloth.grip_mix=0.
	physics_cloth.hat_release=move_toward(physics_cloth.hat_release,0.,dt*5.)
	physics_cloth.set_flight_sample(dt,0,0,0,0,false)
	physics_cloth.bank=move_toward(physics_cloth.bank,0,dt*3.0)
	physics_cloth.nod=move_toward(physics_cloth.nod,0,dt*3.0)
	actor.rotation.x=lerp_angle(actor.rotation.x,0.,1.-exp(-dt*9.))
	actor.rotation.z=lerp_angle(actor.rotation.z,0.,1.-exp(-dt*9.))
	current_speed=move_toward(current_speed,0.,dt*15.)
	physics_cloth.clock=clock
	wind_fx.update(dt,body.global_position,Vector3(sin(actor.rotation.y),0,cos(actor.rotation.y)),Vector3.ZERO,0,false,0)

func ground_end(dt: float) -> float:
	jump_draw_time+=dt
	if jump_phase=="gather":return (3./39.)*smoothstep(0.,JUMP_GATHER,jump_draw_time)
	if jump_phase=="drop":
		if body.is_on_floor():
			contact_pose=drop_pose
			jump_phase="recover"
			jump_draw_time=0.
			drop_landings+=1
			# Absorb excess horizontal momentum cleanly on high-altitude touchdown (reduces forward slide/inertia).
			body.velocity.x*=.24
			body.velocity.z*=.24
			var water_level:float=water_path.level_at(body.position) if water_path else -INF
			wind_fx.sound_contact("land",body.position.y>water_level+.12 and impact_speed>7.)
			body.floor_snap_length=.44
			return contact_pose
		drop_pose=.61*smoothstep(0.,.37,jump_draw_time)+.065*smoothstep(4.2,11.,-body.velocity.y)
		return drop_pose
	if jump_phase=="air":
		peak_jump=maxf(peak_jump,body.position.y-jump_origin)
		if body.is_on_floor() and jump_draw_time>.095:
			jump_phase="recover"
			jump_draw_time=0.0
			touch_count+=1
			wind_fx.sound_contact("land")
			body.floor_snap_length=.44
			return 30./39.
		# The clip clock advances through the apex even while vertical speed crosses zero.
		return lerpf(3./39.,30./39.,clampf(jump_draw_time/.735,0.,1.))
	if jump_phase=="recover":
		var walking:=Vector2(body.velocity.x,body.velocity.z).length()>.18
		if dismounting:
			var duration:=.22 if walking else .25
			var compression:=smoothstep(0.,.075,jump_draw_time)*(1.-smoothstep(.08,duration,jump_draw_time))
			physics_cloth.landing_compression=compression*smoothstep(3.,24.,impact_speed)*.68
			drop_pose=lerpf(contact_pose,.82,smoothstep(0.,.080,jump_draw_time))+.18*smoothstep(.080,duration,jump_draw_time)
			if jump_draw_time<duration:return drop_pose
		elif jump_draw_time<.16:return lerpf(30./39.,1.,smoothstep(0.,.16,jump_draw_time))
		jump_phase=""
		dismounting=false
	return -1.0
