extends RefCounted
signal plant_sound(point:Vector3)

# Anatomical targets use character space (+Z forward). Bone rest axes come from the imported rig.
var rig:Skeleton3D
var basis_rest:Array[Quaternion]=[]
var bind:Array[Transform3D]=[]
var joints:Dictionary={}
var face:ShaderMaterial
var garment:ShaderMaterial
var paint:Array[ShaderMaterial]=[]
var brush:Node3D
var attachment:BoneAttachment3D
var floor_owner
var planted:Array[Vector3]=[]
var lifted:=-1
var next_foot:=0
var swing_time:=0.
var swing_duration:=.38
var pelvis_y:=0.
var pelvis_x:=0.
var gait_speed:=0.
var foot_angles:=[0.,0.]
var shoes:Array=[]
var slope_pitch:=[0.,0.]
var last_root:=Vector3.ZERO
var from:Vector3
var into:Vector3
var stride_time:=0.
var brush_tip:=Vector3.ZERO
var grip_r:=Vector3.ZERO
var grip_l:=Vector3.ZERO
var foot_world:Array[Vector3]=[]
var ends:Array[Vector3]=[]
var time:=0.
var sweep_weight:=0.
var walk_weight:=0.
var gaze:=Vector2.ZERO
var blink_wait:=3.8
var blink_age:=-1.
var blink_amount:=0.
var half_blink_delay:=-1.
var blink_strength:=1.
var eyes:=Vector2.ZERO
var smile:=0.
var expression:=preload("res://expression_cue.gd").new()
var rng:=RandomNumberGenerator.new()
var shaft_pose:=Transform3D.IDENTITY
var carry_azimuth:=.14
var applied_style:=-1
const SIDES=["L","R"]
const CLOTH=preload("res://reimu_character.gdshader")
const WEAVE=preload("res://assets/cloth-weave.png")

func setup(npc,model:Node3D) -> void:
	floor_owner=npc
	rng.seed=839013
	rig=model.find_children("*","Skeleton3D",true,false)[0]
	for i in rig.get_bone_count():
		joints[String(rig.get_bone_name(i)).replace("_",".")]=i
		bind.append(rig.get_bone_global_rest(i))
		basis_rest.append(bind[i].basis.get_rotation_quaternion())
	for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		node.custom_aabb=AABB(Vector3(-.90,-.24,-.80),Vector3(1.80,2.15,1.70))
		for i in node.mesh.get_surface_count():
			var original:=node.mesh.surface_get_material(i) as StandardMaterial3D
			var material:=ShaderMaterial.new()
			material.shader=CLOTH
			material.set_shader_parameter("colour_atlas",preload("res://assets/reimu_Reimu-paint.png"))
			material.set_shader_parameter("use_local_shelter",true)
			material.set_shader_parameter("relief_strength",0.)
			var kind:=original.resource_name.to_lower()
			if "skin" in kind:
				face=material
				for flag in ["portrait","head_complexion","miko_grip"]:material.set_shader_parameter(flag,true)
				material.set_shader_parameter("face_light",1.)
				material.set_shader_parameter("local_lids",preload("res://assets/Reimu-lids.png"))
				material.set_shader_parameter("iris_paint",preload("res://assets/Reimu-iris.png"))
				material.set_shader_parameter("brow_paint",preload("res://assets/Reimu-brow.png"))
				material.set_shader_parameter("mouth_sheet",preload("res://assets/Reimu-mouth.png"))
			elif "hair" in kind:
				material.set_shader_parameter("relief",preload("res://assets/reimu_Reimu-normal.png"))
				material.set_shader_parameter("relief_strength",.16)
				material.set_shader_parameter("miko_locks",true)
				material.set_shader_parameter("hair_fiber",true)
				material.set_shader_parameter("hair_tint",Vector3(1.01,.96,.92))
				material.set_shader_parameter("hair_spec_tint",Vector3(.018,.015,.012))
			else:
				garment=material
				material.set_shader_parameter("relief",preload("res://assets/reimu_Reimu-normal.png"))
				material.set_shader_parameter("relief_strength",.34)
				material.set_shader_parameter("miko_locks",true)
				material.set_shader_parameter("miko_cloth",true)
				material.set_shader_parameter("fabric_kind",1)
				material.set_shader_parameter("weave",WEAVE)
			node.set_surface_override_material(i,material)
			paint.append(material)
	attachment=BoneAttachment3D.new()
	attachment.name="RightHandBroomSocket"
	rig.add_child(attachment)
	attachment.bone_name=rig.get_bone_name(joints["Hand.R"])
	brush=preload("res://assets/reimu-broom.glb").instantiate()
	brush.name="ReimuBroom";attachment.add_child(brush)

func bone_position(n:String) -> Vector3:
	return rig.get_bone_global_pose(joints[n]).origin

