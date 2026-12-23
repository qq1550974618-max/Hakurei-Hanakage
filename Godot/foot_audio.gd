extends Node3D
# Shots are triggered by contacts, never by an independent repeating timer.
signal struck(actor:String, surface:String, at:Vector3, variant:int)
const CLIPS={
	"stone":[preload("res://assets/v23l/stone0.wav"),preload("res://assets/v23l/stone1.wav"),preload("res://assets/v23l/stone2.wav")],
	"wood":[preload("res://assets/v23l/wood0.wav"),preload("res://assets/v23l/wood1.wav"),preload("res://assets/v23l/wood2.wav")],
	"grass":[preload("res://assets/v23l/grass0.wav"),preload("res://assets/v23l/grass1.wav"),preload("res://assets/v23l/grass2.wav")],
	"soil":[preload("res://assets/v23l/soil0.wav"),preload("res://assets/v23l/soil1.wav"),preload("res://assets/v23l/soil2.wav")],
	"gravel":[preload("res://assets/v23l/gravel0.wav"),preload("res://assets/v23l/gravel1.wav"),preload("res://assets/v23l/gravel2.wav")],
	"snow":[preload("res://assets/v23l/snow0.wav"),preload("res://assets/v23l/snow1.wav"),preload("res://assets/v23l/snow2.wav")],
	"broom":[preload("res://assets/v23k/broom0.wav"),preload("res://assets/v23k/broom1.wav"),preload("res://assets/v23k/broom2.wav")]
}
var world
var slots:Array[AudioStreamPlayer3D]=[]
# The player's own contacts have a fixed stereo image in either body camera.
# Remote listeners continue to hear their distance, direction and occlusion.
const PERSONAL_TRIM_DB := -7.4
var personal:Array[AudioStreamPlayer]=[]
var personal_cursor:=0
var brush:=AudioStreamPlayer3D.new()
var cursor:=0
var last_choice:Dictionary={}
var last_side:=-1
var last_stride:=""
var step_delay:=0.
var step_gain:=1.
var last_pass:=-1
var rng:=RandomNumberGenerator.new()

func setup(scene) -> void:
	world=scene
	rng.seed=772018
	for i in 5:
		var v:=AudioStreamPlayer3D.new()
		v.name="Contact%d"%i
		add_child(v)
		slots.append(v)
	for i in 5:
		var local:=AudioStreamPlayer.new()
		local.name="PersonalContact%d"%i
		add_child(local)
		personal.append(local)
	world.river_wind.personal_wade=play_personal_wade
	brush.name="Bristles"
	brush.unit_size=2.6
	brush.max_distance=13.
	brush.max_db=-14.5
	add_child(brush)
	world.reimu.animation.plant_sound.connect(miko_step)

func material_at(at:Vector3)->String:
	# Resolve the supporting surface at the planted foot, including raised
	# walkable structures. The creek owns all wading transients.
	if preload("res://kirisame.gd").on_boards(at):return "wood"
	var north:=-at.z
	var x:=absf(at.x)
	var b:Array=world.layout.bridge
	var bridge:bool=absf(at.x-b[0])<1.66 and absf(north-b[1])<float(b[2])*.5 and at.y>=world.bridge_surface(north)-.30
	var veranda:bool=at.y>.68 and ((x<2.36 and north>=11.06 and north<14.65) or (x<6.5 and north>=14.02 and north<=22.69))
	var cape:Vector3=at-world.highlands.deck
	var boards:bool=bridge or veranda or (absf(cape.y)<.52 and absf(cape.x)<3.15 and absf(cape.z)<2.5)
	if world.lighting.coating>.23 and not veranda:
		if x>=53. or absf(at.z)>81. or world.weather_fx.roof_height(at)<at.y+.33:
			return "snow"
	if boards:return "wood"
	if x<=2.14 and north>=float(world.layout.summit) and north<11.06:return "stone"
	if x<=2.22 and at.z>0. and at.z<43.:return "stone"
	if north>24. and north<72. and x<16.:
		var pt:=Vector2(at.x,north)
		var d:=INF
		for mark:Array in world.layout.backtrail:
			d=minf(d,pt.distance_squared_to(Vector2(mark[0],mark[1])))
		if d<.42:return "stone"
		if d<2.68:return "soil"
	if at.z>42. and at.z<103. and absf(at.x-world.road_x(north))<2.36:return "gravel"
	if x<11.3 and at.z> -14.3 and at.z<14.:return "soil"
	return "grass"

