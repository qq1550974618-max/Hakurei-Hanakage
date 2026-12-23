extends Node3D

const GARDEN=preload("res://foliage.gdshader")
const SKIN=preload("res://character.gdshader")
const WIND=preload("res://assets/broom-air.wav")
const GUST=preload("res://assets/broom-gust.wav")
const RUSTLE=preload("res://assets/leaf-rustle.wav")
var materials: Array[ShaderMaterial]=[]
var wakes: Array[Vector4]=[]
var timer:=0.0
var swells:=0.0
var boosting:=false
var boost_drive:=0.
var gust_strength:=0.0
var noise: Array[AudioStreamPlayer3D]=[]
var ribbons: Array[MeshInstance3D]=[]
var points: Array=[[],[]]
var carried: CPUParticles3D
var pollen: CPUParticles3D
var active_peak:=0.0
var sound_peak:=-80.0
var breeze_frames:=0
var seat_materials:Array[ShaderMaterial]=[]
var face_material:ShaderMaterial
var skull_materials:Array[ShaderMaterial]=[]
var blink_level:=0.
var blink_time:=-1.
var next_blink:=.93
var double_blink:=false
const STYLE_NAMES:=["柔色","动画光影","融合色调"]
var brow_pose:=Vector3.ZERO
var mouth_weights:=Vector4(1.,0.,0.,0.)
var style_index:=0
var illustrated:=false
var portrait_materials:Array[ShaderMaterial]=[]
var blink_rng:=RandomNumberGenerator.new()
var gaze_rng:=RandomNumberGenerator.new()
var eye_gaze:=Vector2.ZERO
var expression:=preload("res://expression_cue.gd").new()
var portrait_aim:=Vector3.ZERO
var wind_squint:=0.
var cheek_warmth:=.06
var smile_time:=-1.
var smile_wait:=0.
var close_watch:=0.
var smile_opportunity:=1.2
var last_hat_phase:=-1.
var dash_flash:=0.
var loop_trace=preload("res://loop_trace.gd").new()
var star_period:=1.
var star_emitting:=false
var eye_camera:=false
var star_mesh:=ImmediateMesh.new()
var star_origin:Node3D
var star_direction:=Vector3.FORWARD
var star_timer:=-1.
var star_spin:=1.
var star_points:=PackedVector3Array()
var star_drift:=PackedVector3Array()
var star_age:=PackedFloat32Array()
var charge_intake:=AudioStreamPlayer.new()
var burst_sound:=AudioStreamPlayer.new()
var movement_sound:=AudioStreamPlayer.new()
const FOLEY={
	"mount":preload("res://assets/broom-catch.wav"),"release":preload("res://assets/broom-release.wav"),
	"jump":preload("res://assets/shoe-push.wav"),"land":preload("res://assets/shoe-land.wav")
}
func sound_contact(gesture:String,loose_dust:=false) -> void:
	magic.cue(gesture,loose_dust)
	if DisplayServer.get_name()=="headless" or AudioServer.is_bus_mute(0):
		return
	movement_sound.stream=FOLEY[gesture]
	movement_sound.volume_db=-18. if gesture in ["jump","land"] else -15.
	movement_sound.play()
var star_peak:=0
var ground_drift:=preload("res://ground_drift.gd").new()
var magic=preload("res://broom_magic.gd").new()
var fittings:Array[BaseMaterial3D]=[]
const ARM_KERNELS={
	"Textile":preload("res://assets/arm-textile.res"),"Complexion":preload("res://assets/arm-complexion.res"),
	"World vest":preload("res://assets/arm-world-vest.res")}
var arm_materials:Array[ShaderMaterial]=[]
var reed_materials:Array[ShaderMaterial]=[]
var wind_distance:=0.
var wing_material:=ShaderMaterial.new()
var shutter:=0.
var dive_wind:=0.
var drop_wind:=0.
var peak_blur:=0.
var peak_streams:=0
var speed_pass:=MeshInstance3D.new()
var stream_mat:StandardMaterial3D
var speed_layer:=CanvasLayer.new()
var speed_screen:=ColorRect.new()
var meadow_shutter:=preload("res://meadow_shutter.gd").new()
var speed_mat:=ShaderMaterial.new()
var camera:Camera3D
var previous_forward:=Vector3.ZERO
var wind_clock:=0.
var cloth_clock:=0.
var acceleration_flash:=0.
var previous_boost:=0.
var pressure:=0.
var charge_glow:=0.
var boom_flash:=0.
var pass_timer:=0.
var pass_cooldown:=0.
var grove:=false
var blossoms:=false
var rush:=AudioStreamPlayer3D.new()
var resonance:=AudioStreamPlayer.new()
var passes:=0

