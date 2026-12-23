extends Node3D

const PRECINCT = preload("res://assets/hakurei.glb")
const MARISA = preload("res://assets/marisa.glb")
const SKY_MAP = preload("res://assets/sky.jpg")
const BASE_WALK := 1.34
const BASE_RUN := 3.02*1.40
const WALK := BASE_WALK*1.10
const RUN := BASE_RUN*1.20
const BROOM=preload("res://assets/broom.glb")
const AIR=preload("res://aerial.gd")
const GARDEN_FX=preload("res://air_effects.gd")
const SECONDARY=preload("res://rider_response.gd")
const LIGHTING=preload("res://woodland_light.gd")
const STORE=preload("res://kirisame.gd")
var atelier=STORE.new()
var lighting=LIGHTING.new()
var reimu=preload("res://reimu_npc.gd").new()
var weather_fx=preload("res://shrine_weather.gd").new()
var setting_panel=PanelContainer.new()
var setting_buttons:Array[Button]=[]
var pending_label:=Label.new()
var restore_capture:=false
var hud_before_settings:=true
var display_button:=Button.new()
var first_person:=false
var gait_camera_mix:=0.
var ground_eye_y:=INF
var ground_eye_speed:=0.
const WALK_FOV:=58.0
var eye_pitch:=0.
var head_joint:=-1
var head_meshes:Array[MeshInstance3D]=[]
var world_vest:MeshInstance3D
var eye_vest:MeshInstance3D
var seated:=false
var rising:=0.
var seat_entry:=Vector3.ZERO
var seat_position:=Vector3.ZERO
var available_seats:Array[Vector3]=[]
var seat_phase:=""
var riding_thighs:MeshInstance3D
var seat_type:=""
var seat_time:=0.
var stand_queued:=false
var seat_anchor:=Vector3.ZERO
var seat_facing:=0.
var seat_focus:=0.
var visual_style:=Button.new()
var prayer_ropes=preload("res://prayer_ropes.gd").new()
var previous_steps:MeshInstance3D
var steps_notice:=Label.new()
var steps_notice_tween:Tween
var hat_tie=preload("res://hat_ribbon.gd").new()
var quality_readout:=Label.new()
enum RenderPreset { FSR2, NATIVE_2K, NATIVE_4K }
const RESOLUTION_TITLES:=["超分","2K","4K"]
const RESOLUTION_DESCRIPTIONS:=["超分 · 2560 × 1440 · FSR2","2K · 2560 × 1440 · 原生","4K · 3840 × 2160 · 原生"]
var render_preset:int=RenderPreset.FSR2
var resolution_buttons:Array[Button]=[]
var manual_orbit:=false
var light_choice:=CheckButton.new()
var rider_shelter:=0.
var prefs:=ConfigFile.new()
var pref_file:="user://graphics.cfg"
var precinct_wind=preload("res://court_breeze.gd").new()
var bank_camera:=0.
var idle_wait:=0.0
var next_gesture:=34.0
var idle_clock:=RandomNumberGenerator.new()
var river_mirror=preload("res://river_mirror.gd").new()
var wildlife:=preload("res://wildlife.gd").new()
var secrets:=preload("res://kasumi.gd").new()
var guest:=preload("res://snow_guest.gd").new()
var rain_cameo:=preload("res://rain_cameo.gd").new()
var highlands:=preload("res://highlands.gd").new()
var river_wind=preload("res://river_wind.gd").new()
var footsteps:=preload("res://foot_audio.gd").new()
var stream_voice:=AudioStreamPlayer3D.new()
var stream_update:=0.
var window_before:=Rect2i()
var air=AIR.new()
var wheel=preload("res://gesture_wheel.gd").new()
var fx=GARDEN_FX.new()
var flight_check:=false
var flight_results:={}
var neutral_drift:=0.
var camera_override:=0.
var pitch_override:=0.
var last_camera_focus:=Vector3.ZERO
var tour:=false
var tour_tick:=0
var inside_check:=false
var trail_check:=false
var trail_marks:Array[Vector2]=[]
var trail_current:=0
var trail_top:=0.
var peak_run_speed:=0.
var gait_phase_error:=0.
var layout: Dictionary
var hanakage
var land: Node3D
var body := CharacterBody3D.new()
var figure: Node3D
var animator: AnimationPlayer
var skeleton: Skeleton3D
var sensor := Camera3D.new()
var free_view:=preload("res://free_camera.gd").new()
var mouse_before_free:=Input.MOUSE_MODE_CAPTURED
var lens:=CameraAttributesPractical.new()
var hull := StaticBody3D.new()
var floors := StaticBody3D.new()
var ui := CanvasLayer.new()
var ui_root := Control.new()
var place := Label.new()
var motion := Label.new()
var action_hint:=Label.new()
var clips := {}
var playing := ""
var entry_rotation:Array[Quaternion]=[]
var entry_position:Array[Vector3]=[]
var entry_age:=0.
const PHASED=["Jump","Mount","Drop","Spiral","BenchDown","BenchUp","FloorDown","FloorUp"]
var yaw := 0.0
var pitch := .13
var distance := 3.65
var flight_distance:=4.85
var follow_velocity:=Vector3.ZERO
var aim_velocity:=Vector3.ZERO
var aim_point:=Vector3.INF
var last_camera_target:=Vector3.INF
var filtered_target_speed:=Vector3.ZERO
var realtime_pbr:=true
enum AA { TEMPORAL, MSAA, MSAA_FXAA }
const AA_LABELS := ["TAA · 柔润", "MSAA 4× · 精致", "MSAA 4× + FXAA"]
var aa_mode:int=AA.MSAA_FXAA
var roll_press:=-1
var roll_drag:=0.
var cinema_button:CheckButton=null
var follow_rate:=0.
var hard_camera := true
var loop_guard_pitch:=0.
var verifying := false
var verify_frame := 0
var seen := {}
var previous_height := -100.0
var peak := -99.0
var crossings := [false,false,false]
var terrain_ok := false
var window_marks := {}
var lock_errors := {"Walk":0.0,"Run":0.0}
var lock_samples := {"Walk":0,"Run":0}
var feet := {}
const FLOOR_CONTACT_FRAMES={"FloorDown":Vector2i(0,79),"FloorSit":Vector2i(80,170),"FloorUp":Vector2i(171,239)}
var finished := false
var photograph := ""
var photo_tick := 0

func _ready() -> void:
	DisplayServer.window_set_title("博丽神社 V23N2 · 巫女巡庭")
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json"))
	land = PRECINCT.instantiate()
	add_child(land)
	preload("res://kirisame.gd").align_road(land,layout)
	preload("res://south_trail.gd").clear_lane(land)
	previous_steps = land.find_child("HaidenStepsPrevious", true, false) as MeshInstance3D
	add_child(hull)
	floors.name="WalkableDecks"
	floors.collision_layer=1<<25
	floors.collision_mask=0
	add_child(floors)
	preload("res://bamboo_verge.gd").install_sills(land)
	build_collision()
	set_sky()
	add_child(body)
	body.floor_snap_length = .44
	body.floor_max_angle = deg_to_rad(53)
	body.safe_margin = .004
	var capsule := CapsuleShape3D.new()
	capsule.radius = .225
	capsule.height = 1.51
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = .755
	body.add_child(collision)
	figure = MARISA.instantiate()
	body.add_child(figure)
	animator = figure.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
	skeleton = figure.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	for key in animator.get_animation_list():
		for title in ["Idle","HatIdle","Walk","Run","Jump","Ride","RideFast","Sit","Mount","Drop","Spiral","BenchDown","BenchUp","FloorDown","FloorSit","FloorUp"]:
			if str(key).get_file().to_lower()==title.to_lower() or str(key).to_lower().ends_with("_"+title.to_lower()):
				clips[title] = key
				animator.get_animation(key).loop_mode = Animation.LOOP_NONE if title in PHASED or title=="HatIdle" else Animation.LOOP_LINEAR
	# These support-foot curves are baked for 1.34 m/s at 0.93x playback.
	var stride_library:=AnimationLibrary.new()
	stride_library.add_animation(&"Walk",preload("res://assets/walk-stride.res"))
	animator.add_animation_library(&"calibrated",stride_library)
	clips["Walk"]=&"calibrated/Walk"
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for index in skeleton.get_bone_count():
		var key := str(skeleton.get_bone_name(index)).to_lower().replace("_", ".")
		if key in ["foot.l","foot.r"]: feet[key] = index
		if key=="head":head_joint=index
	for mesh:MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		if "marisa_head" in str(mesh.name).to_lower() or "marisa_head" in mesh.mesh.resource_name.to_lower():head_meshes.append(mesh)
		var model_name:=mesh.mesh.resource_name.to_lower()+str(mesh.name).to_lower()
		if "worldvest" in model_name:world_vest=mesh
		if "viewvest" in model_name:
			eye_vest=mesh;mesh.hide();mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	var response=SECONDARY.new()
	skeleton.add_child(response)
	
	add_child(fx)
	fx.shade(land,figure)
	fit_costume(response)
	response.surface_materials=fx.arm_materials
	response.drape_materials=fx.seat_materials
	response.skull_materials=fx.skull_materials
	response.modification_processed.connect(response.update_arm_surface)
	fx.setup(body)
	air.body=body
	air.actor=figure
	air.broom=BROOM.instantiate()
	body.add_child(air.broom)
	response.grip_point=Marker3D.new()
	response.grip_point.name="LeftPalmGrip"
	air.broom.add_child(response.grip_point)
	response.grip_point.position=Vector3(-.004,.851,.309)
	air.broom.hide()
	air.prepare_broom_collision()
	fx.bind_broom(air.broom,sensor)
	air.physics_cloth=response
	air.wind_fx=fx
	add_child(air)
	add_child(sensor)
	sensor.fov = WALK_FOV
	sensor.near = .075
	sensor.far = 720.
	sensor.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	sensor.current = true
	add_child(free_view)
	sensor.attributes=lens;free_view.attributes=lens
	frame_lens()
	setup_hud()
	wheel.install(self)
	lighting.install_lanterns(layout)
	var verge:=preload("res://bamboo_verge.gd").new()
	add_child(verge);verge.add_to_group("pbr_detail")
	verge.call_deferred("plant_shoulder",self)
	add_child(weather_fx);weather_fx.setup(sensor,lighting,land,body,layout)
	preload("res://carved_garden.gd").prepare(land,fx.materials)
	preload("res://carved_garden.gd").dress(land)
	preload("res://haiden_detail.gd").install(land)
	preload("res://carved_garden.gd").reflections(self)
	setup_settings()
	add_child(precinct_wind);precinct_wind.setup(land,layout,lighting,fx.materials)
	verifying = "--verify" in OS.get_cmdline_user_args()
	flight_check="--verify-flight" in OS.get_cmdline_user_args()
	tour="--tour" in OS.get_cmdline_user_args()
	inside_check="--verify-interior" in OS.get_cmdline_user_args()
	trail_check="--verify-backtrail" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shotdir="): photograph = arg.trim_prefix("--shotdir=")
	start_at(-62 if verifying else float(layout.bridge[1]))
	if not verifying:
		body.global_position=Vector3(-6.318,bridge_surface(-81.902)+.075,81.902)
		reset_cut_interpolation()
	var seat:Array=layout.seat
	seat_position=Vector3(seat[0],seat[2],-float(seat[1]))
	for item in layout.get("seats",[seat]):available_seats.append(Vector3(item[0],item[2],-float(item[1])))
	if has_meta("field_plan"):
		highlands.field_layout=get_meta("field_plan")
		remove_meta("field_plan")
	add_child(highlands)
	add_child(rain_cameo);highlands.setup(land,weather_fx.river_material,fx.materials)
	available_seats.append(highlands.ocean_bench)
	available_seats.append_array(highlands.tea_places)
	preload("res://landmark_upgrade.gd").align_rear_fir(land)
	preload("res://fine_forest.gd").install(land,fx.materials)
	preload("res://slope_flora.gd").install(land, layout, fx.materials)
	batch_understory(land)
	weather_fx.deck_probe_center=highlands.deck
	for light_site:Array in layout.luminaries:
		if -float(light_site[2]) > 145.:
			precinct_wind.register_post(light_site[0],float(light_site[1])-1.2,light_site[2],1.8)
	for group in [highlands.sites.trees_contacts,highlands.sites.woods_contacts]:
		for trunk:Array in group:precinct_wind.register_post(trunk[0],trunk[1],trunk[2],trunk[3])
	for tree:Array in highlands.sites.trees:
		if tree[4]=="sakura":precinct_wind.add_petal_shower(Vector3(tree[0],tree[1],tree[2]),float(tree[3]))
	fx.highlands=highlands
	add_child(river_wind);river_wind.setup(layout.stream,weather_fx.river_material)
	river_wind.highlands=highlands
	add_child(wildlife);wildlife.setup(self)
	reimu.name="ReimuNPC";add_child(reimu);reimu.setup(self)
	response.stairs.setup(self)
	add_child(prayer_ropes);prayer_ropes.install(self)
	var cobbles:=preload("res://creek_cobbles.gd").new()
	land.add_child(cobbles);cobbles.build()
	add_child(river_mirror);river_mirror.setup(river_wind,weather_fx.river_material,weather_fx)
	idle_clock.randomize();next_gesture=idle_clock.randf_range(28.,42.)
	air.water_path=river_wind
	stream_voice.stream=preload("res://assets/stream-near.wav")
	(stream_voice.stream as AudioStreamWAV).loop_mode=AudioStreamWAV.LOOP_FORWARD
	(stream_voice.stream as AudioStreamWAV).loop_end=roundi(stream_voice.stream.get_length()*32000.)
	stream_voice.unit_size=2.0;stream_voice.max_distance=19.;stream_voice.volume_db=-15.
	add_child(stream_voice)
	setup_spring_basins()
	add_child(footsteps)
	footsteps.setup(self)
	preload("res://architectural_finish.gd").install(land)
	preload("res://landmark_upgrade.gd").install(self,land)
	atelier.install(self)
	add_child(secrets);secrets.install(self)
	add_child(guest)
	preload("res://woodland_forms.gd").rails(land)

	if DisplayServer.get_name()!="headless":
		stream_voice.play()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if flight_check:start_at(-12.6)
	if inside_check:
		start_at(12.65)
		body.position=Vector3(.58,.98,-12.68)
	if trail_check:
		start_at(12.68)
		body.position=Vector3(.58,.98,-12.68)
		trail_marks.assign([Vector2(0,15.75),Vector2(-4.48,16.77),Vector2(4.54,17.80),Vector2(-4.10,19.55),Vector2(4.56,20.02),Vector2(4.56,23.18)])
		for pt in layout.backtrail:trail_marks.append(Vector2(pt[0],pt[1]))
	if tour:
		start_at(-6.4)
		body.position.x=.83
		figure.rotation.y=PI
		yaw=2.34
		distance=2.78
		pitch=.049
		ui.hide()
	play_clip("Idle",1)
	# Larger centered startup window (fills ~86% usable desktop height at 16:9, e.g. ~2112x1188 on 2K monitors).
	if DisplayServer.get_name()!="headless" and not ("--resolution" in OS.get_cmdline_args()):
		var win:=get_window()
		if win and win.mode==Window.MODE_WINDOWED:
			var usable:=DisplayServer.screen_get_usable_rect(win.current_screen)
			var th:int=mini(int(roundf(float(usable.size.y)*0.86)),usable.size.y-46)
			var tw:int=int(roundf(float(th)*16.0/9.0))
			if tw>usable.size.x-28:
				tw=usable.size.x-28
				th=int(roundf(float(tw)*9.0/16.0))
			if tw>=1280 and th>=720:
				win.size=Vector2i(tw,th)
				win.position=usable.position+Vector2i((usable.size.x-tw)/2,maxi(28,(usable.size.y-th)/2))
	# Default startup camera: immersive First-Person view (V toggles back to 3rd person anytime).
	if DisplayServer.get_name()!="headless" and not verifying and not flight_check and not inside_check and not trail_check and not tour and photograph.is_empty():
		first_person=true
		frame_lens()
		hard_camera=true
		show_character_from_eyes(true)
		sensor.near=.075
		yaw=.041
		eye_pitch=-.023

	var grove=preload("res://grove_study.gd").new()
	grove.name="GroveStudy"
	add_child(grove)
	grove.call_deferred("install",self)

