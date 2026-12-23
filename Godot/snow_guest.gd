extends Node3D

# The only persistent state is on the live main scene. Re-entering the
# grounds, a weather transition and a camera switch cannot arm a second visit.
enum Act { DORMANT, FOOTFALL, TRAIL, CALL, BRIM, FINISHED }
const HAT=preload("res://assets/kasumi/echo_hat.glb")
const RING=preload("res://assets/kasumi/faint_doublet.wav")
var ink:=preload("res://echo_ink.gd").new()
var phone:=AudioStreamPlayer3D.new()
var hat:Node3D
var stage:=Act.DORMANT
var starts:=0
var appearances:=0
var calls:=0
var rounds:=0
var age:=0.
const ROUNDS_REQUIRED:=3
const STRIDES_PER_ROUND:=4
const STOP_TIME:=.55
const HAT_DISTANCE:=5.6
var lane:=0
var walked:=0.
var previous:=Vector3.INF
var steps:=0
var still:=0.
var resume_distance:=-1.
var facing_time:=0.
var approach_heading:=Vector3.ZERO
var axis:=Vector3.FORWARD
var first_axis:=Vector3.FORWARD
var side:=Vector3.RIGHT
var mark:=Vector3.ZERO
var brim_spot:=Vector3.ZERO
var hat_yaw:=0.
var angled:=false
var play_camera:Transform3D
var play_fov:=58.
var weight:=0.

func _ready():
	hat=HAT.instantiate()
	hat.name="PassingBrim"
	add_child(hat)
	hat.hide()
	add_child(phone)
	phone.unit_size=2.25
	phone.max_distance=10.
	phone.max_db=-10.
	phone.volume_db=-13.
	phone.stream=RING
	add_child(ink)
	ink.setup()

func area(game,p:Vector3)->int:
	if p.z>43.55 and p.z<69.7 and absf(p.x-game.road_x(-p.z))<3.35 and absf(p.y-game.surface(-p.z))<.48:return 1
	return 0

func before_camera(game):
	if not angled:return
	game.sensor.global_transform=play_camera
	game.sensor.fov=play_fov
	angled=false
	weight=0.

func shot(game,eye:Vector3,target:Vector3,fov:float,amount:float):
	if amount<.0001 or not game.sensor.current:return
	var cam:Camera3D=game.sensor
	play_camera=cam.global_transform
	play_fov=cam.fov
	angled=true
	weight=amount
	var look:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
	cam.global_transform=play_camera.interpolate_with(look,amount)
	cam.fov=lerpf(play_fov,fov,amount)

func after_camera(game,dt:float):
	var cart=game.secrets
	if cart.tea.age>=0.:cart.tea.film(self,game,cart)
	if stage==Act.FINISHED:return
	var pos:Vector3=game.body.global_position
	var zone:=area(game,pos)
	var grounded:bool=not game.seated and not game.air.mounted and game.body.is_on_floor() and game.air.jump_phase in ["","recover"]
	var snowy:bool=game.lighting.weather==2 and game.lighting.weather_progress>.97
	var normal:bool=game.sensor.current and not game.wheel.visible and game.wheel.active<0 and not game.setting_panel.visible and game.rain_cameo.elapsed<0.
	ink.advance(dt,stage==Act.BRIM)
	if not snowy or zone==0 or not normal or not grounded or lane!=zone:
		if ink.live and (not snowy or lane!=zone):ink.clear()
		if phone.playing and (not snowy or lane!=zone):phone.stop()
		if stage==Act.BRIM:
			if hat.visible:complete()
			else:next_act(Act.CALL)
		# Once the introductory shot starts, no interruption may replay it.
		if stage==Act.FOOTFALL:next_act(Act.TRAIL)
		if lane!=zone or not snowy:
			steps=0
			approach_heading=Vector3.ZERO
		resume_distance=-1.
		facing_time=0.
		lane=zone
		previous=pos
		walked=0.
		still=0.
		return
	var shift:=pos-previous
	previous=pos
	shift.y=0.
	var displacement:=shift.length()
	if displacement>1.5:
		ink.clear()
		if stage==Act.FOOTFALL:next_act(Act.TRAIL)
		elif stage==Act.TRAIL or stage==Act.CALL:next_act(stage)
		elif stage==Act.BRIM:complete()
		walked=0.
		return
	age+=dt
	if stage==Act.BRIM:
		finale(game,pos,dt)
		return
	var heading:=Vector3(sin(game.yaw),0.,-cos(game.yaw))
	if displacement>.002 and Vector2(game.body.velocity.x,game.body.velocity.z).length()>.18:
		axis=shift/displacement
		if approach_heading==Vector3.ZERO:approach_heading=heading
		if still>=STOP_TIME and steps>=STRIDES_PER_ROUND:resume_distance=0.
		if resume_distance>=0.:resume_distance+=displacement
		still=0.
		walked+=displacement
		if stage==Act.DORMANT and walked>=1.28:
			next_act(Act.FOOTFALL)
			starts+=1
			walked=.02
			for k in [2,1,0]:
				stamp(game,pos-axis*.42*float(k))
		elif stage!=Act.DORMANT and walked>=.462:
			walked=fmod(walked,.462)
			stamp(game,pos)
	else:still+=dt
	if stage==Act.DORMANT:return
	if stage==Act.FOOTFALL:
		var aim:=pos-axis*.61+side*.41
		var eye:=pos+Vector3.UP*1.76+side*1.01-axis*1.49
		shot(game,eye,aim,43.,smoothstep(0.,.42,age)*(1.-smoothstep(1.31,1.88,age)))
		if age>=1.89:next_act(Act.TRAIL)
		return
	# Distance only arms a response. Standing still or walking straight cannot
	# finish a round, and a held look-back cannot count again on the next leg.
	if steps<STRIDES_PER_ROUND or not ink.live:return
	if approach_heading.dot(heading)<-.34:
		facing_time+=dt
	else:
		facing_time=0.
	var looked_back:=facing_time>=.24
	if rounds<ROUNDS_REQUIRED:
		if age<1.18 or (not looked_back and resume_distance<.27):return
		rounds+=1
		if rounds==1:
			phone.position=pos+Vector3.UP*1.13-heading*1.68+side*.20
			phone.play()
			calls+=1
		if rounds<ROUNDS_REQUIRED:
			next_act(Act.CALL)
			return
	# Only a still-unseen finale can be resumed after an interruption.
	reveal_hat(game,pos,heading if looked_back else -axis)

