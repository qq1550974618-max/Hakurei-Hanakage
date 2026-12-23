extends Node3D

const LOAN=preload("res://assets/kasumi/loan.glb")
const OFFERING=preload("res://assets/kasumi/offering.glb")
const RIFT=preload("res://assets/kasumi/rift.glb")
const BOWL=preload("res://assets/kasumi/thimble.glb")
const CENTER:=Vector3(3.17,7.46,-17.69)
const LANDING:=Vector3(6.102,.88440,-22.267)
var bounce:=OmniLight3D.new()
var offering:Node3D
var rift:Node3D
var wisps:Array[Node3D]=[]
var eyes:Array[Node3D]=[]
var pupils:Array[Node3D]=[]
var glow:=OmniLight3D.new()
var night_seconds:=0.
var glint:=OmniLight3D.new()
var seen:=false
var retreat:=0.
var timer:=-1.

const HARVEST=preload("res://assets/kasumi/harvest.glb")
const SIZE_9:=1.15
var tea:=preload("res://tea_surprise.gd").new()
var combine:Node3D
var pilot:Node3D
var wheels_front:Array[Node3D]=[]
var wheels_back:Array[Node3D]=[]
var drum:Node3D
var route_time:=0.
var run_speed:=0.
var safety:CollisionShape3D
var field_edge

func start_harvest(game):
	field_edge=game.highlands
	combine=HARVEST.instantiate()
	combine.name="No9"
	add_child(combine)
	for part in combine.get_children():
		if part.name.begins_with("FrontAxle"):wheels_front.append(part)
		elif part.name.begins_with("RearAxle"):wheels_back.append(part)
		elif part.name.begins_with("WindReel"):drum=part
		elif part.name=="PilotNod":pilot=part
	for surface in combine.find_children("*","GeometryInstance3D",true,false):
		surface.visibility_range_end=62.
		surface.visibility_range_end_margin=4.
	var hull:=StaticBody3D.new()
	combine.add_child(hull)
	safety=CollisionShape3D.new()
	var envelope:=BoxShape3D.new()
	envelope.size=Vector3(.462,.468,.82)*SIZE_9
	safety.shape=envelope
	safety.position=Vector3(0.,.246,.145)*SIZE_9
	hull.add_child(safety)
	add_child(tea)
	tea.setup(game)
	ride(game,0.)

const START_X:=-130.35
const RUN_LENGTH:=43.5
const TURN_RADIUS:=.685
const TURN_ARC:=PI*TURN_RADIUS
const ONE_WAY:=RUN_LENGTH+TURN_ARC
var pilot_time:=0.
var departed:=false

# Equal inward/outward shoulders, joined by tangent half-turns at both ends.
func lane_point(distance_along:float)->Vector2:
	var distance_loop:=fposmod(distance_along,ONE_WAY*2.)
	var inward:=distance_loop<ONE_WAY
	var phase:=fposmod(distance_loop,ONE_WAY)
	var turn:=maxf(0.,phase-RUN_LENGTH)/TURN_RADIUS
	var progress:=minf(phase,RUN_LENGTH)+TURN_RADIUS*sin(turn)
	var x:=START_X-progress if inward else START_X-RUN_LENGTH+progress
	var shoulder:=TURN_RADIUS*cos(turn)*(1. if inward else -1.)
	return Vector2(x,-230.-1.67*sin((x+158.)*.163)-shoulder)