func setup_spring_basins() -> void:
	# Animate back-trail tsukubai water & strip its frozen patina ripple torus rings, plus add 3D spring water audio.
	var water_shader:Shader=preload("res://temizu_water.gdshader")
	for ob:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		if not ob.mesh or not String(ob.name).to_lower().begins_with("backtrail | stopping"):continue
		var water_idx:=-1;var patina_idx:=-1
		for idx in ob.mesh.get_surface_count():
			var sm:Material=ob.mesh.surface_get_material(idx)
			var sn:=sm.resource_name.to_lower() if sm else ""
			if sn=="water":water_idx=idx
			elif sn=="patina":patina_idx=idx
		if patina_idx>=0 and ob.mesh is ArrayMesh:
			var am:ArrayMesh=ob.mesh
			var rebuilt:=ArrayMesh.new()
			for idx in am.get_surface_count():
				var arrays:=am.surface_get_arrays(idx)
				var prim:Mesh.PrimitiveType=am.surface_get_primitive_type(idx)
				if idx==patina_idx and arrays.size()>Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX]!=null:
					var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
					var inds:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
					var keep:=PackedInt32Array()
					for k in range(0,inds.size(),3):
						var a:=verts[inds[k]];var b:=verts[inds[k+1]];var c:=verts[inds[k+2]]
						var mid:=(a+b+c)/3.
						if mid.y<2.2 and mid.x>9.3 and mid.x<10.6 and mid.z>-38.5 and mid.z<-37.2:continue
						keep.append(inds[k]);keep.append(inds[k+1]);keep.append(inds[k+2])
					if not keep.is_empty():
						arrays[Mesh.ARRAY_INDEX]=keep
						rebuilt.add_surface_from_arrays(prim,arrays)
						rebuilt.surface_set_material(rebuilt.get_surface_count()-1,ob.mesh.surface_get_material(idx))
						continue
				rebuilt.add_surface_from_arrays(prim,arrays)
				rebuilt.surface_set_material(rebuilt.get_surface_count()-1,ob.mesh.surface_get_material(idx))
			var saved_ov:Array=[]
			for idx in ob.mesh.get_surface_count():saved_ov.append(ob.get_surface_override_material(idx))
			ob.mesh=rebuilt
			for idx in mini(saved_ov.size(),ob.mesh.get_surface_count()):
				if saved_ov[idx]:ob.set_surface_override_material(idx,saved_ov[idx])
		if water_idx>=0:
			var tsukubai:=ShaderMaterial.new()
			tsukubai.shader=water_shader
			tsukubai.set_shader_parameter("basin_center",Vector2(9.96,-37.86))
			tsukubai.set_shader_parameter("spout_xz",Vector2(10.150,-37.886))
			tsukubai.set_shader_parameter("basin_half",Vector2(.45,.39))
			tsukubai.set_shader_parameter("round_basin",true)
			ob.set_surface_override_material(water_idx,tsukubai)
	for cfg in [
		["TsukubaiVoice",Vector3(10.15,1.88,-37.89),1.48,1.3,12.5,-10.5],
		["TemizuyaVoice",Vector3(-9.80,.92,.77),1.36,1.4,13.5,-11.5]]:
		var voice:=AudioStreamPlayer3D.new()
		voice.name=cfg[0];voice.stream=stream_voice.stream
		voice.position=cfg[1];voice.pitch_scale=cfg[2]
		voice.unit_size=cfg[3];voice.max_distance=cfg[4];voice.volume_db=cfg[5]
		add_child(voice)
		if DisplayServer.get_name()!="headless":voice.play()

func road_x(north: float) -> float:
	var blend := clampf((-43.0-north)/25.0,0,1)
	return -6.4*blend*blend*(3-2*blend)

func surface(north: float) -> float:
	if north < -43: return -9.90 - .011*minf(50,-43-north) - .04
	for item in layout.steps:
		if north < float(item[1]): return float(item[2])
	return .049

func bridge_surface(north:float) -> float:
	var bridge:Array=layout.bridge
	var t:=clampf((north-float(bridge[1]))/float(bridge[2])+.5,0.,1.)
	var arc:=maxf(0.,sin(PI*t))
	return surface(north)+.075+.17*arc+3.07*pow(arc,1.42)

