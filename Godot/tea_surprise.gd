extends Node3D

# The existing lane is parametrised by arc length. Backing up rewinds just
# this coordinate, never the heading or the simulation clock.
const HUSH = preload("res://assets/kasumi/clicks.wav")
const FLIGHT = preload("res://assets/kasumi/freewheel.wav")
const BRAKE := 1.63
const FLEE := 5.53
const END := FLEE + 2.64
const GLANCE_SCALE := 2. / 3.
const LIFT_START := 2.76
const LIFT_END := 3.80
const CUE_DB := -8.5
const CUE_LIMIT := -6.
var count := 0
var locked := false
var age := -1.0
var retreat := 0.0
var coast := 0.0
var side := 1.0
var cancelled := false
var parasol:Node3D
var silk:Transform3D
var clamp_point:Vector3
var heads:ShaderMaterial
var sound:=AudioStreamPlayer3D.new()
var stopped_at:Vector3
var from_body:Vector3
var turned := 0.

func setup(game):
	parasol=game.highlands.tea_parasol
	silk=parasol.transform
	# The lowest part of the bent handle stays fixed on the lawn.
	clamp_point=Vector3(.070,.031,0.)
	heads=game.highlands.sun_heads
	add_child(sound)
	sound.max_distance=17.
	sound.unit_size=3.7
	sound.max_db=CUE_LIMIT
	sound.volume_db=CUE_DB

func chair(game)->bool:
	return game.seated and game.seat_phase=="hold" and game.seat_type=="Bench" and game.seat_anchor in game.highlands.tea_places

func release():
	age=-1.
	parasol.transform=silk
	heads.set_shader_parameter("watch",Vector4.ZERO)
	sound.stop()

func cue(what:AudioStream,at:Vector3):
	# Both cues reuse this 3D player. Raise the near-field ceiling by the
	# same gain for the reverse cue, and restore both on every brake.
	var gain:=linear_to_db(1.5) if what==FLIGHT else 0.
	sound.volume_db=CUE_DB+gain
	sound.max_db=CUE_LIMIT+gain
	sound.position=at
	sound.stream=what
	sound.play()

func speed(game,cart,dt:float,rel:Vector3,ordinary:float)->float:
	var p:Vector3=cart.combine.position
	if not game.seated:locked=false
	var sitting:=chair(game)
	if age<0.:
		var approach:=(-158.-p.x)*signf(cart.combine.basis.z.x)
		if locked or not sitting or not game.sensor.current or game.setting_panel.visible or dt<=0. or ordinary<.17 or approach<-.22 or approach>1.80:
			return ordinary
		age=0.
		side=signf(cart.combine.basis.z.x)
		from_body=game.body.position
		locked=true
		cancelled=false
		retreat=0.
		coast=0.
		count+=1
		stopped_at=p
		turned=0.
	var prev:=age
	age+=dt
	if not sitting or not game.sensor.current:cancelled=true
	if age>=END:
		release()
		return 0.
	if prev<BRAKE and age>=BRAKE:cue(HUSH,p+Vector3.UP*.44)
	if prev<FLEE and age>=FLEE:cue(FLIGHT,p+Vector3.UP*.44)
	sound.position=p+Vector3.UP*.44
	if age<BRAKE:
		stopped_at=p
		return ordinary
	if age<FLEE:return move_toward(cart.run_speed,0.,dt*6.4)
	# The player can get up mid-shot. Give the rear fender a larger
	# stopping margin, even on a long frame.
	var behind:float=-rel.dot(cart.combine.basis.z)
	var across:float=absf(rel.dot(cart.combine.basis.x))
	var gap:=1.
	if behind>-.08 and across<.83 and absf(rel.y)<1.2:
		gap=smoothstep(.91,2.10,behind)
	var burst:=6.85*smoothstep(FLEE,FLEE+.32,age)*(1.-smoothstep(FLEE+1.74,END-.10,age))
	return -burst*gap