func shade(land: Node3D, rider: Node3D) -> void:
	blink_rng.seed=84737
	gaze_rng.seed=62017
	var seen:={}
	for ob in land.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh=ob.mesh
		if not mesh:continue
		for index in mesh.get_surface_count():
			var original:=mesh.surface_get_material(index) as BaseMaterial3D
			if not original:continue
			var label:=original.resource_name.to_lower()
			var slices:=label.begins_with("canopy_scan_")
			var meadow:=label.begins_with("meadow_")
			var sakura:=label.begins_with("sakura_raceme_")
			var fine_leaf:=label.begins_with("fineacer")
			var leaf:=fine_leaf or sakura or slices or label.begins_with("branch_scan_") or label in ["leaf_light","leaf_deep","blossom","sugi_spray","maple_spray"]
			var grass:=meadow or label.begins_with("grass") or label=="fern" or label.begins_with("lycoris_")
			var crown:=label.begins_with("pine") or label.begins_with("bamboo_leaf")
			if not (leaf or grass or crown):continue
			if not seen.has(original):
				var mat:=ShaderMaterial.new()
				mat.shader=GARDEN
				mat.set_shader_parameter("is_card",leaf and not fine_leaf)
				mat.set_shader_parameter("acer_leaf",fine_leaf)
				mat.set_shader_parameter("blossom",label=="blossom" or sakura)
				mat.set_shader_parameter("warm_petals",(label.begins_with("lycoris_") and label!="lycoris_stem") or label in ["meadow_floret","meadow_seed","grass_silver_seed","grass_silver_silk"])
				mat.set_shader_parameter("bamboo_blade",label.begins_with("bamboo_leaf"))
				mat.set_shader_parameter("painted_grass",grass and not meadow and (label.begins_with("grass") or label=="fern"))
				mat.set_shader_parameter("on_ground",grass)
				mat.set_shader_parameter("crown",not grass)
				mat.set_shader_parameter("sliced_crown",slices)
				mat.set_shader_parameter("measured_grass",meadow)
				mat.set_shader_parameter("bank_tuft",label.begins_with("grass_bank_"))
				mat.set_shader_parameter("soft_leaf",slices or meadow or label.begins_with("branch_scan_") or label.begins_with("bamboo_leaf") or label=="sugi_spray")
				if original.albedo_texture:mat.set_shader_parameter("ink",original.albedo_texture)
				if original.normal_texture:mat.set_shader_parameter("relief",original.normal_texture)
				mat.set_shader_parameter("tint",original.albedo_color)
				seen[original]=mat
				materials.append(mat)
			ob.set_surface_override_material(index,seen[original])
	for ob in rider.find_children("*","MeshInstance3D",true,false):
		for index in ob.mesh.get_surface_count():
			var original:=ob.mesh.surface_get_material(index) as BaseMaterial3D
			if not original or not original.albedo_texture: continue
			var mat:=ShaderMaterial.new()
			mat.shader=SKIN
			portrait_materials.append(mat)
			var tag:=original.resource_name.get_slice("/",1).strip_edges()
			if tag=="Hair":mat.set_shader_parameter("hair_fiber",true)
			if tag in ["Textile","View linen","World vest","Felt","Skirt"]:
				mat.set_shader_parameter("fabric_kind",2 if tag=="Felt" else 3 if tag=="World vest" else 4 if tag=="Skirt" else 1)
				mat.set_shader_parameter("weave",preload("res://assets/cloth-weave.png"))
			var head_mesh:bool="head" in (str(ob.name)+ob.mesh.resource_name).to_lower()
			var skin_surface:=tag in ["Complexion","Portrait"]
			if skin_surface and head_mesh:
				skull_materials.append(mat)
				mat.set_shader_parameter("head_complexion",tag=="Complexion")
			if ARM_KERNELS.has(tag) and not head_mesh:
				mat.set_shader_parameter("arm_corrective",true)
				mat.set_shader_parameter("arm_kernel",ARM_KERNELS[tag])
				mat.set_shader_parameter("vest_lining",tag=="World vest")
				arm_materials.append(mat)
			mat.set_shader_parameter("colour_atlas",original.albedo_texture)
			# View vest uses a separate 512px painting; the other materials share Marisa's atlas.
			if original.albedo_texture.get_width()==1024:
				mat.set_shader_parameter("full_paint",true);mat.set_shader_parameter("original_paint",preload("res://assets/paint-v14.res"))
			if not skin_surface and original.normal_texture and original.normal_texture.get_width()==1024:
				mat.set_shader_parameter("full_normals",true);mat.set_shader_parameter("original_normals",preload("res://assets/normal-v14.res"))
			if not skin_surface and original.normal_texture:mat.set_shader_parameter("relief",original.normal_texture)
			mat.set_shader_parameter("relief_strength",0. if skin_surface else .18)
			if "Skirt" in original.resource_name:
				mat.set_shader_parameter("garment",true)
				mat.set_shader_parameter("broom_top",preload("res://assets/broom-contact-top.png"))
				mat.set_shader_parameter("waist_drape",preload("res://assets/waist-drape.res"))
				mat.set_shader_parameter("floor_shape",preload("res://assets/support-v14.res"))
				mat.set_shader_parameter("skirt_layers",preload("res://assets/skirt-layers.res"))
				mat.set_shader_parameter("knee_silhouette",preload("res://assets/knee-silhouette.res"))
				seat_materials.append(mat)
			mat.set_shader_parameter("face_light",1.0 if "Complexion" in original.resource_name else 0.0)
			if "Portrait" in original.resource_name:
				face_material=mat
				mat.set_shader_parameter("face_light",1.);mat.set_shader_parameter("portrait",true)
				mat.set_shader_parameter("eyelids",preload("res://assets/lids-v14.res"))
				mat.set_shader_parameter("brow_paint",preload("res://assets/portrait-brows.png"))
				mat.set_shader_parameter("mouth_sheet",preload("res://assets/Marisa-mouth.png"))
				mat.set_shader_parameter("iris_paint",preload("res://assets/Marisa-iris.png"))
			ob.set_surface_override_material(index,mat)

func set_character_style(enabled:bool) -> void:
	set_style_index(1 if enabled else 0)

func set_style_index(index:int) -> void:
	style_index=clampi(index,0,STYLE_NAMES.size()-1)
	illustrated=style_index==1
	for mat in portrait_materials:
		mat.set_shader_parameter("illustrated",illustrated)
		mat.set_shader_parameter("colour_fusion",style_index==2)

func _physics_process(delta:float) -> void:
	if star_timer>=0.:advance_stars(delta)