func flat(center: Vector3, size: Vector3, incline: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = center
	part.rotation.x = incline
	hull.add_child(part)

func slab(start: float, stop: float, h0: float, h1: float, width: float, cross_x: float = 0.0) -> void:
	var incline := atan2(h1-h0,stop-start)
	var center := Vector3(cross_x,(h0+h1)*.5,-(start+stop)*.5)
	center -= Vector3(0,cos(incline),sin(incline))*.15
	flat(center,Vector3(width,.3,Vector2(stop-start,h1-h0).length()+.015),incline)
	var query:=CollisionShape3D.new()
	var original:=hull.get_child(-1) as CollisionShape3D
	query.shape=original.shape
	query.transform=original.transform
	floors.add_child(query)

func pillar(wx: float, north: float, base: float, height: float, radius: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = Vector3(wx,base+height*.5,-north)
	hull.add_child(part)

func build_collision() -> void:
	for node in land.find_children("*","MeshInstance3D",true,false):
		if str(node.name).begins_with("Terrain"):
			var shape := CollisionShape3D.new()
			shape.shape = node.mesh.create_trimesh_shape()
			var terrain_body:=StaticBody3D.new()
			terrain_body.name="WalkableEarth";terrain_body.collision_layer=1|(1<<14);terrain_body.collision_mask=0
			land.add_child(terrain_body);terrain_body.add_child(shape)
			shape.global_transform = node.global_transform
			terrain_ok = true
			break
	for node in land.find_children("*","MeshInstance3D",true,false):
		var title:=str(node.name).to_lower()
		if (("roof" in title or "karahafu" in title or "chidori" in title or "rear sanctuary" in title or "west residential" in title or "temizuya" in title or "vermilion" in title or "backtrailtread" in title) and node.mesh):
			var roof_shape:=CollisionShape3D.new()
			if not "backtrailtread" in title:roof_shape.set_meta("overhang",true)
			roof_shape.shape=node.mesh.create_trimesh_shape()
			hull.add_child(roof_shape)
			roof_shape.global_transform=node.global_transform
	var crossing:Array=layout.bridge
	# The road collider lives on RoadSills. No raised, invisible slabs in the grove.
	for start in range(-91,-43):
		if start>=-70:continue
		var a:=float(start)
		var north_bank:float=crossing[1]+crossing[2]*.5
		var south_bank:float=crossing[1]-crossing[2]*.5
		if a+1.<=north_bank and a>=south_bank:continue
		var b:=a+1.
		if a<south_bank:continue # The Blender walking profile meets the south sill.
		else:a=maxf(a,north_bank)
		if b>a:slab(a,b,surface(a),surface(b) if start< -44 else -9.94,4.54,road_x((a+b)*.5))
	for flight in 3:
		var first: Array = layout.steps[flight*20]
		var last: Array = layout.steps[flight*20+19]
		var top := float(last[0])+.42
		slab(first[0],top,float(first[2])-.165+.045,float(last[2])+.045,4.34)
		if float(last[1]) > top+.05: slab(top,last[1],float(last[2])+.045,float(last[2])+.045,4.34)
	slab(float(layout.summit),9.18,.049,.049,4.06)
	slab(9.18,10.88,.065,.884,4.21)
	slab(10.88,14.65,.884,.884,4.74)
	slab(14.02,22.69,.884,.884,13.00)
	for side in [-1,1]:
		flat(Vector3(side*3.44,2.56,-14.71),Vector3(4.55,3.35,.22))
		flat(Vector3(side*5.70,2.56,-18.35),Vector3(.23,3.35,7.4))
	flat(Vector3(-1.17,2.56,-21.99),Vector3(9.22,3.4,.20))
	flat(Vector3(5.69,2.56,-21.99),Vector3(.18,3.4,.20))
	slab(22.68,24.94,.884,-.040,2.32,4.56)
	for o in layout.trail_obstacles:
		if absf(o[0]+7.32)<.01 and absf(o[1]-68.02)<.01:continue # A05 has actual trimesh collision.
		# Skip removed '山の泉' (8.83, 35.84) and '奥の祠' (-9.15, 63.59) wooden guidepost colliders (V23F).
		if absf(o[0]-8.83)<.05 and absf(o[1]-35.84)<.05:continue
		if absf(o[0]+9.15)<.05 and absf(o[1]-63.59)<.05:continue
		flat(Vector3(o[0],o[2],-float(o[1])),Vector3(o[3],o[5],o[4]))
	for o in layout.interior_props:flat(Vector3(o[0],o[2],-float(o[1])),Vector3(o[3],o[5],o[4]))
	var bridge:Array=layout.bridge
	for j in 36:
		var t:=float(j)/36.;var t2:=float(j+1)/36.
		var a:float=bridge[1]+(t-.5)*bridge[2];var b:float=bridge[1]+(t2-.5)*bridge[2]
		var low:=bridge_surface(a)
		var high:=bridge_surface(b)
		slab(a,b,low,high,3.30,bridge[0])
		hull.get_child(-1).set_meta("overhang",true)
		for side in [-1.,1.]:
			var angle:=atan2(high-low,b-a)
			flat(Vector3(float(bridge[0])+side*1.58,(low+high)*.5+.43,-(a+b)*.5),Vector3(.12,.86,Vector2(b-a,high-low).length()+.02),angle)
			hull.get_child(-1).set_meta("overhang",true)
	flat(Vector3(0,4.26,-18.37),Vector3(11.5,.24,7.3))
	flat(Vector3(0,1.27,-21.00),Vector3(3.14,.76,1.0))
	flat(Vector3(0,1.28,-11.46),Vector3(1.70,.80,.88))
	for side in [-1,1]:
		pillar(side*2.36,layout.gate_y,0,4.30,.34)
		pillar(side*1.97,11.28,.86,2.85,.21)
	for item in layout.lamps: pillar(item[0],item[1],surface(item[1])-.10,2.46*float(item[2])/.44+.10,item[2])
	for stem:Array in layout.bamboo_stems:
		var first:=preload("res://bamboo_verge.gd").stem_point(stem,0.)
		for i in 4:
			var t:=float(i+1)/4.
			var last:=preload("res://bamboo_verge.gd").stem_point(stem,t)
			var shape:=CylinderShape3D.new();shape.radius=float(stem[4])*(1.-.81*pow(t-.125,1.25))
			shape.height=first.distance_to(last)+.012
			var part:=CollisionShape3D.new();part.shape=shape
			part.transform=Transform3D(Basis(Quaternion(Vector3.UP,(last-first).normalized())),(first+last)*.5)
			hull.add_child(part);first=last
	for index in layout.trees.size():
		var item:Array=layout.trees[index]
		if float(item[1])>74.76:continue
		pillar(item[0],item[1],float(layout.tree_floor[index])-.25,8,float(item[2])*.92)
	for trunk:Array in layout.hill_trunks:
		pillar(trunk[0],trunk[1],trunk[2],trunk[3],trunk[4])
	flat(Vector3(-9,.43,.82),Vector3(2.02,.91,1.04))
	for side in [-1,1]:
		for rear in [-1,1]: pillar(-9+side*1.37,-.82+rear*.96,-.10,2.66,.12)
	flat(Vector3(8,1.16,-5.5),Vector3(2.47,2.45,.25))
	flat(Vector3(-10.4,1.66,-20.25),Vector3(6.28,3.40,4.54))
	flat(Vector3(-6.80,1.43,-21.60),Vector3(2.54,2.88,2.32))
	flat(Vector3(0,1.50,-24.20),Vector3(4.2,3.0,4.4))
	flat(Vector3(0,1.83,-28.00),Vector3(5.7,3.66,4.74))

func set_sky() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var backdrop := PanoramaSkyMaterial.new()
	backdrop.panorama = SKY_MAP
	sky.sky_material = backdrop
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.76,.86,.94)
	env.ambient_light_energy = .53
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.ssao_enabled=true
	env.ssil_enabled=true
	env.ssil_radius=2.3
	env.ssil_intensity=.86
	env.ssil_normal_rejection=.76
	env.ssao_radius=.69
	env.ssao_intensity=1.9
	env.ssao_power=1.35
	env.glow_enabled=true
	env.glow_intensity=.30
	env.glow_hdr_threshold=1.35
	env.fog_enabled = true
	env.fog_light_color = Color(.64,.75,.83)
	env.fog_density = .0020
	env.fog_height = -22.0
	env.fog_height_density = 0.0
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = env
	add_child(atmosphere)
	var sunshine := DirectionalLight3D.new()
	sunshine.light_color = Color(1.0,.925,.77)
	sunshine.light_energy = 1.40
	sunshine.light_angular_distance=.85
	sunshine.shadow_enabled = true
	sunshine.directional_shadow_max_distance = 82
	sunshine.shadow_bias = .052
	sunshine.shadow_normal_bias=.88
	sunshine.directional_shadow_split_1=.085
	sunshine.directional_shadow_split_2=.23
	sunshine.directional_shadow_split_3=.54
	fill_light(Vector3(-1.4,2.42,-14.8),Color(1.,.78,.53),.84,5.9)
	fill_light(Vector3(3.2,2.90,-18.9),Color(.65,.78,1.),.36,4.8)
	add_child(sunshine)
	sunshine.look_at_from_position(Vector3(-26,33,26),Vector3.ZERO,Vector3.UP)
	add_child(lighting)
	lighting.observer=body
	lighting.setup(env,sunshine)
	fill_light(Vector3(4.57,2.52,-21.77),Color(.69,.84,1.),.70,5.20)
	for pos in [Vector3(-1.54,3.35,-15.62),Vector3(1.54,3.35,-18.57),Vector3(0,3.34,-17.21)]:
		fill_light(pos,Color(1.,.65,.34),.37,2.45)
	fill_light(Vector3(7.2,3.98,-36.3),Color(1.,.91,.72),.93,6.7)
	fill_light(Vector3(-9.6,13.2,-64.9),Color(.85,.92,1.),1.02,8.1)

func batch_understory(land:Node3D) -> void:
	var buckets:Dictionary={}
	var plants:Dictionary={}
	var maple_transforms:Dictionary={}
	var to_local_space:=land.global_transform.affine_inverse()
	# Load bamboo culm positions once to prune ANY stray deciduous/evergreen trees (incl. Momiji & Acer-mesh oaks) inside the bamboo grove.
	var grove_stems:=PackedVector2Array()
	if layout is Dictionary and layout.has("bamboo_stems"):
		for s:Array in layout.bamboo_stems:
			grove_stems.append(Vector2(float(s[0]),-float(s[1])))
	var pruned_grove:Array[Vector2]=[]
	for ob:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		if ob.is_queued_for_deletion():continue
		var label:=String(ob.name)
		if label.begins_with("Root flare"):
			if label in ["Root flare | cedar -1 2","Root flare | oak -1 2"]:
				ob.hide();ob.queue_free();continue
			ob.visibility_range_end=46.;ob.visibility_range_end_margin=7.
			ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var ground_cover:=label.begins_with("Understory") or label.begins_with("Garden | rooted") or label.begins_with("Higanbana |") or label.begins_with("Stream | tumbled")
		var woodland:=label.begins_with("Valley | far") or label.begins_with("Cryptomeria |") or label.begins_with("Mountain oak |") or label.begins_with("Sugi |") or label.begins_with("Madake |") or label.begins_with("Momiji |")
		if not (ground_cover or woodland):continue
		var local_chk:=to_local_space*ob.global_transform
		var is_non_bamboo_tree:=woodland and not label.begins_with("Madake |") and not label.begins_with("Valley | far")
		if is_non_bamboo_tree and not grove_stems.is_empty():
			var fp:=Vector2(local_chk.origin.x,local_chk.origin.z)
			if fp.y>=41.0 and fp.y<=75.8 and fp.x>=-28.5 and fp.x<=21.5:
				var best_sq:=INF;var near_cnt:=0
				for bs in grove_stems:
					var dsq:=fp.distance_squared_to(bs)
					if dsq<best_sq:best_sq=dsq
					if dsq<30.25:near_cnt+=1
				if best_sq<2.8*2.8 or (best_sq<4.2*4.2 and near_cnt>=6):
					pruned_grove.append(fp)
					ob.hide();ob.queue_free();continue
		var mesh:=ob.mesh as ArrayMesh
		if not mesh:continue
		var spring_bole:=label=="Mountain oak | grove 045"
		var surface_key:Array=[mesh,ob.layers,ob.cast_shadow,ground_cover]
		if spring_bole:surface_key.append(label)
		for i in mesh.get_surface_count():surface_key.append(ob.get_active_material(i))
		if not plants.has(surface_key):
			var copy:=mesh.duplicate() as ArrayMesh
			if spring_bole:copy.set_meta("spring_bole",true)
			if mesh.has_meta("tree_form"):copy.set_meta("tree_form",mesh.get_meta("tree_form"))
			for i in mesh.get_surface_count():copy.surface_set_material(i,ob.get_active_material(i))
			plants[surface_key]=copy
		var local:=to_local_space*ob.global_transform
		var w:=10. if mesh.resource_name.contains("Acer | ") else (16. if ground_cover else 23.)
		var cell:=Vector2i(floori(local.origin.x/w),floori(local.origin.z/w))
		var id:Array=[plants[surface_key],cell]
		if not buckets.has(id):
			buckets[id]=[plants[surface_key],[],Vector3((cell.x+.5)*w,0.,(cell.y+.5)*w),ground_cover,ob.layers,ob.cast_shadow]
		buckets[id][1].append(local)
		ob.hide();ob.queue_free()
	for bucket:Array in buckets.values():
		var origin:Vector3=bucket[2]
		var group:=MultiMeshInstance3D.new()
		var instances:=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_3D
		instances.mesh=bucket[0];instances.instance_count=bucket[1].size()
		var maple:=instances.mesh.resource_name.contains("Acer | ")
		for i in instances.instance_count:
			var tr:Transform3D=bucket[1][i]
			tr.origin-=origin;instances.set_instance_transform(i,tr)
			if maple:bucket[1][i]=tr
		group.multimesh=instances;group.layers=bucket[4];group.cast_shadow=bucket[5]
		group.name="GroundCoverCell" if bucket[3] else "WoodlandCell"
		group.visibility_range_end=85. if bucket[3] else 270.
		group.visibility_range_end_margin=9. if bucket[3] else 16.
		land.add_child(group);group.position=origin
		if maple:maple_transforms[group]=bucket[1]
	preload("res://maple_ranges.gd").install(land,maple_transforms,fx.materials)
	if not pruned_grove.is_empty():
		print("GROVE_TREES_PRUNED ",pruned_grove.size())
		preload("res://fine_forest.gd").remove_pruned_colliders.call_deferred(land,pruned_grove)

func fill_light(at:Vector3,tint:Color,energy:float,radius:float) -> void:
	var lamp:=OmniLight3D.new()
	lamp.position=at
	lamp.light_color=tint
	lamp.light_energy=energy
	lamp.omni_range=radius
	add_child(lamp)

func setup_hud() -> void:
	ui.layer=4
	add_child(ui)
	ui_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui_root.size=Vector2(1422,800)
	ui.add_child(ui_root)
	# Refined semi-transparent Japanese shrine plaque (pure Chinese, no English/version clutter).
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.065, 0.102, 0.112, 0.40)
	style.border_color = Color(0.95, 0.89, 0.76, 0.24)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 13
	style.content_margin_right = 22
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel",style)
	ui_root.add_child(panel)
	panel.position = Vector2(24,22)
	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 11)
	panel.add_child(badge_row)
	var bar := Panel.new()
	bar.custom_minimum_size = Vector2(3, 40)
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.91, 0.78, 0.52, 0.90)
	bar_style.corner_radius_top_left = 2; bar_style.corner_radius_top_right = 2
	bar_style.corner_radius_bottom_left = 2; bar_style.corner_radius_bottom_right = 2
	bar.add_theme_stylebox_override("panel", bar_style)
	badge_row.add_child(bar)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	badge_row.add_child(stack)
	var small := Label.new()
	small.text = "博 丽 神 社"
	small.add_theme_font_size_override("font_size",12)
	small.add_theme_color_override("font_color", Color(0.95, 0.87, 0.69, 0.94))
	small.add_theme_constant_override("shadow_offset_x", 0)
	small.add_theme_constant_override("shadow_offset_y", 1)
	small.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.05, 0.65))
	small.add_theme_constant_override("outline_size", 2)
	small.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.06, 0.42))
	stack.add_child(small)
	var hairline := ColorRect.new()
	hairline.custom_minimum_size = Vector2(96, 1)
	hairline.color = Color(0.92, 0.82, 0.60, 0.30)
	stack.add_child(hairline)
	place.add_theme_font_size_override("font_size",20)
	place.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94, 0.98))
	place.add_theme_constant_override("shadow_offset_x", 0)
	place.add_theme_constant_override("shadow_offset_y", 1)
	place.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.05, 0.72))
	place.add_theme_constant_override("outline_size", 3)
	place.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.06, 0.46))
	stack.add_child(place)
	ui_root.add_child(action_hint)
	action_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	action_hint.anchor_left=.5
	action_hint.anchor_right=.5
	action_hint.anchor_top=.747
	action_hint.anchor_bottom=.747
	action_hint.offset_left=-86.
	action_hint.offset_right=86.
	action_hint.offset_top=-21.
	action_hint.offset_bottom=21.
	action_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	action_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	action_hint.add_theme_font_size_override("font_size",22)
	action_hint.add_theme_color_override("font_color",Color("fff3cf"))
	action_hint.add_theme_color_override("font_outline_color",Color(.04,.055,.055,.84))
	action_hint.add_theme_constant_override("outline_size",4)
	var backing:=StyleBoxFlat.new()
	backing.bg_color=Color(.043,.077,.082,.71)
	backing.set_corner_radius_all(9)
	backing.border_color=Color(.89,.76,.49,.49)
	backing.set_border_width_all(1)
	action_hint.add_theme_stylebox_override("normal",backing)
	action_hint.hide()
	ui_root.add_child(motion)
	motion.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	motion.offset_left = 25
	motion.offset_top = -40
	motion.add_theme_font_size_override("font_size",14)
	motion.add_theme_constant_override("outline_size",5)
	motion.add_theme_color_override("font_outline_color",Color(.03,.05,.05,.87))
	motion.text = "WASD 移动    Shift 跑    F 骑扫把    Alt＋滚轮缩放    H 自由镜头    F2 隐藏界面    F11 全屏"

func start_at(north: float) -> void:
	if wheel.active>=0:wheel.finish()
	idle_wait=0.
	clear_seat_support()
	seated=false;rising=0.;seat_phase="";seat_type="";seat_focus=0.;stand_queued=false;bank_camera=0.
	air.reset_state()
	body.global_position = Vector3(road_x(north),surface(north)+.13,-north)
	body.velocity = Vector3.ZERO
	figure.rotation.y = PI
	yaw = 0
	pitch = .13
	hard_camera = true
	camera_override=0
	pitch_override=0.
	follow_rate=0.
	window_marks.clear()
	reset_cut_interpolation()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if wheel.is_inside_tree():wheel.close_menu(true)
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		restore_capture=false
		roll_press=-1
		if air:air.clear_mouse_steering()

func _input(event:InputEvent) -> void:
	if wheel.is_inside_tree() and wheel.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_TAB or (event.physical_keycode==KEY_ESCAPE and setting_panel.visible and setting_panel.is_inside_tree()):
			show_settings(not setting_panel.visible)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_F11:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed:
		air.clear_mouse_steering()
		var tap:=roll_press>=0 and Time.get_ticks_msec()-roll_press<=260 and roll_drag<8.
		roll_press=-1
		if tap and air.mounted and not free_view.current and not setting_panel.visible:air.try_barrel()
	if event is InputEventKey and not event.pressed and air.mounted:
		if event.physical_keycode==KEY_X:air.release_dive("vertical")
		elif event.physical_keycode==KEY_Z:air.release_dive("left")
		elif event.physical_keycode==KEY_C:air.release_dive("right")
	if setting_panel.visible:return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_H:
				toggle_free_camera()
				return
			KEY_F2:
				ui.visible=not ui.visible
				return
			KEY_ESCAPE:
				roll_press=-1
				air.clear_mouse_steering()
				show_settings(true)
				return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if free_view.current:
			free_view.pan(event.screen_relative)
			return
		var driving:bool=air.mounted and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT)!=0
		if driving:
			roll_drag+=event.screen_relative.length()
			air.steer_mouse(event.screen_relative)
		else:
			yaw=wrapf(yaw+event.screen_relative.x*.0026,-PI,PI)
		if first_person:eye_pitch=clampf(eye_pitch+event.screen_relative.y*.0026,-1.30,1.34)
		elif not driving:pitch=clampf(pitch+event.screen_relative.y*.0025,-.30,1.12)
		camera_override=.65 if air.mounted else 2.35
		pitch_override=1.25
		if not driving and not first_person:
			manual_orbit=true
		elif driving:
			manual_orbit=false
		follow_rate=0.
		if driving:yaw=wrapf(yaw+event.screen_relative.x*.0026,-PI,PI)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT and air.mounted and not free_view.current:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			roll_press=Time.get_ticks_msec();roll_drag=0.
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			elif not free_view.current:request_spin()
			return
	if free_view.current:return
	if air.mounted and event is InputEventKey and not event.echo:
		if event.pressed and event.physical_keycode==KEY_SHIFT:air.shift_tap()
		if (not event.pressed and event.physical_keycode in [KEY_W,KEY_UP]) or (event.pressed and event.physical_keycode in [KEY_S,KEY_DOWN]):air.air_brake()
	if event is InputEventMouseButton and event.pressed:
		if not first_person and event.alt_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var increment:float=(-.30 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .30)*event.factor
			if air.mounted:flight_distance=clampf(flight_distance+increment,2.8,9.5)
			else:distance=clampf(distance+increment,1.9,6.5)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_V: switch_perspective()
			KEY_F8: set_miniature(not lighting.miniature)
			KEY_T: set_time_of_day(lighting.PRESET_IDS[(lighting.PRESET_IDS.find(lighting.preset)+1)%lighting.PRESET_IDS.size()])
			KEY_R: set_scene_weather(lighting.WEATHER_ORDER[(lighting.WEATHER_ORDER.find(lighting.weather)+1)%lighting.WEATHER_ORDER.size()])
			KEY_1: start_at(-62)
			KEY_2: start_at(-15)
			KEY_3: start_at(5.45)
			KEY_4:
				start_at(17.60)
				body.position=Vector3(.36,.94,-17.60)
				figure.rotation.y=0.
				yaw=PI
				distance=1.95
				pitch=.055
			KEY_SPACE:
				if not seated and rising<=0.:air.jump_request()
			KEY_X:
				if air.mounted:air.start_dive(0.,"vertical")
			KEY_C:
				if air.mounted:air.start_dive(-1.,"right")
				elif not body.is_on_floor() and air.jump_phase=="air":body.velocity.y=minf(body.velocity.y,-7.8)
			KEY_Q:request_spin()
			KEY_E:request_seat("Bench")
			KEY_Z:
				if air.mounted:air.start_dive(1.,"left")
				elif seat_type=="Floor":request_seat("Floor")
				elif not seated:wheel.press_z()
			KEY_K:toggle_character_style()
			KEY_8, KEY_9:
				var site:=highlands.entry if event.physical_keycode==KEY_8 else highlands.deck
				start_at(-site.z);body.position=site+Vector3.UP*.14
			KEY_7:
				start_at(-83.);body.position=Vector3(-5.20,bridge_surface(-83.)+.24,83.);yaw=.05
			KEY_5:
				start_at(25.)
				body.position=Vector3(4.64,.16,-25.0)
			KEY_6:
				var pt:Array=layout.backtrail[layout.backtrail.size()-4]
				start_at(pt[1])
				body.position=Vector3(pt[0],float(pt[2])+.10,-float(pt[1]))
			KEY_F:
				if air.mounted:air.toggle_mount()
				elif not seated and rising<=0. and not STORE.indoors(body.position) and not STORE.on_boards(body.position):
					air.toggle_mount();yaw=PI-air.heading
					flight_distance=4.85;follow_rate=0.

		if event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_9:
			reset_cut_interpolation()