func ride(game,dt:float):
	var snow:bool=game.lighting.weather==2
	if safety.disabled!=snow:safety.set_deferred("disabled",snow)
	combine.visible=not snow
	if snow:
		if tea.age>=0.:
			tea.release()
			run_speed=0.
		return
	var rel:Vector3=game.body.position-combine.position
	if dt>0.:
		var d2:float=game.scene_eye().distance_squared_to(combine.position)
		if d2>68.*68. and tea.age<0.:return
		if not departed:
			if minf(d2,rel.length_squared())>18.*18. and not tea.chair(game):return
			departed=true
	var phase:=fposmod(route_time,ONE_WAY)
	var ease:=smoothstep(0.,2.1,minf(phase,RUN_LENGTH-phase))
	var forward:float=rel.dot(combine.basis.z)
	var clearance:=smoothstep(.94,1.63,rel.length()) if forward>-.12 else 1.
	# Half the ground speed on both lanes and turns. Scale normal acceleration
	# quadratically to keep the same easing distance. Keep pedestrian braking.
	run_speed=move_toward(run_speed,lerpf(.36,.97,ease)*clearance,dt*(3.6 if clearance<.99 else .45))
	# Use distance rather than a ping-pong timer so tyre slip and orientation stay continuous.
	run_speed=tea.speed(game,self,dt,rel,run_speed)
	var advance:=minf(dt,.1)*run_speed
	route_time=fposmod(route_time+advance,2.*ONE_WAY)
	var point:=lane_point(route_time)
	var x:=point.x
	var n:=-point.y
	var floor_y:float=field_edge.height_at(x,n)
	var dx:float=field_edge.height_at(x+.5,n)-field_edge.height_at(x-.5,n)
	var dn:float=field_edge.height_at(x,n+.5)-field_edge.height_at(x,n-.5)
	var up:=Vector3(-dx,1.,dn).normalized()
	var tangent:=lane_point(route_time+.05)-lane_point(route_time-.05)
	var side:=up.cross(Vector3(tangent.x,0.,tangent.y)).normalized()
	var along:=side.cross(up)
	var next:=Vector3(x,floor_y,-n)
	var dist:=next.distance_to(combine.position)*signf(advance)
	combine.transform=Transform3D(Basis(side,up,along),next)
	for part in wheels_front:part.rotate_x(dist/(.113*SIZE_9))
	for part in wheels_back:part.rotate_x(dist/(.085*SIZE_9))
	if dist>0.:drum.rotate_x(dist*3.85/SIZE_9)
	pilot_time+=absf(dist)
	pilot.rotation.y=.08*sin(pilot_time*.62)+.29*(1.-ease)
	pilot.rotation.x=.041+.023*sin(pilot_time*5.5)
	pilot.rotation.z=.029*sin(pilot_time*1.9)-.045*(1.-ease)
	tea.pose(self,dt,advance)

func install(game):
	start_harvest(game)
	var loan:Node3D=LOAN.instantiate()
	game.atelier.add_child(loan)
	loan.name="Loan"
	loan.position=Vector3(-.052,1.28845,.023)
	loan.rotation.y=-.085
	offering=OFFERING.instantiate()
	add_child(offering)
	offering.name="Offering"
	offering.position=Vector3(-6.820,9.5617,-67.272)
	offering.scale=Vector3.ONE*.74
	for tag in ["Aka","Kin"]:
		var flame:MeshInstance3D=offering.get_node(tag)
		flame.hide()
		flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisps.append(flame)
		var fire:=ShaderMaterial.new()
		fire.shader=Shader.new()
		fire.shader.code="""
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec3 ember : source_color;
uniform float strength = 0.0;
void fragment(){
	float side = clamp(dot(normalize(NORMAL), normalize(VIEW)),0.0,1.0);
	ALBEDO = mix(ember,vec3(1.0,0.81,0.40),pow(side,6.0)*0.74);
	EMISSION = ALBEDO * (0.54 + 1.78*side);
	ALPHA = strength*smoothstep(0.,0.95,side);
}"""
		fire.set_shader_parameter("ember",Color("ff5121") if tag=="Aka" else Color("ffac32"))
		flame.material_override=fire
	offering.add_child(glow)
	glow.position=Vector3(-.139,.126,.01)
	glow.light_color=Color("ff8e44")
	glow.omni_range=.41
	glow.shadow_enabled=false
	glow.hide()
	var bowl:Node3D=BOWL.instantiate()
	add_child(bowl)
	bowl.name="NeedleBowl"
	bowl.position=LANDING
	bowl.rotation.y=PI-.08
	add_child(bounce)
	bounce.position=LANDING+Vector3(-.065,.198,-.246)
	bounce.light_color=Color("ffe6ce")
	bounce.omni_range=.90
	bounce.light_size=.11
	bounce.light_specular=.044
	bounce.shadow_enabled=false
	bounce.hide()
	rift=RIFT.instantiate()
	add_child(rift)
	rift.name="Rift"
	rift.position=CENTER
	rift.rotation.x=.282
	rift.rotation.y=-.13
	add_child(glint)
	glint.position=CENTER+Vector3(-.37,.53,.67)
	glint.light_color=Color("ffb5d6")
	glint.omni_range=2.56
	glint.shadow_enabled=false
	glint.hide()
	rift.hide()
	for ob:MeshInstance3D in rift.find_children("*","MeshInstance3D",true,false):
		ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in ob.mesh.get_surface_count():
			var m:StandardMaterial3D=ob.mesh.surface_get_material(i).duplicate()
			if "Deep ink" in m.resource_name:
				m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color=Color("100519")
			else:
				m.emission_enabled=true
				m.emission=m.albedo_color
				m.emission_energy_multiplier=.31 if "Iris" in ob.name else (.103 if "Lid" in ob.name else .087)
			ob.set_surface_override_material(i,m)
	for i in 9:
		eyes.append(rift.get_node("Lid"+str(i)))
		pupils.append(rift.get_node("Iris"+str(i)))

