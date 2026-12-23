extends SkeletonModifier3D

var wind := 0.0
var bank := 0.0
var nod := 0.0
var clock := 0.0
var joints := {}
var settled:=PackedFloat32Array()
var contact_samples:=0
var largest_residual:=0.
var load_fore:=0.
var load_side:=0.
var speed_air:=0.
var lift_air:=0.
var seat_mix:=0.
var springs:=Vector3.ZERO
var spring_velocity:=Vector3.ZERO
var secondary:=Vector3.ZERO
var secondary_rate:=Vector3.ZERO
var braking:=0.
var trim_pressure:=0.
var head_steer:=0.
var peak_spring:=0.
var motion:=""
var phase:=0.
var pose_time:=0.
var idle_weight:=0.
var hat_weight:=0.
var foot_cycles:=0
var stairs=preload("res://stair_contacts.gd").new()
var jump_stage:=""
var jump_v:=0.
var jump_lead:=1.
var jump_float:=0.
var jump_apex:=0.
var jump_time:=0.
var last_gait:=""
var ground_spring:=Vector2.ZERO
var ground_spring_speed:=Vector2.ZERO
var ground_turn:=0.
var floor_hand:=0.
var floor_frame:=0.
const LAP_FIELD:Image=preload("res://assets/lap-surface.res")
const LAP_CLEARANCE:Image=preload("res://assets/lap-contact.res")
const STANDING_SKIRT:Image=preload("res://assets/standing-skirt.res")
var cloth_air:=0.
var diving_weight:=0.
var grip_point:Marker3D
var roll_lag:=0.
var charge_pose:=0.
var sling_release:=0.
var sling_recoil:=0.
var grip_mix:=0.
var gait_weight:=0.
var gait_run:=0.
var walk_direction:=1.
var walk_avoid:=[Vector2.ZERO,Vector2.ZERO]
var walk_folds:=PackedFloat32Array()
var walk_entry_arms:Dictionary={}
var walk_entry_time:=1.
var walk_neck_lag:=Vector3.ZERO
var walk_body:MeshInstance3D
var original_garment:Mesh
const OPEN_WALK_HEM:=preload("res://assets/walk-hem.res")
var freefall:=0.
var landing_compression:=0.
var skull_materials:Array[ShaderMaterial]=[]
var step_rise:=0.
var hat_release:=0.
var grip_error:=0.
var surface_materials:Array[ShaderMaterial]=[]
var drape_materials:Array[ShaderMaterial]=[]
var inverse_bind:Array[Transform3D]=[]
var palette:=PackedVector4Array()
var attention_aim:=Vector3.ZERO
var attention_history:Array[Vector4]=[]
var attention_time:=0.

func track_ground_view(dt:float,target:Vector3,third_person:bool) -> void:
	# Discard pending motion when entering eye view or mounting the broom.
	if not third_person:
		attention_history.clear()
		attention_aim=Vector3.ZERO
		return
	attention_time+=dt
	attention_history.append(Vector4(target.x,target.y,target.z,attention_time))
	var delayed:=attention_time-.18
	while attention_history.size()>1 and attention_history[1].w<=delayed:attention_history.pop_front()
	var goal:=Vector3.ZERO
	if attention_history[0].w<=delayed:
		var sample:=attention_history[0]
		if attention_history.size()>1:
			var second:=attention_history[1]
			sample=sample.lerp(second,clampf((delayed-sample.w)/maxf(.0001,second.w-sample.w),0.,1.))
		goal=Vector3(sample.x,sample.y,sample.z)
	attention_aim=attention_aim.lerp(goal,1.-exp(-11.*dt))

func update_arm_surface() -> void:
	var rig:=get_skeleton()
	if surface_materials.is_empty() or rig==null:return
	if inverse_bind.is_empty():
		for j in rig.get_bone_count():inverse_bind.append(rig.get_bone_global_rest(j).affine_inverse())
		palette.resize(3*rig.get_bone_count())
	for j in rig.get_bone_count():
		var m:=rig.get_bone_global_pose(j)*inverse_bind[j]
		palette[3*j]=Vector4(m.basis.x.x,m.basis.y.x,m.basis.z.x,m.origin.x)
		palette[3*j+1]=Vector4(m.basis.x.y,m.basis.y.y,m.basis.z.y,m.origin.y)
		palette[3*j+2]=Vector4(m.basis.x.z,m.basis.y.z,m.basis.z.z,m.origin.z)
	if not skull_materials.is_empty():
		var head:int=joints.head
		var center:Vector3=rig.get_bone_global_pose(head)*inverse_bind[head]*Vector3(-.002,1.475,.022)
		for material in skull_materials:material.set_shader_parameter("skull_center",center)
	if seat_mix>.001:
		var top:=PackedVector3Array();var knees:=PackedVector3Array();var feet:=PackedVector3Array()
		for side in [".l",".r"]:
			top.append(rig.get_bone_global_pose(joints["thigh"+side]).origin)
			knees.append(rig.get_bone_global_pose(joints["shin"+side]).origin)
			feet.append(rig.get_bone_global_pose(joints["foot"+side]).origin)
		for dress in drape_materials:
			dress.set_shader_parameter("hip_rotation",(rig.get_bone_global_pose(joints.hips)*inverse_bind[joints.hips]).basis.orthonormalized())
			dress.set_shader_parameter("thigh_top",top);dress.set_shader_parameter("thigh_knee",knees);dress.set_shader_parameter("thigh_ankle",feet)
	var chest:int=joints.chest
	var chest_inverse:Transform3D=(rig.get_bone_global_pose(chest)*inverse_bind[chest]).affine_inverse()
	for material in surface_materials:
		material.set_shader_parameter("arm_rows",palette)
		material.set_shader_parameter("chest_from_pose",chest_inverse)

const BANDS=["upper","fold","hem"]
const WALK_FOLD_RESPONSE:=Vector3(.22,.43,.075)
const SURFACE=[
	[.173,.148,.106,.106,.120,.100,.101,.143,.162,.166,.175,.172,.164,.175,.180,.172],
	[.227,.211,.167,.166,.183,.167,.166,.206,.225,.222,.176,.195,.177,.180,.192,.209],
	[.283,.268,.229,.229,.227,.220,.220,.260,.276,.275,.236,.241,.227,.227,.245,.264]]

func sample_motion(dt:float,title:String,clip_time:float,clip_length:float,accel:float,yaw_rate:float,rise:float) -> void:
	motion=title
	pose_time+=dt
	if title=="Walk":
		walk_entry_time=0. if last_gait!=title else walk_entry_time+dt
	elif title not in ["Idle","Run","HatIdle"]:
		walk_entry_arms.clear()
		walk_folds.clear()
	var in_gait:=motion in ["Walk","Run"]
	var next_phase:=fposmod(clip_time/maxf(.001,clip_length),1.)
	if title=="Walk" and last_gait==title:
		var advance:=wrapf(next_phase-phase,-.5,.5)
		if absf(advance)>.00001:walk_direction=signf(advance)
	elif last_gait!=title:
		walk_avoid[0]=Vector2.ZERO;walk_avoid[1]=Vector2.ZERO
		walk_direction=1.
	if in_gait and last_gait==title and absf(phase-next_phase)>.5:foot_cycles+=1
	last_gait=title
	phase=next_phase
	gait_weight=lerpf(gait_weight,1. if in_gait else 0.,1.-exp(-dt*13.))
	gait_run=lerpf(gait_run,1. if title=="Run" else 0.,1.-exp(-dt*10.))
	idle_weight=lerpf(idle_weight,1. if title=="Idle" else 0.,1.-exp(-dt*6.))
	hat_weight=lerpf(hat_weight,1. if title=="HatIdle" else 0.,1.-exp(-dt*8.))
	var seat_target:=smoothstep(.13,.49,phase) if title=="FloorDown" else 1. if title=="FloorSit" else 1.-smoothstep(.30,.82,phase) if title=="FloorUp" else 0.
	floor_hand=lerpf(floor_hand,seat_target,1.-exp(-dt*17.))
	ground_turn=lerpf(ground_turn,clampf(yaw_rate*.16,-1.,1.) if in_gait else 0.,1.-exp(-dt*14.))
	var force:=Vector2(clampf(accel/16.,-1.,1.),ground_turn) if in_gait or title=="Idle" else Vector2.ZERO
	var step:=minf(dt,.034)
	ground_spring_speed+=((force-ground_spring)*68.-ground_spring_speed*12.7)*step
	ground_spring+=ground_spring_speed*step
	step_rise=lerpf(step_rise,smoothstep(.20,1.40,rise) if in_gait else 0.,1.-exp(-dt*12.))