func request_spin() -> void:
	if air.mounted:air.try_dash(Input.is_physical_key_pressed(KEY_SHIFT))

func toggle_free_camera() -> void:
	roll_press=-1
	air.clear_mouse_steering()
	if free_view.current:
		sensor.make_current()
		hard_camera=true
		reset_cut_interpolation()
		show_character_from_eyes(first_person)
		Input.mouse_mode=mouse_before_free
	else:
		mouse_before_free=Input.mouse_mode
		if air.overdrive:air.end_overdrive()
		free_view.enter(sensor,first_person)
		free_view.reset_physics_interpolation()
		show_character_from_eyes(false)
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	frame_lens()
	fx.camera=get_viewport().get_camera_3d()
	weather_fx.camera=fx.camera
	weather_fx.listener=free_view if free_view.current else body
	fx.previous_forward=-fx.camera.global_basis.z
	fx.speed_layer.visible=not free_view.current

func toggle_character_style() -> void:
	apply_character_style((fx.style_index+1)%fx.STYLE_NAMES.size())
	prefs.set_value("appearance","character_style",fx.style_index);prefs.save(pref_file)

func apply_character_style(index:int) -> void:
	fx.set_style_index(index)
	visual_style.text="角色画风 · %s" % fx.STYLE_NAMES[fx.style_index]

func nearest_bench() -> Vector3:
	var nearest:=seat_position
	for point in available_seats:
		if point.distance_squared_to(body.position)<nearest.distance_squared_to(body.position):nearest=point
	return nearest

func clear_ground_seat() -> bool:
	for offset in [Vector3.ZERO,Vector3(.34,0,0),Vector3(-.34,0,0),Vector3(0,0,.30),Vector3(0,0,-.30)]:
		var p:Vector3=body.position+offset
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.38,p+Vector3.DOWN*.27)
		query.exclude=[body.get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.normal.y<.91 or absf(hit.position.y-body.position.y)>.12:return false
	return true

# Approach the garden chairs through the aisle. A straight line from behind
# the backrest would carry the skirt through the weave or the parasol.
func bench_reachable(at:Vector3) -> bool:
	var gap:=body.position-at
	if gap.length_squared()>1.45*1.45:return false
	if at not in highlands.tea_places:return true
	var inward:float=gap.x*(1. if at==highlands.tea_places[0] else -1.)
	return gap.z>.28 and inward>-.35 and inward<.78 and gap.length_squared()<1.28*1.28

func request_seat(kind:String) -> void:
	if seat_phase!="":
		if seat_type!=kind:return
		if seat_phase=="down":stand_queued=true
		elif seat_phase=="hold":seat_phase="up";seat_time=0.;rising=1.
		return
	if air.mounted or not body.is_on_floor() or air.jump_phase not in ["","recover"]:return
	if kind=="Floor" and not clear_ground_seat():return
	var at:=nearest_bench() if kind=="Bench" else body.position
	if kind=="Bench" and not bench_reachable(at):return
	seat_entry=body.position;seat_anchor=at;seat_facing=(PI if at.is_equal_approx(highlands.ocean_bench) else 0.) if kind=="Bench" else figure.rotation.y
	var garden:bool=kind=="Bench" and at in highlands.tea_places
	if garden:seat_facing=PI*.5 if at==highlands.tea_places[0] else -PI*.5
	# The riding supplement overlaps the body when the legs fold under the skirt.
	# Floor contact was authored against the original skinned legs.
	if riding_thighs:riding_thighs.visible=kind!="Floor"
	seat_phase="down";seat_type=kind;seat_time=0.;seated=true;stand_queued=false
	body.velocity=Vector3.ZERO;air.jump_phase=""
	var inside:=at.distance_squared_to(seat_position)<.001
	for mat in fx.seat_materials:
		mat.set_shader_parameter("support_center",at+Vector3.UP*((.522 if inside else .513) if kind=="Bench" else .002))
		mat.set_shader_parameter("support_size",Vector2(.268,.313) if garden else Vector2(1.025,.263) if (inside or at.is_equal_approx(highlands.ocean_bench)) and kind=="Bench" else Vector2(.385,.201) if kind=="Bench" else Vector2(.78,.78))
		mat.set_shader_parameter("support_mix",1.)
		mat.set_shader_parameter("floor_sitting",kind=="Floor")

func clear_seat_support() -> void:
	if riding_thighs:riding_thighs.show()
	for mat in fx.seat_materials:
		mat.set_shader_parameter("support_mix",0.)
		mat.set_shader_parameter("floor_sitting",false)

func update_floor_drape() -> void:
	if not FLOOR_CONTACT_FRAMES.has(playing):return
	var frames:Vector2i=FLOOR_CONTACT_FRAMES[playing]
	var sample:=clampf(animator.current_animation_position*30.-1.,0.,frames.y-frames.x)+frames.x
	air.physics_cloth.floor_frame=sample
	for mat in fx.seat_materials:
		mat.set_shader_parameter("floor_frame",sample)
		mat.set_shader_parameter("floor_body_from_world",figure.global_transform.affine_inverse())

func tick_seat(dt:float) -> void:
	body.velocity=Vector3.ZERO;seat_time+=dt
	figure.rotation.y=lerp_angle(figure.rotation.y,seat_facing,1.-exp(-dt*10.))
	var floor_sit:=seat_type=="Floor"
	var base:=seat_anchor if floor_sit else seat_anchor+Vector3.BACK.rotated(Vector3.UP,seat_facing)*.14
	var garden:bool=not floor_sit and seat_anchor in highlands.tea_places
	if garden:base=seat_anchor+Vector3.BACK.rotated(Vector3.UP,seat_facing)*.17
	var hold:="FloorSit" if floor_sit else "Sit"
	if seat_phase=="hold":
		play_clip(hold,1.)
		return
	var clip:=seat_type+("Down" if seat_phase=="down" else "Up")
	var t:=minf(1.,seat_time/animator.get_animation(clips[clip]).length)
	if seat_phase=="down":
		if garden:
			var ease:=1.-exp(-dt*7.*(1.-smoothstep(.43,.86,t)))
			var side:=signf(seat_facing)
			if first_person:
				yaw=lerp_angle(yaw,seat_facing,ease)
				eye_pitch=lerpf(eye_pitch,.245,ease)
			else:
				yaw=lerp_angle(yaw,side*.215,ease)
				pitch=lerpf(pitch,.328,ease)
		body.position=seat_entry.lerp(base,smoothstep(0.,.69,t))
		seat_focus=(.64 if floor_sit else .32)*smoothstep(0.,.78,t)
	else:
		var away:=base if floor_sit else seat_anchor+Vector3.BACK.rotated(Vector3.UP,seat_facing)*.67
		if garden:
			away=base+Vector3.BACK*.805+Vector3.BACK.rotated(Vector3.UP,seat_facing)*.155
			away.y=highlands.height_at(away.x,-away.z)+.006
		body.position=base.lerp(away,smoothstep(.42,1.,t))
		seat_focus=(.64 if floor_sit else .32)*(1.-smoothstep(.28,1.,t))
	sample_action(clip,t,dt)
	if t>=1.:
		if seat_phase=="down":
			seat_phase="up" if stand_queued else "hold";seat_time=0.;rising=1. if stand_queued else 0.
		else:
			seated=false;rising=0.;seat_type="";seat_phase="";seat_focus=0.;play_clip("Idle",1.)
			clear_seat_support()

func toggle_fullscreen() -> void:
	var win:=get_window()
	if win.mode==Window.MODE_FULLSCREEN or win.mode==Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode=Window.MODE_WINDOWED
		if window_before.size.x>0:
			restore_window.call_deferred(window_before)
	else:
		window_before=Rect2i(win.position,win.size)
		win.mode=Window.MODE_FULLSCREEN

# The old volume control had unity at 50%, not 100%.
const FIXED_FOOT_GAIN:=30.*.02
const FIXED_DEPTH:=.30

# These three controls are per session. Only weather and display options persist.
const START_TIME_NOON:=0
func set_time_of_day(id:int) -> void:
	lighting.set_preset(id,false)
	sync_sun_controls()

var manual_warm:=false
func sync_miniature_for_weather() -> void:
	var snow:bool=lighting.weather==2
	lighting.miniature=manual_warm and not snow
	light_choice.disabled=snow
	light_choice.text="暖光 · 雪关" if snow else "暖光"
	light_choice.set_pressed_no_signal(lighting.miniature)
	lighting.apply_light()
	frame_lens(sensor.global_position.distance_to(body.global_position+Vector3.UP))

func set_scene_weather(value:int) -> void:
	lighting.set_weather(value)
	sync_miniature_for_weather()
	prefs.set_value("environment","weather",value)
	prefs.save(pref_file)

# The elevation is local to each time slot until exit. Never load old direction preferences.
var sun_alt:=HSlider.new()
var alt_text:=Label.new()
var sun_reset:=Button.new()
var lut_switch:=Button.new()

func slide_sun(value:float)->void:
	lighting.set_elevation(value)
	sync_sun_controls()

func reset_sun()->void:
	slide_sun(lighting.START_ELEVATIONS[lighting.preset])

# The approach and bamboo grove are always graded. The rest of the map has its own session switch.
var outside_lut:=false
var bamboo_zone:=true
func sync_grade_control()->void:
	lut_switch.disabled=bamboo_zone
	lut_switch.text="调色 LUT · 竹林常开" if bamboo_zone else "调色 LUT · "+("开" if outside_lut else "关")
	lut_switch.tooltip_text="竹林与桥头固定开启，离开后可调" if bamboo_zone else ""

func update_bamboo_grade(p:Vector3)->void:
	# Keep the previous 1.6 m transition buffer to prevent toggling at the edge.
	var margin:=1.6 if bamboo_zone else 0.
	var here:=p.z>=41.8-margin and p.z<=86.6+margin and absf(p.x-road_x(-p.z))<21.+margin
	if here==bamboo_zone:return
	bamboo_zone=here
	lighting.lut_enabled=bamboo_zone or outside_lut
	lighting.choose_grade(lighting.precipitation.x+lighting.precipitation.y,lighting.time_mix.w)
	sync_grade_control()

func toggle_sun_lut()->void:
	if bamboo_zone:return
	outside_lut=not outside_lut
	lighting.lut_enabled=outside_lut
	lighting.apply_light()
	sync_grade_control()

func sync_sun_controls()->void:
	var slot:int=lighting.preset
	sun_alt.set_value_no_signal(lighting.sun_elev)
	alt_text.text="%s  %.1f°" % [["午间仰角","晨雾仰角","月光仰角"][slot],lighting.sun_elev]
	sun_reset.tooltip_text="恢复%s默认仰角 %.1f°" % [lighting.TITLES[slot],lighting.START_ELEVATIONS[slot]]
	sync_grade_control()

func build_sun_panel(column:VBoxContainer)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	column.add_child(row)
	alt_text.custom_minimum_size.x=132.
	alt_text.add_theme_font_size_override("font_size",16)
	alt_text.modulate=Color("#ebce94")
	row.add_child(alt_text)
	sun_alt.name="Altitude"
	sun_alt.min_value=10.
	sun_alt.max_value=85.
	sun_alt.step=.5
	sun_alt.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sun_alt.custom_minimum_size=Vector2(148,30)
	sun_alt.scrollable=false
	sun_alt.tooltip_text="仅本局的当前时段有效，重启恢复默认仰角"
	sun_alt.value_changed.connect(slide_sun)
	row.add_child(sun_alt)
	sun_reset.text="复位"
	sun_reset.pressed.connect(reset_sun)
	row.add_child(sun_reset)

func choose_resolution(id:int, persist:=true) -> void:
	if id<0 or id>=RESOLUTION_TITLES.size():id=RenderPreset.FSR2
	if persist and id==render_preset:return
	render_preset=id
	resolution_buttons[id].button_pressed=true
	resize_sampling()
	apply_filters()
	frame_lens()
	if persist:
		prefs.set_value("quality","resolution_mode",id)
		prefs.save(pref_file)
		show_notice(RESOLUTION_DESCRIPTIONS[id])

func build_resolution_row(column:VBoxContainer) -> void:
	var row:=HBoxContainer.new()
	column.add_child(row)
	var title:=Label.new()
	title.text="分辨率"
	title.custom_minimum_size.x=53.
	row.add_child(title)
	var group:=ButtonGroup.new()
	for i in RESOLUTION_TITLES.size():
		var option:=Button.new()
		option.text=RESOLUTION_TITLES[i]
		option.tooltip_text=RESOLUTION_DESCRIPTIONS[i]
		option.toggle_mode=true
		option.button_group=group
		option.add_theme_color_override("font_pressed_color",Color("#f1d394"))
		option.add_theme_color_override("font_hover_pressed_color",Color("#f1d394"))
		option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		option.custom_minimum_size=Vector2(83,34)
		option.pressed.connect(choose_resolution.bind(i))
		row.add_child(option)
		resolution_buttons.append(option)

func setup_settings() -> void:
	ui_root.add_child(setting_panel)
	setting_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	setting_panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	setting_panel.grow_vertical=Control.GROW_DIRECTION_BOTH
	var style:=StyleBoxFlat.new();style.bg_color=Color("#192727f3")
	style.content_margin_left=24;style.content_margin_right=24
	style.content_margin_top=19;style.content_margin_bottom=18
	style.border_color=Color("#c8ad77");style.border_width_top=2
	setting_panel.add_theme_stylebox_override("panel",style)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",8);setting_panel.add_child(column)
	column.custom_minimum_size.x=386.
	var title:=HBoxContainer.new();column.add_child(title)
	var header:=Label.new();header.text="环境与镜头";header.modulate=Color("#ebce94")
	header.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.add_child(header)
	for j in 2:
		var group:=ButtonGroup.new();var row:=HBoxContainer.new();column.add_child(row)
		var label:=Label.new();label.text="时段" if j==0 else "天气";label.custom_minimum_size.x=53.;row.add_child(label)
		var titles:Array=lighting.TITLES if j==0 else lighting.WEATHER
		for i in titles.size():
			var button:=Button.new();button.text=titles[i];button.toggle_mode=true;button.button_group=group
			button.custom_minimum_size=Vector2(83,34);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(button);setting_buttons.append(button)
			if j==0:button.pressed.connect(set_time_of_day.bind(lighting.PRESET_IDS[i]))
			else:button.pressed.connect(set_scene_weather.bind(lighting.WEATHER_ORDER[i]))
	pending_label.add_theme_font_size_override("font_size",14);pending_label.modulate=Color("#d7c8a7")
	title.add_child(pending_label)
	column.add_child(HSeparator.new())
	build_sun_panel(column)
	column.add_child(HSeparator.new())
	build_resolution_row(column)
	var controls:=HBoxContainer.new();column.add_child(controls)
	display_button.text="全屏";display_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;display_button.pressed.connect(toggle_fullscreen);controls.add_child(display_button)
	visual_style.text="角色画风 · 柔色";visual_style.size_flags_horizontal=Control.SIZE_EXPAND_FILL;visual_style.pressed.connect(toggle_character_style);controls.add_child(visual_style)
	var graphics:=HBoxContainer.new();column.add_child(graphics)
	lut_switch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lut_switch.pressed.connect(toggle_sun_lut)
	graphics.add_child(lut_switch)
	light_choice.text="暖光";light_choice.toggled.connect(set_miniature);graphics.add_child(light_choice)
	light_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ui_root.add_child(steps_notice)
	steps_notice.position = Vector2(29, 112)
	steps_notice.add_theme_font_size_override("font_size", 20)
	steps_notice.add_theme_constant_override("outline_size", 5)
	steps_notice.add_theme_color_override("font_outline_color", Color(.055, .064, .075, .88))
	steps_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steps_notice.hide()
	quality_readout.add_theme_font_size_override("font_size",14)
	quality_readout.modulate=Color("#d7c8a7");column.add_child(quality_readout)
	get_window().size_changed.connect(resize_sampling)
	prefs.load(pref_file)
	var saved_weather:=int(prefs.get_value("environment","weather",0))
	if saved_weather not in lighting.WEATHER_ORDER:
		saved_weather=0
		prefs.set_value("environment","weather",saved_weather)
		prefs.save(pref_file)
	# Never restore a prior session's clock, warm light or either zone's grade.
	outside_lut=false
	bamboo_zone=true
	lighting.lut_enabled=true
	manual_warm=false
	footsteps.step_gain=FIXED_FOOT_GAIN
	river_wind.step_gain=FIXED_FOOT_GAIN
	lighting.set_preset(START_TIME_NOON,true)
	frame_lens()
	sync_sun_controls()
	lighting.set_weather(saved_weather)
	sync_miniature_for_weather()
	precinct_wind.set_density(1)
	# Cinema light is permanently enabled by default (UI toggle removed in V23E).
	set_cinema(true,false)
	aa_mode=AA.MSAA_FXAA
	RenderingServer.global_shader_parameter_set("realistic_mix",1.)
	for detail in get_tree().get_nodes_in_group("pbr_detail"):
		detail.visible=true
	apply_character_style(int(prefs.get_value("appearance","character_style",0)))
	# Older builds stored menu indices here. Remove them even on first launch.
	var migrated:=false
	for key in ["aa","af"]:
		if prefs.has_section_key("quality",key):
			prefs.erase_section_key("quality",key)
			migrated=true
	if migrated:prefs.save(pref_file)
	# The former, independent flags could select 4K and FSR2 at the same time.
	# New and upgraded profiles default to FSR2 until a preset is explicitly chosen.
	var saved_mode=prefs.get_value("quality","resolution_mode",RenderPreset.FSR2)
	choose_resolution(saved_mode if saved_mode is int else RenderPreset.FSR2,false)
	setting_panel.hide()

func set_cinema(_enabled:bool,_save:bool) -> void:
	# Permanently enabled in V23E.
	lighting.set_cinema(true)
	sensor.far=720.
	free_view.far=sensor.far

func show_notice(message:String) -> void:
	steps_notice.text=message
	if steps_notice_tween:
		steps_notice_tween.kill()
	steps_notice.modulate.a = 1.
	steps_notice.show()
	steps_notice_tween = create_tween()
	steps_notice_tween.tween_interval(1.15)
	steps_notice_tween.tween_property(steps_notice, "modulate:a", 0., .32)
	steps_notice_tween.tween_callback(steps_notice.hide)

func refresh_quality_readout() -> void:
	var viewport:=get_viewport()
	var pixels:=get_window().size
	var method:=RenderingServer.get_current_rendering_method()
	var engine:="Forward+" if method=="forward_plus" else method
	var samples:int=[1,2,4,8][int(viewport.msaa_3d)]
	var base:=get_window().content_scale_size if get_window().content_scale_mode==Window.CONTENT_SCALE_MODE_VIEWPORT else pixels
	var render_size:=Vector2i(Vector2(base)*viewport.scaling_3d_scale)
	var aa:String="FSR2" if render_preset==RenderPreset.FSR2 else ("MSAA %d×"%samples+(" + FXAA" if viewport.screen_space_aa else ""))
	quality_readout.text="%s  ·  3D %d × %d  ·  %s  ·  AF %d×" % [engine,render_size.x,render_size.y,aa,1<<int(viewport.anisotropic_filtering_level)]

func apply_filters() -> void:
	var vp:=get_viewport()
	aa_mode=AA.MSAA_FXAA
	vp.use_taa=false
	vp.use_debanding=true
	if render_preset==RenderPreset.FSR2:
		vp.msaa_3d=Viewport.MSAA_DISABLED
		vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR2
		vp.scaling_3d_scale=.77
		vp.fsr_sharpness=.25
	else:
		vp.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale=1.
		vp.msaa_3d=Viewport.MSAA_4X
		vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	vp.anisotropic_filtering_level=Viewport.ANISOTROPY_8X
	if river_mirror.capture:
		river_mirror.capture.anisotropic_filtering_level=vp.anisotropic_filtering_level
	refresh_quality_readout()

func resize_sampling() -> void:
	var win:=get_window()
	var desired:=Vector2i(3840,2160) if render_preset==RenderPreset.NATIVE_4K else Vector2i(2560,1440)
	win.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	if win.content_scale_size!=desired:win.content_scale_size=desired
	if win.content_scale_mode!=Window.CONTENT_SCALE_MODE_VIEWPORT:win.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	var ui_scale:=float(desired.y)/820.
	ui_root.scale=Vector2.ONE*ui_scale
	ui_root.size=Vector2(desired)/ui_scale
	refresh_quality_readout()

func set_miniature(enabled:bool) -> void:
	if lighting.weather==2:return
	manual_warm=enabled
	sync_miniature_for_weather()

func scene_eye() -> Vector3:
	if free_view.is_inside_tree() and free_view.current:return free_view.global_position
	return body.global_position+Vector3.UP*(1.49-seat_focus)

func frame_lens(_focus_m:=3.,dt:=0.) -> void:
	# World-space detail uses the traveller. Lens ramps need the actual projected
	# separation, since terrain and obstructions can shorten the follow boom.
	var behind:=0.
	if body.is_inside_tree() and sensor.is_inside_tree():
		var anchor:=scene_eye()
		if sensor.current and not first_person:
			behind=clampf((anchor-sensor.global_position).dot(-sensor.global_basis.z),0.,12.)
		lighting.view_origin=anchor
		lighting.follow_depth=behind
		RenderingServer.global_shader_parameter_set("walk_eye",Vector4(anchor.x,anchor.y,anchor.z,1. if sensor.current else 0.))
	# Keep the rider and people close by in focus. All cameras use this falloff in metres.
	var power:=FIXED_DEPTH
	lens.dof_blur_far_enabled=true
	lens.dof_blur_far_distance=lerpf(19.,9.,power)+behind
	lens.dof_blur_far_transition=lerpf(40.,24.,power)
	lens.dof_blur_near_enabled=false
	lens.dof_blur_amount=(.50-.08*power)*power*(1.5 if render_preset==RenderPreset.NATIVE_4K else 1.)

	if hanakage!=null and hanakage.focus_mix>.0001:
		var coastal:float=hanakage.focus_mix
		lens.dof_blur_far_distance+=coastal*82.
		lens.dof_blur_far_transition+=coastal*116.
		lens.dof_blur_amount*=1.-coastal*.52

func reset_cut_interpolation() -> void:
	loop_guard_pitch=0.
	for node:Node3D in [body,figure,air.broom,sensor]:
		node.reset_physics_interpolation()

func show_settings(open:bool) -> void:
	setting_panel.visible=open
	if open:
		air.clear_mouse_steering()
		hud_before_settings=ui.visible;ui.show();restore_capture=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		sync_miniature_for_weather()
		sync_sun_controls()
		setting_panel.reset_size()
		setting_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT,Control.PRESET_MODE_KEEP_SIZE)
		setting_panel.position.x-=36.
		setting_buttons[lighting.PRESET_IDS.find(lighting.preset)].set_pressed_no_signal(true)
		setting_buttons[lighting.TITLES.size()+lighting.WEATHER_ORDER.find(lighting.weather)].set_pressed_no_signal(true)
	else:
		ui.visible=hud_before_settings
		if restore_capture:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func restore_window(bounds:Rect2i) -> void:
	await get_tree().process_frame
	var win:=get_window()
	if win.mode==Window.MODE_WINDOWED:
		win.size=bounds.size
		win.position=bounds.position