func reveal_hat(game,p:Vector3,direction:Vector3):
	# Keep the radius even at a bend or either end of the path. Favour
	# the line of sight on a turn and the trail behind on a restart.
	var best:=-INF
	for i in 72:
		var bearing:=direction.rotated(Vector3.UP,TAU*float(i)/72.)
		var candidate:=p+bearing*HAT_DISTANCE
		var offset:float=candidate.x-game.road_x(-candidate.z)
		if candidate.z<=43.8 or candidate.z>=69.45 or absf(offset)>1.96:continue
		var score:=bearing.dot(direction)-.16*absf(offset)
		if score<=best:continue
		best=score
		first_axis=-bearing
		brim_spot=candidate
	if best==-INF:return
	brim_spot.y=game.surface(-brim_spot.z)+1.24
	side=Vector3(-first_axis.z,0.,first_axis.x)
	if (p.x-game.road_x(-p.z))*side.x>0.:side=-side
	hat_yaw=atan2(first_axis.x,first_axis.z)
	next_act(Act.BRIM)

func next_act(action:int):
	stage=action
	age=0.
	steps=0
	walked=0.
	still=0.
	resume_distance=-1.
	facing_time=0.
	approach_heading=Vector3.ZERO

func stamp(game,p:Vector3):
	side=Vector3(-axis.z,0.,axis.x)
	var parity:=1. if ink.total%2==0 else -1.
	var trace:=p-axis*.21+side*(parity*.094)
	mark=p-axis*.41+side*(.80+parity*.062)
	var center:float=game.road_x(-mark.z)
	if absf(mark.x-center)>2.03:
		side=-side
		mark=p-axis*.41+side*(.80+parity*.062)
	ink.add_pair(trace,mark,axis)
	steps+=1

func finale(game,p:Vector3,dt:float):
	var reveal:=smoothstep(.28,.57,age)
	var vanish:=smoothstep(1.89,2.25,age)
	if age>=2.72:
		complete()
		return
	if not hat.visible and age>=.28 and age<1.89:
		hat.show()
		appearances+=1
	var gaze:=brim_spot
	var approach:=smoothstep(.0,.5,age)
	# Keep the viewpoint by the player's shoulder instead of cutting to a
	# close-up at the far end of the lane. Use the side towards the road.
	var eye:=gaze+first_axis*(HAT_DISTANCE-.45)+side*.78+Vector3.UP*.29
	hat_yaw=lerp_angle(hat_yaw,atan2(eye.x-gaze.x,eye.z-gaze.z),1.-exp(-dt*8.))
	hat.position=gaze+Vector3.UP*(.052*sin(age*3.8)-.127*(1.-reveal)+.238*vanish)+side*(.056*sin(3.6*age)+.125*vanish)
	hat.rotation=Vector3(.08+.115*cos(3.7*age),hat_yaw-.18+.21*sin(age*2.7)-.62*vanish,-.105+.114*sin(age*4.4)+.32*vanish)
	hat.scale=Vector3.ONE*maxf(.001,reveal*(1.-vanish))
	shot(game,eye,gaze+Vector3.UP*.039,48.,approach*(1.-smoothstep(2.04,2.71,age)))

func complete():
	hat.hide()
	phone.stop()
	ink.clear()
	stage=Act.FINISHED

# The eye camera normally omits the player's head. Re-enable all world
# costume pieces as the lens leaves the eye, even when V was not pressed.
func present(game):
	if not game.sensor.current:return
	var hide_head:bool=game.first_person and (not angled or play_camera.origin.distance_squared_to(game.sensor.position)<.34)
	if hide_head!=game.fx.eye_camera:game.show_character_from_eyes(hide_head)