func global_rotation(i:int,q:Quaternion) -> void:
	var parent:=rig.get_bone_parent(i)
	var relative:=rig.get_bone_global_pose(parent).basis.get_rotation_quaternion().inverse()*q if parent>=0 else q
	rig.set_bone_pose_rotation(i,relative.normalized())

func offset(n:String,angles:Vector3) -> void:
	var i:int=joints[n]
	var r_quat:=basis_rest[i]
	var rest:=rig.get_bone_rest(i).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(i,(rest*r_quat.inverse()*Quaternion.from_euler(angles)*r_quat).normalized())

func aim(n:String,child:String,direction:Vector3) -> void:
	var i:int=joints[n]
	var j:int=joints[child]
	var parent:=rig.get_bone_parent(i)
	var inherited:=rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()*basis_rest[parent].inverse()
	var original:=inherited*(bind[j].origin-bind[i].origin).normalized()
	global_rotation(i,Quaternion(original,direction.normalized())*inherited*basis_rest[i])

func aim_aligned(n:String,child:String,direction:Vector3,front_hint:Vector3) -> void:
	# Twist-free leg aim: aligns bone vector to direction AND locks front axis strictly to front_hint,
	# eliminating quaternion swing-twist axial roll (prevents duck-foot splay & twisted knees/ankles!).
	var i:int=joints[n]
	var j:int=joints[child]
	var dir:=direction.normalized()
	var rest_dir:=(bind[j].origin-bind[i].origin).normalized()
	var q_swing:=Quaternion(rest_dir,dir)
	var cur_fwd:=(q_swing*Vector3(0.,0.,1.)).slide(dir)
	var tgt_fwd:=front_hint.slide(dir)
	var q_twist:=Quaternion.IDENTITY
	if cur_fwd.length_squared()>.0001 and tgt_fwd.length_squared()>.0001:
		q_twist=Quaternion(cur_fwd.normalized(),tgt_fwd.normalized())
	global_rotation(i,(q_twist*q_swing*basis_rest[i]).normalized())

func solve(top:String,middle:String,end:String,target:Vector3,pole:Vector3) -> void:
	var a:=bone_position(top)
	var line:=target-a
	var axis:=line.normalized()
	var len1:=bind[joints[top]].origin.distance_to(bind[joints[middle]].origin)
	var len2:=bind[joints[middle]].origin.distance_to(bind[joints[end]].origin)
	var is_leg:=top.begins_with("Thigh.")
	var limit:float=(len1+len2)*.995 if is_leg else len1+len2-.00001
	var reach:=clampf(line.length(),absf(len1-len2)+.00001,limit)
	var advance:=(reach*reach+len1*len1-len2*len2)/(2.*reach)
	var plane:=(pole-axis*pole.dot(axis)).normalized()
	var bend:=axis*advance+plane*sqrt(maxf(0.,len1*len1-advance*advance))
	if is_leg:
		var front_hint:=Vector3(pole.x,0.,maxf(.25,pole.z)).normalized()
		aim_aligned(top,middle,bend,front_hint)
		aim_aligned(middle,end,a+axis*reach-bone_position(middle),front_hint)
	else:
		aim(top,middle,bend)
		aim(middle,end,a+axis*reach-bone_position(middle))

func floor_point(point:Vector3) -> Vector3:
	point.y=floor_owner.floor_at(point)
	if point.z< -8.86 and point.z> -11.43 and absf(point.x)<2.2:
		# Probe the support under the toe and heel, including the next nosing.
		var tangent:=rig.global_basis.z.normalized()
		point.y=maxf(point.y,maxf(floor_owner.floor_at(point+tangent*.127),floor_owner.floor_at(point-tangent*.062)))
	return point

func reset_feet(desired:Array[Vector3]) -> void:
	planted.assign(desired)
	foot_world.assign(desired)
	lifted=-1
	next_foot=0
	swing_time=0.
	from=desired[0]
	into=from
	foot_angles=[0.,0.]

func stride_endpoint(point:Vector3,stairs:bool=false) -> Vector3:
	var end:=floor_point(point)
	# Full rear-to-front swing spans ~2x single step (~1.06 m on flat ground for a 0.53 m youthful stride).
	var max_span:=.72 if stairs else 1.24
	if from.distance_squared_to(end)<=max_span*max_span:return end
	# Include riser height in the stride budget. A sloped projection alone can cross a nosing.
	var low:=0.
	var high:=1.
	for i in 8:
		var u:=(low+high)*.5
		if from.distance_squared_to(floor_point(from.lerp(end,u)))<=max_span*max_span:low=u
		else:high=u
	return floor_point(from.lerp(end,low))

