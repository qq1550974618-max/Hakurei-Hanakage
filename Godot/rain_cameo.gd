extends Node3D

# A single short sight gag under the spring oak. Any loss of rain resets the clock.
const DROP=preload("res://assets/kaze/raindrop.glb")
const PEEK=preload("res://assets/kaze/peek.wav")
const BOING=preload("res://assets/kaze/twang.wav")
const ANCHOR=Vector3(11.44,6.34,-37.229)
var clock:=0.
var played:=false
var elapsed:=-1.
var count:=0
var item:Node3D
var eye:Node3D
var tongue:Node3D
var sound:=AudioStreamPlayer3D.new()
var weight:=0.
var gaze:=ANCHOR-Vector3.UP*3.06
var exit_pop:=false
var entry_pop:=false
var heading:=0.
func _ready():
	item=DROP.instantiate()
	add_child(item)
	eye=item.get_node("Eye")
	tongue=item.get_node("Tongue")
	item.hide()
	add_child(sound)
	sound.volume_db=-8.5
	sound.max_db=-6.
	sound.unit_size=5.2
	sound.max_distance=22.
	sound.position=gaze
func chirp(clip:AudioStream):
	sound.stream=clip
	sound.play()
func after_camera(game,dt:float):
	var body:Vector3=game.body.global_position
	var rain:bool=game.lighting.weather==1
	if not rain:
		played=false
		clock=0.
	elif game.lighting.weather_progress>=.99:
		clock+=dt
	var distance:=Vector2(body.x-ANCHOR.x,body.z-ANCHOR.z).length()
	var normal:bool=game.sensor.current and not game.air.mounted and not game.setting_panel.visible
	if elapsed<0.:
		if rain and not played and clock>=10. and normal and distance<8.25 and distance>2.15 and body.x<10.8 and absf(body.y-1.1)<2.55:
			elapsed=0.;played=true;count+=1;entry_pop=false;exit_pop=false
			item.show()
			heading=atan2(game.sensor.global_position.x-ANCHOR.x,game.sensor.global_position.z-ANCHOR.z)
		else:return
	elif not rain or not normal or distance>12.5:
		elapsed=maxf(elapsed,4.04)
	elapsed+=dt
	var t:=elapsed
	var grow:=smoothstep(.48,.76,t)
	var down:=clampf((t-.50)/.55,0.,1.)
	var spring:=maxf(0.,t-1.05)
	var bounce:=.294*sin(spring*19.)*exp(-spring*4.)
	var back:=smoothstep(3.92,4.44,t)
	var depth:=(2.16*down*down+bounce+.123*smoothstep(3.74,3.94,t))*(1.-back)
	var swing:=sin(5.85*spring)*exp(-.91*spring)
	item.position=ANCHOR+Vector3(.143*swing,-depth,.045*sin(t*5.)*grow)
	var to_eye:Vector3=game.sensor.global_position-item.position
	heading=lerp_angle(heading,atan2(to_eye.x,to_eye.z),1.-exp(-dt*5.45))
	item.rotation=Vector3(-.057+.122*swing,heading,.122*sin(t*4.7)+.22*swing)
	item.scale=Vector3.ONE*maxf(.001,grow*(1.-smoothstep(4.13,4.46,t)))
	eye.scale.y=maxf(.054,1.-.96*exp(-pow(abs(t-2.55)*16.,2.)))
	tongue.rotation.x=.135*sin(11.4*t)+.28*swing
	tongue.rotation.z=.073*cos(9.*t)
	gaze=ANCHOR-Vector3.UP*(1.86+1.13*smoothstep(.36,1.13,t)-.52*back)
	if not entry_pop and t>=.83 and t<1.7:
		entry_pop=true;chirp(PEEK)
	if not exit_pop and t>=3.93:
		exit_pop=true
		if rain and normal and distance<11.:chirp(BOING)
	weight=move_toward(weight,.92*smoothstep(0.,.75,t)*(1.-smoothstep(3.99,4.94,t)),dt*2.5)
	if game.sensor.current and weight>.0001:
		var to_target:Vector3=gaze-game.sensor.global_position
		if Vector2(to_target.x,to_target.z).length()>.25:
			var look:=Basis.looking_at(to_target,Vector3.UP)
			game.sensor.global_basis=game.sensor.global_basis.orthonormalized().slerp(look,weight).orthonormalized()
	if t>=4.96:
		item.hide();elapsed=-1.;weight=0.
