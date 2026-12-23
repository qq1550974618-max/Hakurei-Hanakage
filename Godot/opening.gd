extends CanvasLayer
# The opening picture is a render of the actual courtyard. No second 3D world
# is created. A small, shared-world view runs only for two warm-up frames.
const SCENE:="res://Main.tscn"
const PLATE:="res://assets/kozue/titles.bin"
const GROUPS:=[
	["res://assets/hakurei.glb", 117.3],
	["res://assets/hanakage/leaf-vault.glb", 36.8],
	["res://assets/grove/field-grove.glb", 35.1],
	["res://assets/kozue/arbor.glb", 33.6],
	["res://assets/v22c/fine-trees-hq.glb", 20.7],
	["res://assets/marisa.glb", 15.7],
	["res://assets/hanakage/leaf-ridge.glb", 15.6],
	["res://assets/grove/tall-grove.glb", 14.9],
	["res://assets/omote/sakura-pendants.glb", 11.8],
	["res://assets/v23n2/v17-road-dressing.glb", 11.0],
	["res://assets/kozue/ridge.glb", 9.9],
	["res://assets/maple-distance.glb", 7.4],
	["res://assets/v23d/fine-trees-high.glb", 6.9],
	["res://assets/kozue/yamazakura.glb", 6.8],
	["res://assets/carved-forms.glb", 6.5],
	["res://assets/v22b/sakura-trimmed-hq.glb", 5.7],
	["res://assets/reimu_Reimu-normal.png", 5.3],
	["res://assets/hanakage/seaward.glb", 5.3],
	["res://assets/landmark-finish/bridge-hinoki-color.jpg", 5.3],
	["res://assets/landmark-finish/bridge-hinoki-normal.jpg", 5.3],
	["res://assets/landmark-finish/bridge-hinoki-rough.png", 5.3],
	["res://assets/v21e5/yotsume.glb", 4.2],
	["res://assets/reimu_Reimu-paint.png", 3.9],
	["res://assets/v23n2/spring-bark-ao.png", 2.7],
	["res://assets/v23n2/spring-bark-normal.png", 2.7],
	["res://assets/hanakage/wild-herbs.glb", 2.5],
	["res://assets/hanakage/porch-metalwork.glb", 2.4],
	["res://assets/highlands.glb", 2.2],
	["res://assets/omote/maku-akari.glb", 2.2],
	["res://assets/v21e4/haiden-roof-hq.glb", 2.1],
	["res://assets/v23n2/mountain-spring.glb", 2.1],
	["res://assets/reimu.glb", 2.0],
	["res://assets/cape-flora.glb", 1.9],
	["res://assets/omote/flow-stone.glb", 1.8],
	["res://assets/omote/courtyard-craft.glb", 1.7],
	["res://assets/cape-terrace.glb", 1.6],
	["res://assets/haiden-joinery.glb", 1.6],
	["res://assets/omote/hanabira.glb", 1.6],
	["res://assets/v21e5/okunohokora-hq.glb", 1.4],
	["res://assets/court-ground-packed.png", 1.3],
	["res://assets/hakurei_maple-spray.png", 1.3],
	["res://assets/hinoki-grain-finish.png", 1.3],
	["res://assets/ishidatami-carved-surface.png", 1.3],
	["res://assets/spring-botany.png", 1.3],
	["res://assets/v11-cedar-base.jpg", 1.3],
	["res://assets/v11-cedar-detail.jpg", 1.3],
	["res://assets/v11-granite-base.jpg", 1.3],
	["res://assets/v11-granite-detail.jpg", 1.3],
	["res://assets/v11-gravel-base.jpg", 1.3],
	["res://assets/v11-gravel-detail.jpg", 1.3],
	["res://assets/grove/hinoki-sprig.png", 1.3],
	["res://assets/hanakage/corolla.glb", 1.3],
	["res://assets/hanakage/konara-spray.png", 1.3],
	["res://assets/landmark-finish/old-hinoki-n.jpg", 1.3],
	["res://assets/landmark-finish/old-hinoki-r.png", 1.3],
	["res://assets/landmark-finish/old-hinoki.jpg", 1.3],
	["res://assets/v21d/v21d_mikage_granite_albedo.jpg", 1.3],
	["res://assets/v21d/v21d_mikage_granite_normal.jpg", 1.3],
	["res://assets/v21d/v21d_shrine_patina_albedo.jpg", 1.3],
	["res://assets/v21d/v21d_shrine_patina_normal.jpg", 1.3],
	["res://assets/v21d/v21d_shrine_patina_rough.png", 1.3],
	["res://assets/v21e2/hinoki-bridge-hq.glb", 1.2],
	["res://assets/hakurei_fir_tree_01_1.png", 1.1],
	["res://assets/hakurei_fir_tree_01_2.png", 1.1],
	["res://assets/hakurei_tree_small_02_0.png", 1.1],
	["res://assets/jet-spray.png", 1.1],
	["res://assets/hanakage/gold-normal.png", 1.1],
	["res://assets/hanakage/konara-normal.png", 1.1],
	["res://assets/hanakage/strata-normal.png", 1.0],
	["res://assets/v23d/slope-flora-hq.glb", 1.0],
	["res://assets/v23n2/spring-granite-ao.png", 1.0],
	["res://assets/v23n2/spring-granite-normal.png", 1.0],
	["res://assets/broom.glb", 0.9],
	["res://assets/grove/botanic-normal.png", 0.9],
	["res://assets/v23j/backtrail-cut.glb", 0.9],
	["res://assets/v23j/grove-relief.webp", 0.9],
	["res://assets/creek-cobble-colour.jpg", 0.8],
	["res://assets/creek-cobble-relief.png", 0.8],
	["res://assets/hakurei_sugi-spray.png", 0.8],
	["res://assets/hill-sward.png", 0.8],
	["res://assets/tree-rind-finish.png", 0.8],
	["res://assets/upland-relief.png", 0.8],
	["res://assets/grove/spring-botany.glb", 0.8],
	["res://assets/v23j/road-sills.glb", 0.8],
	["res://assets/breaking-water.png", 0.7],
	["res://assets/floodplain-cover.png", 0.7],
	["res://assets/hakurei_bark-graded.jpg", 0.7],
	["res://assets/hakurei_fir_tree_01_bark_diff_1k.jpg", 0.7],
	["res://assets/hakurei_lanternpaper.jpg", 0.7],
	["res://assets/hakurei_moss-graded.jpg", 0.7],
	["res://assets/hakurei_rock-graded.jpg", 0.7],
	["res://assets/hakurei_screenpaper.jpg", 0.7],
	["res://assets/hakurei_washi-n.jpg", 0.7],
	["res://assets/hakurei_washi-r.png", 0.7],
	["res://assets/quarry-normal.png", 0.7],
	["res://assets/Reimu-lids.png", 0.7],
	["res://assets/rice-straw-fibres.png", 0.7],
	["res://assets/v23h/cirno-snowman.glb", 0.7],
	["res://assets/v23n2/spring-oak.glb", 0.6],
]