func _lanterns(dt:float,strength:float):
	if strength<=.001:
		if night_seconds>0.:
			for f in wisps:f.hide()
			glow.hide()
			night_seconds=0.
		return
	night_seconds+=dt
	var brightest:=0.
	for i in 2:
		var phase:=fposmod(night_seconds+1.1-.74*i,8.8)
		var power:=strength*smoothstep(.18,1.35,phase)*(1.-smoothstep(3.12,4.94,phase))
		var f:=wisps[i]
		f.visible=power>.001
		if not f.visible:continue
		f.position=Vector3(-.16+.091*sin(phase*1.31+PI*i),.121+phase*.045+.023*sin(phase*2.78+i),.044*cos(phase*1.55+PI*i))
		f.rotation.z=.26*cos(phase*2.13+i)
		f.scale=Vector3.ONE*(.57+.32*power+.071*sin(phase*6.2))
		f.material_override.set_shader_parameter("strength",.73*power)
		brightest=maxf(power,brightest)
	glow.visible=brightest>.001
	glow.light_energy=brightest*.05

func follow(game,dt:float):
	ride(game,dt)
	var pos:Vector3=game.body.global_position
	var night:float=game.lighting.time_mix.w
	_lanterns(dt,smoothstep(.55,.94,night) if pos.distance_squared_to(offering.position)<225. else 0.)
	var floor_distance:=pos.distance_squared_to(LANDING)
	bounce.visible=floor_distance<81.
	if bounce.visible:
		bounce.light_energy=lerpf(.178,.071,night)*(1.-smoothstep(36.,81.,floor_distance))
	# The line of sight opens from the forecourt. A close approach shuts the seam until the next night.
	var dist:=Vector2(pos.x-CENTER.x,pos.z-CENTER.z).length()
	if night<.15:seen=false
	if timer<0.:
		if seen or night<.89 or game.lighting.preset!=2:return
		if pos.z< -8. or dist<10. or dist>28. or absf(pos.x)>9.9:return
		if not game.sensor.current or game.setting_panel.visible:return
		var forward:Vector3=-game.sensor.global_basis.z
		if forward.dot(game.sensor.global_position.direction_to(CENTER))<.70:return
		timer=0.
		retreat=0.
		glint.show()
		rift.show()
	timer+=dt
	var near:bool=dist<9.25 or pos.z< -9.6 or game.get_viewport().get_camera_3d().global_position.distance_squared_to(CENTER)<18.49
	if near:seen=true
	if retreat>0. or near or night<.75 or dist>32. or absf(pos.x)>13.:
		retreat+=dt
	if retreat>=.74:
		glint.hide()
		rift.hide()
		timer=-1.
		return
	var open:=smoothstep(.08,.87,timer)*(1.-smoothstep(.0,.56,retreat))
	var spread:=smoothstep(.0,.42,timer)*(1.-smoothstep(.33,.74,retreat))
	glint.light_energy=open*(.076+.015*sin(timer*3.1))
	rift.scale=Vector3(.002+.827*spread,.002+.96*spread,.003+.704*open)
	rift.position.y=CENTER.y+.017*sin(timer*1.7)
	rift.rotation.z=-.019+.015*sin(timer*1.58)
	for i in eyes.size():
		var eye:=eyes[i]
		var pupil:=pupils[i]
		var blink:=maxf(.026,smoothstep(.018,.15,absf(fposmod(timer,5.8)-2.41-.055*(i%3))))
		if i!=0:blink*=.86+.135*cos(i*4.1+timer*2.2)
		eye.scale.y=blink
		pupil.scale.y=blink
		pupil.visible=blink>.46
		var glance:=.13*sin(timer*2.04+i*.42)+.185*(smoothstep(1.12,1.26,timer)-smoothstep(1.87,2.,timer))
		pupil.position.x=eye.position.x+glance*eye.mesh.get_aabb().size.x*.45