func switch_perspective() -> void:
	# V keeps the actual viewing angle. Scripted starts can still level the eye.
	var down:=asin(clampf(sensor.global_basis.z.y,-1.,1.))
	set_first_person(not first_person)
	if first_person:
		eye_pitch=clampf(down,-1.30,1.34)
	elif not air.mounted:
		# Invert the chase boom and its aiming offset, including the stair incline.
		var rise:=stair_tilt(-cos(yaw))
		var bias:=.46*sin(down)-(.27-.45*rise)*cos(down)
		pitch=clampf(down+rise+asin(clampf(bias/maxf(distance,.75),-.95,.95)),-.30,1.12)

func stair_tilt(forward_z:float) -> float:
	var north:=-body.position.z
	var slope:=smoothstep(-45.,-40.,north)*(1.-smoothstep(float(layout.summit)-1.5,float(layout.summit)+2.5,north))
	return -.23*forward_z*slope

func set_first_person(enabled:bool) -> void:
	first_person=enabled
	frame_lens()
	hard_camera=true
	show_character_from_eyes(enabled)
	sensor.near=.075
	if enabled:
		eye_pitch=0.
		if air.mounted:yaw=PI-air.heading
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func fit_costume(response:SkeletonModifier3D) -> void:
	for part:MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		if not part.mesh.resource_name.ends_with("Marisa_Body"):continue
		for i in part.mesh.get_surface_count():
			if not part.mesh.surface_get_material(i).resource_name.ends_with("/ Complexion"):continue
			var thighs:=MeshInstance3D.new();thighs.name="UpperLegs"
			riding_thighs=thighs
			thighs.mesh=preload("res://assets/riding-thighs.res")
			var skin_finish:=part.get_active_material(i).duplicate() as ShaderMaterial
			# Arm correction data is indexed by vertices of the original body.
			skin_finish.set_shader_parameter("arm_corrective",false)
			thighs.material_override=skin_finish
			fx.portrait_materials.append(skin_finish)
			part.get_parent().add_child(thighs);thighs.transform=part.transform
			thighs.skeleton=thighs.get_path_to(skeleton);thighs.skin=part.skin
			break
		break
	var silk:=ShaderMaterial.new();silk.shader=preload("res://character.gdshader")
	silk.set_shader_parameter("ribbon_silk",true);silk.set_shader_parameter("fabric_kind",1)
	silk.set_shader_parameter("weave",preload("res://assets/cloth-weave.png"))
	fx.portrait_materials.append(silk)
	hat_tie.name="HatBowTail";skeleton.add_child(hat_tie)
	hat_tie.fit(skeleton,response,silk);head_meshes.append(hat_tie)
	response.modification_processed.connect(hat_tie.simulate)

func show_character_from_eyes(enabled:bool) -> void:
	fx.eye_camera=enabled
	for mesh in head_meshes:
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if world_vest:world_vest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if eye_vest:eye_vest.visible=enabled

func stand_idle(dt:float) -> void:
	if playing=="HatIdle":
		var length_sec:float=animator.get_animation(clips["HatIdle"]).length
		if not animator.is_playing() or animator.current_animation_position>=length_sec-.025:
			idle_wait=0.;next_gesture=idle_clock.randf_range(38.,64.)
			play_clip("Idle",1.)
		return
	idle_wait+=dt
	if idle_wait>=next_gesture:
		idle_wait=0.;play_clip("HatIdle",1.)
	else:play_clip("Idle",1.)

func play_clip(title: String, speed: float) -> void:
	if title != playing and clips.has(title):
		var blend:=.39 if title=="Sit" or playing=="Sit" else .105 if playing in PHASED else .16 if title.begins_with("Ride") else .125
		if title=="HatIdle" or playing=="HatIdle":blend=.32
		elif title=="Idle" and playing in ["Walk","Run"]:blend=.24
		elif playing=="Spiral" and title.begins_with("Ride"):blend=.17
		elif playing in ["Jump","Drop"]:blend=.12
		animator.play(clips[title],blend)
		playing = title
		seen[title] = true
	animator.speed_scale = speed

func sample_action(title:String,progress:float,dt:float) -> void:
	if playing!=title:
		entry_rotation.clear()
		entry_position.clear()
		for i in skeleton.get_bone_count():
			entry_rotation.append(skeleton.get_bone_pose_rotation(i))
			entry_position.append(skeleton.get_bone_pose_position(i))
		entry_age=0.
		animator.play(clips[title],0.)
		playing=title
		seen[title]=true
	animator.speed_scale=1.
	animator.seek(clampf(progress,0.,1.)*animator.current_animation_length,true,true)
	entry_age+=dt
	if entry_age<.075:
		var weight:=smoothstep(0.,.075,entry_age)
		for i in entry_rotation.size():
			skeleton.set_bone_pose_rotation(i,entry_rotation[i].slerp(skeleton.get_bone_pose_rotation(i),weight))
			skeleton.set_bone_pose_position(i,entry_position[i].lerp(skeleton.get_bone_pose_position(i),weight))

var awaiting_opening:=false
func down(key: Key) -> float:
	if awaiting_opening or wheel.visible:return 0.
	return 1.0 if not free_view.current and not setting_panel.visible and Input.is_physical_key_pressed(key) else 0.0

