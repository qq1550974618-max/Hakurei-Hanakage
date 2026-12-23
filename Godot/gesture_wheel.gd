extends Control

# The four sectors are drawn in the same 820-unit coordinate space as the HUD.
# The rig pass runs after cloth, breathing and attention on the actual skeleton.
enum { GREET, FEINT, SIT, BROOM }
const NAMES := ["打招呼","？","坐下","站立"]
const GOLD := Color("efd398")
const INK := Color("14272b")
const PAPER := Color("fff4d7")
const RADIUS := 174.
const INNER := 59.
const HOLD_DELAY := .18
var z_time := -1.
const RUN_UP := .244
const FLIGHT_SPEED := 9.2
var game
var active := -1
var hover := -1
var elapsed := 0.
var opening := 0.
var previous_mouse := Input.MOUSE_MODE_CAPTURED
var before_hud := true
var return_eyes := false
var orbit := Vector4.ZERO
var aim := Vector3.ZERO
var starting_yaw := 0.
var planted_y := 0.
var takeoff_y := 0.
var stance: Array[Transform3D] = []
var grip := Vector3.ZERO
var release := -1.
var landed := -1.
var impact := -1.
var speed := 0.
var offsets := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
var can_sit := false
var cursor := Vector2.ZERO

class MotionPass extends SkeletonModifier3D:
	var wheel
	func _process_modification_with_delta(_dt:float) -> void:
		if wheel.active>=0:wheel.pose(get_skeleton())

func install(scene) -> void:
	game=scene
	name="GestureWheel"
	hide()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	game.ui_root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer:=MotionPass.new()
	layer.name="GroundGestures"
	layer.wheel=self
	game.skeleton.add_child(layer)
	set_process(false)

# Relative input works with the captured gameplay mouse. Keep a finite thumb
# travel so quick flicks cannot miss the outer edge, and let centre cancel.
func point(offset:Vector2) -> void:
	cursor=offset.limit_length(RADIUS-10.)
	hover=-1 if cursor.length_squared()<22.*22. else posmod(roundi((cursor.angle()+PI*.5)/(PI*.5)),4)
	queue_redraw()

func _process(dt:float) -> void:
	if opening<1.:
		opening=minf(1.,opening+dt*7.)
		queue_redraw()

func label(p:Vector2,txt:String,px:int,tint:Color) -> void:
	var font:Font=game.motion.get_theme_font("font")
	var at:=p-Vector2(260,0)+Vector2(0,round((font.get_ascent(px)-font.get_descent(px))*.5))
	draw_string_outline(font,at,txt,HORIZONTAL_ALIGNMENT_CENTER,520.,px,4,Color(.025,.045,.055,.54))
	draw_string(font,at,txt,HORIZONTAL_ALIGNMENT_CENTER,520.,px,tint)

func stroke(p:Vector2,points:Array,ink:Color,width:=2.) -> void:
	var path:=PackedVector2Array()
	for q in points:path.append(p+q)
	draw_polyline(path,ink,width,true)

