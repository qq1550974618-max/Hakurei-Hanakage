extends Node3D

const COUNT:=56
const IMPACTS:=8
var step_gain:=1.
var personal_wade:Callable
var waves:=preload("res://river_wave_sim.gd").new()
var airborne:Array[Dictionary]=[]
var last_secondary:=-1.
var clipped_fan_vertices:=0
var generated_fan_vertices:=0
const FAN_ROWS:=21
const FAN_ACROSS:=9
var blade_finish:=ShaderMaterial.new()
var blade_points:=PackedVector3Array()
var blade_times:=PackedFloat32Array()
var samples:=PackedVector4Array()
var tangents:=PackedVector4Array()
var feet_marks:=PackedVector4Array()
var highlands
var path:Array=[]
var water:ShaderMaterial
var cursor:=0
var foot_cursor:=0
var age:=0.
var since_sample:=1.
var wakes_written:=0
var step_count:=0
var left_steps:=0
var right_steps:=0
var impact_count:=0
var active_strength:=0.
var last_mark:=Vector3.INF
var last_mark_time:=-10.
var last_ring_time:=-10.
var was_wading:=false
var last_step:=-1
var last_phase:=""
var jets:Array[GPUParticles3D]=[]
var breakers:Array[GPUParticles3D]=[]
var lip_height:=0.
var spray:=GPUParticles3D.new()
var impacts:=GPUParticles3D.new()
var swish:=AudioStreamPlayer3D.new()
var splash_sound:=AudioStreamPlayer3D.new()
var water_fans:=ArrayMesh.new()
var fan_marks:Array[Dictionary]=[]
var fan_clock:=0.
var splash_clock:=0.
var splash_grade:=0
var flight_entries:=0
var quiet_wakes:=0
var splash_events:=PackedInt32Array([0,0,0])
var last_particle_grade:=-1
var grade:=0
var trough_depth:=0.
var curtain_height:=0.
var live_fan_peak:=0.
var last_wet_y:=-INF
var falling_speed:=0.
var rng:=RandomNumberGenerator.new()

func setup(stream:Array,material:ShaderMaterial) -> void:
	path=stream;water=material
	add_child(waves)
	waves.setup(material)
	samples.resize(COUNT);tangents.resize(COUNT);feet_marks.resize(IMPACTS)
	if water:
		water.set_shader_parameter("current_map",preload("res://assets/creek-current.png"))
	var curtain:=MeshInstance3D.new();curtain.mesh=water_fans
	curtain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;curtain.layers=1<<17
	blade_finish.shader=preload("res://water_spray.gdshader")
	blade_finish.set_shader_parameter("filaments",preload("res://assets/tidal-shear.png"))
	blade_finish.set_shader_parameter("shoreline_domain",waves.DOMAIN)
	blade_finish.render_priority=3;curtain.material_override=blade_finish;add_child(curtain)
	blade_points.resize(2*FAN_ROWS*FAN_ACROSS);blade_times.resize(FAN_ROWS)
	build_particles(spray,244,.91,true)
	build_particles(impacts,168,.76,true)
	impacts.draw_pass_1.size=Vector2(.115,.088)
	for i in 2:
		var jet:=GPUParticles3D.new()
		build_particles(jet,512,1.10,false);jets.append(jet)
		var breaker:=GPUParticles3D.new()
		build_particles(breaker,200,.42,false,true);breakers.append(breaker)
		jet.draw_pass_1.material.set_shader_parameter("left_wing",i==0)
		breaker.draw_pass_1.material.set_shader_parameter("left_wing",i==0)
	var loop:=preload("res://assets/river-slip.wav") as AudioStreamWAV
	loop.loop_mode=AudioStreamWAV.LOOP_FORWARD;loop.loop_end=roundi(loop.get_length()*loop.mix_rate)
	swish.stream=loop;swish.unit_size=11.;swish.max_distance=65.;swish.max_db=3.8;swish.volume_db=-80.;add_child(swish)
	splash_sound.stream=preload("res://assets/creek-foot.wav");splash_sound.max_polyphony=4;splash_sound.unit_size=8.5
	splash_sound.max_distance=45.;splash_sound.max_db=1.;add_child(splash_sound);rng.seed=39581
	if DisplayServer.get_name()!="headless":swish.play()