func natural_blink(delta:float) -> Vector2:
	if blink_time<0.:
		next_blink-=delta
		if next_blink>0.:return Vector2.ZERO
		blink_time=0.
	blink_time+=delta
	var lids:=Vector2(smoothstep(.013,.100,blink_time)*(1.-smoothstep(.209,.346,blink_time)),
		smoothstep(0.,.083,blink_time)*(1.-smoothstep(.188,.333,blink_time)))
	if blink_time>=.348:
		blink_time=-1.
		if not double_blink and blink_rng.randf()<.19:
			double_blink=true;next_blink=.17
		else:
			double_blink=false;next_blink=blink_rng.randf_range(2.15,4.05)
	return lids

func update_portrait(dt:float,viewer:Vector3,clip:String,phase:float,bank:float,exertion:float,weather:Vector2,head_aim:Vector3,braking:=0.,drive:=0.,fall:=0.,flight_speed:=0.) -> void:
	portrait_aim=Vector3.ZERO
	if not face_material:return
	var yaw:=atan2(viewer.x,viewer.z)
	var pitch:=atan2(viewer.y,Vector2(viewer.x,viewer.z).length())
	var distance:=viewer.length()
	var attention:=0.
	if not eye_camera and viewer.z>0.:
		attention=(1.-smoothstep(4.2,5.7,distance))*(1.-smoothstep(deg_to_rad(43.),deg_to_rad(64.),absf(yaw)))
		attention*=1.-smoothstep(deg_to_rad(29.),deg_to_rad(53.),absf(pitch))
	var resting:=clip in ["Idle","Sit","FloorSit"]
	var contact:=attention if resting else 0.
	expression.advance(dt,contact)
	var aim:=attention*Vector2((yaw-head_aim.x)*.106,(-pitch+head_aim.y)*.072)
	aim.x-=clampf(bank,-.65,.65)*.030
	eye_gaze=expression.look(dt,aim,(1.-.14*attention)*(1.-exertion),gaze_rng)
	# Preserve the much smaller head and eyebrow movement while the irises lead.
	var glance:=expression.glance*.35
	var glance_weight:=smoothstep(0.,.027,expression.glance.length())
	# Radians in local yaw, elevation and roll. The skeleton delays this by 180 ms.
	if resting and not eye_camera:
		portrait_aim.x=clampf(yaw,-.314,.314)*contact+glance.x*2.2
		portrait_aim.y=clampf(pitch,-.175,.175)*contact-glance.y*2.7-.027*expression.nod
		portrait_aim.z=clampf(-.15*yaw,-.053,.053)*contact+.021*expression.warmth-glance.x*.92
	# Actual broom speed only. Rain, snow, facial expressions and a held
	# charge must leave the eyelids open between normal blinks.
	var target_squint:=(.28+.04*smoothstep(12.7,19.4,flight_speed))*smoothstep(9.,12.7,flight_speed)
	wind_squint=minf(target_squint,lerpf(wind_squint,target_squint,1.-exp(-7.*dt)))
	cheek_warmth=lerpf(cheek_warmth,.06+.08*maxf(attention,maxf(exertion,weather.y)),1.-exp(-2.6*dt))
	# Roll the dice once per close look or hat-tip, never once per frame.
	smile_wait=maxf(0.,smile_wait-dt)
	var hat_peak:=clip=="HatIdle" and last_hat_phase<.46 and phase>=.46
	last_hat_phase=phase if clip=="HatIdle" else -1.
	var close_idle:=clip=="Idle" and attention>.78 and distance<3.45
	if close_idle:close_watch+=dt
	else:
		close_watch=0.
		smile_opportunity=1.2
	var opportunity:=close_idle and close_watch>=smile_opportunity
	if opportunity:smile_opportunity+=gaze_rng.randf_range(7.,12.)
	if (hat_peak or opportunity) and smile_wait<=0. and smile_time<0. and blink_time<0. and wind_squint<.12 and not eye_camera:
		if gaze_rng.randf()<(.32 if hat_peak else .16):
			smile_time=0.
			smile_wait=gaze_rng.randf_range(15.,26.)
	var lids:=Vector2.ONE*wind_squint+(1.-wind_squint)*natural_blink(dt)
	# Close looks still animate the eyebrows and smile without a half-closed eye.
	var grin:=0.
	if smile_time>=0.:
		smile_time+=dt
		grin=smoothstep(0.,.09,smile_time)*(1.-smoothstep(.316,.46,smile_time))
		if smile_time>=.46:smile_time=-1.
	blink_level=lids.x
	var target_mouth:=Vector4(1.,0.,0.,0.)
	if braking>.24:target_mouth=Vector4(0.,0.,0.,1.)
	elif clip in ["Jump","Spiral","RideFast"] or exertion>.64:target_mouth=Vector4(0.,1.,0.,0.)
	elif resting:
		var smile:=.12*contact+.70*expression.warmth
		target_mouth=Vector4(1.-smile,smile,0.,0.)
	var brows:=Vector3(.16*contact+.36*expression.lift-.045*glance_weight,.11*expression.warmth,glance.x*19.+.12*expression.lift)
	var playful:=maxf(grin,.63*sin(PI*clampf((phase-.29)/.39,0.,1.)) if clip=="HatIdle" else 0.)
	brows.z=lerpf(brows.z,.45,playful)
	if playful>0.:target_mouth=target_mouth.lerp(Vector4(.30,.70,0.,0.),playful)
	brows=brows.lerp(Vector3(-.28,-.52,0.),drive)
	brows=brows.lerp(Vector3(.52,.18,0.),fall)
	if fall>.4:target_mouth=Vector4(.04,.16,.80,0.)
	brows=brows.lerp(Vector3(-.36,-.32,0.),smoothstep(.07,.75,braking))
	brow_pose=brow_pose.lerp(brows,1.-exp(-dt*13.))
	face_material.set_shader_parameter("brow_lift",brow_pose.x)
	face_material.set_shader_parameter("brow_tilt",brow_pose.y)
	face_material.set_shader_parameter("brow_asym",brow_pose.z)
	mouth_weights=mouth_weights.lerp(target_mouth,1.-exp(-dt*8.))
	face_material.set_shader_parameter("mouth_state",mouth_weights)
	face_material.set_shader_parameter("eye_gaze",eye_gaze)
	face_material.set_shader_parameter("blush",cheek_warmth)
	face_material.set_shader_parameter("blink",lids.x)
	face_material.set_shader_parameter("blink_other",lids.y)