func landing(desired:Vector3,foot:int,travel:Vector3,remaining:float,stairs:bool) -> Vector3:
	# Predict the planted shoe in the future hip frame, without moving the supporting foot.
	var forward:=rig.global_basis.z
	var speed:=travel.length()
	var future:=rig.global_position+travel*remaining
	var yaw:float=clampf(floor_owner.turn_speed*remaining,-.68,.68)
	var track:=rig.global_basis.rotated(Vector3.UP,yaw)
	var lead:=minf(.195,speed*swing_duration*(.42 if stairs else .50))
	var side:=.076 if foot==0 else -.076
	var heading:=maxf(.0,forward.dot(travel.normalized()))
	var point:=future+track.x*side+track.z*(lead*heading-.006)
	if speed<.01 and absf(yaw)<.01:point=desired
	return stride_endpoint(point,stairs)

func begin_step(desired:Array[Vector3],travel:Vector3,stairs:bool,excess:float) -> void:
	lifted=next_foot
	next_foot=1-lifted
	swing_time=minf(excess,.05)
	from=planted[lifted]
	var turning:=smoothstep(.38,2.7,absf(floor_owner.turn_speed))
	var duration:=clampf(.395/maxf(.96,gait_speed),.285,.39)
	swing_duration=.29 if stairs else lerpf(duration,.226,turning)
	if travel.length()<.12 and not stairs:swing_duration=.225
	into=landing(desired[lifted],lifted,travel,swing_duration-swing_time,stairs)

func plant_feet(dt:float,travel:Vector3) -> void:
	var desired:Array[Vector3]=[]
	for s in [1.,-1.]:
		desired.append(floor_point(rig.to_global(Vector3(s*.076,0.,-.006))))
	var root_pos:=rig.global_position
	var warped:=root_pos.distance_squared_to(last_root)>.78*.78
	if planted.is_empty() or warped or planted[0].distance_to(desired[0])>.76 or planted[1].distance_to(desired[1])>.76:
		reset_feet(desired)
		pelvis_y=0.
		pelvis_x=0.
		gait_speed=0.
		if warped:rig.reset_physics_interpolation()
	last_root=root_pos
	var speed:=travel.length()
	gait_speed=lerpf(gait_speed,speed,1.-exp(-dt*13.))
	var walking:=speed>.09
	var stairs:bool=floor_owner.on_stairs()
	if lifted<0:
		var left:=planted[0].distance_to(desired[0])
		var right:=planted[1].distance_to(desired[1])
		if maxf(left,right)>.028:
			next_foot=0 if left>right else 1
		if walking or maxf(left,right)>.028:
			begin_step(desired,travel,stairs,0.)
	if lifted>=0:
		swing_time+=dt
		var u:=clampf(swing_time/swing_duration,0.,1.)
		if u<.88:
			var forecast:=landing(desired[lifted],lifted,travel,swing_duration*(1.-u),stairs)
			var gain:=1.-exp(-dt*20.*(1.-smoothstep(.50,.88,u)))
			into=stride_endpoint(into.lerp(forecast,gain),stairs)
		var t:=smoothstep(0.,1.,u)
		var toe:=from.lerp(into,t)
		var reach:=smoothstep(.035,.52,from.distance_to(into))
		var clearance:=.092 if stairs else .014+.047*reach
		var arch:=sin(PI*u)
		toe.y=maxf(toe.y,floor_point(toe).y)+arch*arch*clearance
		planted[lifted]=toe
		var target_pitch:=deg_to_rad(5.6-9.6*smoothstep(.10,.90,u))*walk_weight
		var stance_pitch:=deg_to_rad(-4.*(1.-smoothstep(0.,.32,u))+5.6*smoothstep(.54,1.,u))*walk_weight
		var follow:=1.-exp(-dt*30.)
		foot_angles[lifted]=lerpf(foot_angles[lifted],target_pitch,follow)
		foot_angles[1-lifted]=lerpf(foot_angles[1-lifted],stance_pitch,follow)
		if u>=1.:
			planted[lifted]=into
			if walking:plant_sound.emit(into)
			lifted=-1
			if walking:begin_step(desired,travel,stairs,swing_time-swing_duration)
	else:
		for i in 2:foot_angles[i]=lerpf(foot_angles[i],0.,1.-exp(-dt*18.))
	foot_world=planted.duplicate()

func sole_basis(i:int,pitch:float) -> Quaternion:
	# Keep shoes dead-level (zero ankle roll/sprain) and cleanly straight-ahead (zero duck-foot splay!).
	var side:String=SIDES[i]
	var foot:int=joints["Foot."+side]
	var toe:Vector3=bind[joints["Toe."+side]].origin-bind[foot].origin
	var yaw:=atan2(toe.x,toe.z)
	var target:=.012 if i==0 else -.012
	var safe_pitch:=clampf(pitch,deg_to_rad(-6.0),deg_to_rad(7.2))
	return (Quaternion(Vector3.UP,target)*Quaternion(Vector3.RIGHT,safe_pitch)*Quaternion(Vector3.UP,-yaw)*basis_rest[foot]).normalized()