var line:ColorRect
var status:Label
var game
var request_active:=false
var progress:=0.0
var clock:Dictionary={}
var first_world:=false
var finished:=false

func rect(parent:Node,tint:Color,from:Vector2,to:Vector2)->ColorRect:
	var r:=ColorRect.new()
	r.color=tint
	parent.add_child(r)
	r.anchor_left=from.x
	r.anchor_top=from.y
	r.anchor_right=to.x
	r.anchor_bottom=to.y
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return r

func label(parent:Node,copy:String,at:Vector2,pt:int,ink:Color)->Label:
	var l:=Label.new()
	parent.add_child(l)
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.position=at
	l.text=copy
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",ink)
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,.65))
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func mark(key:String)->void:
	clock[key]=Time.get_ticks_usec()*.001
	print("OPENING ",key," ",int(clock[key]))

func _ready()->void:
	layer=120
	mark("begin")
	# Centering is shared with the main scene so the first playable frame never jumps.
	adapt_window()
	if DisplayServer.get_name()=="headless":
		get_tree().change_scene_to_file.call_deferred(SCENE)
		return
	var plate:=TextureRect.new()
	plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var still:=Image.new()
	if FileAccess.file_exists(PLATE) and still.load_jpg_from_buffer(FileAccess.get_file_as_bytes(PLATE))==OK:
		plate.texture=ImageTexture.create_from_image(still)
	rect(plate,Color(.04,.08,.075,.16),Vector2.ZERO,Vector2.ONE)
	var shadow:=TextureRect.new()
	plate.add_child(shadow)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shadow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var wash:=GradientTexture2D.new()
	wash.width=4
	wash.height=512
	wash.fill_from=Vector2(0,.55)
	wash.fill_to=Vector2(0,1)
	wash.gradient=Gradient.new()
	wash.gradient.colors=PackedColorArray([Color(.036,.072,.068,0.),Color(.026,.05,.05,.92)])
	shadow.texture=wash
	var box:=Control.new()
	plate.add_child(box)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position=Vector2(140,plate.size.y-308)
	box.size=Vector2(710,232)
	var gold:=Color("ecd59b")
	label(box,"博麗神社",Vector2(0,37),74,Color("fff9ee"))
	status=label(box,"准备参道",Vector2(4,164),24,Color("f0ede1"))
	var track:=rect(box,Color(1.,.93,.73,.31),Vector2(.006,.655),Vector2(.87,.655))
	track.offset_bottom=3
	line=rect(track,gold,Vector2.ZERO,Vector2(.01,1.))
	await RenderingServer.frame_post_draw
	mark("plate")
	read_group()