func begin_star_burst(broom:Node3D,aim:Vector3,sign_side:float,duration:float) -> void:
	star_origin=broom;star_direction=aim;star_spin=sign_side
	acceleration_flash=1.
	magic.pressure_wave(aim,true,.06)
	loop_trace.begin()
	star_period=duration;star_emitting=true
	star_timer=0.;star_points.clear();star_drift.clear();star_age.clear()
	burst_sound.pitch_scale=.79
	burst_sound.play()

func break_sound_barrier(velocity:Vector3) -> void:
	boom_flash=1.
	magic.pressure_wave(velocity,true);magic.ghost_stars(velocity)
	resonance.volume_db=-11.2-(.7 if eye_camera else 0.)+linear_to_db(.5)
	resonance.play()

func release_pressure(velocity:Vector3) -> void:
	magic.release_swirl(velocity)

var highlands
const LEAF_OUTPUT:=.25
var leaf_contact:=AudioStreamPlayer.new()
var leaf_gain:=0.
var leaf_hold:=0.
var leaf_cursor:=0.

# One envelope follows successful emissions. A full pool or a bare road creates no new attacks.
func mix_leaf_contact(dt:float,births:int,rate:float) -> void:
	leaf_hold=.094 if births>0 else maxf(0.,leaf_hold-dt)
	var drive:=smoothstep(3.,25.,rate)
	var level:=lerpf(.21,.375,drive) if leaf_hold>0. else 0.
	leaf_gain=lerpf(leaf_gain,level,1.-exp(-dt*(38. if level>leaf_gain else 8.6)))
	if leaf_gain<.001:
		if leaf_contact.playing:leaf_contact.stop()
		return
	leaf_contact.volume_db=linear_to_db(leaf_gain*LEAF_OUTPUT)
	leaf_contact.pitch_scale=.91+.19*drive+.022*sin(timer*4.2)
	if not leaf_contact.playing and DisplayServer.get_name()!="headless":
		leaf_cursor=fmod(leaf_cursor+.729,RUSTLE.get_length())
		leaf_contact.play(leaf_cursor)

func sample_passby(dt:float,pos:Vector3,velocity:Vector3,power:float,garden,clearance:float,over_water:bool) -> void:
	pass_timer-=dt;pass_cooldown=maxf(0.,pass_cooldown-dt)
	if power>.15 and pass_timer<=0.:
		pass_timer=.07
		var obstacle:Vector3=garden.nearest_post(pos+Vector3.UP*.85)
		grove=obstacle.is_finite()
		blossoms=garden.near_blossoms(pos)
		var near_ground:=clearance<7.5 and not over_water
		if grove and pass_cooldown<=0. and velocity.length()>16.:
			var diff:=obstacle-(pos+Vector3.UP*.85)
			var along:=diff.dot(velocity.normalized())
			if diff.length_squared()<7.3 and along>-.7 and along<1.65:
				rush.global_position=obstacle;rush.volume_db=-17.+(-6.02 if eye_camera else 0.)
				rush.play();passes+=1;pass_cooldown=.48
		grove=grove or near_ground
	var band:int=highlands.band_at(pos) if highlands and velocity.length_squared()>9. else -1
	var flower_power:=maxf(power,gust_strength*.74) if band>=0 else power
	var game=ground_drift.actor.get_parent()
	var n:=-pos.z
	var path_x:float=-7.5+5.2*sin((n-69.)*.074)+2.6*sin((n-76.)*.157)+.122*(n-76.)
	var dirt:bool=(n>75. and n<159. and absf(pos.x-path_x)<1.35) or (n> -46. and n<13. and absf(pos.x)<3.35) or (n< -43. and absf(pos.x-game.road_x(n))<2.8)
	if highlands and n>150. and highlands.height_at(pos.x,n)<highlands.SEA+1.45:dirt=true
	var ground_kind:=-1 if over_water or clearance>5.3 else (2 if dirt else 0)
	ground_drift.update_contact(dt,pos,velocity,ground_kind,flower_power,clearance)
	var count_before:int=magic.petals.released
	magic.canopy.advance(dt,magic,pos,velocity,clearance,garden,over_water,game)
	magic.air_debris(dt,pos,velocity,flower_power,(band>0 if band>=0 else blossoms),boost_drive>.25 and (grove or band>=0) and not over_water and not dirt and (clearance<6.5 if band>=0 else clearance<7.5 or blossoms),physics_turn,band,clearance,game.lighting.coating)

	mix_leaf_contact(dt,magic.petals.released-count_before,velocity.length())

var physics_turn:=0.

func cancel_star_burst() -> void:
	star_emitting=false
	loop_trace.stop_sampling()
	if burst_sound.playing:burst_sound.stop()