func _physics_process(dt: float) -> void:
	if finished: return
	guest.before_camera(self)
	var north := -body.position.z
	var prev_yaw:=figure.rotation.y
	var prev_speed:=Vector2(body.velocity.x,body.velocity.z).length()
	air.tick_timers(dt)
	stream_update-=dt
	if stream_update<=0.:
		stream_update=.18
		var closest:=INF
		for v in layout.stream:
			var point:=Vector3(v[0],v[2],-float(v[1]));var gap:=point.distance_squared_to(body.position)
			if gap<closest:closest=gap;stream_voice.position=point
	var throttle:=down(KEY_W)+down(KEY_UP)-down(KEY_S)-down(KEY_DOWN)
	var rudder:=down(KEY_D)+down(KEY_RIGHT)-down(KEY_A)-down(KEY_LEFT)
	var vertical:=down(KEY_SPACE)-down(KEY_CTRL)
	var forward := Vector3(sin(yaw),0,-cos(yaw))
	var sideways := Vector3(cos(yaw),0,sin(yaw))
	var steer := (forward*(down(KEY_W)+down(KEY_UP)-down(KEY_S)-down(KEY_DOWN))+sideways*(down(KEY_D)+down(KEY_RIGHT)-down(KEY_A)-down(KEY_LEFT))).limit_length(1.0)
	var fast:=down(KEY_SHIFT)>0.
	if air.mounted and fast and throttle==0. and down(KEY_S)+down(KEY_DOWN)==0.:
		throttle=1.
	if free_view.current and not setting_panel.visible:free_view.travel(dt)
	if trail_check:
		verify_frame+=1
		var planar_position:=Vector2(body.position.x,north)
		var diff:=trail_marks[trail_current]-planar_position
		if diff.length()<(.48 if trail_current==trail_marks.size()-1 else .32):
			trail_current+=1
			if trail_current==trail_marks.size():
				var good:bool=trail_top>6. and body.is_on_floor() and not air.mounted
				print("BACKTRAIL_CHECK ",good," checkpoints=",trail_current," peak=",trail_top," position=",body.position)
				get_tree().quit(0 if good else 2)
				return
			diff=trail_marks[trail_current]-planar_position
		steer=Vector3(diff.x,0,-diff.y).normalized()
		fast=north>24.
		trail_top=maxf(trail_top,body.position.y)
		if verify_frame>4100:
			print("BACKTRAIL_BLOCKED ",trail_current," at ",body.position," target ",trail_marks[trail_current])
			get_tree().quit(2)
			return
	if inside_check:
		verify_frame+=1
		steer=Vector3.FORWARD if verify_frame<340 else Vector3.ZERO
		if verify_frame==350:
			var passed:=north>17.2 and body.position.y>.85
			print("INTERIOR_CHECK ",passed," actual_position ",body.position)
			get_tree().quit(0 if passed else 2)
			return
	if tour:
		tour_tick+=1
		steer=Vector3.FORWARD if tour_tick<189 else Vector3.ZERO
		fast=tour_tick>=71 and tour_tick<182
		if tour_tick==216:
			start_at(-40.)
			body.position.x=-1.32
			figure.rotation.y=PI-.025
			yaw=1.00
			distance=3.44
			pitch=.06
			air.toggle_mount()
		throttle=1.0 if tour_tick>=250 and tour_tick<586 else 0.
		if tour_tick>=216:fast=tour_tick>=342 and tour_tick<583
		rudder=.24 if tour_tick>=295 and tour_tick<325 else -.33 if tour_tick>=351 and tour_tick<397 else .19 if tour_tick>=433 and tour_tick<465 else .22 if tour_tick>=485 and tour_tick<510 else 0.
		vertical=.68 if tour_tick>=270 and tour_tick<311 else .79 if tour_tick>=502 and tour_tick<571 else 0.
		if tour_tick==245:camera_override=1.75
		if tour_tick==593:air.toggle_mount()
		if tour_tick>=688 and tour_tick<745:steer=Vector3(.19,0,-1.).normalized()
		if tour_tick>=770:
			finished=true
			get_tree().quit()
			return
	if flight_check:
		verify_frame+=1
		steer=Vector3.ZERO
		if verify_frame==18:air.jump_request()
		if verify_frame==110:air.toggle_mount()
		throttle=1.0 if verify_frame>=145 and verify_frame<235 else 0.0
		fast=verify_frame>=180 and verify_frame<229
		rudder=1.0 if verify_frame in range(192,215) else 0.0
		vertical=1. if verify_frame>=248 and verify_frame<304 else 0.
		if verify_frame==167:flight_results["slow_speed"]=air.current_speed
		if verify_frame==225:flight_results["fast_speed"]=air.current_speed
		if verify_frame==235:neutral_drift=body.position.z
		if verify_frame==249:flight_results["coast_m"]=absf(neutral_drift-body.position.z)
		if verify_frame==310 and air.mounted:
			var at_release:=body.position
			air.toggle_mount()
			flight_results["broom_hidden_on_key"]=not air.broom.visible and not air.mounted
			flight_results["release_displacement"]=body.position.distance_to(at_release)
			flight_results["release_clearance"]=air.last_drop_height
	if not photograph.is_empty():
		var tick:=photo_tick
		if tick==92:air.jump_request()
		if tick==180:air.toggle_mount()
		if tick>=203 and tick<368:
			throttle=1.
			fast=tick>=275
			rudder=.28 if tick>=266 and tick<297 else -.20 if tick>=327 and tick<358 else 0.
		if tick>=254 and tick<260:vertical=.25
		if tick>=369 and tick<409:throttle=0.;rudder=0.
	if verifying:
		verify_frame += 1
		if verify_frame > 14 and north < 12.70:
			var cross_x := road_x(north+2.4) if north < -43 else 0.0
			if north > 4: cross_x = minf(1.39,(north-4)*.40)
			steer = Vector3(clampf((cross_x-body.position.x)*.85,-.7,.7),0,-1).normalized()
			fast = verify_frame > 110 and (north < -12 or (north > -5.5 and north < 4.0))
		else: steer = Vector3.ZERO
	var planar:=0.0
	var backwards:=false
	wheel.tick(dt,steer.length_squared()>.01)
	if wheel.active==wheel.FEINT:
		planar=wheel.rush(dt)
	elif seat_phase!="":
		tick_seat(dt)
	elif air.mounted:
		var old_heading:float=air.heading
		fx.boosting=boost_active(fast,air.current_speed)
		air.fly(dt,throttle,-rudder,clampf(vertical,-1,1),fast,free_view.current)
		planar=air.current_speed
		if air.barrel_elapsed>=0.:
			sample_action("Spiral",air.barrel_elapsed/air.BARREL_SECONDS,dt)
		elif air.dash_elapsed>=0.:
			sample_action("Spiral",air.dash_elapsed/air.SPIN_SECONDS,dt)
		elif air.mount_clock<air.MOUNT_SECONDS:
			sample_action("Mount",air.mount_clock/air.MOUNT_SECONDS,dt)
		elif air.mounted:play_clip("RideFast" if planar>6.4 else "Ride",.91+planar*.021)
		follow_rider(dt,old_heading)
		forward=Vector3(sin(yaw),0,-cos(yaw))
	else:
		air.ground_begin(dt)
		var stair_stride:float=.86 if air.physics_cloth.stairs.active else 1.
		var ground_speed:float=(RUN if fast else WALK)*stair_stride
		var goal := highlands.guide(body.position,steer*ground_speed,ground_speed)
		var stop_rate:float=maxf(WALK,prev_speed)/(.075 if air.dismounting and air.jump_phase=="recover" else .17)
		var accel:float=11.5 if air.jump_phase=="drop" else (9.1 if air.jump_phase=="air" else (stop_rate if steer.length_squared()<.01 else (16.8 if fast else 12.0)))
		var drift := Vector2(body.velocity.x,body.velocity.z).move_toward(Vector2(goal.x,goal.z),dt*accel)
		body.velocity.x = drift.x
		body.velocity.z = drift.y
		body.move_and_slide()
		var measured := body.get_real_velocity()
		planar = Vector2(measured.x,measured.z).length()
		if drift.length() > .07 and steer.length_squared() > .01:
			backwards=first_person and steer.dot(forward)<-.55
			var facing:Vector3=-steer if backwards else steer
			figure.rotation.y = lerp_angle(figure.rotation.y,atan2(facing.x,facing.z),1.0-exp(-dt*14))
		elif first_person and not free_view.current:figure.rotation.y=lerp_angle(figure.rotation.y,PI-yaw,1.-exp(-dt*12.))
		var marker:float=air.ground_end(dt)
		if marker>=0:
			if air.dismounting:sample_action("Drop",air.drop_pose,dt)
			else:sample_action("Jump",marker,dt)
		elif wheel.active>=0:play_clip("Idle",1.)
		elif planar < .14 and steer.length_squared() < .01: stand_idle(dt)
		elif planar > 1.95:
			var stair_cadence:float=1.10 if air.physics_cloth.stairs.active else 1.
			play_clip("Run",(-1. if backwards else 1.)*clampf(planar/BASE_RUN,.42,1.68)*stair_cadence)
		else:
			var stair_cadence:float=1.10 if air.physics_cloth.stairs.active else 1.
			play_clip("Walk",(-1. if backwards else 1.)*clampf((planar/BASE_WALK)*.93,.34,1.48)*stair_cadence)
	north = -body.position.z
	if playing not in ["Idle","HatIdle"]:idle_wait=0.
	if playing not in PHASED:animator.advance(dt)
	if seat_type=="Floor":update_floor_drape()
	air.physics_cloth.sample_motion(dt,playing,animator.current_animation_position,animator.current_animation_length,(planar-prev_speed)/dt,angle_difference(prev_yaw,figure.rotation.y)/dt,body.get_real_velocity().y)
	river_wind.track_wave_field(body.global_position)
	var wake_velocity:Vector3=air.flight_velocity if air.mounted else body.get_real_velocity()
	var skim_speed:=Vector2(wake_velocity.x,wake_velocity.z).length()
	var drive:bool=air.mounted and boost_active(fast,skim_speed)
	fx.boosting=drive
	river_wind.update_wake(dt,body.position,wake_velocity,air.mounted,skim_speed,maxf(air.plunge_mix,air.pressure),drive)
	if not air.mounted or river_wind.was_wading:
		river_wind.update_feet(body,air.mounted,air.jump_phase,air.physics_cloth.phase,feet,skeleton)
	var center:=body.position+Vector3.UP*(.44 if not air.mounted else -clampf(air.clearance*.38,0.,1.1))
	var flight_push:float=(1.-smoothstep(1.4,4.8,air.clearance))*(.75+.35*smoothstep(2.,16.,planar)) if air.mounted else (.85+.25*smoothstep(.1,3.5,planar))
	if air.mounted and not drive:flight_push*=.18
	RenderingServer.global_shader_parameter_set("meadow_body",Vector4(center.x,center.y,center.z,flight_push))
	var walking_feet:bool=wheel.active!=wheel.FEINT and not air.mounted and body.is_on_floor() and planar>.22
	footsteps.step(dt,walking_feet,playing,air.physics_cloth.phase,backwards)
	for foot_key in feet:
		var foot_at:=skeleton.to_global(skeleton.get_bone_global_pose(feet[foot_key]).origin)
		var field_name:="meadow_foot_l" if foot_key=="foot.l" else "meadow_foot_r"
		RenderingServer.global_shader_parameter_set(field_name,Vector4(foot_at.x,foot_at.y,foot_at.z,1. if walking_feet else 0.))
	var over_water:=is_finite(river_wind.level_at(body.position))
	var snowy:bool=air.mounted and lighting.coating>.25 and not over_water and air.clearance<3.4 and planar>=5.5
	if snowy and absf(body.position.x)<53. and absf(body.position.z)<83.:
		snowy=weather_fx.roof_height(body.position)<body.position.y-air.clearance+.27
	highlands.track(dt,body.position,planar if not air.mounted or drive else 0.,air.mounted,air.clearance if air.mounted else 0.,air.pressure,snowy)
	weather_fx.wind_pressure=air.pressure
	precinct_wind.wake_center=body.position
	precinct_wind.wake_power=air.pressure
	fx.sample_passby(dt,body.position,air.flight_velocity if air.mounted else Vector3.ZERO,air.pressure,precinct_wind,air.clearance,over_water)
	if not air.mounted:peak_run_speed=maxf(peak_run_speed,planar)
	var hint_text:=""
	update_bamboo_grade(scene_eye())
	place.text = "山麓旧道" if north < -43 else ("鎮守の森 · 石段" if north < float(layout.summit) else ("鳥居 · 参道" if north < 6.8 else "博麗神社 · 拝殿"))
	if air.mounted:
		place.text+="   /   "+("疾飞" if air.current_speed>6.4 else "御帚")
		motion.text="右键轻点桶滚／按住驾驶 · Alt＋滚轮缩放    A/D 转向    Shift 疾飞    W/S 进退    空格/Ctrl 升降    X 垂直俯冲    C 右弧 / Z 左弧    左键/Q 回旋    F 收帚"
		if air.overdrive:motion.text="超高速    S / 再点 Shift 减速    X 垂直俯冲    C 右弧 / Z 左弧    左键/Q 回旋    F 收帚"
		elif air.overdrive_window>0.:motion.text="轻点 Shift 突破音障   "+motion.text.replace("    ","  ")
	else:
		motion.text=("Z 起身" if seat_type=="Floor" else "") if seated else "WASD 移动    Shift 跑    F 骑扫把    按住Z动作"
		if wheel.active in [wheel.GREET,wheel.BROOM]:motion.text="WASD 移动    移动结束动作    按住Z动作"
		if not free_view.current and not setting_panel.visible:
			if seat_phase=="hold" and seat_type=="Bench":
				hint_text="E　起身"
			elif not seated and body.is_on_floor() and air.jump_phase in ["","recover"]:
				var bench:=nearest_bench()
				if bench_reachable(bench):
					hint_text="E　茶座坐下" if bench in highlands.tea_places else "E　坐下"
	action_hint.visible=not hint_text.is_empty() and not wheel.visible and wheel.active<0
	if action_hint.visible and action_hint.text!=hint_text:action_hint.text=hint_text
	if not air.mounted and not seated:
		if STORE.indoors(body.position):motion.text=motion.text.replace("F 骑扫把    ","")
		elif STORE.on_boards(body.position):motion.text=motion.text.replace("F 骑扫把","靠近自动开门")
	motion.text+="    V 第三人称    H 自由镜头    F2 隐藏    F11 全屏    Tab/Esc 菜单·退出"
	if free_view.current:
		motion.text="自由镜头    WASD 移动    鼠标环视    空格/Ctrl 升降    Shift 加速    H 返回    F2 隐藏    F11 全屏    Esc 释放"
	if setting_panel.visible:
		var time_title:String=lighting.TITLES[lighting.PRESET_IDS.find(lighting.preset)]
		pending_label.text="光照正在过渡" if lighting.progress<1. else "天气正在过渡" if lighting.weather_progress<1. else time_title+"  ·  "+lighting.WEATHER[lighting.weather]
		display_button.text="返回窗口" if get_window().mode==Window.MODE_FULLSCREEN else "全屏"
	if Vector2(body.position.x-STORE.SITE.x,body.position.z-STORE.SITE.z).length_squared()<96.04:place.text="魔法の森 · 霧雨魔法店"
	if STORE.indoors(body.position):place.text="霧雨魔法店 · 星読の間"
	if north>23.2:place.text="奥の祠 · 山顶小祠" if north>60 else "裏参道 · 后山小路"
	if north>74.:place.text="山峡の入江 · 小海" if north>158. else "裏山 · 春風の花野"
	if north>216. and north<244. and preload("res://field_layout.gd").sun_area(body.position.x,body.position.z)!=0:
		place.text="裏山 · 太陽の畑"
	if body.position.y< -28.:
		body.position.y=move_toward(body.position.y,-27.98,dt*12.)
		body.velocity.y=maxf(body.velocity.y,4.)
	update_camera(forward,dt)
	rain_cameo.after_camera(self,dt)
	secrets.follow(self,dt)
	guest.after_camera(self,dt)
	guest.present(self)
	var view:=get_viewport().get_camera_3d()
	var chest_point:=body.global_position+Vector3.UP*1.24
	var shade:float=0.
	if absf(chest_point.x)<53. and chest_point.z> -81. and chest_point.z<83.:
		shade=smoothstep(.16,.78,weather_fx.roof_height(chest_point)-chest_point.y)
	shade=maxf(shade,STORE.shelter_mix(chest_point))
	rider_shelter=lerpf(rider_shelter,shade,1.-exp(-dt*7.))
	RenderingServer.global_shader_parameter_set("rider_shelter",rider_shelter)
	if view and head_joint>=0:
		var head_motion:=skeleton.get_bone_global_pose(head_joint)*skeleton.get_bone_global_rest(head_joint).affine_inverse()
		var eye_center:=skeleton.to_global(head_motion*Vector3(0.,1.479,.078))
		var viewer:=figure.global_basis.orthonormalized().transposed()*(view.global_position-eye_center)
		var riding_bank:float=air.roll if air.mounted else -air.physics_cloth.ground_turn*.35
		var pressure:float=maxf(smoothstep(5.6,12.7,air.current_speed),air.physics_cloth.diving_weight) if air.mounted else 0.
		fx.update_portrait(dt,viewer,playing,air.physics_cloth.phase,riding_bank,pressure,lighting.precipitation,air.physics_cloth.attention_aim,maxf(air.brake_mix,air.physics_cloth.landing_compression),maxf(pressure,maxf(air.charge_pose,air.dash_strength)),maxf(air.plunge_mix,air.fall_wind if air.jump_phase=="drop" else 0.),air.flight_velocity.length() if air.mounted else 0.)
		air.physics_cloth.track_ground_view(dt,fx.portrait_aim,(not first_person or free_view.current) and not air.mounted)
	var arc_blur:float=maxf(air.plunge_mix,1.-smoothstep(.35,1.22,air.pull_age) if air.pull_age>=0. else 0.)
	fx.flight_view(dt,air.mounted,air.flight_velocity,air.broom,air.roll,air.mount_mix>.68,arc_blur)
	if verifying: check_route(north,planar)
	if flight_check and verify_frame>=412:
		flight_results.merge({"jump":air.peak_jump,"landed_jump":air.touch_count,"landed_broom":not air.mounted,"bank":air.bank_peak,"max_turn_step":air.max_angle_step,"downwash_frames":fx.breeze_frames,"foliage_surfaces":fx.materials.size(),"wind_db":fx.sound_peak,"clips":seen,"live_skirt_contact_samples":air.physics_cloth.contact_samples,"max_live_skirt_correction_m":air.physics_cloth.largest_residual})
		var good:bool=air.touch_count==1 and air.peak_jump>1.0 and not air.mounted and air.bank_peak>.13 and air.max_angle_step<.05 and flight_results.fast_speed>9.0 and flight_results.slow_speed>3.7 and flight_results.coast_m>.23 and fx.breeze_frames>20 and fx.materials.size()>5 and fx.sound_peak>-30 and seen.has("Jump") and seen.has("RideFast") and seen.has("Ride") and air.physics_cloth.contact_samples>0
		flight_results.merge({"drop_frames":air.drop_frames,"drop_touch":air.drop_landings,"blur_peak":fx.peak_blur,"air_streaks":fx.peak_streams,"inertia_response":air.physics_cloth.peak_spring,"broom_shader":fx.reed_materials.size(),"cloth_seat_surfaces":fx.seat_materials.size()})
		good=good and flight_results.broom_hidden_on_key and flight_results.release_displacement<.001 and flight_results.release_clearance>1.7 and air.drop_frames>16 and air.drop_landings==1 and body.is_on_floor() and fx.peak_blur>.6 and fx.peak_streams>=6 and air.physics_cloth.peak_spring>.20 and not fx.reed_materials.is_empty() and not fx.seat_materials.is_empty()
		print("FLIGHT_CHECK ",JSON.stringify(flight_results)," PASS ",good)
		finished=true
		get_tree().quit(0 if good else 2)
	if not photograph.is_empty(): photo_mode()