var field_plan=preload("res://field_layout.gd").new()
var queued:Dictionary={}
var resources:Array=[]
var total_weight:=0.0
var disk_weight:=0.0
var next_batch:=0
var scene_requested:=false

func read_group()->void:
	for entry in GROUPS:total_weight+=entry[1]
	field_plan.begin()
	request_active=true
	advance_group()

func advance_group()->void:
	var reading:=0.
	var amount:=[]
	for file:String in queued.keys():
		var progress_state:=ResourceLoader.load_threaded_get_status(file,amount)
		if progress_state==ResourceLoader.THREAD_LOAD_LOADED:
			resources.append(ResourceLoader.load_threaded_get(file))
			disk_weight+=queued[file]
			queued.erase(file)
		elif progress_state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if !amount.is_empty():reading+=float(amount[0])*float(queued[file])
		else:
			queued.erase(file)
			push_warning("Retrying through main scene "+file)
	while queued.size()<8 and next_batch<GROUPS.size():
		var entry:Array=GROUPS[next_batch]
		next_batch+=1
		if ResourceLoader.load_threaded_request(entry[0],"",false)==OK:
			queued[entry[0]]=entry[1]
	progress=maxf(progress,(disk_weight+reading)/maxf(.01,total_weight)*.48)
	if !queued.is_empty():return
	mark("grove")
	status.text="整理花木"
	scene_requested=true
	if ResourceLoader.load_threaded_request(SCENE,"PackedScene",false)!=OK:fail()

func adapt_window()->void:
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

func fail()->void:
	request_active=false
	status.text="载入失败，请检查游戏资源包"
	push_error("Main scene unavailable")

func _process(_delta:float)->void:
	if !request_active:return
	if !scene_requested:
		advance_group()
		line.anchor_right=.04+.68*progress
		return
	var percent:=[]
	var state:=ResourceLoader.load_threaded_get_status(SCENE,percent)
	if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if !percent.is_empty():progress=maxf(progress,.48+.52*float(percent[0]))
		line.anchor_right=.04+.68*progress
		return
	request_active=false
	if state!=ResourceLoader.THREAD_LOAD_LOADED:
		fail()
		return
	mark("resources")
	status.text="布置庭院"
	line.anchor_right=.76
	await RenderingServer.frame_post_draw
	assemble()