func icon(p:Vector2,i:int,c:Color) -> void:
	match i:
		GREET:
			draw_circle(p+Vector2(-4,-8),4.7,c,false,2.,true)
			stroke(p,[Vector2(-13,11),Vector2(-12,6),Vector2(-8,1),Vector2(-1,1),Vector2(5,3),Vector2(10,-7)],c)
			stroke(p,[Vector2(0,4),Vector2(5,7),Vector2(9,5),Vector2(13,-4)],c)
			draw_arc(p+Vector2(7,-5),8.,-1.87,-.4,12,c,1.6,true)
			draw_arc(p+Vector2(7,-5),12.,-1.7,-.5,12,c,1.5,true)
		BROOM:
			stroke(p,[Vector2(10,-15),Vector2(-1,0)],c,2.6)
			stroke(p,[Vector2(-4,-1),Vector2(2,3),Vector2(-2,15),Vector2(-10,12),Vector2(-16,6),Vector2(-4,-1)],c)
			stroke(p,[Vector2(-7,1),Vector2(1,6)],c,1.45)
			stroke(p,[Vector2(-11,10),Vector2(-7,6)],c,1.4)
			stroke(p,[Vector2(-6,12),Vector2(-4,8)],c,1.4)
			draw_circle(p+Vector2(-9,-9),1.65,c,true,-1.,true)
		SIT:
			draw_circle(p+Vector2(0,-11),4.2,c,false,2.,true)
			stroke(p,[Vector2(-2,-4),Vector2(-6,5),Vector2(6,7),Vector2(8,11),Vector2(-13,11),Vector2(-8,7)],c)
			stroke(p,[Vector2(1,-4),Vector2(3,0),Vector2(10,4)],c)
			draw_line(p+Vector2(-15,15),p+Vector2(14,15),c,1.2,true)
		FEINT:
			for k in 3:
				var z:Vector2=p+[Vector2(-2,0),Vector2(11,-9),Vector2(-13,10)][k]
				var r:float=[13.,5.5,4.][k]
				var path:=PackedVector2Array()
				for j in 8:
					path.append(z+Vector2.UP.rotated(PI*j*.25)*r*(1. if j%2==0 else .31))
				draw_colored_polygon(path,c)

func _draw() -> void:
	var center:=size*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color(.012,.024,.03,.17*opening))
	var scale_in:=lerpf(.90,1.,1.-pow(1.-opening,3.))
	draw_set_transform(center,0.,Vector2.ONE*scale_in)
	draw_circle(Vector2(0,5),RADIUS+7,Color(0.,.025,.03,.27),true,-1.,true)
	draw_circle(Vector2.ZERO,RADIUS+4,Color(.038,.085,.10,.68),true,-1.,true)
	for i in 4:
		var chosen:=hover==i
		var faded:=i==SIT and not can_sit
		var tint:=Color("aca895") if faded else (PAPER if chosen else GOLD)
		var mid:float=i*PI*.5-PI*.5
		var start:=mid-PI*.25+.014
		var end:=mid+PI*.25-.014
		var outer:=RADIUS+(3. if chosen else 0.)
		var points:=PackedVector2Array()
		for k in 41:points.append(Vector2.RIGHT.rotated(lerpf(start,end,k/40.))*outer)
		for k in 41:points.append(Vector2.RIGHT.rotated(lerpf(end,start,k/40.))*INNER)
		draw_colored_polygon(points,Color("805138f5") if chosen and faded else (Color("376660f9") if chosen else Color("1e3436f2")))
		draw_arc(Vector2.ZERO,outer-2.,start,end,44,tint if chosen else Color(GOLD,.53),2.6 if chosen else 1.15,true)
		var spot:Vector2=offsets[i]*114.
		icon(spot-Vector2(0,15),i,tint)
		label(spot+Vector2(0,18),NAMES[i],24 if i==FEINT else 20,tint if faded else PAPER)
		label(offsets[i]*155.,str(i+1),13,Color(tint,.9))
	draw_circle(Vector2.ZERO,INNER-5,INK,true,-1.,true)
	draw_arc(Vector2.ZERO,INNER-5,0,TAU,90,Color(GOLD,.69),1.4,true)
	label(Vector2(0,-12),"Z",22,GOLD)
	label(Vector2(0,13),"动 作",16,PAPER)
	var hint:="按住 Z 选择    ·    松开执行    ·    右键取消"
	if hover==SIT and not can_sit:hint="请到平坦的地方坐下"
	elif hover<0 and active in [GREET,BROOM]:hint="松开 Z 结束动作    ·    右键取消"
	if hover>=0:
		var tip:=cursor.normalized()*(INNER+13.)
		draw_circle(tip,5.2,INK,true,-1.,true)
		draw_circle(tip,3.4,GOLD,true,-1.,true)
	label(Vector2(0,RADIUS+34),hint,16,PAPER)