func move_legs(dt:float,travel:Vector3,cycle:float) -> void:
	plant_feet(dt,travel)
	var stride_phase:=clampf(swing_time/swing_duration,0.,1.) if lifted>=0 else 0.
	# Continuous weight transfer, with zero vertical velocity at double support.
	var rise:=sin(PI*stride_phase)
	var drop:=(-.026+.021*rise*rise)*walk_weight-.003*sweep_weight
	var shift:=.014*rise*(1. if lifted==1 else -1.)*walk_weight
	pelvis_x=lerpf(pelvis_x,shift,1.-exp(-dt*19.))
	var sway:=pelvis_x
	var ankles:Array[Vector3]=[]
	for i in 2:
		var side:String=SIDES[i]
		var rest_height:=bind[joints["Foot."+side]].origin.y
		var pivot:=Vector3(0.,0.,.105 if foot_angles[i]>0. else -.050)
		var ankle:=rig.to_local(planted[i])+pivot-Basis(Vector3.RIGHT,foot_angles[i])*(pivot-Vector3.UP*rest_height)
		ankles.append(ankle)
		var hip:=bind[joints["Thigh."+side]].origin
		var dxz:=Vector2(ankle.x-hip.x-sway,ankle.z-hip.z).length()
		var length:=bind[joints["Shin."+side]].origin.distance_to(hip)+bind[joints["Foot."+side]].origin.distance_to(bind[joints["Shin."+side]].origin)
		var support:=sqrt(maxf(.01,pow(.995*length,2)-dxz*dxz))
		drop=minf(drop,ankle.y+support-hip.y-.002)
	# Allow natural -0.072 m geometric drop at wide 0.54 m double-support stride (old -0.035 clipped stride length!).
	drop=clampf(drop,-.072,.024)
	# The IK reach cap still wins over the filter when lowering on a step.
	pelvis_y=lerpf(pelvis_y,drop,1.-exp(-dt*16.))
	drop=minf(drop+.004,pelvis_y)
	var hips:int=joints["Hips"]
	rig.set_bone_pose_position(hips,rig.get_bone_rest(hips).origin+Vector3(sway+.007*sin(cycle)*sweep_weight,drop,0.))
	offset("Hips",Vector3(-.004*walk_weight+.010*cos(2.*stride_time)*walk_weight,.018*sin(cycle)*sweep_weight+.026*sin(stride_time)*walk_weight,.011*sin(stride_time)*walk_weight))
	for i in 2:
		var side:String=SIDES[i]
		# Straight-ahead parallel knee poles (no outward duck-foot / bow-legged splay!).
		solve("Thigh."+side,"Shin."+side,"Foot."+side,ankles[i],Vector3(0.,-.02,1.))
		global_rotation(joints["Foot."+side],sole_basis(i,foot_angles[i]))
		offset("Toe."+side,Vector3(-.60*maxf(0.,foot_angles[i]),0.,0.))
	if shoes.is_empty():
		for i in 2:
			var shoe:=preload("res://sole_contact.gd").new()
			shoe.setup(rig,joints["Foot."+SIDES[i]],joints["Toe."+SIDES[i]],true,i)
			shoes.append(shoe)
	# Evaluate the skinned sole against its planted plane. Solve rotations only.
	# If the leg is extended, shorten the horizontal contact arc, keeping heel height.
	for i in 2:
		var side:String=SIDES[i]
		var shoe=shoes[i]
		var level:float=planted[i].y
		var porch:=planted[i].z< -8.86 and planted[i].z> -11.43 and absf(planted[i].x)<2.2
		# Never reuse cached horizontal targets as physical tread heights.
		for layer in shoe.patches:layer.clear()
		for attempt in (4 if porch else 1):
			var gap:float
			if porch:
				gap=minf(shoe.measure(rig,floor_owner.floor_at),rig.to_global(rig.get_bone_global_pose(shoe.foot).origin).y-level-bind[shoe.foot].origin.y)
				if attempt>0 and gap>=0.:break
			else:
				gap=shoe.measure(rig,func(_point:Vector3)->float:return level)
			if not is_finite(gap):break
			var goal:Vector3=rig.get_bone_global_pose(shoe.foot).origin
			goal+=rig.global_basis.inverse()*Vector3.UP*(.002-gap)
			var top:=bone_position("Thigh."+side)
			var knee:=bind[joints["Shin."+side]].origin
			var max_len:=.995*(bind[joints["Thigh."+side]].origin.distance_to(knee)+bind[shoe.foot].origin.distance_to(knee))
			var horiz:=Vector2(goal.x-top.x,goal.z-top.z).limit_length(sqrt(maxf(0.,max_len*max_len-pow(goal.y-top.y,2))))
			goal=Vector3(top.x+horiz.x,goal.y,top.z+horiz.y)
			solve("Thigh."+side,"Shin."+side,"Foot."+side,goal,Vector3(0.,-.02,1.))
			global_rotation(shoe.foot,sole_basis(i,foot_angles[i]))
			ankles[i]=goal
	for k in 10:
		var a:=TAU*k/10.;var ray:=Vector3(sin(a),0.,cos(a))
		var foot:=ankles[0] if ray.x>=0. else ankles[1]
		var forward_offset:=maxf(0.,(foot-Vector3(0,0,-.026)).dot(ray))
		var angle:=.019+.68*forward_offset+.026*walk_weight*sin(stride_time-a)+.018*sweep_weight*sin(cycle-.35)*cos(a)
		var axis:=Vector3.DOWN.cross(ray)
		offset("Skirt.%02d"%k,axis*clampf(angle,-.018,.40))