func advance_stars(dt:float) -> void:
	var before:=star_timer;star_timer+=dt
	var flank:=star_direction.cross(Vector3.UP).normalized()
	var above:=flank.cross(star_direction).normalized()
	var phase:=clampf(star_timer/star_period,0.,1.)
	if burst_sound.playing:burst_sound.pitch_scale=.82-.17*sin(PI*phase)+.26*smoothstep(.64,1.,phase)
	var born:=mini(74,floori(74.*(.32*phase+.68*smoothstep(0.,1.,phase))))
	while star_emitting and star_points.size()<born and before<star_period:
		var i:=star_points.size()
		var ang:=star_spin*(TAU*(.24*phase+.76*smoothstep(0.,1.,phase))+(i%2)*PI+.15*sin(i*1.46))
		var radial:=flank*cos(ang)+above*sin(ang)
		var at:=star_origin.to_global(Vector3(0,.68,-1.12))+radial*(.16+.42*sin(i*1.71)*sin(i*1.71))
		star_points.append(at);star_drift.append(radial*(1.47+.74*sin(i*2.23))-star_direction*(.7+.46*cos(i)) + Vector3.UP*.48);star_age.append(0.)
	star_peak=maxi(star_peak,born)
	star_mesh.clear_surfaces()
	if star_timer>star_period+1.55:star_timer=-1.;return
	var cam:=get_viewport().get_camera_3d()
	if cam==null:return
	var side:=cam.global_basis.x;var up:=cam.global_basis.y
	var drawing:=false
	for i in star_points.size():
		star_age[i]+=dt
		var t:=star_age[i];var life:=1.28+.26*(.5+.5*cos(i*2.1))
		if t>=life:continue
		if not drawing:star_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES);drawing=true
		var center:=star_points[i]+star_drift[i]*t+Vector3.DOWN*t*t*.42
		var scale:=((.070+.066*(.5+.5*sin(i*17.1))) if i%4 else .235)*(1.-smoothstep(.38*life,life,t))
		var alpha:float=(1.-smoothstep(.48*life,life,t))*.92
		var palette:=[Color(1.,.61,.09),Color(1.,.85,.43),Color(.70,.49,1.),Color(.34,.81,1.)]
		var edge:Color=palette[i%4];edge.a=alpha
		var turns:=4 if i%5==3 else 5
		for j in 2*turns:
			var a:=float(j)*PI/turns+i*.91+t*(2.1 if i%2 else -2.5)
			var b:=a+PI/turns;var ra:=scale if j%2==0 else scale*.38;var rb:=scale*.38 if j%2==0 else scale
			star_mesh.surface_set_color(edge.lightened(.47));star_mesh.surface_add_vertex(center)
			star_mesh.surface_set_color(edge);star_mesh.surface_add_vertex(center+(side*cos(a)+up*sin(a))*ra)
			star_mesh.surface_set_color(edge);star_mesh.surface_add_vertex(center+(side*cos(b)+up*sin(b))*rb)
	if drawing:star_mesh.surface_end()

func transparent(color: Color) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color
	mat.vertex_color_use_as_albedo=true
	return mat

func setup(owner_body: Node3D) -> void:
	add_child(loop_trace)
	add_child(magic);magic.install(owner_body)
	add_child(ground_drift);ground_drift.install(owner_body)
	charge_intake.stream=preload("res://assets/charge-breath.wav");charge_intake.volume_db=-16.;add_child(charge_intake)
	var stellar:=MeshInstance3D.new();stellar.mesh=star_mesh;stellar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stellar.custom_aabb=AABB(Vector3(-140,-40,-140),Vector3(280,140,280))
	var sparkle:=ShaderMaterial.new();sparkle.shader=preload("res://dash_star.gdshader")
	stellar.material_override=sparkle;add_child(stellar)
	burst_sound.stream=preload("res://assets/star-swish.wav");burst_sound.volume_db=-8.5;add_child(burst_sound)
	add_child(movement_sound)
	rush.stream=preload("res://assets/broom-flyby.wav")
	rush.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	rush.unit_size=3.;rush.max_distance=17.;add_child(rush)
	resonance.stream=preload("res://assets/broom-pressure.wav");add_child(resonance)
	for index in 3:
		var player:=AudioStreamPlayer3D.new()
		var stream:AudioStreamWAV=[WIND,GUST,RUSTLE][index]
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
		player.stream=stream
		player.volume_db=-80
		player.unit_size=3.7
		player.max_distance=37.0
		owner_body.add_child(player)
		player.position.y=.85
		noise.append(player)
	leaf_contact.stream=RUSTLE
	leaf_contact.volume_db=-80.
	add_child(leaf_contact)
	for side in 2:
		var strand:=MeshInstance3D.new()
		strand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wing_material.shader=preload("res://slip_ribbon.gdshader")
		wing_material.set_shader_parameter("swept",true)
		strand.material_override=wing_material
		strand.mesh=ImmediateMesh.new()
		add_child(strand)
		ribbons.append(strand)
	carried=CPUParticles3D.new()
	carried.amount=55
	carried.lifetime=.61
	carried.local_coords=false
	carried.direction=Vector3(0,.47,1)
	carried.spread=34
	carried.gravity=Vector3(0,-1.2,0)
	carried.initial_velocity_min=2.9
	carried.initial_velocity_max=6.4
	carried.angular_velocity_min=-260
	carried.angular_velocity_max=260
	carried.scale_amount_min=.62
	carried.scale_amount_max=.90
	carried.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	carried.emission_sphere_radius=.79
	var leaf:=QuadMesh.new()
	leaf.size=Vector2(.036,.089)
	leaf.material=transparent(Color(.51,.54,.26,.86))
	carried.mesh=leaf
	carried.emitting=false
	add_child(carried)
	pollen=CPUParticles3D.new()
	pollen.amount=62
	pollen.lifetime=.53
	pollen.local_coords=false
	pollen.gravity=Vector3.ZERO
	pollen.spread=19
	pollen.initial_velocity_min=1.0
	pollen.initial_velocity_max=2.45
	pollen.color=Color(.95,.91,.72,.59)
	pollen.scale_amount_min=.39
	pollen.scale_amount_max=1.25
	pollen.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	pollen.emission_sphere_radius=.13
	var spark:=SphereMesh.new()
	spark.radius=.010
	spark.height=.020
	spark.radial_segments=4
	spark.rings=2
	spark.material=transparent(Color(.99,.83,.43,.9))
	pollen.mesh=spark
	pollen.emitting=false
	add_child(pollen)
	for index in 4:wakes.append(Vector4(0,-1000,0,0))