# Skin joints keep their rest offsets. All arm corrections use rotations.
func apply_character_life(rig:Skeleton3D) -> void:
	var quiet:=idle_weight
	var breath:=sin(pose_time*TAU/2.42)
	var shift:=sin(pose_time*TAU/7.9-.41)
	var walk:=gait_weight
	var step:=phase*TAU
	var stroll:=walk*(1.-gait_run) if motion=="Walk" else 0.
	# The captured left upper arm reaches its forward extreme just before half a cycle.
	var shoulder_phase:=step-PI*.5
	var ground:=maxf(walk,maxf(quiet,hat_weight))
	if ground>.002:
		var idx:int=joints.hips
		var pos:=rig.get_bone_pose_position(idx)
		# Centre of pressure shifts over the planted foot. Chest balances the opposite side.
		rig.set_bone_pose_position(idx,pos+Vector3((.011+.007*shift)*quiet,.0035*breath*quiet,0.))
		tilt_joint(rig,"hips",.009*breath*quiet,(.021+.013*shift)*quiet)
		tilt_joint(rig,"spine",.016*breath*quiet-.052*ground_spring.x,.026*ground_spring.y-.024*quiet,.037*hat_weight)
		tilt_joint(rig,"chest",.011*breath*quiet-.032*ground_spring.x,.047*ground_spring.y-.012*quiet,.057*hat_weight)
		if stroll>.001:
			var twist:=sin(shoulder_phase)
			var support:=sin(2.*step-.58)
			# The walk capture already leans forward. Set the net inclination relative to bind.
			for key in ["spine","chest"]:
				var idx_torso:int=joints[key]
				var relative:=rig.get_bone_global_pose(idx_torso)*rig.get_bone_global_rest(idx_torso).affine_inverse()
				var incline:=atan2(relative.basis.y.z,relative.basis.y.y)
				var target:=deg_to_rad(1.7+.18*support if key=="spine" else 2.94+.20*support)
				var turn:=deg_to_rad(1.25)*twist
				if key=="chest":
					var hip_pose:=rig.get_bone_global_pose(idx)*rig.get_bone_global_rest(idx).affine_inverse()
					var hip_yaw:=atan2(hip_pose.basis.z.x,hip_pose.basis.z.z)
					turn=-1.02*hip_yaw-atan2(relative.basis.z.x,relative.basis.z.z)
				tilt_joint(rig,key,(target-incline)*stroll,0.,turn*stroll)
		tilt_joint(rig,"neck",.014*breath*quiet-.024*hat_weight,0.,.052*ground_turn)
		tilt_joint(rig,"head",-.012*breath*quiet-.035*hat_weight,(.048+.023*shift)*quiet,.076*ground_turn+.025*shift*quiet)
		for side in [".l",".r"]:
			var sign_side:=1. if side==".l" else -1.
			var delay:=0. if side==".l" else .66
			var sway:=sin(pose_time*TAU/2.42-delay)
			var through:=sin(step+(0. if side==".l" else PI))
			var late:=sin(step-.58+(0. if side==".l" else PI))
			if quiet>.001 and motion=="Idle":
				tilt_joint(rig,"clavicle"+side,.009*sway*quiet,-sign_side*.021*quiet,0.)
				pose_idle_arm(rig,side,sign_side,sway,quiet)
			if stroll>.001:
				var arm_phase:=shoulder_phase+(0. if side==".l" else PI)
				tilt_joint(rig,"clavicle"+side,0.,sign_side*stroll*deg_to_rad(.85)*sin(arm_phase-.22))
				pose_walking_arm(rig,side,sign_side,arm_phase,1. if not walk_entry_arms.is_empty() else stroll)
			tilt_joint(rig,"backhair"+side,.060*ground_spring.x+.009*sway*ground,.044*ground_spring.y)
			tilt_joint(rig,"hairends"+side,.068*ground_spring.x+.016*sway*ground+.014*late*walk,.050*ground_spring.y)
			if step_rise>.002:tilt_joint(rig,"foot"+side,-.095*step_rise*walk*maxf(0.,-through),0.)
		tilt_joint(rig,"hat",.037*ground_spring.x+.009*breath*ground,.052*ground_spring.y)
		tilt_joint(rig,"braid",.081*ground_spring.x+.020*sin(pose_time*2.4-.55)*ground,-.055*ground_spring.y)
		tilt_joint(rig,"upperarm.l",.033*hat_weight,-.019*hat_weight)
		for sector in 16:
			var angle:=TAU*sector/16.
			var response:=ground_spring.x*cos(angle)+ground_spring.y*sin(angle)
			for band in ["fold","hem"]:
				var w:=.47 if band=="fold" else 1.
				tilt_joint(rig,"skirt."+band+".%02d"%sector,w*(.029*response+.008*sin(step-angle)*walk),.018*w*ground_spring.y)
	for side in [".l",".r"]:
		var strength:float=clampf(quiet+walk*(1.+.35*gait_run)+hat_weight,0.,1.35)
		if side==".r":strength*=1.-hat_weight
		if strength<.003:continue
		var sign_side:=1. if side==".l" else -1.
		var curls:=[.16,.21,.31,.41,.50]
		for digit in 5:
			var finger:String=["thumb","index","middle","ring","little"][digit]
			var pulse:=1.+.06*sin(pose_time*2.6+digit*.24)+.07*walk*sin(step-.22*digit)
			for segment in [finger,finger+"tip"]:
				var idx:int=joints[segment+side]
				var axis:=rig.get_bone_global_rest(idx).basis.inverse()*Vector3.FORWARD
				var extra:float=float(curls[digit]) if segment==finger else .20
				if motion=="Idle":extra*=1.16
				rig.set_bone_pose_rotation(idx,(rig.get_bone_pose_rotation(idx)*Quaternion(axis.normalized(),sign_side*extra*strength*pulse*.65)).normalized())
	if floor_hand>.002:
		var hand:=rig.get_bone_global_pose(joints["hand.l"])
		hand.origin+=Vector3(.049,.036,.022)*floor_hand
		keep_grip(rig,".l",hand)

# Work in the character's sagittal plane. The clip keeps its shoulder travel and
# axial twist; only the directions that define the silhouette are calibrated.
func pose_idle_arm(rig:Skeleton3D,side:String,lateral:float,breath:float,weight:float) -> void:
	var u:int=joints["upperarm"+side];var e:int=joints["forearm"+side]
	var h:int=joints["hand"+side];var middle:int=joints["middle"+side]
	var upper:=Vector3(lateral*tan(deg_to_rad(9.45+.65*breath)), -1.,-.055+.012*breath).normalized()
	turn_walking_segment(rig,u,e,upper,weight)
	var flex:=deg_to_rad(18.4+1.1*lateral+1.4*breath)
	var plane:=Vector3(lateral*.07,0.,1.).slide(upper).normalized()
	var fore:=upper*cos(flex)+plane*sin(flex)
	turn_walking_segment(rig,e,h,fore,weight)
	var fingers:=Vector3(fore.x-lateral*.080,-1.,.093+.015*breath).normalized()
	turn_walking_segment(rig,h,middle,fingers,weight)
	var hand:=rig.get_bone_global_pose(h)
	var axis:=hand.origin.direction_to(rig.get_bone_global_pose(middle).origin)
	var across:=rig.get_bone_global_pose(joints["index"+side]).origin-rig.get_bone_global_pose(joints["little"+side]).origin
	var thumb:=Vector3(-lateral*.10,0.,1.).slide(axis).normalized()
	hand.basis=Basis(axis,across.slide(axis).normalized().signed_angle_to(thumb,axis)*weight)*hand.basis
	rig.set_bone_global_pose(h,hand)