func palm_anchor(side:String) -> Vector3:
	# Calibrated in the rest space of the source palm, from wrist to the middle metacarpals.
	var s:=1. if side=="L" else -1.
	return Vector3(s*.050,-.014,-.001)

func hold(side:String,point:Vector3,shaft:Vector3,amount:float,cycle:float) -> void:
	var s:=1. if side=="L" else -1.
	var shoulder:=bone_position("UpperArm."+side)
	var reach:=point-shoulder
	var tangent:=(reach-shaft*reach.dot(shaft)).normalized()
	var x:=s*tangent
	var z:=s*shaft
	var hand_delta:=Basis(x,z.cross(x).normalized(),z).orthonormalized()
	var wrist:=point-hand_delta*palm_anchor(side)
	var swing_l:=sin(stride_time-.12)
	var resting:=Vector3(s*(.238+.008*sin(time*1.48)+.012*walk_weight),.838+.024*walk_weight*(1.-cos(2.*stride_time))*.5,.018-s*.148*walk_weight*swing_l)
	var hand_arc:=Vector3(s*.055,.075,.065)*(4.*amount*(1.-amount))
	wrist=resting.lerp(wrist,amount)+hand_arc
	# Relaxed downward-and-back elbow poles so detached miko sleeves drape gracefully (no flared chicken wings!).
	var elbow_pole:=Vector3(s*.62,-.58,-.76).lerp(Vector3(s*.74,-.72,-.60),amount)
	elbow_pole=elbow_pole.lerp(Vector3(s*.66,-.78,-.56),walk_weight*(1.-sweep_weight)*amount)
	solve("UpperArm."+side,"Forearm."+side,"Hand."+side,wrist,elbow_pole)
	if amount>.001:
		# Use the solved forearm so a carried wrist does not fold back into its cuff on a riser.
		var forearm:=(point-bone_position("Forearm."+side)).normalized()
		var incoming:=forearm.slide(shaft)
		if incoming.length_squared()>.001:
			x=s*incoming.normalized().slerp(forearm,.42)
			z=s*shaft.slide(x).normalized()
			hand_delta=Basis(x,z.cross(x).normalized(),z).orthonormalized()
			wrist=resting.lerp(point-hand_delta*palm_anchor(side),amount)+hand_arc
			solve("UpperArm."+side,"Forearm."+side,"Hand."+side,wrist,elbow_pole)
	var relax:=Quaternion(Vector3.BACK,-s*1.24)*Quaternion(Vector3.RIGHT,.20*walk_weight*swing_l)*Quaternion(Vector3.UP,-s*.16)
	var orientation:=relax.slerp(hand_delta.get_rotation_quaternion(),amount)
	global_rotation(joints["Hand."+side],orientation*basis_rest[joints["Hand."+side]])
	for finger in ["Thumb","Index","Middle","Ring","Little"]:
		var thumb:bool=finger=="Thumb"
		var curl:float=lerpf(.22 if thumb else .27,.81 if thumb else 1.12,amount)
		offset(finger+"."+side,Vector3(0.,s*(.29 if thumb else .005)*amount,-s*curl))
		offset(finger+"Tip."+side,Vector3(0.,0.,-s*curl*.96))
	for j in 3:
		var n:String=["SleeveFold","SleeveDrape","SleeveCuff"][j]+"."+side
		var i:int=joints[n]
		var base:=rig.get_bone_global_pose(i).origin
		# Limit the lower edge against a conservative skirt cross-section at its resting height.
		var extent:=clampf(.127+(.976-(base.y-.28))*.48,.135,.304)
		var xz:=Vector2(base.x,base.z*.99)
		var radial:=xz.normalized() if xz.length()>.01 else Vector2(s,0.)
		var outward:=maxf(0.,extent+.045-xz.length())
		var lag:=.018*sin(cycle-.55)*sweep_weight+.014*sin(stride_time-.48)*walk_weight
		var d:=Vector3(radial.x*(outward+.077),-.272,radial.y*(outward+.077)+lag)
		var initial:=Vector3(-s*.012,-.275,-.015).normalized()
		global_rotation(i,Quaternion(initial,d.normalized())*basis_rest[i])