func can_open() -> bool:
	if game.air.mounted or game.seated or game.awaiting_opening or active==FEINT:return false
	if game.setting_panel.visible or game.free_view.current or not game.body.is_on_floor():return false
	if game.air.jump_phase not in ["","recover"] or game.rain_cameo.elapsed>=0.:return false
	return game.guest.stage not in [game.guest.Act.FOOTFALL,game.guest.Act.BRIM]

func press_z() -> void:
	if can_open():z_time=0.

func show_menu() -> void:
	z_time=-1.
	previous_mouse=Input.mouse_mode
	before_hud=game.ui.visible
	game.ui.show()
	hover=-1
	opening=0.
	cursor=Vector2.ZERO
	can_sit=game.clear_ground_seat()
	game.roll_press=-1
	game.air.jump_buffer=0.
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	show()
	set_process(true)
	queue_redraw()

func close_menu(focus_lost:=false) -> void:
	z_time=-1.
	if not visible:return
	hide()
	set_process(false)
	game.ui.visible=before_hud
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if focus_lost else previous_mouse

func handle(event:InputEvent) -> bool:
	if z_time>=0.:
		if event is InputEventKey and not event.echo:
			var pending_key:Key=event.physical_keycode
			if pending_key==KEY_Z and not event.pressed:
				z_time=-1.
				if can_open():select(SIT)
				return true
			if event.pressed and pending_key==KEY_ESCAPE:
				z_time=-1.
				return true
			if event.pressed and (pending_key in [KEY_TAB,KEY_F,KEY_E,KEY_H,KEY_SPACE] or (pending_key>=KEY_1 and pending_key<=KEY_9)):
				z_time=-1.
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			z_time=-1.
			return true
	if visible:
		if event is InputEventMouseMotion:
			var delta:Vector2=event.screen_relative if event.screen_relative!=Vector2.ZERO else event.relative
			point(cursor+delta*(820./maxf(1.,get_window().size.y)))
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			close_menu()
		elif event is InputEventKey and not event.echo:
			var key:Key=event.physical_keycode
			if not event.pressed:
				if key==KEY_Z:
					var choice:=hover
					close_menu()
					if choice>=0:select(choice)
					elif active in [GREET,BROOM]:end_pose()
				return true
			match key:
				KEY_ESCAPE:close_menu()
				KEY_TAB:
					close_menu()
					return false
				KEY_F11:return false
				KEY_1,KEY_2,KEY_3,KEY_4:point(offsets[key-KEY_1]*110.)
				KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT:
					point(offsets[[KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT].find(key)]*110.)
		return true
	if active<0 or game.setting_panel.visible or game.free_view.current:return false
	if event is InputEventKey and event.pressed and not event.echo:
		var code:Key=event.physical_keycode
		if code==KEY_V:return_eyes=false
		if code==KEY_Z:
			if active==SIT:game.request_seat("Floor")
			elif active!=FEINT:press_z()
			return true
		if code==KEY_F or code==KEY_SPACE or code==KEY_E or (code>=KEY_1 and code<=KEY_9):
			if active==FEINT:return true
			if active!=SIT:finish()
	return false

func select(i:int) -> void:
	if not game.body.is_on_floor() or game.air.mounted or game.seated:return
	if game.air.jump_phase not in ["","recover"] or game.setting_panel.visible:return
	if i==SIT and not game.clear_ground_seat():return
	if active==BROOM and i==BROOM and release<0.:return
	if active>=0:finish()
	if i==SIT:
		game.request_seat("Floor")
		if not game.seated:return
	active=i
	elapsed=0.
	release=-1.
	landed=-1.
	impact=-1.
	speed=0.
	starting_yaw=game.figure.rotation.y
	aim=Vector3.BACK.rotated(Vector3.UP,starting_yaw)
	game.body.velocity=Vector3.ZERO
	game.air.jump_phase=""
	game.air.jump_buffer=0.
	game.idle_wait=0.
	return_eyes=game.first_person
	if return_eyes:
		orbit=Vector4(game.yaw,game.pitch,game.eye_pitch,game.distance)
		game.set_first_person(false)
		game.distance=3.45 if i==FEINT else (3.18 if i==BROOM else 2.75)
		game.pitch=.15 if i==FEINT else .105
		game.yaw=PI-starting_yaw if i==FEINT else -.34-starting_yaw
		game.hard_camera=true
	if i==BROOM:locate_ground()
	if i==FEINT:
		takeoff_y=game.body.position.y
		stance.clear()
		for suffix in [".l",".r"]:
			var joint:int=game.air.physics_cloth.joints["foot"+suffix]
			stance.append(game.skeleton.get_bone_global_pose(joint))