func boost_active(fast:bool,speed:float)->bool:
	return fast or air.overdrive or air.dash_elapsed>=0. or air.barrel_elapsed>=0. or air.dive_time>=0. or air.pull_age>=0. or speed>=8.2

func follow_rider(dt:float,old_heading:float)->void:
	camera_override=maxf(0.,camera_override-dt)
	pitch_override=maxf(0.,pitch_override-dt)
	if first_person:
		yaw=wrapf(yaw-angle_difference(old_heading,air.heading),-PI,PI)
		follow_rate=0.
		return
	if camera_override>0. or free_view.current or not air.mounted:
		follow_rate=0.
		return
	# Never yank a player's third-person mouse orbit back behind Marisa unless verifying or right-mouse steering!
	if manual_orbit and not verifying:
		var turn_delta:float=angle_difference(old_heading,air.heading)
		yaw=wrapf(yaw-turn_delta,-PI,PI)
		follow_rate=0.
		return
	# Integrate in the heading frame. Feed forward the turn, so extra yaw lag
	# comes from the bank rather than growing without bound with speed.
	var delta_heading:float=angle_difference(old_heading,air.heading)
	var turn_rate:float=delta_heading/maxf(.0001,dt)
	var lag:=deg_to_rad(5.6)*clampf(turn_rate/1.32,-1.,1.)*smoothstep(.025,.24,absf(air.roll))
	var error:=angle_difference(yaw,PI-old_heading+lag)
	var omega:=12.0
	var decay:=exp(-omega*dt)
	var relative:float=follow_rate+turn_rate
	var accel:float=relative-omega*error
	var step:float=error-(error-accel*dt)*decay-delta_heading
	var limit:=deg_to_rad(126.)
	follow_rate=clampf((relative-omega*accel*dt)*decay-turn_rate,-limit,limit)
	yaw=wrapf(yaw+clampf(step,-limit*dt,limit*dt),-PI,PI)
	if pitch_override<=0. and air.current_speed>2.:
		var slope:float=atan2(air.flight_velocity.y,maxf(.1,air.current_speed))
		var target_pitch:=.19-clampf(slope*.24,-deg_to_rad(6.),deg_to_rad(6.))
		pitch=lerpf(pitch,target_pitch,1.-exp(-1.8*dt))

func roll_progress() -> float:
	if air.barrel_elapsed>=0.:return clampf(air.barrel_elapsed/air.BARREL_SECONDS,0.,1.)
	return clampf(air.dash_elapsed/air.SPIN_SECONDS,0.,1.)

func flight_lens(rest:float,cockpit:bool,dt:float) -> void:
	var target:=rest
	var speed:=5.5
	if air.mounted:
		if air.dive_mode=="vertical" and (air.dive_time>=0. or air.pull_age>=0.):
			var falling:float=clampf(-air.flight_velocity.y/23.5,0.,1.)
			target+=17.*smoothstep(.02,1.,falling)
			if air.pull_age>=0.:target+=9.*(1.-smoothstep(.0,.85,air.pull_age))
		elif air.dive_mode in ["right","left"] and (air.dive_time>=0. or air.pull_age>=0.):
			var pull:float=1.-smoothstep(.37,1.22,air.pull_age) if air.pull_age>=0. else 0.
			var arc:float=maxf(air.plunge_mix,pull)
			target=lerpf(target,78.5,arc)
			speed=9.0
		if air.dash_elapsed>=0. or air.barrel_elapsed>=0.:speed=18.
		if air.overdrive:
			var launch_t:float=air.CHARGE_SECONDS+air.LAUNCH_HOLD
			var released:float=air.overdrive_age-launch_t
			var launch:float=smoothstep(-.005,.125,released)
			var overshoot:float=smoothstep(0.,.095,released)*(1.-smoothstep(.16,.54,released))
			var coil_fov:float=lerpf(rest,45.5,air.charge_pose)
			target=lerpf(coil_fov,66.7,launch)+1.8*overshoot
			speed=24. if released<0. else 26.
		if not cockpit and (air.dash_elapsed>=0. or air.barrel_elapsed>=0.):
			var phase:=roll_progress()
			target+=3.5*smoothstep(0.,.32,phase)*(1.-smoothstep(.58,1.,phase))
		if cockpit:target=minf(target,78.)
	if not air.mounted:target+=5.2*air.fall_wind
	sensor.fov=lerpf(sensor.fov,target,1.-exp(-dt*speed))
	if air.overdrive and not cockpit:sensor.fov=minf(68.5,sensor.fov)

# Separate the smooth ground slope from short vertical bumps under the capsule.
# The follow target retains the full height and travel of a continuous incline.
func ground_camera_offset(dt:float) -> float:
	var grounded:bool=not air.mounted and body.is_on_floor() and not seated and air.jump_phase in ["","recover"]
	if hard_camera or not grounded or not is_finite(ground_eye_y) or absf(ground_eye_y-body.position.y)>0.65:
		ground_eye_y=body.position.y
		ground_eye_speed=0.
		gait_camera_mix=0.
	if not grounded:return 0.
	var moving:=playing in ["Walk","Run"]
	gait_camera_mix=move_toward(gait_camera_mix,1. if moving else 0.,dt*8.)
	if gait_camera_mix<=0.:
		ground_eye_y=body.position.y
		ground_eye_speed=0.
		return 0.
	# Predict steady ascent; correct rough-ground residuals without following every lip.
	var decay:=exp(-dt*3.)
	var predicted:=ground_eye_y+ground_eye_speed*dt
	var error:=body.position.y-predicted
	ground_eye_y=predicted+(1.-decay*decay)*error
	ground_eye_speed+=pow(1.-decay,2)*error/maxf(dt,.0001)
	return .5*gait_camera_mix*(ground_eye_y-body.position.y)