func assemble()->void:
	var scene:=ResourceLoader.load_threaded_get(SCENE) as PackedScene
	if !scene:
		fail()
		return
	resources.clear()
	game=scene.instantiate()
	game.awaiting_opening=true
	field_plan.finish()
	game.set_meta("field_plan",field_plan)
	field_plan=null
	get_tree().root.add_child(game)
	get_tree().current_scene=game
	get_tree().root.move_child(self,-1)
	mark("attached")
	status.text="点亮桥灯"
	line.anchor_right=.9
	# One auxiliary camera for the blind side of the opening meadow.
	# It shares the existing world and uses the live pipeline settings.
	var root:=get_viewport()
	var proof:=SubViewport.new()
	proof.size=Vector2i(320,180)
	proof.world_3d=game.get_world_3d()
	proof.msaa_3d=root.msaa_3d
	proof.use_taa=root.use_taa
	proof.scaling_3d_mode=root.scaling_3d_mode
	proof.scaling_3d_scale=root.scaling_3d_scale
	proof.positional_shadow_atlas_size=512
	proof.mesh_lod_threshold=.14
	proof.gui_disable_input=true
	proof.render_target_update_mode=SubViewport.UPDATE_ONCE
	game.add_child(proof)
	var reverse:=Camera3D.new()
	proof.add_child(reverse)
	reverse.current=true
	reverse.fov=101.
	reverse.far=game.sensor.far
	reverse.cull_mask=game.sensor.cull_mask
	reverse.look_at_from_position(Vector3(-13.,11.6,-97.),Vector3(-1.,2.,-11.),Vector3.UP)
	await RenderingServer.frame_post_draw
	first_world=true
	mark("world")
	line.anchor_right=.95
	status.text="整理光影"
	# The top of the stairs exposes the small wood, stone and leaf shaders
	# which are occluded by the ridge when seen from the initial position.
	reverse.look_at_from_position(Vector3(.25,1.55,14.8),Vector3(-1.5,1.9,-4.),Vector3.UP)
	proof.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	mark("reverse")
	# Prime the actual forward+ petal, sunflower and vehicle materials in the
	# existing off-screen view. Do not relocate the player or start the vehicle.
	reverse.look_at_from_position(Vector3(-125.,-1.82,-228.6),Vector3(-153.,-3.52,-230.),Vector3.UP)
	proof.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	mark("flower_lane")
	# A 180-degree turn on the bridge used to request the shop and the
	# opposite stand of trees together during the player's first pan.
	reverse.look_at_from_position(Vector3(-6.32,-5.76,81.90),Vector3(-9.1,-7.6,105.),Vector3.UP)
	proof.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	mark("shop_road")
	proof.queue_free()
	line.anchor_right=.977
	# Release input once the burst of specialised variants has finished. The extra
	# frames are conditional and bounded; cached runs often need very few.
	var start:=Time.get_ticks_msec()
	var quiet:=0
	var paced:=0
	var last_frame:=start
	var previous:=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)
	while (quiet<8 or paced<6) and Time.get_ticks_msec()-start<1850:
		await RenderingServer.frame_post_draw
		var current:=Time.get_ticks_msec()
		paced=paced+1 if current-last_frame<=48 else 0
		last_frame=current
		line.anchor_right=.977+.021*minf(1.,float(current-start)/1850.)
		var total:=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)
		quiet=quiet+1 if total==previous else 0
		previous=total
	line.anchor_right=1.
	await RenderingServer.frame_post_draw
	game.awaiting_opening=false
	hide()
	await RenderingServer.frame_post_draw
	mark("play")
	finished=true
	queue_free()

func _input(_event:InputEvent)->void:
	if visible:get_viewport().set_input_as_handled()

func _exit_tree():
	if field_plan:field_plan.finish()