func build_particles(node:GPUParticles3D,count:int,life:float,mist:bool,breaker:=false) -> void:
	var flow:=ParticleProcessMaterial.new()
	flow.direction=Vector3.UP;flow.spread=23. if mist else 10.
	flow.particle_flag_align_y=true
	flow.initial_velocity_min=.5;flow.initial_velocity_max=2.
	flow.gravity=Vector3(0,-8.4 if mist else -9.8,0)
	flow.scale_min=.48;flow.scale_max=1.15
	flow.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents=Vector3(.28,.045,.20) if mist else Vector3(.20,.040,.18)
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.085,.30,.74,1.])
	ramp.colors=PackedColorArray([Color(1,1,1,0),Color(1,1,1,.57),Color.WHITE,Color(1,1,1,.67),Color(1,1,1,0)])
	if breaker:
		# Liquid sheets shed into jets before the ballistic apex.
		ramp.offsets=PackedFloat32Array([0.,.12,.28,.57,1.])
		ramp.colors=PackedColorArray([Color(1,1,1,0),Color(1,1,1,.48),Color(1,1,1,.62),Color(1,1,1,.16),Color(1,1,1,0)])
	elif not mist:
		ramp.offsets=PackedFloat32Array([0.,.045,.16,.58,1.])
	var colors:=GradientTexture1D.new();colors.gradient=ramp;flow.color_ramp=colors
	var quad:=QuadMesh.new()
	quad.size=Vector2(.117,.085) if mist else Vector2.ONE
	var mat:=ShaderMaterial.new();mat.shader=preload("res://creek_droplet.gdshader")
	mat.set_shader_parameter("shoreline_domain",waves.DOMAIN)
	mat.set_shader_parameter("mist",mist);mat.set_shader_parameter("breaker",breaker)
	mat.set_shader_parameter("shape_tex",preload("res://assets/breaking-water.png") if breaker else preload("res://assets/creek-splash-clusters.png") if mist else preload("res://assets/jet-spray.png"))
	mat.render_priority=4;quad.material=mat
	node.process_material=flow;node.draw_pass_1=quad;node.amount=count;node.lifetime=life;node.local_coords=false
	if not mist:
		node.fixed_fps=60
		node.interpolate=true
	node.visibility_aabb=AABB(Vector3(-28,-7,-28),Vector3(56,19,56));node.emitting=false
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.layers=1<<17;add_child(node)

func level_at(pos:Vector3) -> float:
	if highlands and pos.z< -152.:
		var coast:float=highlands.sea_at(pos)
		if is_finite(coast):return coast
	if path.size()<2 or pos.x<path[0][0] or pos.x>path[-1][0]:return -INF
	var idx:=clampi(floori((pos.x-float(path[0][0]))/(float(path[1][0])-float(path[0][0]))),0,path.size()-2)
	var a:Array=path[idx];var b:Array=path[idx+1]
	var t:=clampf(inverse_lerp(a[0],b[0],pos.x),0.,1.)
	return lerpf(a[2],b[2],t)+.018 if absf(pos.z+lerpf(a[1],b[1],t))<lerpf(a[3],b[3],t) else -INF

func track_wave_field(at:Vector3) -> void:
	var water_y:=level_at(at)
	var by_water:=is_finite(water_y) and absf(at.y-water_y)<18.
	if not by_water and not waves.buffers.is_empty():
		for direction in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var h:=level_at(at+direction*8.)
			if is_finite(h) and absf(at.y-h)<15.:
				by_water=true
				break
	waves.track(at,by_water)