func update_camera(forward: Vector3,dt: float) -> void:
	var ground_offset:=ground_camera_offset(dt)
	if first_person or not air.mounted:
		aim_point=Vector3.INF;last_camera_target=Vector3.INF;follow_velocity=Vector3.ZERO
	if first_person:
		var eye:=body.position+Vector3.UP*1.49
		if head_joint>=0:
			var head_pos:=skeleton.to_global(skeleton.get_bone_global_pose(head_joint).origin)
			if gait_camera_mix>0. and not air.mounted:
				var rest:=skeleton.to_global(skeleton.get_bone_global_rest(head_joint).origin)
				rest.y-=figure.position.y
				head_pos=head_pos.lerp(rest,.5*gait_camera_mix)
			eye=head_pos+Vector3.UP*.124
		eye.y+=ground_offset
		var nod:=smoothstep(.14,1.34,eye_pitch)
		var facing:Vector3=air.heading_vector() if air.mounted else Vector3(sin(figure.rotation.y),0.,cos(figure.rotation.y))
		if air.dash_elapsed>=0.:
			var hold:=sin(PI*clampf(air.dash_elapsed/air.SPIN_SECONDS,0.,1.))
			eye=eye.lerp(body.position+Vector3.UP*1.48+facing*.14,hold)
		var end:=eye+facing*(.068+nod*(.076 if air.mounted else .109))+forward*(.024+.040*nod)
		if air.mounted:
			var sideways:=facing.cross(Vector3.UP)
			var speed_weight:=clampf(air.current_speed/13.,0.,1.)
			end+=sideways*(.024+.0018*speed_weight*sin(air.clock*38.))+Vector3.UP*.0013*speed_weight*sin(air.clock*33.1)
		var feeler:=PhysicsRayQueryParameters3D.create(eye,end)
		feeler.exclude=[body.get_rid()]
		var obstruction:=get_world_3d().direct_space_state.intersect_ray(feeler)
		eye=end if obstruction.is_empty() else Vector3(obstruction.position)+(eye-end).normalized()*.046
		sensor.position=eye
		var look:Vector3=forward*cos(eye_pitch)-Vector3.UP*sin(eye_pitch)
		var tilt:float=air.roll*.14 if air.mounted else 0.
		sensor.look_at(eye+look,Vector3.UP.rotated(look,tilt))
		var wide:float=smoothstep(6.8,12.7,air.current_speed) if air.mounted else 0.
		flight_lens(WALK_FOV+6.8*wide,true,dt)
		frame_lens(3.,dt)
		if hard_camera:reset_cut_interpolation()
		last_camera_focus=eye
		hard_camera=false
		return
	var focus := body.position+Vector3.UP*(1.07 if air.mounted else 1.21-seat_focus)
	if wheel.active==wheel.FEINT:focus.y-=.31*smoothstep(.14,.40,wheel.elapsed)*(1.-smoothstep(.12,.6,wheel.elapsed-wheel.landed) if wheel.landed>=0. else 1.)
	focus.y+=ground_offset
	var rolling:bool=air.mounted and (air.barrel_elapsed>=0. or air.dash_elapsed>=0.)
	if not rolling:
		bank_camera=lerpf(bank_camera,clampf(air.roll*(.055+.36*air.pressure),-.177,.177)*smoothstep(.14,.40,absf(air.roll)) if air.mounted else 0.,1.-exp(-dt*4.8))
	if not hard_camera and air.jump_phase=="air":focus.y=lerpf(last_camera_focus.y,focus.y,1.-exp(-dt*10.))
	last_camera_focus=focus
	var climb_look:=stair_tilt(forward.z)*(.52 if air.mounted else 1.0)
	var angle := pitch-climb_look
	var fly_ratio:float=clampf(air.current_speed/12.,0,1) if air.mounted else 0.
	var overdrive_ratio:float=smoothstep(12.7,20.8,air.current_speed)*air.pressure if air.mounted else 0.
	var charge:float=air.charge_pose
	var recoil:float=(1.-smoothstep(.26,.60,.64-air.brake_time)) if air.brake_time>0. else 0.
	var launch_t:float=air.CHARGE_SECONDS+air.LAUNCH_HOLD
	var released_age:float=(air.overdrive_age-launch_t) if air.overdrive else -1.
	var kick:float=(smoothstep(-.01,.055,released_age)*(1.-smoothstep(.24,.58,released_age))) if air.overdrive else 0.
	var boom_shake:float=((1.-smoothstep(0.,.22,released_age)) if released_age>=0. else 0.) if air.overdrive else 0.
	var x_weight:=0.
	if air.mounted and air.dive_mode in ["vertical","left","right"]:
		if air.dive_time>=0.:x_weight=smoothstep(0.,.17,air.dive_time)
		elif air.pull_age>=0.:x_weight=1.-smoothstep(.64,1.35,air.pull_age)
	var curve:float=x_weight if air.dive_mode!="vertical" else 0.
	if curve>.001:
		var dutch:float=-air.dive_side*deg_to_rad(14.)*curve
		bank_camera=lerpf(bank_camera,dutch,1.-exp(-dt*19.))
	var boost_chase:float=smoothstep(6.8,12.7,air.current_speed) if air.mounted else 0.
	var fast_chase:=flight_distance+lerpf(1.10*boost_chase,1.85,overdrive_ratio)
	# Include launch recoil in the same chase budget as the damped boom.
	var desired_dist:=fast_chase+.70*curve-.48*charge+.88*kick-.34*recoil if air.mounted else distance
	if seat_type=="Bench" and seat_anchor in highlands.tea_places:
		desired_dist=lerpf(desired_dist,minf(desired_dist,2.36),smoothstep(0.,.32,seat_focus))
	if air.overdrive and released_age<.04:desired_dist=lerpf(desired_dist,flight_distance-.50,charge)
	angle-=deg_to_rad(.7)*overdrive_ratio+deg_to_rad(1.2)*charge*(1.-kick)
	var loop_u:=roll_progress()
	var loop_open:=smoothstep(0.,.15,loop_u)*(1.-smoothstep(.82,1.,loop_u))
	var side_arc:=0.
	if rolling:
		var barrel:bool=air.barrel_elapsed>=0.
		var hand:float=air.barrel_side if barrel else air.dash_sign
		if barrel:
			focus-=air.orbit_offset*.88
			focus.y+=.90*loop_open
		else:
			focus-=air.orbit_offset*(.82+.045*loop_open)
			focus.y+=air.loop_clearance_lift*smoothstep(0.,.20,loop_u)*(1.-smoothstep(.60,.94,loop_u))+.50*loop_open
		desired_dist+=1.45*loop_open
		# Let the lens swing past the outside of each half turn, keeping focus on the flight axis.
		var wave:=sin(TAU*loop_u)*loop_open*hand
		side_arc=-.65*wave
		bank_camera=lerpf(bank_camera,deg_to_rad(14.85)*wave,1.-exp(-dt*23.))
	var room:=0.
	if not air.mounted and body.position.distance_squared_to(STORE.SITE)<51.:
		var here:=STORE.local_point(body.position)
		room=(1.-smoothstep(3.57,4.21,absf(here.x)))*(1.-smoothstep(3.12,5.49,absf(here.z)))*(1.-smoothstep(2.4,3.59,here.y))
		desired_dist=lerpf(desired_dist,minf(2.17,desired_dist),room)
	var intended := focus-forward*desired_dist*cos(angle)+Vector3.UP*(.27+desired_dist*sin(angle)+(.09-.44*overdrive_ratio if air.mounted else 0.))
	if air.mounted:
		var pull:float=(1.-smoothstep(.10,.72,air.pull_age)) if air.pull_age>=0. else 0.
		if x_weight>0.:
			var near_ground:=1.-smoothstep(1.8,6.2,air.clearance)
			var pull_t:=clampf(air.pull_age/maxf(.15,air.pull_seconds),0.,1.)
			var settle:float=near_ground*smoothstep(.22,.88,pull_t)*(1.-smoothstep(.65,1.32,air.pull_age))
			intended.y+=.46*air.plunge_mix-1.04*settle
			intended+=air.heading_vector().cross(Vector3.UP)*air.dive_side*2.35*curve
			if settle>.01:
				var surface_y:float=air.flight_floor(intended)
				if is_finite(surface_y):intended.y=lerpf(intended.y,surface_y+.82,settle*.82)
			focus.y+=.48*air.plunge_mix-.18*settle
		else:
			intended.y+=.63*air.plunge_mix-.96*pull
			focus.y+=.49*air.plunge_mix+.35*pull
		intended+=forward.cross(Vector3.UP)*(air.roll*.57*overdrive_ratio+side_arc)
		intended.y-=.08*charge*(1.-kick)
		var tremor:float=air.pressure*.007+.024*(air.water_beat/.11)+.014*charge*charge+.048*boom_shake
		intended+=Vector3(sin(air.clock*46.),sin(air.clock*61.),0.)*tremor
	flight_lens(WALK_FOV+6.8*boost_chase,false,dt)
	if air.mounted and precinct_wind:
		var blocked:Vector3=precinct_wind.bamboo_pressure(intended,1.28)
		blocked+=precinct_wind.bamboo_pressure(focus.lerp(intended,.68),1.02)*.52
		intended+=blocked.limit_length(1.45)
		if blocked.length_squared()>.08:intended.y+=.28
	var ray := PhysicsRayQueryParameters3D.create(focus,intended)
	ray.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty(): intended = hit.position+(focus-hit.position).normalized()*.16
	var floor_query:=PhysicsRayQueryParameters3D.create(intended+Vector3.UP*1.4,intended+Vector3.DOWN*1.7)
	floor_query.exclude=[body.get_rid()]
	var ground:=get_world_3d().direct_space_state.intersect_ray(floor_query)
	if not ground.is_empty() and ground.normal.y>.54 and ground.position.y<focus.y+.3:intended.y=maxf(intended.y,ground.position.y+.24)
	var target_aim:=focus+forward*(.46+fly_ratio*.24+overdrive_ratio*.48)+Vector3.UP*(climb_look*.45+(.47 if air.mounted else 0.))
	if air.mounted:
		target_aim+=air.flight_velocity.limit_length(24.)*.033
		target_aim.y-=clampf(air.flight_velocity.y*.053,-.9,.6)
		var initial:=hard_camera or not last_camera_target.is_finite()
		if initial:
			sensor.position=intended;aim_point=target_aim;follow_velocity=Vector3.ZERO;aim_velocity=Vector3.ZERO;filtered_target_speed=Vector3.ZERO
		else:
			var lead:Vector3=air.flight_velocity
			lead.y*=1.-.64*x_weight
			var surface_y:float=air.flight_floor(sensor.position+Vector3(follow_velocity.x,0.,follow_velocity.z)*dt) if x_weight>.01 else -INF
			var gap:=sensor.position.y-surface_y
			var cushion:float=x_weight*(1.-smoothstep(.35,3.6,gap))
			filtered_target_speed=filtered_target_speed.lerp(lead,1.-exp(-dt*lerpf(17.,7.,x_weight)))
			filtered_target_speed.y=lerpf(filtered_target_speed.y,maxf(lead.y,-maxf(.0,gap-.34)*3.2),cushion*(1.-exp(-dt*18.)))
			var omega:=lerpf(lerpf(lerpf(15.,9.2,boost_chase),8.5,kick),7.4,x_weight)
			var cross_spring:=lerpf(11.,7.5,x_weight)
			var forward_axis:Vector3=air.heading_vector()
			var error:=intended-sensor.position-filtered_target_speed*dt*overdrive_ratio
			var drag:=filtered_target_speed-follow_velocity
			var axial:=forward_axis*error.dot(forward_axis)
			var axial_drag:=forward_axis*drag.dot(forward_axis)
			follow_velocity+=dt*(axial*omega*omega+2.*omega*axial_drag+(error-axial)*cross_spring*cross_spring+(drag-axial_drag)*2.*cross_spring)
			if cushion>0. and follow_velocity.y<0.:
				var stopping_speed:=maxf(.02,3.8*maxf(0.,gap-.28))
				var soft_limit:=-stopping_speed*tanh(-follow_velocity.y/stopping_speed)
				follow_velocity.y=lerpf(follow_velocity.y,soft_limit,cushion*cushion)
			sensor.position+=follow_velocity*dt
			if is_finite(surface_y) and sensor.position.y<surface_y+.23:
				# A discontinuous ledge can still enter laterally between samples.
				sensor.position.y=surface_y+.23
			if air.overdrive and not rolling:
				var boom:=sensor.position-focus
				if boom.length()>7.35:
					var radial:=boom.normalized()
					var radius:=7.35+.33*tanh((boom.length()-7.35)/.33)
					sensor.position=focus+radial*radius
					follow_velocity-=radial*maxf(0.,(follow_velocity-lead).dot(radial))
				sensor.position=body.position+(sensor.position-body.position).limit_length(7.85)
			# Resolve the actual damped camera as well as the target, particularly under bamboo.
			ray.from=focus;ray.to=sensor.position
			var block:=get_world_3d().direct_space_state.intersect_ray(ray)
			if not block.is_empty():
				sensor.position=block.position+(focus-block.position).normalized()*.18
				follow_velocity=follow_velocity.slide(block.normal)
			aim_velocity+=dt*((target_aim-aim_point)*121.+(filtered_target_speed.lerp(air.flight_velocity,.91*x_weight)-aim_velocity)*22.)
			aim_point+=aim_velocity*dt
		last_camera_target=intended
		sensor.look_at(aim_point,Vector3.UP.rotated(forward,bank_camera))
		var guard_target:=0.
		if loop_open>.005:
			# Protect head and feet against steep terrain without pinning the pilot to the centre.
			var point:=body.position+Vector3.UP*.94
			var viewport_size:=get_viewport().get_visible_rect().size
			var screen:=sensor.unproject_position(point)/viewport_size
			var excess:=screen.y-clampf(screen.y,.285,.745)
			guard_target=clampf(-atan(excess*2.*tan(deg_to_rad(sensor.fov*.5))),-.26,.26)
		loop_guard_pitch=lerpf(loop_guard_pitch,guard_target,1.-exp(-dt*12.))
		sensor.rotate_object_local(Vector3.RIGHT,loop_guard_pitch)
	else:
		sensor.position=intended if hard_camera else sensor.position.lerp(intended,1.-exp(-dt*13.))
		if room>.001:
			ray.from=focus
			ray.to=sensor.position
			var wall:=get_world_3d().direct_space_state.intersect_ray(ray)
			if not wall.is_empty():
				sensor.position=wall.position+(focus-wall.position).normalized()*.15
		sensor.look_at(target_aim,Vector3.UP)
	frame_lens(sensor.global_position.distance_to(focus),dt)
	if hard_camera:reset_cut_interpolation()
	hard_camera = false

func check_route(north: float,planar: float) -> void:
	peak = maxf(peak,body.position.y)
	if north > -42.7 and body.position.y < -9.0: crossings[0] = true
	if north > -15.6 and body.position.y > -.3: crossings[1] = true
	if north > 12.5 and body.position.y > .84: crossings[2] = true
	var valid := ((north > -10.5 and north < -6.0 and playing == "Walk" and absf(planar-WALK)<.035) or (north > -3.9 and north < 3.25 and playing == "Run" and absf(planar-RUN)<.04))
	if valid and animator.current_animation_length > 0:
		var phase := animator.current_animation_position/animator.current_animation_length
		gait_phase_error=maxf(gait_phase_error,absf(air.physics_cloth.phase-fposmod(phase,1.)))
		for key in feet:
			var side_phase := fposmod(phase+(.0 if key == "foot.l" else .5),1.0)
			var point := skeleton.to_global(skeleton.get_bone_global_pose(feet[key]).origin)
			var pos := Vector2(point.x,point.z)
			if side_phase > .12 and side_phase < (.395 if playing == "Walk" else .25):
				if window_marks.has(key):
					lock_errors[playing] = maxf(lock_errors[playing],pos.distance_to(window_marks[key]))
					lock_samples[playing] += 1
				else: window_marks[key] = pos
			else: window_marks.erase(key)
	else: window_marks.clear()
	if (crossings[2] and playing == "Idle") or verify_frame > 2800:
		finished = true
		var good: bool = terrain_ok and not crossings.has(false) and seen.size() == 3 and skeleton.get_bone_count() >= 90 and feet.size() == 2 and layout.steps.size() == 60 and lock_samples.Walk > 8 and lock_samples.Run > 8 and lock_errors.Walk < .055 and lock_errors.Run < .055
		good=good and air.physics_cloth.foot_cycles>=3 and gait_phase_error<.0001
		print("ARM_CLOCK cycles=",air.physics_cloth.foot_cycles," maximum_phase_error=",gait_phase_error)
		print("ROUTE_CHECK ",JSON.stringify({"passed":good,"ticks":verify_frame,"position":str(body.position),"peak_m":peak,"max_ground_speed_m_s":peak_run_speed,"checkpoints":crossings,"terrain":terrain_ok,"bones":skeleton.get_bone_count(),"feet":feet,"clips":seen,"lock_samples":lock_samples,"max_flat_stance_drift_m":lock_errors}))
		get_tree().quit(0 if good else 2)

func photo_mode() -> void:
	if DisplayServer.get_name() == "headless": return
	photo_tick += 1
	if photo_tick == 1:
		ui.hide()
		start_at(2.25)
		body.position.x = 1.60
		yaw = -.20
		figure.rotation.y = -.15
		distance = 4.5
		pitch = .015
	if photo_tick == 36: save_photo.call_deferred("Godot-Court.png")
	if photo_tick == 44:
		start_at(-38.1)
		distance = 4.0
		pitch = .035
	if photo_tick == 78: save_photo.call_deferred("Godot-Stairs.png")
	if photo_tick==87:
		start_at(3.7);body.position.x=-1.0
		yaw=-2.30;figure.rotation.y=.65;distance=3.30;pitch=.14
	if photo_tick==121:save_photo.call_deferred("Godot-Jump.png")
	if photo_tick==163:
		start_at(-11.75);body.position.x=-6.63;figure.rotation.y=PI;distance=3.8;pitch=.09
	if photo_tick==223:
		yaw=1.08;camera_override=.66;pitch=.075;hard_camera=true
	if photo_tick==236:save_photo.call_deferred("Godot-Sidesaddle.png")
	if photo_tick==320:save_photo.call_deferred("Godot-Flight.png")
	if photo_tick==393:save_photo.call_deferred("Godot-Glide.png")
	if photo_tick > 407:
		finished = true
		get_tree().quit()

func save_photo(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	frame.save_png(photograph.path_join(filename))