func end_pose() -> void:
	if release<0.:release=elapsed

func finish() -> void:
	if active==BROOM and not game.air.mounted:
		game.air.broom.hide()
		game.air.broom.transform=Transform3D.IDENTITY
	if active==FEINT:
		game.figure.rotation.y=starting_yaw
		game.body.floor_snap_length=.44
		game.body.velocity.x=0.
		game.body.velocity.z=0.
	if return_eyes:
		game.yaw=orbit.x
		game.pitch=orbit.y
		game.distance=orbit.w
		game.set_first_person(true)
		game.eye_pitch=orbit.z
		return_eyes=false
	active=-1

func locate_ground() -> void:
	var base:Vector3=game.figure.to_global(Vector3(.56,0,-.025))
	var q:=PhysicsRayQueryParameters3D.create(base+Vector3.UP*.38,base-Vector3.UP*.48)
	q.exclude=[game.body.get_rid()]
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(q)
	planted_y=0. if hit.is_empty() else game.figure.to_local(hit.position).y

func pose_gain() -> float:
	return smoothstep(.02,.37,elapsed)*(1.-smoothstep(0.,.28,elapsed-release) if release>=0. else 1.)

func plant_broom() -> void:
	# Rotate the original prop around its bristle tips. Its grip drives wrist IK.
	var broom:Node3D=game.air.broom
	var amount:=pose_gain()
	var tilt:=.036+.19*(1.-amount)+.006*sin(1.9*elapsed)
	var frame:=Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,-1.41+.14*(1.-amount))
	var tip:=Vector3(0.,.57,-1.608)
	var base:=Vector3(.56,planted_y+.018+.17*(1.-amount),-.025)
	var scale_prop:=.548*smoothstep(.04,.65,amount)
	broom.visible=scale_prop>.01
	if not broom.visible:return
	var facing:Basis=game.figure.basis
	broom.basis=(facing*frame).scaled(Vector3.ONE*scale_prop)
	broom.position=game.figure.position+facing*base-broom.basis*tip
	grip=game.figure.to_local(broom.to_global(Vector3(-.004,.851,.38)))

func tick(dt:float,moving:bool) -> void:
	if z_time>=0.:
		if not can_open():z_time=-1.
		else:
			z_time+=dt
			if z_time>=HOLD_DELAY:show_menu()
	if visible and (not game.body.is_on_floor() or game.air.mounted):close_menu()
	if active<0:return
	elapsed+=dt
	match active:
		SIT:
			if not game.seated:finish()
			elif moving and game.seat_phase=="hold":game.request_seat("Floor")
		GREET,BROOM:
			if moving or not game.body.is_on_floor():
				finish()
				return
			if active==GREET and elapsed>1.72:end_pose()
			if active==BROOM:plant_broom()
			if release>=0. and elapsed-release>=.28:finish()