var flight_ground_weight:=0.

func update(dt: float, base: Vector3, heading: Vector3, velocity: Vector3, clearance: float, mounted: bool, roll: float, over_water:=false) -> void:
	timer+=dt
	flight_ground_weight=1.-smoothstep(1.55,7.2,clearance) if mounted else 0.
	physics_turn=roll
	boom_flash=maxf(0.,boom_flash-dt*2.35)
	var rate:=velocity.length()
	boost_drive=1. if boosting or pressure>.0 else smoothstep(6.8,12.2,rate)
	var breeze:=.08+.06*smoothstep(0.,6.5,rate)
	var target:=lerpf(breeze,clampf(.42+rate/16.,0.,1.25),boost_drive) if mounted else 0.
	swells=lerpf(swells,target,1.-exp(-dt*8.6))
	if mounted and not boosting and rate<7.2:swells=minf(swells,.16)
	var ground_strength:=(1.-smoothstep(.75,4.2,clearance))*swells
	gust_strength=lerpf(gust_strength,ground_strength,1.-exp(-dt*13.))
	if mounted and not boosting and rate<7.2:gust_strength=minf(gust_strength,.16)
	if gust_strength>.16:breeze_frames+=1
	active_peak=maxf(active_peak,gust_strength)
	var center:=base+Vector3.UP*.58-heading*.48
	for index in range(3,0,-1):
		wakes[index]=wakes[index].lerp(wakes[index-1],1.-exp(-dt*(7.5-index*.65)))
	wakes[0]=Vector4(center.x,center.y,center.z,swells)
	for mat in materials:
		mat.set_shader_parameter("wind_pressure",pressure)
		for index in 4: mat.set_shader_parameter("wake_"+str(index),wakes[index])
		mat.set_shader_parameter("flight_direction",heading)
	var boost:=smoothstep(5.3,12.0,rate)
	var levels:=[swells*(.44+.05*pressure),boost*swells*(.49+.055*pressure+.18*dive_wind),gust_strength*lerpf(.10,.42,boost_drive)]
	levels[2]*=1.-minf(.8,leaf_gain*2.)
	levels[0]+=drop_wind*.13
	levels[1]+=drop_wind*.24
	var cockpit_gain:=lerpf(1.,.5,boost) if eye_camera and mounted else 1.
	burst_sound.volume_db=-8.5+linear_to_db(.5 if eye_camera else 1.)
	for index in 3:
		# Both broom layers are recorded close to the listener in first person.
		var flight_gain:=.5 if eye_camera and mounted and index<2 else 1.
		# Keep emission thresholds, ducking and broom layers intact.
		if index==2:flight_gain=LEAF_OUTPUT
		var desired:=linear_to_db(maxf(.0001,levels[index]*cockpit_gain*flight_gain))
		noise[index].volume_db=lerpf(noise[index].volume_db,desired-6.0,1-exp(-dt*(8. if mounted else 12.)))
		noise[index].pitch_scale=lerpf(noise[index].pitch_scale,.77+.36*boost+.095*absf(roll)+.11*dive_wind,1.-exp(-dt*5.5))
		if levels[index]>.006 and not noise[index].playing and DisplayServer.get_name()!="headless":noise[index].play()
		if levels[index]<.001 and noise[index].volume_db< -60. and noise[index].playing:noise[index].stop()
		if index==0:sound_peak=maxf(sound_peak,noise[index].volume_db)
	var cross:=heading.cross(Vector3.UP).normalized()
	for side in 2:
		var sign_side:float=-1. if side==0 else 1.
		var trail:Array=points[side]
		if mounted and rate>3.1:
			var origin:=base+Vector3.UP*(.57+sign_side*roll*.16)-heading*1.26+cross*sign_side*.17
			trail.push_front(origin)
		elif not trail.is_empty():trail.pop_back()
		if trail.size()>32:trail.pop_back()
		var mesh:=ribbons[side].mesh as ImmediateMesh
		mesh.clear_surfaces()
		if trail.size()<3:continue
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in (trail.size()-1)*2+1:
			var index:=mini(j/2,trail.size()-2)
			var u:=float(j-index*2)*.5
			var age:=float(j)/(2.*(trail.size()-1))
			var ribbon_center:Vector3=Vector3(trail[index]).cubic_interpolate(trail[index+1],trail[maxi(0,index-1)],trail[mini(trail.size()-1,index+2)],u)
			var pt:Vector3=ribbon_center+cross*(sign_side*(.036+.35*age)+.093*age*sin(timer*14.0-age*8.0))+Vector3.UP*(.12*age+.082*sin(timer*10.-age*12.)*age)
			var width:=(.009+.068*boost)*(.15+sin(PI*age)*.85)
			var color:=Color(side,1.,1.,(1.-age)*swells*(.59+.37*boost))
			mesh.surface_set_uv(Vector2(age,0.));mesh.surface_set_color(color);mesh.surface_add_vertex(pt+Vector3.UP*width)
			mesh.surface_set_uv(Vector2(age,1.));mesh.surface_set_color(color);mesh.surface_add_vertex(pt-Vector3.UP*width)
		mesh.surface_end()
	carried.global_position=base-Vector3.UP*minf(clearance,.85)-heading*.61
	carried.direction=(-heading+Vector3.UP*.71).normalized()
	carried.emitting=mounted and not over_water and boost_drive>.25 and rate>8. and clearance<3.8 and gust_strength>.33
	pollen.global_position=base+Vector3.UP*.56-heading*1.17
	pollen.direction=-heading
	pollen.emitting=mounted and rate>3.2 and rate<5.4