func animate_brush(cycle:float) -> void:
	var wave:=sin(cycle)
	var flat_tip:=Vector3(-.486,.008,.361)
	var carrying:=walk_weight*(1.-sweep_weight)
	# Graceful two-handed FRONT broom carry while walking: cradled naturally across waist/lower-chest
	# at a gentle ~36 deg upright diagonal (continuous smooth bob/sway, zero discrete grid-search snapping!),
	# seamlessly lifting straight out of her idle/sweep two-handed grip with zero wrist crossing.
	var two_hand:=1.0
	var bob:=.014*sin(2.*stride_time-.25)
	var sway_x:=.016*sin(stride_time-.18)
	var sway_z:=.010*cos(stride_time-.12)
	var front_lower:=Vector3(-.074+sway_x,.882+bob,.268+sway_z)
	var front_axis:=Vector3(.625+.025*sin(stride_time),.766,-.148+.018*cos(stride_time)).normalized()
	var carry_handle:=0.72
	var carry_tip:=front_lower-front_axis*carry_handle
	var carry_tip_w:=rig.to_global(carry_tip)
	var min_ground:float=floor_owner.floor_at(carry_tip_w)+.22
	if carry_tip_w.y<min_ground:
		carry_tip_w.y=min_ground
		carry_tip=rig.to_local(carry_tip_w)
		front_axis=(front_lower-carry_tip).normalized()
	var swept:=Vector3(-.394+.238*wave,.006,.568+.067*(1.-wave*wave))
	var desired:=flat_tip.lerp(carry_tip,carrying).lerp(swept,sweep_weight)
	var transfer:=4.*sweep_weight*(1.-sweep_weight)
	desired+=Vector3(-.045,.095,.10)*transfer
	var tip_world:=rig.to_global(desired)
	var grounded:float=floor_owner.floor_at(tip_world)+flat_tip.y*(1.-sweep_weight)+swept.y*sweep_weight+.095*transfer
	tip_world.y=lerpf(grounded,carry_tip_w.y,carrying)
	var tip:=rig.to_local(tip_world)
	var lower:=Vector3(-.173,.872,.285).lerp(front_lower,carrying).lerp(Vector3(-.115+.073*wave,.864,.331),sweep_weight)
	lower+=Vector3(-.045,.095,.10)*transfer
	var up:=(lower-tip).normalized()
	up=up.slerp(front_axis,carrying*.75).normalized()
	var forward:=(Vector3.BACK-up*Vector3.BACK.dot(up)).normalized()
	if forward.length_squared()<.01:forward=Vector3.RIGHT
	var shaft_basis:=Basis(up.cross(forward).normalized(),up,forward).orthonormalized()
	var handle_length:=lerpf(clampf((lower-tip).length(),.56,.96),carry_handle,carrying)
	# Orient the flat bamboo fan along the ground while sweeping; display flat side neatly angled forward when carrying.
	if sweep_weight>.001 and up.z<-.035:
		var level:=up.cross(Vector3.UP).normalized()
		if level.dot(shaft_basis.x)<0.:level=-level
		var edge:=shaft_basis.x.slerp(level,sweep_weight)
		shaft_basis=Basis(edge,up,edge.cross(up)).orthonormalized()
		var contact:=-INF
		for probe in [Vector3(-.14,.023,-.01),Vector3(-.076,.011,.014),Vector3(0,0,0),Vector3(.076,.011,-.014),Vector3(.14,.023,.01)]:
			var world:=rig.to_global(tip+shaft_basis*probe)
			contact=maxf(contact,floor_owner.floor_at(world)+.003-world.y)
		tip.y+=(clampf(contact,-.014,.18)+.013)*sweep_weight
		tip_world=rig.to_global(tip)
	var bottom:=tip+up*handle_length
	var top:=bottom+up*lerpf(.238,.224,carrying)
	hold("R",bottom,up,1.,cycle)
	hold("L",top,up,two_hand,cycle)
	var hand_pose:=rig.get_bone_global_pose(joints["Hand.R"])
	grip_r=hand_pose.origin+(hand_pose.basis*bind[joints["Hand.R"]].basis.inverse())*palm_anchor("R")
	var left_pose:=rig.get_bone_global_pose(joints["Hand.L"])
	grip_l=left_pose.origin+(left_pose.basis*bind[joints["Hand.L"]].basis.inverse())*palm_anchor("L")
	shaft_pose=Transform3D(shaft_basis,tip)
	face.set_shader_parameter("miko_shaft_origin",tip)
	face.set_shader_parameter("miko_shaft_up",up)
	face.set_shader_parameter("miko_shaft_side",shaft_basis.x)
	garment.set_shader_parameter("miko_shaft_origin",tip)
	garment.set_shader_parameter("miko_shaft_up",up)
	var palm_dirs:=PackedVector3Array([(bone_position("UpperArm.R")-tip).slide(up).normalized(),(bone_position("UpperArm.L")-tip).slide(up).normalized()])
	face.set_shader_parameter("miko_palm_dirs",palm_dirs)
	face.set_shader_parameter("miko_working",sweep_weight)
	face.set_shader_parameter("miko_left_hand",two_hand*(1.-smoothstep(.10,.22,(left_pose.origin-tip).slide(up).length())))
	brush.transform=hand_pose.affine_inverse()*shaft_pose
	brush_tip=tip_world
	ends.assign([bottom,top])