# One collision capsule moves for the entire lunge. Never translate the figure
# independently of the player or rewind the body through scenery.
func rush(dt:float) -> float:
	var actor:CharacterBody3D=game.body
	var lift:=actor.velocity.y
	game.air.ground_begin(dt)
	actor.velocity.y=lift
	if elapsed<.13 or (landed>=0. and elapsed-landed>=.21):
		game.play_clip("Idle",1.)
	elif game.playing!="Sit":
		game.animator.play(game.clips["Sit"],.233)
		game.playing="Sit"
		game.animator.speed_scale=1.
	if elapsed<RUN_UP:
		actor.velocity=Vector3.DOWN*.35
		actor.move_and_slide()
		return 0.
	if elapsed-dt<RUN_UP:
		actor.floor_snap_length=0.
		actor.velocity.y=4.18
		game.fx.sound_contact("jump")
		speed=FLIGHT_SPEED
	if landed<0.:
		actor.velocity.y=maxf(-16.,actor.velocity.y-19.8*dt)
		if impact>=0.:speed=move_toward(speed,0.,dt*5.1)
		elif elapsed>RUN_UP+.43:speed=move_toward(speed,0.,dt*27.)
	else:
		actor.velocity.y=-.35
		speed=move_toward(speed,0.,dt*52.)
	actor.velocity.x=aim.x*speed
	actor.velocity.z=aim.z*speed
	# Probe a hand's breadth ahead of the capsule so the shoulder and hat
	# stay clear of shelves. Only a blocking face can trigger a rebound.
	if impact<0. and landed<0. and speed>0.:
		var probe:=KinematicCollision3D.new()
		if actor.test_move(actor.global_transform,actor.velocity*dt+aim*.215,probe,.002,false,4):
			for i in probe.get_collision_count():
				var n:=probe.get_normal(i)
				if absf(n.y)<.59 and n.dot(aim)<-.30:
					impact=elapsed
					speed=-5.95
					actor.velocity=aim*speed+Vector3.UP*3.67
					game.fx.sound_contact("land")
					break
	actor.move_and_slide()
	if landed<0. and actor.is_on_floor() and (impact<0. or elapsed-impact>.06) and actor.velocity.y<=.01:
		landed=elapsed
		actor.floor_snap_length=.44
		game.fx.sound_contact("land",true)
	if landed>=0. and elapsed-landed>.61:
		finish()
	elif elapsed>1.84 and landed<0.:
		# Hand control back to the normal fall/landing solver at a cliff.
		finish()
	return absf(speed)

func hand(rig:Skeleton3D,side:String,wrist:Vector3,rot:Basis,pole:Vector3,w:float) -> void:
	var driver=game.air.physics_cloth
	var start:=rig.get_bone_global_pose(driver.joints["hand"+side])
	var goal:=Transform3D(rot,wrist)
	driver.keep_grip(rig,side,start.interpolate_with(goal,w),pole,w)

func tilt(rig:Skeleton3D,key:String,delta:Basis) -> void:
	var id:int=game.air.physics_cloth.joints[key]
	var p:=rig.get_bone_global_pose(id)
	p.basis=delta*p.basis
	rig.set_bone_global_pose(id,p)

func fingers(rig:Skeleton3D,side:String,bend:float) -> void:
	for name_part in ["index","middle","ring","little"]:
		for part in [name_part,name_part+"tip"]:
			var id:int=game.air.physics_cloth.joints[part+side]
			var axis:=rig.get_bone_global_rest(id).basis.inverse()*Vector3.FORWARD
			var local:=rig.get_bone_pose_rotation(id)
			rig.set_bone_pose_rotation(id,local*Quaternion(axis.normalized(),bend*(1. if side==".l" else -1.)))

func welcome(rig:Skeleton3D,w:float) -> void:
	var phase:=TAU*2.25*(elapsed-.39)
	var stroke_weight:=smoothstep(.21,.49,elapsed)*(1.-smoothstep(1.47,1.79,elapsed))
	var sweep:=sin(phase)*stroke_weight
	var shoulder:=sin(phase-.7)*stroke_weight
	var breath:=sin(PI*minf(elapsed/2.,1.))
	tilt(rig,"spine",Basis(Vector3.BACK,(.075+.022*shoulder)*w))
	tilt(rig,"chest",Basis(Vector3.UP,(.18+.038*shoulder)*w))
	tilt(rig,"head",Basis(Vector3.RIGHT,(.08*breath+.046*shoulder)*w)*Basis(Vector3.BACK,-.15*w))
	var wrist:=Vector3(-.34+.078*sweep,1.433+.026*shoulder,.204+.027*cos(phase))
	var palm:=Basis(Vector3.BACK,-.48*sin(phase+.41)*stroke_weight)*Basis(Vector3.UP,.08)*Basis(Vector3.RIGHT,-.13)
	hand(rig,".r",wrist,palm,Vector3(-.82,-1.,-.31),w)
	fingers(rig,".r",-.26*w)
	tilt(rig,"upperarm.l",Basis(Vector3.BACK,.105*w)*Basis(Vector3.RIGHT,.09*w))