func mark_step(at:Vector3,strength:float,wading_step:=false) -> void:
	if not is_finite(level_at(at)):return
	waves.impulse(at,Vector2.RIGHT,.095*strength,.32+.11*strength,.22*strength)
	feet_marks[foot_cursor]=Vector4(at.x,at.z,age,strength)
	foot_cursor=(foot_cursor+1)%IMPACTS;last_ring_time=age;step_count+=1
	if DisplayServer.get_name()=="headless":return
	impacts.global_position=at
	var drops:=roundi(5.+9.*strength)
	for i in drops:
		var angle:=rng.randf_range(0.,TAU);var outward:=rng.randf_range(.18,.66)*strength
		var v:=Vector3(cos(angle)*outward,rng.randf_range(.38,1.17)*strength,sin(angle)*outward)
		impacts.emit_particle(Transform3D(Basis.IDENTITY,at+Vector3(cos(angle)*.10,.015,sin(angle)*.10)),v,Color.WHITE,Color(),GPUParticles3D.EMIT_FLAG_POSITION|GPUParticles3D.EMIT_FLAG_VELOCITY)
	if wading_step and step_gain<=0.:return
	var gain_db:=linear_to_db((.16+.20*strength)*(.145*step_gain if wading_step else 1.))
	var playback_pitch:=rng.randf_range(.88,1.15)
	if wading_step and personal_wade.is_valid() and personal_wade.call(splash_sound.stream,gain_db,playback_pitch):return
	splash_sound.global_position=at
	splash_sound.volume_db=gain_db
	splash_sound.pitch_scale=playback_pitch
	splash_sound.play()

func update_feet(body:CharacterBody3D,mounted:bool,phase:String,gait:float,bones:Dictionary,skeleton:Skeleton3D) -> void:
	var level:=level_at(body.position)
	var wet:=is_finite(level) and body.position.y<level+.115 and body.position.y>level-2.15
	var vel:=body.get_real_velocity()
	var side:=floori(fposmod(gait+.06,1.)*2.)
	if wet and not was_wading:
		mark_step(Vector3(body.position.x,level+.018,body.position.z),clampf(.79-falling_speed*.095,.79,1.85));impact_count+=1
	elif was_wading and (mounted or (last_phase!=phase and phase=="air") or not wet and vel.y>1.8):
		if is_finite(last_wet_y):mark_step(Vector3(body.position.x,last_wet_y+.018,body.position.z),1.04)
	elif wet and not mounted and body.is_on_floor() and Vector2(vel.x,vel.z).length()>.3 and side!=last_step and age-last_ring_time>.115:
		var key:="foot.l" if side==0 else "foot.r"
		if bones.has(key):
			var foot:=skeleton.to_global(skeleton.get_bone_global_pose(bones[key]).origin)
			var foot_water:=level_at(foot)
			if is_finite(foot_water):
				mark_step(Vector3(foot.x,foot_water+.012,foot.z),clampf(.52+vel.length()*.14,.58,1.12),true)
				if side==0:left_steps+=1
				else:right_steps+=1
	last_step=side;last_phase=phase;was_wading=wet and not mounted
	if wet:last_wet_y=level
	falling_speed=minf(0.,vel.y)

func write_station(tail:Vector3,axis:Vector3,depth:float,foam:float) -> void:
	var heading:=Vector2(axis.x,axis.z)
	var continuous:=last_mark.is_finite() and tail.distance_squared_to(last_mark)<11. and age-last_mark_time<.22
	if continuous:
		var middle:=last_mark.lerp(tail,.5)
		waves.impulse(middle,heading,-depth*.84,1.28*(.42+depth*.63),foam*.87,.64)
	waves.impulse(tail,heading,-depth*.852,1.28*(.43+depth*.62),foam*.12,.54)
	var flank:=Vector3(-axis.z,0.,axis.x)
	for sign_side in [-1.,1.]:
		var crest:=tail+flank*float(sign_side)*(1.28*(.48+.68*depth))
		if is_finite(level_at(crest)):waves.impulse(crest,heading,.588*depth,1.28*(.24+.25*depth),.93*foam,.61)
	var distance:=tail.distance_to(last_mark) if last_mark.is_finite() else INF
	var length:=distance if distance<5. and age-last_mark_time<.21 else .36
	samples[cursor]=Vector4(tail.x,tail.z,age,depth)
	tangents[cursor]=Vector4(axis.x,axis.z,length,foam)
	cursor=(cursor+1)%COUNT;since_sample=0.;last_mark=tail;last_mark_time=age;wakes_written+=1