func pose_walking_arm(rig:Skeleton3D,side:String,lateral:float,arm_phase:float,weight:float) -> void:
	var u:int=joints["upperarm"+side]
	var e:int=joints["forearm"+side]
	var h:int=joints["hand"+side]
	var m:int=joints["middle"+side]
	var swing:=sin(arm_phase+.055*sin(2.*arm_phase))
	var forward_arc:=smoothstep(-.48,.90,swing)
	var pitch:=deg_to_rad(2.+14.5*swing)
	var spread:=deg_to_rad(24.1-3.4*forward_arc+.85*(1.-swing*swing))
	var upper_aim:=Vector3(lateral*tan(spread),-1.,tan(pitch)).normalized()
	turn_walking_segment(rig,u,e,upper_aim,weight)

	var upper:=(rig.get_bone_global_pose(e).origin-rig.get_bone_global_pose(u).origin).normalized()
	var elbow_phase:=arm_phase-.35*walk_direction
	var lift:=.5+.5*sin(elbow_phase)
	var flex:=deg_to_rad(11.+15.*pow(lift,1.35))
	# The forearm passes slightly outside the elbow at the hip, then folds inward at the apron.
	var passing:=1.-swing*swing
	var carry:=lerpf(.207,.12,forward_arc)+.027*passing
	var bend_plane:=Vector3(lateral*carry,0.,1.).slide(upper).normalized()
	var fore_aim:=upper*cos(flex)+bend_plane*sin(flex)
	turn_walking_segment(rig,e,h,fore_aim,weight)

	var fore:=(rig.get_bone_global_pose(h).origin-rig.get_bone_global_pose(e).origin).normalized()
	var wrist_phase:=elbow_phase-.35*walk_direction
	var wrist_pitch:=atan2(fore.z,-fore.y)+deg_to_rad(1.0+5.8*sin(wrist_phase))
	var hand_aim:=Vector3(fore.x/(-fore.y)-lateral*.028,-1.,tan(wrist_pitch)).normalized()
	turn_walking_segment(rig,h,m,hand_aim,weight)
	# Thumb side faces forward, palm faces the thigh and turns a little aft on the backswing.
	var hand_pose:=rig.get_bone_global_pose(h)
	var axis:=(rig.get_bone_global_pose(m).origin-hand_pose.origin).normalized()
	var across:=rig.get_bone_global_pose(joints["index"+side]).origin-rig.get_bone_global_pose(joints["little"+side]).origin
	var thumb_side:=Vector3(-lateral*.09*(1.-forward_arc),0.,1.).slide(axis).normalized()
	var twist:=across.slide(axis).normalized().signed_angle_to(thumb_side,axis)
	hand_pose.basis=Basis(axis,twist*weight)*hand_pose.basis
	rig.set_bone_global_pose(h,hand_pose)
	# Start from the last displayed arm (including contact), also when slowing from a run.
	if walk_entry_time<.13 and not walk_entry_arms.is_empty():
		var blend:=smoothstep(0.,.13,walk_entry_time)
		for bone:int in [u,e,h]:
			var previous:Quaternion=walk_entry_arms[bone]
			rig.set_bone_pose_rotation(bone,previous.slerp(rig.get_bone_pose_rotation(bone),blend))

func turn_walking_segment(rig:Skeleton3D,index:int,child:int,direction:Vector3,weight:float) -> void:
	var pose:=rig.get_bone_global_pose(index)
	var current:=(rig.get_bone_global_pose(child).origin-pose.origin).normalized()
	pose.basis=Basis(Quaternion.IDENTITY.slerp(Quaternion(current,direction.normalized()),weight))*pose.basis
	rig.set_bone_global_pose(index,pose)

func follow_walking_shoulders(rig:Skeleton3D,dt:float) -> void:
	if motion!="Walk":
		walk_neck_lag=Vector3.ZERO
		return
	var stride:=phase*TAU
	var aim:=Vector3(deg_to_rad(.48)*sin(2.*stride-.24),ground_turn*.093+deg_to_rad(.39)*sin(stride),deg_to_rad(.32)*sin(stride+.24))
	walk_neck_lag=walk_neck_lag.lerp(aim,1.-exp(-dt*19.))
	var weight:=smoothstep(0.,.15,walk_entry_time)*gait_weight
	var head_id:int=joints.head
	var head:=rig.get_bone_global_pose(head_id)
	var rest:=rig.get_bone_global_rest(head_id).basis.orthonormalized()
	var target:=(Basis.from_euler(walk_neck_lag)*rest).get_rotation_quaternion()
	var correction:=(target*head.basis.orthonormalized().get_rotation_quaternion().inverse()).normalized()
	# Both rotations are in rig space, so turning the character still turns her gaze.
	for key in ["neck","head"]:
		var id:int=joints[key]
		var pose:=rig.get_bone_global_pose(id)
		pose.basis=Basis(Quaternion.IDENTITY.slerp(correction,weight*(.35 if key=="neck" else .65)))*pose.basis
		rig.set_bone_global_pose(id,pose)

func pose_ground_jump(rig:Skeleton3D) -> void:
	jump_float=0.
	if motion!="Jump" or jump_stage=="":return
	var gather:=sin(PI*clampf(jump_time/.07,0.,1.)) if jump_stage=="gather" else 0.
	var landing:=sin(PI*clampf(jump_time/.16,0.,1.)) if jump_stage=="recover" else 0.
	var airborne:=smoothstep(0.,.125,jump_time)*smoothstep(-6.8,-1.5,jump_v) if jump_stage=="air" else 0.
	var descent:=smoothstep(.0,.20,jump_time)*smoothstep(.2,5.7,-jump_v) if jump_stage=="air" else 0.
	jump_float=airborne+.48*descent
	var compression:=gather*.53+landing
	var planted_jump_feet:Dictionary={}
	if compression>.001:
		for side in [".l",".r"]:
			planted_jump_feet[side]=rig.get_bone_global_pose(joints["foot"+side])
		var hips:=rig.get_bone_global_pose(joints.hips)
		hips.origin.y+=.066*compression
		rig.set_bone_global_pose(joints.hips,hips)
	tilt_joint(rig,"spine",-.042*airborne+.085*compression,0.)
	tilt_joint(rig,"head",-.049*airborne-.024*descent,0.)
	for side in [".l",".r"]:
		var sign_side:=1. if side==".l" else -1.
		var leading:=sign_side==jump_lead
		tilt_joint(rig,"thigh"+side,(-.21 if leading else .14)*airborne-.105*descent-.19*compression,0.)
		tilt_joint(rig,"shin"+side,(.08 if leading else .53)*airborne+.22*compression,0.)
		tilt_joint(rig,"foot"+side,.12*airborne-.09*descent,0.)
		tilt_joint(rig,"upperarm"+side,-.09*airborne,sign_side*(.26*airborne+.17*descent-.035*compression))
		tilt_joint(rig,"forearm"+side,-.095*airborne,0.)
		# Steer the finished animation chains, so the tucked Jump clip cannot fold both knees alike.
		var flight_weight:=clampf(airborne+descent,0.,1.)
		if flight_weight>.001:
			var hip_angle:=deg_to_rad(lerpf(22. if leading else -9.,7.,descent))
			var knee_angle:=deg_to_rad(lerpf(24. if leading else 61.,25.,descent))
			var thigh_dir:=Vector3(sign_side*.055,-cos(hip_angle),sin(hip_angle))
			var shin_dir:=Vector3(sign_side*.045,-cos(hip_angle-knee_angle),sin(hip_angle-knee_angle))
			turn_walking_segment(rig,joints["thigh"+side],joints["shin"+side],thigh_dir,flight_weight)
			turn_walking_segment(rig,joints["shin"+side],joints["foot"+side],shin_dir,flight_weight)
			var arm_dir:=Vector3(sign_side*(.65+.07*descent),-.80,.13 if leading else -.13)
			turn_walking_segment(rig,joints["upperarm"+side],joints["forearm"+side],arm_dir,flight_weight)
			turn_walking_segment(rig,joints["forearm"+side],joints["hand"+side],arm_dir+Vector3(0.,.03,.30),flight_weight)
		if planted_jump_feet.has(side):plant_falling_foot(rig,side,planted_jump_feet[side])
	for i in 16:
		tilt_joint(rig,"skirt.hem.%02d"%i,.04*jump_float*cos(TAU*i/16.),.04*jump_float*sin(TAU*i/16.))