func rest_on_brush(rig:Skeleton3D,w:float) -> void:
	tilt(rig,"spine",Basis(Vector3.BACK,-.092*w))
	tilt(rig,"chest",Basis(Vector3.UP,.105*w))
	tilt(rig,"head",Basis(Vector3.BACK,.145*w)*Basis(Vector3.UP,-.085*w))
	# Local Y runs from the wrist to the knuckles, local Z is the back of the hand.
	var palm:=Basis(Vector3.UP,-.12)*Basis(Vector3.RIGHT,PI*.5)*Basis(Vector3.UP,-PI*.5)
	hand(rig,".l",grip+Vector3(.031,-.008,-.054),palm,Vector3(.22,-.95,-.65),w)
	fingers(rig,".l",.61*w)
	# Wrist follows the moving waist. Sweep the hand outside the skirt while
	# raising it, then rest the palm on the side with the elbow flared back.
	var hip:=rig.get_bone_global_pose(game.air.physics_cloth.joints.hips).origin
	var wrist:=hip+Vector3(-.144-.092*sin(PI*w),.181,.009+.065*sin(PI*w))
	var knuckles:=Vector3(.24,-.43,.87).normalized()
	var back:=Vector3.LEFT.slide(knuckles).normalized()
	var on_hip:=Basis(knuckles.cross(back),knuckles,back)
	hand(rig,".r",wrist,on_hip,Vector3(-1.,-.22,-.73),w)
	fingers(rig,".r",-.16*w)