func update_wake(dt:float,pos:Vector3,vel:Vector3,mounted:bool,speed:float,pressure:=0.,boosting:=false) -> void:
	age+=dt;since_sample+=dt
	var surface:=level_at(pos);var height:=pos.y-surface
	var limit:=2.9 if speed<=8. else 3.4 if speed<17. else 3.9
	grade=0
	if mounted and (boosting or speed>=8.2) and speed>=2. and is_finite(surface) and height>=-.10 and height<=limit:
		grade=1 if speed<=8. else 2 if speed<17. else 3
	active_strength=0. if grade==0 else (1.-.67*smoothstep(1.2,limit,height))
	var power:=smoothstep(17.,31.,speed)
	trough_depth=(lerpf(.30,.34,power) if grade==3 else lerpf(.23,.30,smoothstep(8.,17.,speed)) if grade==2 else lerpf(.15,.23,smoothstep(2.,8.,speed)) if grade==1 else 0.)
	curtain_height=(lerpf(.54,.65,power) if grade==3 else lerpf(.34,.54,smoothstep(8.,17.,speed)) if grade==2 else lerpf(.26,.34,smoothstep(2.,8.,speed)) if grade==1 else 0.)
	curtain_height*=1.27
	lip_height=curtain_height
	# Separate the crest trajectory from the low refractive lip.
	var launch_angle:=deg_to_rad(50.)
	var spray_lift:=lerpf(1.36,1.46,power) if grade==3 else lerpf(.64,1.16,smoothstep(8.,17.,speed)) if grade==2 else .44
	var launch_speed:=sqrt(19.6*spray_lift)/sin(launch_angle)
	var axis:=Vector3(vel.x,0.,vel.z).normalized()
	var tail:=Vector3(pos.x,surface+.035 if is_finite(surface) else pos.y,pos.z)-axis*.42
	if grade>0 and not is_finite(level_at(tail)):
		tail=Vector3(pos.x,surface+.035,pos.z)
	if water and (grade>0 or last_particle_grade>0):
		water.set_shader_parameter("cut_origin_axis",Vector4(tail.x,tail.z,axis.x,axis.z))
		water.set_shader_parameter("cut_profile",Vector3(trough_depth,lerpf(.35,.65,smoothstep(8.,31.,speed)) if grade>=2 else trough_depth*.75,curtain_height))
	if grade>0 and since_sample>=.075 and axis.length_squared()>.8:
		write_station(tail,axis,trough_depth*lerpf(.76,1.,active_strength),.57 if grade==1 else .83 if grade==2 else 1.)
	elif mounted and grade==0 and since_sample>=.094 and speed>=1. and is_finite(surface) and height>=-.1 and height<=1.05 and is_finite(level_at(tail)):
		waves.impulse(tail,Vector2(axis.x,axis.z),-.018*smoothstep(1.,5.,speed),.46,0.,.54)
		since_sample=0.
		quiet_wakes+=1
	if grade==0 and last_particle_grade>0:
		airborne.clear()
		for emitter in jets+breakers+[spray,impacts]:
			emitter.emitting=false
			emitter.restart()
			emitter.emitting=false
	last_particle_grade=grade
	spray.emitting=grade>=2
	if spray.emitting:
		spray.global_position=tail;spray.amount_ratio=.18 if grade==2 else .40+.09*power
		var mist:=spray.process_material as ParticleProcessMaterial
		mist.direction=(-axis*.66+Vector3.UP*.55).normalized()
		mist.initial_velocity_min=.85;mist.initial_velocity_max=2.7 if grade==2 else 4.6
		mist.scale_max=1.12 if grade==2 else lerpf(1.35,1.65,power)
	for i in jets.size():
		var jet:=jets[i];jet.emitting=grade>0
		var breaker:=breakers[i];breaker.emitting=jet.emitting
		if not jet.emitting:continue
		var across:=axis.cross(Vector3.UP)*(-1. if i==0 else 1.)
		var direction:=(across-axis*.12).normalized()*cos(launch_angle)+Vector3.UP*sin(launch_angle)
		# Cover the distance travelled between particle ticks, including on diagonals.
		# A narrow cross-stream source keeps the crest bound to the cut.
		var source_span:=(Vector3(.16,.045,.16)+axis.abs()*minf(.42,speed/76.))*Vector3(1.25,1.,1.25)
		jet.draw_pass_1.material.set_shader_parameter("surface_y",surface)
		breaker.draw_pass_1.material.set_shader_parameter("surface_y",surface)
		jet.amount_ratio=.31 if grade==1 else .75 if grade==2 else lerpf(.93,1.,power)
		jet.global_position=tail+across*wet_span(tail,across,.98)+Vector3.UP*.16
		var flow:=jet.process_material as ParticleProcessMaterial
		flow.emission_box_extents=source_span
		flow.direction=direction
		flow.initial_velocity_min=launch_speed*.91
		flow.initial_velocity_max=launch_speed*(1.09 if grade==3 else 1.12)
		flow.scale_min=.38
		flow.scale_max=.47 if grade==1 else .58 if grade==2 else .70
		breaker.global_position=tail+across*wet_span(tail,across,.81)+Vector3.UP*.045
		breaker.amount_ratio=.15 if grade==1 else .49 if grade==2 else .83+.17*power
		var foam:=breaker.process_material as ParticleProcessMaterial
		foam.emission_box_extents=source_span
		foam.direction=direction
		foam.initial_velocity_min=launch_speed*.55
		foam.initial_velocity_max=launch_speed*.81
		foam.scale_min=.684
		foam.scale_max=(.67 if grade==1 else .84 if grade==2 else .98)*1.18
	# These specific spray clusters feed the field at their ballistic intersection, not at emission.
	if grade>0 and age-last_secondary>=.038 and DisplayServer.get_name()!="headless":
		last_secondary=age
		for flank in [-1.,1.]:
			var cross_axis:=axis.cross(Vector3.UP)*float(flank)
			var launch:=tail+Vector3.UP*.14+cross_axis*wet_span(tail,cross_axis,.86)
			var angle:=launch_angle+rng.randf_range(-.067,.067)
			var velocity:=((cross_axis-axis*.12).normalized()*cos(angle)+Vector3.UP*sin(angle))*launch_speed*rng.randf_range(.78,.91)
			var duration:= (velocity.y+sqrt(velocity.y*velocity.y+19.6*.17))/9.8
			var landing:=launch+velocity*duration-Vector3.UP*4.9*duration*duration
			var hit:=level_at(landing)
			if not is_finite(hit):continue
			duration=(velocity.y+sqrt(maxf(0.,velocity.y*velocity.y+19.6*(launch.y-hit))))/9.8
			landing=launch+velocity*duration-Vector3.UP*4.9*duration*duration
			if not is_finite(level_at(landing)):continue
			jets[0 if flank<0. else 1].emit_particle(Transform3D(Basis.IDENTITY,launch),velocity,Color.WHITE,Color(),5)
			airborne.append({"at":landing,"due":age+duration})
	for j in range(airborne.size()-1,-1,-1):
		var drop:Dictionary=airborne[j]
		if age<float(drop.due):continue
		var at:=Vector3(drop.at)
		if is_finite(level_at(at)):
			waves.impulse(at,Vector2.RIGHT,.073,.28,.42)
			waves.secondary_impacts+=1
			for burst in 4:
				var angle:=rng.randf_range(0.,TAU)
				var splash:=Vector3(cos(angle)*.41,.78+burst*.32,sin(angle)*.41)
				impacts.emit_particle(Transform3D(Basis.IDENTITY,at+Vector3.UP*.025),splash,Color.WHITE,Color(),5)
		airborne.remove_at(j)
	update_fans(dt,tail,axis,grade,lip_height)
	splash_clock=maxf(0.,splash_clock-dt)
	if grade>0:
		swish.global_position=tail
		if splash_grade==0 and grade>=2 and splash_clock<=0.:
			splash_sound.global_position=tail
			splash_sound.volume_db=-7.
			splash_sound.pitch_scale=1.04
			splash_clock=1.9
			flight_entries+=1
			if DisplayServer.get_name()!="headless":splash_sound.play()
		var rush:=smoothstep(12.5,26.,speed)
		var blend:=1.-exp(-dt*11.)
		swish.pitch_scale=lerpf(swish.pitch_scale,1.+.24*rush,blend)
		var volume:=lerpf(.5,3.8,rush)+linear_to_db(active_strength)
		swish.volume_db=linear_to_db(lerpf(db_to_linear(swish.volume_db),db_to_linear(volume),blend))
	else:
		swish.volume_db=-80.
	splash_grade=grade