func apply_falling_pose(rig:Skeleton3D) -> void:
	var w:=freefall
	if w>.001:
		for key in ["spine","chest","neck","head"]:
			var id:int=joints[key]
			var r:=rig.get_bone_global_pose(id)*rig.get_bone_global_rest(id).affine_inverse()
			var incline:=atan2(r.basis.y.z,r.basis.y.y)
			var goal:float={"spine":12., "chest":21., "neck":35., "head":52.}[key]
			tilt_joint(rig,key,(deg_to_rad(goal)-incline)*w,0.)
		for side in [".l",".r"]:
			var sign_side:=1. if side==".l" else -1.
			var flutter:=sin(clock*6.2+sign_side*.9)
			var aim:=Vector3(sign_side*1.37,-1.,.45+.045*flutter).normalized()
			var fore:=Vector3(sign_side*.88,-.44,.78+.05*flutter).normalized()
			turn_walking_segment(rig,joints["upperarm"+side],joints["forearm"+side],aim,w)
			turn_walking_segment(rig,joints["forearm"+side],joints["hand"+side],fore,w)
			turn_walking_segment(rig,joints["hand"+side],joints["middle"+side],(fore+Vector3.DOWN*.22).normalized(),w)
			var leg:=Vector3(sign_side*.12,-1.,.03+sign_side*.23).normalized()
			turn_walking_segment(rig,joints["thigh"+side],joints["shin"+side],leg,w)
			turn_walking_segment(rig,joints["shin"+side],joints["foot"+side],Vector3(sign_side*.06,-1.,-.31+sign_side*.12).normalized(),w)
			tilt_joint(rig,"backhair"+side,(-.43+.065*flutter)*w,sign_side*.25*w)
			tilt_joint(rig,"hairends"+side,(-.51+.09*flutter)*w,sign_side*.28*w)
		tilt_joint(rig,"braid",-.40*w,.27*w)
		for sector in 16:
			var angle:=TAU*sector/16.
			var axis:=Vector3(cos(angle),0.,-sin(angle))
			for band in ["fold","hem"]:
				var bone:int=joints["skirt."+band+".%02d"%sector]
				var pose:=rig.get_bone_global_pose(bone)
				var lift:=(.15 if band=="fold" else .27)*w*(.88+.12*sin(clock*5.3+angle))
				pose.basis=Basis(Vector3.DOWN.cross(axis).normalized(),lift)*pose.basis
				rig.set_bone_global_pose(bone,pose)
	if landing_compression>.001:
		# The authored Drop already plants both shoes. Let the pelvis load the legs while the soles stay put.
		var feet_before:Dictionary={}
		for side in [".l",".r"]:feet_before[side]=rig.get_bone_global_pose(joints["foot"+side])
		var hip:int=joints.hips
		var hips_pose:=rig.get_bone_global_pose(hip)
		hips_pose.origin+=Vector3(0,-.105,-.023)*landing_compression
		rig.set_bone_global_pose(hip,hips_pose)
		for side in [".l",".r"]:plant_falling_foot(rig,side,feet_before[side])
		tilt_joint(rig,"chest",.13*landing_compression,0.)
		tilt_joint(rig,"hat",.05*landing_compression,0.)
		tilt_joint(rig,"upperarm.r",-.16*landing_compression,.075*landing_compression)

func plant_falling_foot(rig:Skeleton3D,side:String,target:Transform3D) -> void:
	var thigh:int=joints["thigh"+side];var shin:int=joints["shin"+side];var foot:int=joints["foot"+side]
	var h:=rig.get_bone_global_pose(thigh).origin
	var k:=rig.get_bone_global_pose(shin).origin
	var a:=rig.get_bone_global_pose(foot).origin
	var l1:=h.distance_to(k);var l2:=k.distance_to(a)
	var aim:=h.direction_to(target.origin)
	var distance:=clampf(h.distance_to(target.origin),absf(l1-l2)+.001,l1+l2-.0001)
	var base:=(l1*l1-l2*l2+distance*distance)/(2.*distance)
	# Anatomically constrain knee pole forward (+Z in Marisa rig space) so knees can never invert backward.
	var fwd:=Vector3.BACK.slide(aim)
	if fwd.length_squared()<.0001:fwd=Vector3(0.,0.,1.)
	fwd=fwd.normalized()
	var pole:=(k-h).slide(aim)
	if pole.length_squared()<.0001 or pole.dot(fwd)<.25:
		pole=(pole.normalized()*.35+fwd*.85).slide(aim) if pole.length_squared()>.0001 else fwd
	if pole.length_squared()<.0001:pole=fwd
	var knee:=h+aim*base+pole.normalized()*sqrt(maxf(.000001,l1*l1-base*base))
	turn_walking_segment(rig,thigh,shin,h.direction_to(knee),1.)
	turn_walking_segment(rig,shin,foot,rig.get_bone_global_pose(shin).origin.direction_to(target.origin),1.)
	var final_foot:=rig.get_bone_global_pose(foot)
	final_foot.basis=target.basis
	rig.set_bone_global_pose(foot,final_foot)

func lap_height(pos:Vector3) -> float:
	var texel:=(Vector2(pos.x,pos.z)+Vector2(.5,.5))*64.-Vector2(.5,.5)
	if texel.x<0. or texel.y<0. or texel.x>62. or texel.y>62.:return 0.
	var ix:=Vector2i(texel)
	var sub:=texel-Vector2(ix)
	var heights:=Vector2.ZERO
	for k in 2:
		var frame:=mini(239,floori(floor_frame)+k)
		var at:=Vector2i(frame%16,frame/16)*64+ix
		var low:=lerpf(LAP_FIELD.get_pixelv(at).r,LAP_FIELD.get_pixelv(at+Vector2i.RIGHT).r,sub.x)
		var high:=lerpf(LAP_FIELD.get_pixelv(at+Vector2i.DOWN).r,LAP_FIELD.get_pixelv(at+Vector2i.ONE).r,sub.x)
		heights[k]=lerpf(low,high,sub.y)*.98
	return lerpf(heights.x,heights.y,fposmod(floor_frame,1.))

func rest_palms_on_lap(rig:Skeleton3D) -> void:
	if floor_hand<.015:return
	for side in [".l",".r"]:
		var w:int=joints["hand"+side]
		var wrist:=rig.get_bone_global_pose(w)
		var finger:=rig.get_bone_global_pose(joints["middle"+side]).origin
		var local_dir:=(finger-wrist.origin).normalized()
		var horizontal:=Vector3(local_dir.x,0.,local_dir.z).normalized()
		var surface:=lap_height(finger)
		if surface<.015 or finger.y>surface+.14:continue
		var follow:=floor_hand*(1.-smoothstep(.075,.14,finger.y-surface))
		var pitch:=clampf((lap_height(finger+horizontal*.05)-surface)/.05,-.36,.22)-.10
		var tangent:=(horizontal+Vector3.UP*pitch).normalized()
		var to_cloth:=Quaternion.IDENTITY.slerp(Quaternion(local_dir,tangent),follow*.90)
		wrist.basis=Basis(to_cloth)*wrist.basis
		rig.set_bone_global_pose(w,wrist)
		var rise:=0.
		for name in ["hand","thumbtip","index","indextip","middletip","ringtip","littletip"]:
			var tip:=rig.get_bone_global_pose(joints[name+side]).origin
			rise=maxf(rise,lap_height(tip)+(.019 if name.ends_with("tip") else .010)-tip.y)
		wrist.origin.y+=minf(.155,rise)*follow
		keep_grip(rig,side,wrist)

func clear_folded_fingers(rig:Skeleton3D) -> void:
	if motion not in ["FloorDown","FloorSit","FloorUp"]:return
	var frame:=floori(floor_frame)
	for i in 2:
		var sample:=LAP_CLEARANCE.get_pixel(i,frame).lerp(LAP_CLEARANCE.get_pixel(i,mini(239,frame+1)),floor_frame-frame)
		var lift:=Vector3(sample.r,sample.g,sample.b)
		if i==1:
			# Keep the right hand clear as it passes over the tucked shoe.
			var pass_by:=smoothstep(37.,51.,floor_frame)*(1.-smoothstep(59.,72.,floor_frame))
			pass_by+=smoothstep(174.,184.,floor_frame)*(1.-smoothstep(190.,202.,floor_frame))
			lift+=Vector3(-.078,.066,.022)*pass_by
		if lift.length_squared()<.000025:continue
		var side:String=[".l",".r"][i]
		var hand:=rig.get_bone_global_pose(joints["hand"+side])
		hand.origin+=lift
		keep_grip(rig,side,hand)