func update(dt:float,travel:Vector3,working:bool,watch:bool,covered:float,player:Vector3,cycle:float) -> void:
	time+=dt
	var k:=1.-exp(-dt*12.)
	walk_weight=lerpf(walk_weight,smoothstep(.04,.72,travel.length()),k)
	sweep_weight=lerpf(sweep_weight,float(working),k)
	if travel.length_squared()<.0001 and walk_weight<.0001:walk_weight=0.
	if not working and sweep_weight<.0001:sweep_weight=0.
	if lifted>=0:
		var phase:=PI*(clampf(swing_time/swing_duration,0.,1.)+float(lifted))
		stride_time=lerp_angle(stride_time,phase,1.-exp(-dt*22.))
	var local_player:=rig.to_local(player+Vector3.UP*1.48)-Vector3(0,1.42,0)
	var interest:=clampf((4.5-Vector2(local_player.x,local_player.z).length())/.65,0,1) if watch else 0.
	var bearing:=atan2(local_player.x,local_player.z)
	interest*=1.-smoothstep(1.05,1.62,absf(bearing))
	var target_yaw:=clampf(bearing,-.61,.61)*interest
	var pitch:=clampf(atan2(-local_player.y,maxf(.4,Vector2(local_player.x,local_player.z).length())),-.16,.14)
	expression.advance(dt,interest)
	var a:=Vector2(target_yaw,interest*pitch+sweep_weight*.107+.024*expression.nod)
	gaze=gaze.lerp(a,1.-exp(-dt*3.4))
	move_legs(dt,travel,cycle)
	var top:=PackedVector3Array()
	var knee:=PackedVector3Array()
	var ankle:=PackedVector3Array()
	for side in SIDES:
		top.append(bone_position("Thigh."+side));knee.append(bone_position("Shin."+side));ankle.append(bone_position("Foot."+side))
	garment.set_shader_parameter("thigh_top",top)
	garment.set_shader_parameter("thigh_knee",knee)
	garment.set_shader_parameter("thigh_ankle",ankle)
	garment.set_shader_parameter("miko_hips",bone_position("Hips"))
	offset("Spine",Vector3(.022*sweep_weight-.014*walk_weight,.043*sin(cycle-.16)*sweep_weight-.028*sin(stride_time)*walk_weight,.014*cos(cycle)*sweep_weight-.014*sin(stride_time)*walk_weight))
	offset("Chest",Vector3(.028*sweep_weight+.010*cos(2.*stride_time)*walk_weight,.062*sin(cycle)*sweep_weight-.034*sin(stride_time)*walk_weight,.017*sin(cycle+.3)*sweep_weight-.010*sin(stride_time)*walk_weight))
	offset("Neck",Vector3(gaze.y*.30+.010*cos(2.*stride_time)*walk_weight,gaze.x*.28,.006*sin(time*1.9)))
	offset("Head",Vector3(gaze.y*.70-.036*covered*sin(time*.57)+.014*cos(2.*stride_time-.4)*walk_weight,gaze.x*.72+.05*sin(time*.76)*(1.-interest),-.012*interest+.012*sin(stride_time)*walk_weight))
	# Seat Ribbon.Base snugly onto back-crown hair (eliminates ~3.8 cm / 2.8 cm floating bow gap in reimu.glb!).
	if joints.has("Ribbon.Base"):
		var rb:int=joints["Ribbon.Base"]
		rig.set_bone_pose_position(rb,rig.get_bone_rest(rb).origin+Vector3(0.,-.030,.048))
	var chest:=rig.get_bone_global_pose(joints["Chest"])
	var chest_axes:=chest.basis*bind[joints["Chest"]].basis.inverse()
	for material in paint:
		if material==face:continue
		material.set_shader_parameter("miko_chest",chest.origin)
		material.set_shader_parameter("miko_chest_up",chest_axes.y)
		material.set_shader_parameter("miko_chest_front",chest_axes.z)
	for i in 2:
		var side:String=SIDES[i];var s:=1. if i==0 else -1.
		offset("Clavicle."+side,Vector3(.014*sweep_weight,.023*s*sin(cycle)*sweep_weight-.028*s*sin(stride_time)*walk_weight,.026*s*cos(stride_time)*walk_weight))
		var flutter:=.068*sin(stride_time-.30)*walk_weight+.035*sin(cycle-.53)*sweep_weight+.015*sin(time*2.11)
		offset("Ribbon."+side,Vector3(flutter,-s*.052*walk_weight,s*flutter*.65))
		offset("RibbonTail."+side,Vector3(flutter*1.65,-s*flutter*.75,s*.026*sin(time*1.71)))
		offset("BackHair."+side,Vector3(flutter,-flutter*.38,s*.022*walk_weight))
		offset("SideLock."+side,Vector3(-.046*sweep_weight+.032*flutter,-.020*s*interest,s*.018))
	offset("BackHair.C",Vector3(.045*sin(stride_time-.55)*walk_weight+.022*sin(cycle-.6)*sweep_weight,0.,0.))
	animate_brush(cycle)
	var sleeve_centers:=PackedVector3Array()
	var sleeve_vertical:=PackedVector3Array()
	for side in SIDES:
		var start:=sleeve_centers.size()
		var transforms:Array[Transform3D]=[]
		for n in ["UpperArm","Forearm","Hand"]:
			var i:int=joints[n+"."+side]
			transforms.append(rig.get_bone_global_pose(i)*bind[i].affine_inverse())
		for x:float in [.22,.30,.36,.42,.49,.55,.59]:
			var z:=lerpf(-.018,-.023,inverse_lerp(.122,.365,x)) if x<.365 else lerpf(-.023,-.017,clampf(inverse_lerp(.365,.589,x),0.,1.))
			var rest:=Vector3(x if side=="L" else -x,1.255,z)
			var center:Vector3=(transforms[0]*rest).lerp(transforms[1]*rest,smoothstep(.234,.498,x))
			sleeve_centers.append(center.lerp(transforms[2]*rest,smoothstep(.560,.610,x)))
		var tangents:=PackedVector3Array()
		for j in 7:tangents.append((sleeve_centers[start+mini(6,j+1)]-sleeve_centers[start+maxi(0,j-1)]).normalized())
		var up:=Vector3(-.78 if side=="L" else .78,1.,-.23).slide(tangents[6])
		up+=Vector3.BACK.slide(tangents[6])*.22*(1.-smoothstep(.02,.25,up.length()))
		up=up.normalized()
		sleeve_vertical.resize(start+7)
		sleeve_vertical[start+6]=up
		# Parallel transport stops the hanging bell turning inside out as the elbow passes vertical.
		for j in range(5,-1,-1):
			up=(Quaternion(tangents[j+1],tangents[j])*up).normalized()
			sleeve_vertical[start+j]=up
	garment.set_shader_parameter("sleeve_spine",sleeve_centers)
	garment.set_shader_parameter("sleeve_vertical",sleeve_vertical)
	update_face(dt,interest,covered,cycle,a)
	var style:int=floor_owner.game.fx.style_index
	if applied_style!=style:
		applied_style=style
		for material in paint:
			material.set_shader_parameter("illustrated",style==1)
			material.set_shader_parameter("colour_fusion",style==2)