func cue(node,actor:String,kind:String,pt:Vector3,gain:float,pitch:float) -> void:
	var key:=actor+kind
	var choice:=(int(last_choice.get(key,-1))+rng.randi_range(1,2))%3
	last_choice[key]=choice
	if node is AudioStreamPlayer3D:node.global_position=pt
	node.stream=CLIPS[kind][choice]
	node.pitch_scale=pitch*(rng.randf_range(.955,1.043) if kind=="broom" else rng.randf_range(.98,1.02))
	node.volume_db=gain+rng.randf_range(-1.3,.25)
	node.play()
	struck.emit(actor,kind,pt,choice)

func next_personal()->AudioStreamPlayer:
	var voice:=personal[personal_cursor]
	personal_cursor=(personal_cursor+1)%personal.size()
	return voice

func play_personal_wade(clip:AudioStream,gain_db:float,pitch:float)->bool:
	if not world.sensor.current:return false
	var voice:=next_personal()
	voice.stream=clip
	voice.volume_db=gain_db
	voice.pitch_scale=pitch
	voice.play()
	return true

func foot(at:Vector3,npc:bool,running:bool) -> void:
	if step_gain<=0.:return
	var source:=slots[cursor]
	cursor=(cursor+1)%slots.size()
	source.unit_size=2.12 if npc else 3.2
	source.max_distance=12. if npc else 16.
	source.max_db=(-22. if npc else -18.)+linear_to_db(step_gain)
	var surface:=material_at(at)
	var volume:float=(-23. if npc else (-18.7 if running else -21.))
	if surface=="snow" or surface=="grass":volume-=1.4
	if world.lighting.wetness>.45:volume-=.85
	var gain:=volume+linear_to_db(step_gain)
	if not npc and world.sensor.current:
		cue(next_personal(),"Marisa",surface,at,gain+PERSONAL_TRIM_DB,1.018 if running else 1.)
	else:
		cue(source,"Reimu" if npc else "Marisa",surface,at,gain,1.025 if npc else (1.018 if running else 1.))

func miko_step(at:Vector3)->void:
	if world.reimu.state in ["walk","seek_shelter"] and world.reimu.velocity.length()>.08:
		foot(at,true,false)

func step(dt:float,walking:bool,clip:String,phase:float,backwards:bool) -> void:
	step_delay=maxf(0.,step_delay-dt)
	if not walking or clip not in ["Walk","Run"] or world.river_wind.was_wading:
		last_side=-1
		last_stride=""
		return
	# On reversed clips the trailing end of stance becomes the heel strike.
	var contact:=.32 if clip=="Run" else .48
	var side:=floori(fposmod(phase+(.5-contact if backwards else .046),1.)*2.)
	if backwards:side=1-side
	if last_side!=side and last_stride==clip and step_delay<=0.:
		var key:="foot.l" if side==0 else "foot.r"
		var rig:Skeleton3D=world.skeleton
		var pt:=rig.to_global(rig.get_bone_global_pose(world.feet[key]).origin)
		foot(pt,false,clip=="Run")
		step_delay=.143
	last_side=side
	last_stride=clip

func _physics_process(dt:float) -> void:
	if not world:return
	var npc=world.reimu
	if npc.state!="sweep" or npc.animation.sweep_weight<.70:
		last_pass=-1
		if brush.playing:
			brush.volume_db-=dt*94.
			if brush.volume_db< -58.:brush.stop()
		return
	var tip:Vector3=npc.animation.brush_tip
	brush.global_position=tip
	# Start just off the turning point, so the bristle swell meets maximum speed.
	var phase:float=npc.sweep_phase+.5*PI
	var pass_id:=floori(phase/PI)
	var arc:=fposmod(phase,PI)
	if last_pass==pass_id or arc<.43 or arc>1.08:return
	if absf(tip.y-npc.floor_at(tip))>.067:return
	last_pass=pass_id
	var weight:float=1. if pass_id%2==0 else .83
	cue(brush,"Reimu","broom",tip,-15.3+linear_to_db(weight),1.58/npc.sweep_period)