func skirt_radius(slice:int,column:float,row:float) -> float:
	var left:=floori(column)%64
	var right:=(left+1)%64
	var low:=floori(row)
	var high:=mini(low+1,24)+25*slice
	low+=25*slice
	var r1:=lerpf(STANDING_SKIRT.get_pixel(left,low).r,STANDING_SKIRT.get_pixel(right,low).r,column-floorf(column))
	var r2:=lerpf(STANDING_SKIRT.get_pixel(left,high).r,STANDING_SKIRT.get_pixel(right,high).r,column-floorf(column))
	return lerpf(r1,r2,row-floorf(row))

func skirt_clearance(point:Vector3,padding:float) -> Vector2:
	if point.y<.49 or point.y>1.06:return Vector2.ZERO
	var radial:=Vector2(point.x,point.z)
	var column:=fposmod(radial.angle()/TAU,1.)*64.
	var row:=clampf((point.y-.49)/.57*24.,0.,24.)
	var radius:=skirt_radius(0,column,row)
	if motion in ["Walk","Run"]:
		var cycle:=phase*12.
		var first:=13 if motion=="Run" else 1
		var a:=skirt_radius(first+floori(cycle)%12,column,row)
		var b:=skirt_radius(first+(floori(cycle)+1)%12,column,row)
		radius=maxf(radius,lerpf(a,b,fposmod(cycle,1.)))
	var depth:=maxf(0.,radius+padding-radial.length())
	return radial.normalized()*depth

func clear_standing_hands(rig:Skeleton3D,dt:float) -> void:
	if motion not in ["Idle","Walk","Run","HatIdle"]:return
	var hip:int=joints.hips
	var pelvis:=rig.get_bone_global_pose(hip)*rig.get_bone_global_rest(hip).affine_inverse()
	var to_rest:=pelvis.affine_inverse()
	var strolling:=motion=="Walk"
	settle_walking_folds(rig,to_rest,pelvis,strolling,dt)
	if strolling:resolve_drape(rig,dt)
	for side in [".l",".r"]:
		var wrist:=rig.get_bone_global_pose(joints["hand"+side])
		if (to_rest*wrist.origin).y>1.14:
			if not strolling:stash_walking_entry(rig,side)
			continue
		if strolling:
			avoid_walking_cloth(rig,side,pelvis,to_rest,dt)
			continue
		var padding:=.010 if motion=="Idle" else .037
		var offset:=skirt_clearance(to_rest*wrist.origin,padding)
		for digit in ["thumb","index","middle","ring","little"]:
			var base:=to_rest*rig.get_bone_global_pose(joints[digit+side]).origin
			var tip:=to_rest*rig.get_bone_global_pose(joints[digit+"tip"+side]).origin
			for correction in [skirt_clearance(base,padding*.84),skirt_clearance(tip,padding*.81),skirt_clearance(tip+(tip-base)*.80,padding*.73)]:
				if correction.length_squared()>offset.length_squared():offset=correction
		if offset.length_squared()>.000001:
			wrist.origin+=pelvis.basis*Vector3(offset.x,0.,offset.y)
			keep_grip(rig,side,wrist)
		stash_walking_entry(rig,side)

func stash_walking_entry(rig:Skeleton3D,side:String) -> void:
	for name in ["upperarm","forearm","hand"]:
		var idx:int=joints[name+side]
		walk_entry_arms[idx]=rig.get_bone_pose_rotation(idx)

# This full skirt reaches beyond the relaxed hand at hip height. A passing hand
# catches a broad fold, which gives towards the leg and opens again after it passes.
func settle_walking_folds(rig:Skeleton3D,to_rest:Transform3D,pelvis:Transform3D,strolling:bool,dt:float) -> void:
	if walk_folds.is_empty():walk_folds.resize(16)
	var pressure:=[Vector2.ZERO,Vector2.ZERO]
	if strolling:
		for slot in 2:
			var side:= ".l" if slot==0 else ".r"
			for finger in ["thumb","index","middle","ring","little"]:
				var knuckle:=to_rest*rig.get_bone_global_pose(joints[finger+side]).origin
				var joint:=to_rest*rig.get_bone_global_pose(joints[finger+"tip"+side]).origin
				for p:Vector3 in [knuckle,joint,joint+.80*(joint-knuckle)]:
					var needed:=skirt_clearance(p,.014)
					if needed.length_squared()>pressure[slot].length_squared():pressure[slot]=needed
	for sector in 16:
		var theta:=TAU*sector/16.
		var outward:=Vector2(cos(theta),-sin(theta))
		var wanted:=0.
		for load:Vector2 in pressure:
			if load.length_squared()<.000001:continue
			var alignment:=outward.dot(load.normalized())
			wanted=maxf(wanted,minf(.033,load.length())*smoothstep(.12,.83,alignment))
		var pressed:=lerpf(walk_folds[sector],wanted,1.-exp(-dt*(34. if wanted>walk_folds[sector] else 11.)))
		pressed=minf(pressed,.033)
		walk_folds[sector]=pressed
		var lead:=0.
		if strolling and outward.y>.15:
			for side in [".l",".r"]:
				var knee:=to_rest*rig.get_bone_global_pose(joints["shin"+side]).origin
				var advance:=smoothstep(.045,.195,knee.z)
				var alignment:=outward.dot(Vector2(knee.x,knee.z).normalized())
				lead=maxf(lead,advance*smoothstep(.38,.91,alignment))
		if pressed<.0003 and lead<.001:continue
		for band in 3:
			# Maintain room for the advancing knee as the fold above it gives under the fingers.
			var weight:float=WALK_FOLD_RESPONSE[band]
			var key:int=joints["skirt."+BANDS[band]+".%02d"%sector]
			var pose:=rig.get_bone_global_pose(key)
			pose.origin+=pelvis.basis*Vector3(-outward.x,-.09,-outward.y)*pressed*weight
			var release:float=[.019,.012,.031][band]*lead
			pose.origin+=pelvis.basis*Vector3(outward.x*release,0.,outward.y*release)
			rig.set_bone_global_pose(key,pose)

func avoid_walking_cloth(rig:Skeleton3D,side:String,pelvis:Transform3D,to_rest:Transform3D,dt:float) -> void:
	var slot:=0 if side==".l" else 1
	var touch:=Vector2.ZERO
	var fingertip:=Vector3.ZERO
	for name in ["thumb","index","middle","ring","little"]:
		var base:=rig.get_bone_global_pose(joints[name+side]).origin
		var tip:=rig.get_bone_global_pose(joints[name+"tip"+side]).origin
		var end:=tip+.80*(tip-base)
		var point:=to_rest*end
		var gap:=skirt_clearance(point,.006)
		if gap.length_squared()>.000001:
			var cell:=fposmod(atan2(-point.z,point.x)/TAU,1.)*16.
			var relieved:=lerpf(walk_folds[floori(cell)%16],walk_folds[(floori(cell)+1)%16],fposmod(cell,1.))
			gap=gap.normalized()*maxf(0.,gap.length()*.94-.006-.36*relieved)
		if gap.length_squared()>touch.length_squared():
			touch=gap
			fingertip=end
	var eased:Vector2=walk_avoid[slot].lerp(touch.limit_length(.006),1.-exp(-18.*dt))
	walk_avoid[slot]=eased
	if touch.length_squared()<.000001 or eased.length_squared()<.0000001:return
	var wrist:int=joints["hand"+side]
	var pose:=rig.get_bone_global_pose(wrist)
	var finger:=fingertip-pose.origin
	var slip:=pelvis.basis*Vector3(eased.x,0.,eased.y)
	pose.basis=Basis(Quaternion(finger.normalized(),(finger+slip.slide(finger.normalized())).normalized()))*pose.basis
	rig.set_bone_global_pose(wrist,pose)