func wet_span(center:Vector3,outward:Vector3,desired:float) -> float:
	if not is_finite(level_at(center)):return 0.
	if is_finite(level_at(center+outward*(desired+.20))):return desired
	var low:=0.
	var high:=desired+.20
	for step in 7:
		var middle:=(low+high)*.5
		if is_finite(level_at(center+outward*middle)):low=middle
		else:high=middle
	return maxf(0.,low-.20)

func update_fans(dt:float,tail:Vector3,axis:Vector3,tier:int,height:float) -> void:
	fan_clock+=dt
	if tier==0:
		if not fan_marks.is_empty():fan_marks.clear()
		if water_fans.get_surface_count()>0:water_fans.clear_surfaces()
		live_fan_peak=0.
		return
	while not fan_marks.is_empty() and age-float(fan_marks[0].time)>.48:fan_marks.pop_front()
	if fan_clock>=.025:
		if not fan_marks.is_empty() and tail.distance_squared_to(fan_marks[-1].pos)>7.:fan_marks.clear()
		var flank:=axis.cross(Vector3.UP)
		fan_marks.append({"pos":tail,"flank":flank,"time":age,"height":height,
			"left":wet_span(tail,-flank,3.97),"right":wet_span(tail,flank,3.97)})
		fan_clock=0.
	live_fan_peak=0.
	if fan_marks.size()<2:
		if water_fans.get_surface_count()>0:water_fans.clear_surfaces()
		return
	var n:=mini(FAN_ROWS,fan_marks.size())
	var bounds:=AABB(Vector3(fan_marks[0].pos),Vector3.ZERO)
	for wing in 2:
		var side:=-1. if wing==0 else 1.
		for row in n:
			var mark:Dictionary=fan_marks[row]
			var phase:=float(mark.time)
			blade_times[row]=phase
			var t:=clampf((age-phase)/.48,0.,1.)
			var envelope:=sin(PI*pow(t,.75))
			var flank:=Vector3(mark.flank)*side
			var room:=float(mark.left if side<0. else mark.right)
			var noise:=.5+.5*sin(phase*37.+side*2.3)*cos(phase*19.-side)
			var free_height:=float(mark.height)*envelope*smoothstep(.12,1.1,room)
			var centre:=Vector3(mark.pos)
			bounds=bounds.expand(centre)
			var crest_mass:=.5+.5*sin(phase*16.3+side*2.7+.98*sin(phase*35.1-side))
			for edge in FAN_ACROSS:
				var h:=float(edge)/float(FAN_ACROSS-1)
				var tongue:=h*h*smoothstep(.03,.27,t)*(.61*crest_mass+.39*noise)
				var reach:=.51+.84*t+(free_height/1.27)*(.69*h+.28*h*h*h)+(.08*noise+.12*crest_mass)*tongue
				var rise:=free_height*(sin(h*1.88)-.22*h*h*(1.-crest_mass)-.13*pow(h,4.)*noise)
				reach*=1.295
				if room<reach:clipped_fan_vertices+=1
				live_fan_peak=maxf(live_fan_peak,rise)
				blade_points[(wing*FAN_ROWS+row)*FAN_ACROSS+edge]=centre+flank*minf(room,reach)+Vector3.UP*rise
		# Collapse unoccupied rows onto the last live edge. These triangles have zero area.
		var last:=(wing*FAN_ROWS+n-1)*FAN_ACROSS
		for row in range(n,FAN_ROWS):
			blade_times[row]=blade_times[n-1]
			for edge in FAN_ACROSS:blade_points[(wing*FAN_ROWS+row)*FAN_ACROSS+edge]=blade_points[last+edge]
	generated_fan_vertices+=n*2*FAN_ACROSS
	blade_finish.set_shader_parameter("row_time",blade_times.duplicate())
	blade_finish.set_shader_parameter("wave_age",age)
	blade_finish.set_shader_parameter("grade_mix",1. if tier==3 else .62 if tier==2 else .28)
	water_fans.custom_aabb=bounds.grow(3.4)
	if water_fans.get_surface_count()==0:
		var indices:=PackedInt32Array()
		for wing in 2:
			for row in range(FAN_ROWS-1):
				for strip in FAN_ACROSS-1:
					var a:=(wing*FAN_ROWS+row)*FAN_ACROSS+strip
					indices.append_array(PackedInt32Array([a,a+FAN_ACROSS,a+1,a+1,a+FAN_ACROSS,a+FAN_ACROSS+1]))
		var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=blade_points;arrays[Mesh.ARRAY_INDEX]=indices
		water_fans.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	else:
		water_fans.surface_update_vertex_region(0,0,blade_points.to_byte_array())