func update_face(dt:float,interest:float,covered:float,cycle:float,aim:Vector2) -> void:
	blink_wait-=dt
	if blink_wait<=0.:
		blink_age=0.;blink_strength=1.;blink_wait=rng.randf_range(3.,6.)
		if rng.randf()<.16:half_blink_delay=rng.randf_range(.37,.51)
	if half_blink_delay>0.:
		half_blink_delay-=dt
		if half_blink_delay<=0.:
			blink_age=0.;blink_strength=rng.randf_range(.44,.65)
	if blink_age>=0.:
		blink_age+=dt
		blink_amount=blink_strength*smoothstep(0.,.082,blink_age)*(1.-smoothstep(.105,.248,blink_age))
		if blink_age>.25:blink_age=-1.
	else:blink_amount=0.
	# Track the player first, then let the neck take over part of the turn.
	var target:=Vector2(aim.x*.044,aim.y*.055)+(aim-gaze)*.079
	target+=Vector2(.018*sin(cycle+.24),.005)*sweep_weight
	eyes=expression.look(dt,target,(1.-.18*interest)*(1.-.85*sweep_weight),rng)
	smile=lerpf(smile,.23*interest+.62*expression.warmth,1.-exp(-dt*6.))
	var sigh:=.17*covered*(.5+.5*sin(time*.57))*(1.-smile)
	var focus:=.42*sweep_weight*(1.-smile)
	var lid:=blink_amount+(1.-blink_amount)*(.08*smile+.05*sweep_weight)
	face.set_shader_parameter("blink",lid);face.set_shader_parameter("blink_other",lid)
	face.set_shader_parameter("eye_gaze",eyes);face.set_shader_parameter("blush",.041+.07*smile)
	face.set_shader_parameter("brow_lift",.22*smile+.34*expression.lift-.16*sweep_weight+.045*sin(time*.61))
	face.set_shader_parameter("brow_tilt",.09*covered+.12*sweep_weight+.09*smile)
	face.set_shader_parameter("brow_asym",.053*sin(time*.79)-.12*expression.lift+eyes.x*4.)
	face.set_shader_parameter("mouth_state",Vector4(1.-smile-sigh-focus,smile,sigh,focus))
	var skull:=rig.get_bone_global_pose(joints["Head"])*bind[joints["Head"]].affine_inverse()*Vector3(0,1.443,-.005)
	face.set_shader_parameter("skull_center",skull)
	for material in paint:material.set_shader_parameter("local_shelter",covered)