# Ease the existing hem around both knees, then let the right side settle
# over the turned ankle. Keep the hips, feet and contact animation intact.
func ease_floor_hem(rig:Skeleton3D) -> void:
	var folded:=smoothstep(41.,65.,floor_frame)*(1.-smoothstep(176.,200.,floor_frame))
	var bend:=smoothstep(8.,24.,floor_frame)*(1.-smoothstep(40.,58.,floor_frame))
	bend+=smoothstep(183.,200.,floor_frame)*(1.-smoothstep(216.,232.,floor_frame))
	if maxf(folded,bend)<.001:return
	# Advancing knee, then along the line of the tucked shins.
	const OVER_KNEE:=[Vector3(-.03,0.,0.),Vector3(-.091,0.,.022),Vector3(-.16,0.,.056),Vector3(-.179,.031,.102),
		Vector3(-.148,.045,.177),Vector3(-.024,.050,.148),Vector3(.046,.015,.09),Vector3(.04,0.,.06),Vector3(.015,0.,.013)]
	const OVER_SHOE:=[Vector3(-.046,-.016,0.),Vector3(-.082,-.016,.008),Vector3(-.152,-.025,.062),
		Vector3(-.141,-.022,.133),Vector3(-.064,-.01,.087),Vector3(-.037,0.,.051),Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	for i in range(7,16):
		var arc:Vector3=OVER_SHOE[i-7]*folded+OVER_KNEE[i-7]*bend
		for band in ["fold","hem"]:
			var id:int=joints["skirt."+band+".%02d"%i]
			var pose:=rig.get_bone_global_pose(id)
			pose.origin+=arc*(.28 if band=="fold" else 1.)
			rig.set_bone_global_pose(id,pose)

func resolve_drape(rig: Skeleton3D,dt: float) -> void:
	if not joints.has("hips") or not joints.has("skirt.hem.15"):return
	var pelvis:Transform3D=rig.get_bone_global_pose(joints.hips)
	var rest:Transform3D=rig.get_bone_global_rest(joints.hips)
	var unwind:=rest.basis*pelvis.basis.inverse()
	var inverse:=unwind.inverse()
	var probes:=PackedVector4Array()
	for side in [".l",".r"]:
		var upper:Vector3=rest.origin+unwind*(rig.get_bone_global_pose(joints["thigh"+side]).origin-pelvis.origin)
		var knee:Vector3=rest.origin+unwind*(rig.get_bone_global_pose(joints["shin"+side]).origin-pelvis.origin)
		var ankle:Vector3=rest.origin+unwind*(rig.get_bone_global_pose(joints["foot"+side]).origin-pelvis.origin)
		for section in 2:
			var begin:=upper if section==0 else knee
			var end:=knee if section==0 else ankle
			for sample in 9:
				var blend:=float(sample)/8.
				var pen:=begin.lerp(end,blend)
				var radius:=lerpf(.079,.067,blend) if section==0 else lerpf(.067,.051,blend)
				probes.append(Vector4(pen.x,pen.y,pen.z,radius))
	for band in 3:
		var requests:=PackedFloat32Array()
		requests.resize(16)
		for sector in 16:
			var angle:=float(sector)*TAU/16.
			var axis:=Vector2(cos(angle),-sin(angle))
			var key:String="skirt."+str(BANDS[band])+".%02d"%sector
			var index:int=joints[key]
			var center:=rest.origin+unwind*(rig.get_bone_global_pose(index).origin-pelvis.origin)
			var ref:=rig.get_bone_global_rest(index).origin
			var known:float=SURFACE[band][sector]+Vector2(center.x-ref.x,center.z-ref.z).dot(axis)
			for probe in probes:
				var dy:=maxf(0,absf(probe.y-center.y)-.021)
				var planar:=Vector2(probe.x,probe.z)
				var projection:=planar.dot(axis)
				var radius:=probe.w+(.016*floor_hand if sector>=9 and sector<=13 else 0.)
				var disc:=radius*radius-dy*dy-maxf(0,planar.length_squared()-projection*projection)
				if disc>0 and projection>0:
					requests[sector]=maxf(requests[sector],clampf(projection+sqrt(disc)+.009-known,0,.073+.018*floor_hand))
		for sector in 16:
			var needed:=maxf(requests[sector],.42*maxf(requests[(sector+1)%16],requests[(sector+15)%16]))
			var slot:=band*16+sector
			settled[slot]=maxf(needed,settled[slot]-dt*.35)
			if settled[slot]<.00015:continue
			if needed>.0008:contact_samples+=1
			largest_residual=maxf(largest_residual,settled[slot])
			var angle:=float(sector)*TAU/16.
			var index:int=joints["skirt."+str(BANDS[band])+".%02d"%sector]
			var rear:=smoothstep(.18,.9,sin(angle))
			var walking:=motion in ["Walk","Idle","HatIdle"] and seat_mix<.01 and floor_hand<.01
			var yield_out:=1.-.21*rear if walking else 1.
			var rise:=.36-.24*rear if walking else .36
			var correction:Vector3=inverse*Vector3(cos(angle)*yield_out,rise,-sin(angle)*yield_out)*settled[slot]
			var local_delta:Vector3=pelvis.basis.inverse()*correction
			rig.set_bone_pose_position(index,rig.get_bone_pose_position(index)+local_delta)

func set_flight_sample(dt:float,acceleration:float,speed:float,lean:float,tilt:float,seated:bool) -> void:
	seat_mix=move_toward(seat_mix,1. if seated else 0.,dt*(6.2 if seated else 9.))
	speed_air=lerpf(speed_air,speed,1.-exp(-dt*5.9))
	var target:=Vector3(acceleration*.91+speed*.25,lean*1.66,tilt)
	var step:=minf(dt,.035)
	spring_velocity+=((target-springs)*80.-spring_velocity*12.9)*step
	springs+=spring_velocity*step
	secondary_rate+=((springs-secondary)*66.-secondary_rate*14.6)*step
	secondary+=secondary_rate*step
	load_fore=springs.x
	load_side=springs.y
	lift_air=springs.z
	peak_spring=maxf(peak_spring,springs.length())

func tilt_joint(rig:Skeleton3D,key:String,ax:float,az:float,yaw_angle:float=0.) -> void:
	if not joints.has(key):return
	var index:int=joints[key]
	var tr:=rig.get_bone_global_pose(index)
	var turn:=Basis(Vector3.UP,yaw_angle)*Basis(Vector3.BACK,az)*Basis(Vector3.RIGHT,ax)
	tr.basis=turn*tr.basis
	rig.set_bone_global_pose(index,tr)

# Build the knee hinge in skeleton space before mapping it onto each imported bone.
# Both knee and ankle stay on the same side of the broom during the side-saddle tuck.
func riding_segment(rig:Skeleton3D,index:int,child:int,direction:Vector3,hinge:Vector3,weight:float) -> void:
	var bind:=rig.get_bone_global_rest(index)
	var rest_axis:=(rig.get_bone_global_rest(child).origin-bind.origin).normalized()
	var bind_x:=Vector3.RIGHT.slide(rest_axis).normalized()
	var rest_frame:=Basis(bind_x,-rest_axis,bind_x.cross(-rest_axis))
	var posed_frame:=Basis(hinge,-direction,hinge.cross(-direction))
	var pose:=rig.get_bone_global_pose(index)
	var target:=(posed_frame*rest_frame.transposed()*bind.basis).orthonormalized()
	pose.basis=pose.basis.orthonormalized().slerp(target,weight)
	rig.set_bone_global_pose(index,pose)

func support_riding_legs(rig:Skeleton3D,weight:float) -> void:
	if weight<.001:return
	for side in [".l",".r"]:
		var outer:bool=side==".l"
		var sway:=clampf(secondary.y,-.7,.7)
		var gust:=.022*sin(clock*3.4+(.68 if outer else 0.))
		var thigh:=Vector3((.48 if outer else .65)+sway*.083,-.79,-.22-.16*trim_pressure+.16*braking+.085*charge_pose-.20*sling_release).normalized()
		var calf:=Vector3(-.045+sway*.090,-.49+.085*trim_pressure-gust-.14*braking+.15*charge_pose-.055*sling_release,-.87+gust).normalized()
		var hinge:=thigh.cross(calf).normalized()
		var a:int=joints["thigh"+side];var b:int=joints["shin"+side];var c:int=joints["foot"+side]
		riding_segment(rig,a,b,thigh,hinge,weight)
		riding_segment(rig,b,c,calf,hinge,weight)
		var foot:=rig.get_bone_global_pose(c)
		var toe:=Basis(Vector3.UP,.22 if outer else .15)*Basis(Vector3.RIGHT,.24+.15*trim_pressure+.04*sin(clock*3.4-.5))*rig.get_bone_global_rest(c).basis
		foot.basis=foot.basis.orthonormalized().slerp(toe.orthonormalized(),weight)
		rig.set_bone_global_pose(c,foot)

func aim_bone(rig:Skeleton3D,key:int,child:int,to:Vector3) -> void:
	var pose:=rig.get_bone_global_pose(key)
	var old:=rig.get_bone_global_pose(child).origin-pose.origin
	var next:=to-pose.origin
	if old.length_squared()<.000001 or next.length_squared()<.000001:return
	pose.basis=Basis(Quaternion(old.normalized(),next.normalized()))*pose.basis
	rig.set_bone_global_pose(key,pose)

# Rotate the clavicle if the wrist lies outside the two-link arm's reach.
# The three original bone lengths and the saddle contact stay fixed.
func reach_riding_grip(rig:Skeleton3D,target:Vector3) -> void:
	var key:int=joints["clavicle.l"]
	var upper:int=joints["upperarm.l"]
	var c:=rig.get_bone_global_pose(key).origin
	var s:=rig.get_bone_global_pose(upper).origin
	var e:=rig.get_bone_global_pose(joints["forearm.l"]).origin
	var w:=rig.get_bone_global_pose(joints["hand.l"]).origin
	var a:=s.distance_to(e);var b:=e.distance_to(w)
	var arm_reach:=clampf(s.distance_to(target),sqrt(a*a+b*b-2.*a*b*cos(deg_to_rad(45.)))+.001,a+b-.007)
	if absf(arm_reach-s.distance_to(target))<.0005:return
	var span:=c.distance_to(target);var collar:=c.distance_to(s)
	if span<.001 or collar<.001:return
	var axis:=c.direction_to(target)
	var along:=clampf((span*span+collar*collar-arm_reach*arm_reach)/(2.*span),-collar,collar)
	var plane:=(s-c).slide(axis).normalized()
	aim_bone(rig,key,upper,c+axis*along+plane*sqrt(maxf(0.,collar*collar-along*along)))

# Bind-space point sampled on the right front rim of the felt mesh.
const HAT_BRIM_RIGHT:=Vector3(-.26557404,1.5366241,.10838331)
func right_brim(rig:Skeleton3D) -> Vector3:
	var hat:int=joints.hat
	return rig.get_bone_global_pose(hat)*rig.get_bone_global_rest(hat).affine_inverse()*HAT_BRIM_RIGHT

func shape_charge_torso(rig:Skeleton3D,weight:float) -> void:
	if weight<=.001:return
	var axis:=rig.get_bone_global_pose(joints.neck).origin-rig.get_bone_global_pose(joints.spine).origin
	tilt_joint(rig,"spine",wrapf(deg_to_rad(36.)-atan2(axis.z,axis.y),-PI,PI)*weight,0.)

func keep_grip(rig:Skeleton3D,suffix:String,target:Transform3D,pole:Vector3=Vector3.ZERO,guide_weight:float=0.) -> void:
	var u:int=joints["upperarm"+suffix];var e:int=joints["forearm"+suffix];var w:int=joints["hand"+suffix]
	var sh:=rig.get_bone_global_pose(u).origin;var old:=rig.get_bone_global_pose(e).origin;var hand:=rig.get_bone_global_pose(w).origin
	var upper:=old.distance_to(sh);var fore:=old.distance_to(hand);var direction:=(target.origin-sh).normalized()
	var min_bend:=deg_to_rad(45.)
	var min_reach:=sqrt(upper*upper+fore*fore-2.*upper*fore*cos(min_bend))
	var distance:=clampf(sh.distance_to(target.origin),min_reach,upper+fore-.006)
	var along:=(upper*upper-fore*fore+distance*distance)/(2.*distance)
	var elbow_plane:=(old-sh).slide(direction)
	if elbow_plane.length_squared()<.00002:
		elbow_plane=Vector3(.33 if suffix==".l" else -.33,-.3,-.8).slide(direction)
	var side:=elbow_plane.normalized()
	if guide_weight>.001:
		var outward:=pole.slide(direction)
		if outward.length_squared()>.00001:
			side=side.slerp(outward.normalized(),guide_weight).normalized()
	aim_bone(rig,u,e,sh+direction*along+side*sqrt(maxf(0.,upper*upper-along*along)))
	aim_bone(rig,e,w,sh+direction*distance)
	var final:=rig.get_bone_global_pose(w);final.basis=target.basis;rig.set_bone_global_pose(w,final)

func relaxed_reach(rig:Skeleton3D) -> void:
	if motion in ["Walk","Run","Jump"]:return
	for side in [".l",".r"]:
		if side==".r" and seat_mix>.002 and maxf(charge_pose,diving_weight)>.002:continue
		var upper:=rig.get_bone_global_pose(joints["upperarm"+side]).origin
		var elbow:=rig.get_bone_global_pose(joints["forearm"+side]).origin
		var wrist:=rig.get_bone_global_pose(joints["hand"+side])
		var a:=upper.distance_to(elbow);var b:=elbow.distance_to(wrist.origin)
		var current:=upper.distance_to(wrist.origin)
		var lo:=deg_to_rad(47.);var hi:=deg_to_rad(161.)
		if motion=="Idle":lo=deg_to_rad(158.);hi=deg_to_rad(166.)
		elif motion.begins_with("Floor"):hi=deg_to_rad(155.)
		var required:=clampf(current,sqrt(a*a+b*b-2.*a*b*cos(lo)),sqrt(a*a+b*b-2.*a*b*cos(hi)))
		if absf(current-required)<.00025:continue
		wrist.origin=upper+upper.direction_to(wrist.origin)*required
		keep_grip(rig,side,wrist)

func steady_upper_arm(rig:Skeleton3D,side:String) -> void:
	var joint:int=joints["upperarm"+side]
	var fore:int=joints["forearm"+side]
	var bind:=rig.get_bone_rest(joint).basis.get_rotation_quaternion()
	var rotation:=rig.get_bone_pose_rotation(joint)
	var q:=bind.inverse()*rotation
	if q.w<0.:q=-q
	var axis:=rig.get_bone_rest(fore).origin.normalized()
	var roll:=2.*atan2(Vector3(q.x,q.y,q.z).dot(axis),q.w)
	var healthy:=clampf(roll,-1.12,1.12)
	if absf(healthy-roll)<.001:return
	var chain:=rig.get_bone_global_pose(fore)
	rig.set_bone_pose_rotation(joint,(rotation*Quaternion(axis,(healthy-roll)*maxf(diving_weight,charge_pose))).normalized())
	rig.set_bone_global_pose(fore,chain)

func _process_modification_with_delta(delta: float) -> void:
	var rig := get_skeleton()
	if not rig: return
	if joints.is_empty():
		settled.resize(48)
		for index in rig.get_bone_count():
			joints[str(rig.get_bone_name(index)).to_lower().replace("_",".")] = index
		walk_body=rig.find_child("Marisa_Body",true,false) as MeshInstance3D
		if walk_body:original_garment=walk_body.mesh
	if walk_body:
		var wanted:Mesh=OPEN_WALK_HEM if motion=="Walk" or motion.begins_with("Floor") else original_garment
		if walk_body.mesh!=wanted:
			# Only the lining indices differ. Preserve the runtime portrait and cloth materials.
			var finishes:Array[Material]=[]
			for i in walk_body.mesh.get_surface_count():finishes.append(walk_body.get_surface_override_material(i))
			walk_body.mesh=wanted
			for i in finishes.size():walk_body.set_surface_override_material(i,finishes[i])
	apply_character_life(rig)
	follow_walking_shoulders(rig,delta)
	apply_falling_pose(rig)
	pose_ground_jump(rig)
	if stairs.game:stairs.apply(rig,self,delta)
	if attention_aim.length_squared()>.0000001:
		tilt_joint(rig,"neck",-.35*attention_aim.y,.35*attention_aim.z,.35*attention_aim.x)
		tilt_joint(rig,"head",-.65*attention_aim.y,.65*attention_aim.z,.65*attention_aim.x)
	var anchor:=Transform3D.IDENTITY
	var g:=seat_mix
	if g>.002:
		var left:=rig.get_bone_global_pose(joints["hand.l"])
		anchor=left
		if grip_point and grip_mix>.001:
			var palm_offset:=rig.get_bone_global_pose(joints["middle.l"]).origin-left.origin
			var target:=rig.to_local(grip_point.global_position)-palm_offset*.72
			anchor.origin=left.origin.lerp(target,grip_mix)
		var dive_torso:=diving_weight*(1.-charge_pose)
		var counter:=clampf(.027*spring_velocity.y,-.087,.087)
		tilt_joint(rig,"hips",(.045*load_fore+.021*lift_air+.045*diving_weight-.043*braking)*g,(-.066*load_side-counter)*g)
		tilt_joint(rig,"spine",(.075*load_fore+.26*dive_torso-.085*braking)*g,(.053*load_side-counter)*g)
		tilt_joint(rig,"chest",(.089*load_fore+.050*speed_air+.29*dive_torso-.12*braking)*g,.106*load_side*g,-.081*load_side*g)
		tilt_joint(rig,"neck",-.085*load_fore*g,-.045*load_side*g,.37*head_steer*g)
		tilt_joint(rig,"head",-.060*load_fore*g,-.10*load_side*g,(.079*load_side+.63*head_steer)*g)
		for k in [".l",".r"]:
			var phase:float=.0 if k==".l" else .69
			var stagger:float=(1.-smoothstep(.28,.49,speed_air))*(.048+.022*sin(clock*2.2))*(1. if k==".l" else -1.)
			tilt_joint(rig,"thigh"+k,(.065*charge_pose+.095*secondary.x+.115*speed_air+.20*diving_weight+stagger+.032*speed_air*sin(clock*3.1+phase))*g,.073*secondary.y*g)
			tilt_joint(rig,"shin"+k,(-.07*charge_pose+.12*secondary.x-.17*diving_weight+.028*sin(clock*4.8+phase)*speed_air)*g,-.032*secondary.y*g)
			tilt_joint(rig,"foot"+k,.070*load_fore*g+.036*sin(clock*4.8+.8+phase)*speed_air*g,.026*load_side*g)
			tilt_joint(rig,"backhair"+k,(speed_air*.17+load_fore*.11+.035*sin(clock*5.+phase))*g,.103*load_side*g)
			tilt_joint(rig,"hairends"+k,(speed_air*.20+.072*sin(clock*7.2-1.1+phase))*g,.15*load_side*g)
		support_riding_legs(rig,smoothstep(.01,.92,g))
		tilt_joint(rig,"spine",(-.13*sling_recoil+.09*sling_release)*g,-.31*roll_lag*g)
		tilt_joint(rig,"head",.08*charge_pose*g,0.)
		tilt_joint(rig,"chest",(.096*charge_pose-.16*sling_recoil+.11*sling_release)*g,-.29*roll_lag*g)
		tilt_joint(rig,"upperarm.l",.10*charge_pose*g,-.055*charge_pose*g)
		for tag in ["hat","braid","backhair.l","backhair.r"]:
			if joints.has(tag):tilt_joint(rig,tag,(-.06*charge_pose+.23*sling_recoil+.13*sling_release)*g,-.34*roll_lag*g)
		tilt_joint(rig,"upperarm.r",(-.18*speed_air-.16*load_fore-.44*sling_release)*g,-.30*load_side*g,.12*load_side*g-.32*sling_release*g)
		tilt_joint(rig,"forearm.r",(.11*load_fore+.025*sin(clock*4.4))*g,.14*load_side*g)
		tilt_joint(rig,"hand.r",(.15*lift_air+.043*sin(clock*4.2-.51))*g,.18*load_side*g)
	if motion=="Jump" and jump_apex>.001:
		var follow:=sin(jump_time*8.4-.9)*jump_apex
		tilt_joint(rig,"thigh.l",.041*follow,0.)
		tilt_joint(rig,"thigh.r",-.034*follow,0.)
		tilt_joint(rig,"shin.l",-.032*follow,0.)
		for sector in 16:
			var arc:=cos(TAU*sector/16.)
			tilt_joint(rig,"skirt.hem.%02d"%sector,.035*jump_apex+.013*follow*arc,0.)
	if motion!="Walk":resolve_drape(rig,delta)
	if motion.begins_with("Floor"):ease_floor_hem(rig)
	if stairs.game:stairs.constrain_soles(rig,self,delta)
	if (wind < .001 and g<.002) or motion.begins_with("Floor"):
		relaxed_reach(rig)
		clear_standing_hands(rig,delta)
		rest_palms_on_lap(rig)
		clear_folded_fingers(rig)
		return
	for tag in ["chest","neck","head","hat","braid"]:
		if not joints.has(tag): continue
		var index: int = joints[tag]
		var amount: float = {"chest":.17,"neck":-.13,"head":-.27,"hat":.17,"braid":.54}[tag]
		var flutter := sin(clock*(7.5 if tag=="hat" else 5.1)+index*.31)*(.012 if tag=="hat" else .020)*(1.+.87*trim_pressure)
		var soft:bool=tag in ["hat","braid"]
		var counter := Quaternion(Vector3.FORWARD,amount*(secondary.y*.65 if soft and g>.01 else bank))
		# Free fall owns torso and gaze direction; wind still lifts the braid and hat.
		var wind_weight:=1. if soft else 1.-freefall
		var follow := Quaternion(Vector3.RIGHT,(nod*amount+flutter*wind+cloth_air*amount*.40+hat_release*amount*.26)*wind_weight)
		rig.set_bone_pose_rotation(index,(rig.get_bone_pose_rotation(index)*counter*follow).normalized())
	for sector in 16:
		var radians := TAU*sector/16.0
		for tag in ["fold","hem"]:
			var bone_label: String = "skirt."+str(tag)+".%02d"%sector
			if not joints.has(bone_label): continue
			var index: int = joints[bone_label]
			var brush := wind*(.014+.014*sin(clock*7.6-radians*2.0))*(1.0 if tag=="hem" else .46)
			var sway := ((secondary.y*.65-roll_lag*1.9) if g>.01 else bank)*.041*cos(radians)
			rig.set_bone_pose_rotation(index,(rig.get_bone_pose_rotation(index)*Quaternion(Vector3.RIGHT,brush+sway+.052*sling_recoil*cos(radians))).normalized())

	if g>.002:
		shape_charge_torso(rig,smoothstep(.02,.94,charge_pose)*g)
		if grip_mix>.84:reach_riding_grip(rig,anchor.origin)
		keep_grip(rig,".l",anchor)
		if grip_point and grip_mix>.98:
			var palm:=rig.get_bone_global_pose(joints["hand.l"]).origin.lerp(rig.get_bone_global_pose(joints["middle.l"]).origin,.72)
			grip_error=rig.to_global(palm).distance_to(grip_point.global_position)
		if maxf(diving_weight,charge_pose)>.002:
			var press:=maxf(charge_pose,smoothstep(.10,.94,diving_weight))*(1.-sling_release)
			tilt_joint(rig,"clavicle.r",0.,-deg_to_rad(8.)*press)
			for f in ["thumb","index","middle","ring","little"]:
				var curl:float=.070 if f=="index" else .135 if f=="thumb" else .19
				tilt_joint(rig,f+".r",-.29*curl*press,-curl*press)
			var hat_space:=rig.get_bone_global_pose(joints.hat)*rig.get_bone_global_rest(joints.hat).affine_inverse()
			var hand:=rig.get_bone_global_pose(joints["hand.r"])
			var finger:=rig.get_bone_global_pose(joints["indextip.r"]).origin-hand.origin
			var tangent:=(hat_space.basis*Vector3(.74,.61,-.23)).normalized()
			var turn:=Quaternion.IDENTITY.slerp(Quaternion(finger.normalized(),tangent),press)
			hand.basis=Basis(turn)*hand.basis
			hand.origin=hand.origin.lerp(right_brim(rig)+hat_space.basis.y.normalized()*.003-tangent*finger.length(),press)
			var chest:=rig.get_bone_global_pose(joints.chest)*rig.get_bone_global_rest(joints.chest).affine_inverse()
			keep_grip(rig,".r",hand,(chest.basis*Vector3(-.90,-.45,.04)).normalized(),press*.89)
			steady_upper_arm(rig,".r")
	relaxed_reach(rig)
	clear_standing_hands(rig,delta)