func bind_broom(broom:Node3D,view:Camera3D) -> void:
	camera=view
	meadow_shutter.setup(view)
	magic.brush=broom
	var meshes:=broom.find_children("*","MeshInstance3D",true,false)
	if broom is MeshInstance3D:meshes.append(broom)
	for ob in meshes:
		for i in ob.mesh.get_surface_count():
			var original=ob.mesh.surface_get_material(i) as BaseMaterial3D
			if not original:continue
			if not original.resource_name.begins_with("reed_"):
				var finish:=original.duplicate() as BaseMaterial3D
				finish.emission_enabled=true
				finish.emission=Color(1.,.67,.28)
				finish.emission_energy_multiplier=0.
				finish.set_meta("tip_star","star" in original.resource_name.to_lower() or "brass" in original.resource_name.to_lower())
				ob.set_surface_override_material(i,finish);fittings.append(finish)
				continue
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://reeds.gdshader")
			mat.set_shader_parameter("bark",original.albedo_texture)
			mat.set_shader_parameter("grain",original.normal_texture)
			ob.set_surface_override_material(i,mat)
			reed_materials.append(mat)
	magic.setup_air(broom)
	speed_layer.layer=2
	add_child(speed_layer)
	speed_layer.add_child(speed_screen)
	speed_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	speed_screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	speed_mat.shader=preload("res://flight_blur.gdshader")
	speed_screen.material=speed_mat
	speed_screen.hide()
	stream_mat=transparent(Color.WHITE)
	speed_pass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	speed_pass.material_override=stream_mat
	speed_pass.mesh=ImmediateMesh.new()
	add_child(speed_pass)