func pose(cart,dt:float,move:float):
	if age<0.:return
	var p:Vector3=cart.combine.position
	if age<BRAKE+.20:stopped_at=p
	if move<0.:retreat-=move
	# Turn from the outer flowers to the chair, then let the stems relax.
	var look:=Vector4(stopped_at.x,stopped_at.y+.53,stopped_at.z,minf((age-.39)/1.20,END-.17-age))
	heads.set_shader_parameter("watch",look)
	var lift:=smoothstep(LIFT_START,LIFT_END,age)*(1.-smoothstep(FLEE+.56,END-.75,age))
	var tremor:=maxf(age-LIFT_END,0.)
	var tilt:=.048*sin(tremor*10.7)*exp(-tremor*3.9)
	var upright:=Basis(Vector3.UP,.23)*Basis(Vector3.FORWARD,tilt)
	var r:=silk.basis.slerp(upright,lift)
	parasol.transform=Transform3D(r,silk*clamp_point-r*clamp_point)
	# Motor cuts out, reel spins down independently through two more revolutions.
	var a:=clampf((age-dt-BRAKE)/1.42,0.,1.)
	var b:=clampf((age-BRAKE)/1.42,0.,1.)
	var flick:float=2.12*TAU*(pow(1.-a,2.65)-pow(1.-b,2.65))
	coast+=flick
	cart.drum.rotate_x(flick)
	# The driver and the reaction camera share a clock relative to reverse.
	# Compress just the glance, including the two-stage turn and release.
	var beat:=(age-FLEE)/GLANCE_SCALE
	var stiff:=.19*smoothstep(-1.89,-1.77,beat)+.81*smoothstep(-1.57,-1.17,beat)
	var glance:=stiff*(1.-smoothstep(.22,.86,beat))
	var local:Vector3=cart.combine.basis.inverse()*(parasol.global_position+Vector3.UP*1.29-p)
	if beat<-.1:turned=clampf(atan2(local.x,local.z),-1.46,1.46)
	var jolt:=maxf(0.,age-BRAKE)
	var nod:=.17*sin(jolt*19.)*exp(-jolt*6.4)
	cart.pilot.rotation.x+=nod-.195*glance+.123*smoothstep(FLEE-.17,FLEE+.13,age)*(1.-smoothstep(FLEE+.17,FLEE+.56,age))
	cart.pilot.rotation.y=lerp_angle(cart.pilot.rotation.y,turned,glance)
	cart.pilot.rotation.z+=.071*glance*side

func film(director,game,cart):
	if age<0. or cancelled or not game.sensor.current or game.setting_panel.visible:return
	var camera_weight:=smoothstep(.0,.58,age)*(1.-smoothstep(END-1.16,END-.22,age))
	var van:Node3D=cart.combine
	var p:=van.position
	var tea:=parasol.global_position
	var wide:=Vector3(-158.+side*.82,from_body.y+3.05,-226.88)
	var aim:=p.lerp(tea,.36)+Vector3.UP*.72
	# Let the wave of flower heads finish on the wide shot. Cut in on
	# the parasol before the driver sees it, then follow the getaway.
	var beat:=(age-FLEE)/GLANCE_SCALE
	var to_driver:=smoothstep(-2.11,-1.67,beat)
	var insert:=smoothstep(2.46,3.02,age)*(1.-to_driver)
	var reaction:=to_driver*(1.-smoothstep(-.23,.25,beat))
	var pull:=smoothstep(FLEE-.23*GLANCE_SCALE,FLEE+.62,age)
	var close_eye:=tea+Vector3(.97,1.68,3.58-.20*smoothstep(LIFT_START+.06,LIFT_END+.30,age))
	var close_look:=tea+Vector3(.015,.98+.126*smoothstep(LIFT_START,LIFT_END,age),0.)
	var driver_eye:=p+van.basis*Vector3(side*.52,.742,1.33)
	var eye:=wide+(close_eye-wide)*insert+(driver_eye-wide)*reaction
	aim=aim+(close_look-aim)*insert+(p+Vector3.UP*.514-aim)*reaction
	var dolly:=stopped_at+(p-stopped_at).limit_length(2.5)
	eye=eye.lerp(dolly+Vector3(side*2.28,1.29,.11),pull)
	aim=aim.lerp(p+Vector3.UP*.41,pull)
	director.shot(game,eye,aim,47.-12.*insert-9.*reaction,camera_weight)