func tumble(rig:Skeleton3D) -> void:
	var driver=game.air.physics_cloth
	var flight:=smoothstep(.13,.365,elapsed)
	var floor_time:=elapsed-landed if landed>=0. else -1.
	var hit:=elapsed-impact if impact>=0. else -1.
	var bump:=smoothstep(0.,.13,hit)*(1.-smoothstep(.14,.49,hit))
	var dip:=smoothstep(.02,.195,elapsed)*(1.-smoothstep(.21,.31,elapsed))
	var descent:=smoothstep(.15,.406,elapsed-RUN_UP) if impact<0. else smoothstep(.21,.45,hit)
	if landed>=0.:descent=lerpf(descent,1.,smoothstep(0.,.082,floor_time))
	var sit:=smoothstep(-.04,.093,floor_time)
	var recovery:=smoothstep(.165,.595,floor_time)
	var w:=flight*(1.-recovery)
	var turn:=smoothstep(.073,.327,elapsed)*(1.-smoothstep(.09,.55,floor_time))
	var pivot:=Basis(Vector3.UP,2.56*turn)
	# Keep the seated skirt and thighs in the same coordinate frame through
	# the hip-led turn. Flex at the spine and knees, not through the fabric.
	var pelvis:float=(-.47+.36*descent-.035*bump)*w
	var bank:=(-.14+.47*sit)*w
	var offset:=pivot*Basis(Vector3.BACK,bank)*Basis(Vector3.RIGHT,pelvis)
	var hip:int=driver.joints.hips
	var root:=rig.get_bone_global_pose(hip)
	root.basis=offset*root.basis
	root.origin=offset*root.origin
	root.origin.y=lerpf(root.origin.y-.105*dip,.52-.12*descent-.156*sit,w)
	rig.set_bone_global_pose(hip,root)
	tilt(rig,"spine",pivot*Basis(Vector3.RIGHT,(.94-.64*descent-.54*bump)*w+.25*dip)*pivot.inverse())
	tilt(rig,"chest",Basis(Vector3.UP,-.34*w))
	tilt(rig,"head",Basis(Vector3.UP,-.52*w)*Basis(Vector3.RIGHT,.13*w))
	for side in [".l",".r"]:
		var s:=1. if side==".l" else -1.
		var shin:int=driver.joints["shin"+side]
		var ankle:int=driver.joints["foot"+side]
		var calf:=Vector3(.03*s,-.51+.14*s+.19*bump,.8+.11*s)
		var knee:=rig.get_bone_global_pose(shin).origin
		var drop:=clampf((knee.y-.116)/.383,-.56,.98)
		var out:=Vector3(.045*s,-drop,sqrt(1.-drop*drop))
		calf=calf.normalized().slerp(out.normalized(),descent)
		driver.riding_segment(rig,shin,ankle,pivot*calf,pivot*Vector3.RIGHT,w)
		var foot:=rig.get_bone_global_pose(ankle)
		var toe:=pivot*Basis(Vector3.RIGHT,-.36+.17*s-.34*descent)*rig.get_bone_global_rest(ankle).basis
		foot.basis=foot.basis.orthonormalized().slerp(toe.orthonormalized(),w)
		rig.set_bone_global_pose(ankle,foot)
		var palm:=root.origin+pivot*Vector3(s*.34,.27+.135*s+.10*bump,.34+.12*s)
		if s<0.:palm=palm.lerp(root.origin+pivot*Vector3(-.32,-.205,-.08),descent*.29+sit*.71)
		var facing:=pivot*Basis(Vector3.RIGHT,1.69-.51*s-.34*bump)
		hand(rig,side,palm,facing,pivot*Vector3(s*.76,-.78,-.64),w)

	# Lead the front pleats over the extended shins, then settle toward the
	# ankles as the hand takes the weight. The back of the skirt stays down.
	for n in range(8,17):
		var cover:=pow(maxf(0.,-sin(n*TAU/16.)),1.75)*w
		for band in ["hem","fold"]:
			var slot:int=driver.joints["skirt."+band+".%02d"%(n%16)]
			var pleat:=rig.get_bone_global_pose(slot)
			var edge:bool=band=="hem"
			var along:=.079 if edge else .034
			var height:=lerpf(-.056,.138,descent) if edge else lerpf(-.021,.072,descent)
			pleat.origin+=pivot*Vector3(0.,height,along)*cover
			rig.set_bone_global_pose(slot,pleat)

	# Anchor both feet through the load, then release into the hip turn.
	# The seated and idle clips have different hip heights. Match the lower
	# sole during recovery, even while the rest of the rig is still turning.
	var clearance:=INF
	var lock:=1.-smoothstep(.158,.265,elapsed)
	for i in 2:
		var side:String=".l" if i==0 else ".r"
		var joint:int=driver.joints["foot"+side]
		var shoe:=rig.get_bone_global_pose(joint)
		if lock>.001:
			var target:=shoe.interpolate_with(stance[i],lock)
			target.origin.y=maxf(.122,target.origin.y)
			driver.plant_falling_foot(rig,side,target)
			shoe=rig.get_bone_global_pose(joint)
		var toe:int=driver.joints["toe"+side]
		var heel:=shoe.origin.y-.121
		var tip:=rig.get_bone_global_pose(toe).origin.y-.037
		clearance=minf(clearance,minf(heel,tip))
	var gap:float=0. if landed>=0. else clampf(game.body.position.y-takeoff_y,0.,.4)
	if clearance+gap<0.:
		var adjusted:=rig.get_bone_global_pose(hip)
		adjusted.origin.y-=clearance+gap
		rig.set_bone_global_pose(hip,adjusted)

func pose(rig:Skeleton3D) -> void:
	if not rig or game.air.physics_cloth.joints.is_empty():return
	match active:
		GREET:welcome(rig,pose_gain())
		BROOM:
			if game.air.broom.visible:rest_on_brush(rig,pose_gain())
		FEINT:tumble(rig)