func flight_view(dt:float,mounted:bool,velocity:Vector3,broom:Node3D,bank:float,seated_contact:=true,dive_blur:=0.) -> void:
	meadow_shutter.follow(dt,mounted,velocity,broom,camera,highlands)
	var rate:=velocity.length()
	var boost:=smoothstep(5.4,12.5,rate) if mounted else 0.
	shutter=lerpf(shutter,boost,1.-exp(-dt*(7.5 if mounted else 11.)))
	dive_wind=lerpf(dive_wind,dive_blur*smoothstep(10.,27.,rate),1.-exp(-dt*8.))
	var rising:=maxf(0.,boost-previous_boost)/maxf(.001,dt)
	acceleration_flash=maxf(acceleration_flash*exp(-dt*4.1),clampf(rising*.48,0.,1.))
	previous_boost=boost
	wind_distance+=rate*dt
	wing_material.set_shader_parameter("travel_m",wind_distance)
	wing_material.set_shader_parameter("power",.56*(1.-smoothstep(.10,.72,pressure)))
	magic.swept_trail(dt,mounted,broom,pressure,wind_distance)
	magic.airflow_lens.visible=mounted and shutter>.06
	if magic.airflow_lens.visible:
		magic.air_glass.set_shader_parameter("power",clampf(shutter*.42+pressure*.75+dash_flash*.16,0.,1.))
		magic.air_glass.set_shader_parameter("travel_m",wind_distance)
	magic.tick(dt)
	var glow:float=(1.-smoothstep(.025,.27,magic.gleam_age))*float(mounted)
	for fitting in fittings:
		fitting.emission_energy_multiplier=glow*1.55+(.14*acceleration_flash+.042*shutter*(.6+.4*sin(timer*12.))) if fitting.get_meta("tip_star",false) else glow*.65
	wind_clock+=dt*(.7+rate*.34)
	cloth_clock=fmod(cloth_clock+dt*(1.+.87*pressure),TAU*128.)
	peak_blur=maxf(peak_blur,shutter)
	for mat in reed_materials:
		mat.set_shader_parameter("gust",.22*swells+.76*shutter)
		mat.set_shader_parameter("bank",bank)
		mat.set_shader_parameter("pulse",acceleration_flash)
		mat.set_shader_parameter("summon",glow)
	for mat in seat_materials:
		mat.set_shader_parameter("seat_active",mounted and seated_contact)
		mat.set_shader_parameter("flight_pull",shutter*(1.+.87*pressure))
		mat.set_shader_parameter("cloth_time",cloth_clock)
		mat.set_shader_parameter("tail_bank",bank)
		if mounted:
			mat.set_shader_parameter("world_to_broom",broom.global_transform.affine_inverse())
			mat.set_shader_parameter("broom_to_world",broom.global_transform)
	var camera_forward:Vector3=-camera.global_basis.z
	var facing:=velocity.normalized()
	var view_v:=camera.global_basis.inverse()*facing
	var resolution:=camera.get_viewport().get_visible_rect().size
	var mid:=Vector2(.5,.5)
	if mounted and not camera.is_position_behind(broom.global_position+Vector3.UP):
		mid=camera.unproject_position(broom.global_position+Vector3.UP)/resolution
	var turn:=Vector2((camera_forward-previous_forward).dot(camera.global_basis.x),-(camera_forward-previous_forward).dot(camera.global_basis.y))*minf(60.,1./maxf(.001,dt))
	previous_forward=camera_forward
	speed_screen.visible=shutter>.009 or boom_flash>.005 or charge_glow>.005
	if speed_screen.visible:
		speed_mat.set_shader_parameter("cockpit",float(eye_camera))
		speed_mat.set_shader_parameter("dive_blur",maxf(dive_blur,pressure)*smoothstep(9.,20.,rate))
		speed_mat.set_shader_parameter("turn_blur",clampf(bank,-1.,1.))
		speed_mat.set_shader_parameter("shutter",.28*shutter+dash_flash*.26+acceleration_flash*.14+pressure*.26+boom_flash*.28)
		speed_mat.set_shader_parameter("overdrive",pressure)
		speed_mat.set_shader_parameter("boom_chroma",boom_flash)
		speed_mat.set_shader_parameter("charge_glow",charge_glow)
		speed_mat.set_shader_parameter("u_time",timer)
		speed_mat.set_shader_parameter("spin_shutter",dash_flash)
		speed_mat.set_shader_parameter("downward_view",smoothstep(.26,.94,-camera_forward.y) if eye_camera else 0.)
		speed_mat.set_shader_parameter("near_ground",flight_ground_weight)
		speed_mat.set_shader_parameter("speed_ratio",smoothstep(5.2,12.7,rate))
		speed_mat.set_shader_parameter("focus",mid)
		var tail:=broom.to_global(Vector3(.01,.56,-1.50))
		var nose:=broom.to_global(Vector3(0.,.70,1.08))
		speed_mat.set_shader_parameter("tip_uv",camera.unproject_position(tail)/resolution if not camera.is_position_behind(tail) else mid)
		speed_mat.set_shader_parameter("nose_uv",camera.unproject_position(nose)/resolution if not camera.is_position_behind(nose) else mid)
		speed_mat.set_shader_parameter("travel",mid+Vector2(view_v.x,-view_v.y)*.32)
		speed_mat.set_shader_parameter("forward_motion",-view_v.z)
		speed_mat.set_shader_parameter("pan",(Vector2(-view_v.x,view_v.y)*.040+turn*.016).limit_length(.058))
	var mesh:=speed_pass.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if not mounted:
		if drop_wind>.08:draw_falling_air(mesh,camera,drop_wind)
		return
	if shutter<.10 or facing.length_squared()<.5:return
	var side:=facing.cross(Vector3.UP).normalized()
	if side.length_squared()<.001:side=camera.global_basis.x
	var above:=side.cross(facing).normalized()
	var count:=6+int(shutter*2.)+int(boom_flash*6.)
	peak_streams=maxi(peak_streams,count)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var spin:=i*2.39996+.17*sin(wind_clock*.69+i)+bank*.71
		var age:=fposmod(wind_clock*(.31+.027*(i%7))+i*.381966,1.)
		var radial:=(side*cos(spin)+above*sin(spin))
		var offset:=radial*(2.20+(i%5)*.41+age*.31)
		var ahead:=4.3-age*9.
		var front_weight:=smoothstep(.10,2.55,ahead)
		var at:=broom.global_position+Vector3.UP*.99+offset+facing*ahead
		var tail:=at-facing*(.16+shutter*(.23+.055*(i%6)))*(1.-.075*front_weight)+radial*.047
		var edge:=(at-camera.global_position).normalized().cross(facing).normalized()*(.005+.0022*(i%3))
		var center:=at.lerp(tail,.35)
		var screen_at:=camera.unproject_position(at)/resolution
		var rim:=smoothstep(.71,.92,2.*maxf(absf(screen_at.x-.5),absf(screen_at.y-.5)))
		# Reject grazing / near-plane triangles before perspective magnifies them into a white column.
		var near_clear:=smoothstep(1.25,2.25,minf(-camera.to_local(at).z,-camera.to_local(tail).z))
		var projected:=(camera.unproject_position(at)-camera.unproject_position(tail)).length()/resolution.y
		var alpha:=near_clear*(1.-smoothstep(.10,.22,projected))*rim*.16*shutter*pow(sin(PI*age),3.4)*(1.-.47*front_weight)
		for v in [at,center+edge,center-edge,center-edge,center+edge,tail]:
			mesh.surface_set_color(Color(.91,1.03,1.12,alpha*(.13 if v==at or v==tail else 1.)))
			mesh.surface_add_vertex(v)
	mesh.surface_end()

func draw_falling_air(mesh:ImmediateMesh,camera:Camera3D,strength:float) -> void:
	var origin:Vector3=camera.global_position-camera.global_basis.z*3.2
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var phase:=fposmod(timer*(1.38+.09*(i%4))+i*.618,1.)
		var lateral:=(1. if i%2 else -1.)*(1.35+.22*(i%5))
		var p:=origin+camera.global_basis.x*lateral+Vector3.UP*(phase*3.7-1.95)
		var edge:=camera.global_basis.x*.004
		var tip:=p+Vector3.UP*(.13+.22*strength)
		for v in [p-edge,p+edge,tip]:
			mesh.surface_set_color(Color(.76,.84,.87,.17*strength*sin(PI*phase) if v!=tip else 0.))
			mesh.surface_add_vertex(v)
	mesh.surface_end()

func _exit_tree() -> void:
	for player in [movement_sound,burst_sound]:
		if is_instance_valid(player):player.stop()
	for player in noise:
		if is_instance_valid(player):player.stop()
