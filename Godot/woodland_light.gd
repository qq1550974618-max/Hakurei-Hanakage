extends Node3D

const TITLES=["中午","林间晨雾","夜晚"]
# Keep the Z and W channels used for dawn and night by weather, fauna and shaders.
const MIX_CHANNEL=[0,2,3]
static func legacy_time(id:int)->int:
	return [0,0,1,2][clampi(id,0,3)]
const PRESET_IDS=[0,1,2]
const WEATHER=["晴朗","雨","雪"]
const WEATHER_ORDER=[0,1,2]
const SKY=preload("res://woodland_sky.gdshader")
const START_ELEVATIONS:=[56.,21.,30.]
const FIXED_AZIMUTHS:=[360.,329.,360.]
const SUN_TINT=[Color("#ffe9cc"),Color("#fff7e8"),Color("#ffdfa9"),Color("#bad2ec")]
const SKY_TOP=[Color("#166dcc"),Color("#005fd6"),Color("#7992b4"),Color("#0b142b")]
const SKY_EDGE=[Color("#b4defa"),Color("#82c8f7"),Color("#dcd3cc"),Color("#334355")]
const CLOUD=[Color("#fff8ee"),Color("#ffffff"),Color("#fff4e1"),Color("#374056")]
const FILL=[Color("#84b9f5"),Color("#8eb9ec"),Color("#abc6df"),Color("#8799b5")]
const FOG=[Color("#a6cbf1"),Color("#a4c7e3"),Color("#d0d5cf"),Color("#3e5168")]
const SUN_POWER=Vector4(2.43,2.29,2.33,.34)
const AMBIENT=Vector4(.532,.42,.38,.30)
const AIR=Vector4(.00256,.00068,.0045,.0025)
const WEATHER_DURATION=9.0
const TIME_DURATION=4.8
var bounce_lamps:Array[OmniLight3D]=[]
var preset:=0
var weather:=0
var mist_mix:=0.70
var progress:=1.
var weather_progress:=1.
var time_mix:=Vector4(1.,0.,0.,0.)
var time_start:=time_mix
var precipitation:=Vector2.ZERO
var weather_start:=Vector2.ZERO
var wetness:=0.
var coating:=0.
var env:Environment
var sun:DirectionalLight3D
var sky_material:=ShaderMaterial.new()
var lanterns:Array[OmniLight3D]=[]
var sky_clock:=0.
var miniature:=false
var cloud_position:=Vector2.ZERO
var cloud_update:=0.
var observer:Node3D
var stair_shelter:=0.
var cinema:=true
var last_volume_update:=-1000
var last_volume_dir:=Vector3.ZERO
var last_volume_state:=Vector4(-1.,-1.,-1.,-1.)
var bamboo_shafts:Array[FogVolume]=[]
var fog_phase:=.62
var fog_energy:=0.
var fog_density:=0.
var extinction_per_m:=.00386
var forest_relief:=-1.
var court_veil:=-1.
var view_origin:=Vector3.INF
var follow_depth:=0.
var last_follow_depth:=-1.
var stair_weight:=-1.
var occlusion_weather:=0.
var boom_air:FogVolume
var boom_medium:FogMaterial
var chase_splits:=false
var previous_glare_weight:=-1.
var extras=preload("res://cinema_garden.gd").new()

var clear_lut:ImageTexture3D
var weather_lut:ImageTexture3D
var night_lut:ImageTexture3D
var grade_index:=-1
var grade_bakes:=0
var grade_binds:=0
var lut_enabled:=false
const TABLE_SIDE:=17


static func film_sample(rgb:Vector3,mode:int)->Vector3:
	var l:=rgb.dot(Vector3(.2126,.7152,.0722))
	var foot:=1.-smoothstep(0.,.28,l)
	var grain:=l*(1.-l)*(l-.5)
	if mode==1:
		return rgb+Vector3(.0047,.005,.0055)*foot+Vector3.ONE*(grain*.023)
	if mode==2:
		var tint:=smoothstep(.0,.12,l)*(1.-smoothstep(.15,.45,l))
		return rgb+Vector3(.004,.0045,.006)*foot+Vector3(-.002,0.,.004)*tint
	var shade:=smoothstep(.0,.11,l)*foot
	var pearl:=smoothstep(.70,.915,l)*(1.-smoothstep(.96,1.,l))
	# Mask amber earth and bright chartreuse, leaving pinks and faces intact.
	var olive:=smoothstep(.025,.155,minf(rgb.y-rgb.z,rgb.x-rgb.z))*(1.-smoothstep(.015,.11,rgb.x-rgb.y))
	var leaf:=smoothstep(.075,.29,rgb.y-maxf(rgb.x,rgb.z))
	var skin:=smoothstep(.015,.12,rgb.x-rgb.y)*smoothstep(-.04,.045,rgb.y-rgb.z)
	var c:=rgb.lerp(Vector3.ONE*l,(olive*.095+leaf*.078)*(1.-skin))
	c+=Vector3.ONE*(.008*foot+.134*grain)
	c+=Vector3(-.012,.001,.018)*shade*(1.-.72*skin)
	c+=Vector3(.015,.006,-.013)*pearl*(1.-.76*skin)
	return c.clamp(Vector3.ZERO,Vector3.ONE)

func bake_grade(mode:int)->ImageTexture3D:
	var slices:Array[Image]=[]
	for z in TABLE_SIDE:
		var plane:=Image.create(TABLE_SIDE,TABLE_SIDE,false,Image.FORMAT_RGBH)
		for y in TABLE_SIDE:
			for x in TABLE_SIDE:
				var v:=film_sample(Vector3(x,y,z)/float(TABLE_SIDE-1),mode)
				plane.set_pixel(x,y,Color(v.x,v.y,v.z))
		slices.append(plane)
	var table:=ImageTexture3D.new()
	var err:=table.create(Image.FORMAT_RGBH,TABLE_SIDE,TABLE_SIDE,TABLE_SIDE,false,slices)
	if err!=OK:push_error("Sky grade could not be created: "+error_string(err))
	grade_bakes+=1
	return table
func choose_grade(rain_snow:float,moon:float)->void:
	# Hysteresis keeps a short reversed weather transition on the same table.
	var mode:=2 if moon>(.44 if grade_index==2 else .54) else (1 if rain_snow>(.24 if grade_index==1 else .32) else 0)
	if not lut_enabled:mode=-1
	if mode==grade_index:return
	grade_index=mode
	env.adjustment_color_correction=[clear_lut,weather_lut,night_lut][mode] if lut_enabled else null
	grade_binds+=1

# Three independent dials. Keep a user's last custom angle when trying a preset.
var elevations:=PackedFloat32Array(START_ELEVATIONS)
var prior_ray:=Vector3.UP
var sun_elev:float:
	get:return elevations[preset]
var garden_sun_direction:=Vector3.UP

func dial_direction()->Vector3:
	var el:=deg_to_rad(sun_elev)
	var az:=deg_to_rad(fposmod(FIXED_AZIMUTHS[preset],360.))
	return Vector3(cos(el)*sin(az),sin(el),-cos(el)*cos(az)).normalized()

func set_elevation(value:float) -> void:
	elevations[preset]=clampf(value,10.,85.)
	if progress<1.:prior_ray=dial_direction()
	apply_light()

func in_weather(palette:Array,original:Color,wet:float)->Color:
	var c:=mixed(palette)+(original-Color(palette[0]))*(wet*time_mix.x)
	c.a=1.
	return c

func set_cinema(enabled:bool) -> void:
	cinema=enabled
	extras.set_quality(enabled)
	RenderingServer.global_shader_parameter_set("cinema_strength",float(enabled))
	apply_light()
	update_court_shadows()

func setup(environment:Environment,light:DirectionalLight3D) -> void:
	env=environment;sun=light
	# Subtract only part of the extra path through the near air.
	boom_air=FogVolume.new()
	boom_medium=FogMaterial.new()
	boom_air.name="Lens air clearance"
	boom_air.shape=RenderingServer.FOG_VOLUME_SHAPE_BOX
	boom_air.visible=false
	boom_medium.edge_fade=.25
	boom_air.material=boom_medium
	add_child(boom_air)
	var sky:=Sky.new()
	sky_material.shader=SKY
	sky_material.set_shader_parameter("hk_cells",preload("res://assets/hanakage/ceiling.res"))
	sky_material.set_shader_parameter("cumulus",preload("res://assets/cumulus-volume.res"))
	sky.sky_material=sky_material
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	env.sky=sky
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.adjustment_enabled=true
	clear_lut=bake_grade(0);weather_lut=bake_grade(1);night_lut=bake_grade(2)
	env.adjustment_contrast=1.08
	env.volumetric_fog_enabled=true
	env.volumetric_fog_length=103.
	env.volumetric_fog_detail_spread=2.
	env.volumetric_fog_anisotropy=.62
	env.volumetric_fog_ambient_inject=.31
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=15.
	env.fog_depth_end=206.
	env.fog_depth_curve=1.23
	env.fog_height=-11.1
	env.fog_height_density=.039
	env.fog_aerial_perspective=.81
	env.volumetric_fog_temporal_reprojection_enabled=true
	env.volumetric_fog_sky_affect=.13
	env.fog_sky_affect=.12
	env.glow_enabled=true;env.glow_normalized=true
	env.glow_intensity=.60
	env.glow_bloom=.14
	env.glow_hdr_threshold=1.01
	env.ssao_enabled=true
	env.ssao_sharpness=.90
	env.ssao_power=1.45
	for i in 7:env.set_glow_level(i,[.05,.19,.42,.74,.86,.55,.24][i])
	env.ssil_enabled=true;env.ssil_radius=3.2;env.ssil_intensity=.78
	# River reflections use a separate planar pass.
	env.ssr_enabled=false
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_contact_shadows_allow=true
	sun.shadow_contact_shadows_blur=1.2
	sun.directional_shadow_max_distance=185.
	sun.directional_shadow_split_1=12./185.
	sun.directional_shadow_split_2=35./185.
	sun.directional_shadow_split_3=.45
	sun.directional_shadow_blend_splits=true
	sun.shadow_bias=.055;sun.shadow_normal_bias=1.06;sun.light_angular_distance=.60
	for point in [Vector3(-2.8,1.76,-12.4),Vector3(3.3,2.4,-17.7)]:
		var lamp:=OmniLight3D.new();lamp.position=point
		lamp.light_color=Color("#ffc890") if bounce_lamps.is_empty() else Color("#a8bbcb")
		lamp.omni_range=6.9;lamp.omni_attenuation=1.75;lamp.light_specular=.18
		add_child(lamp);bounce_lamps.append(lamp)
	for point in [Vector3(14.,6.,-42.),Vector3(-9.,9.6,-59.)]:
		var mist:=FogVolume.new();mist.shape=RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		mist.size=Vector3(21.,7.,25.);mist.position=point
		var haze:=FogMaterial.new();haze.density=.021;haze.height_falloff=.19;haze.edge_fade=.80
		haze.albedo=Color("#e4ddc8");mist.material=haze;add_child(mist)
	for point in [Vector3(1.,-4.9,57.),Vector3(-2.5,-5.5,65.5)]:
		var shaft:=FogVolume.new()
		shaft.name="Bamboo sunshaft"
		shaft.shape=RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		shaft.size=Vector3(4.9,16.2,8.6);shaft.position=point
		var haze:=FogMaterial.new();haze.density=.043;haze.edge_fade=.86
		haze.albedo=Color("#e8e4bd")
		shaft.material=haze;add_child(shaft);bamboo_shafts.append(shaft)
	add_child(extras);extras.build();extras.set_quality(false)
	apply_light()

func install_lanterns(layout:Dictionary) -> void:
	for p:Array in layout.luminaries:
		var role:String=p[3]
		var hero:bool=role=="bay" or (role=="room" and absf(p[0])<.1) or (role=="eave" and float(p[2])>-12.5)
		add_lantern(Vector3(p[0],p[1],p[2]),3.15 if role=="room" else (4.15 if role=="eave" else 4.68),hero)
	apply_light()

func add_lantern(at:Vector3,radius:float,hero:bool) -> void:
	var lamp:=OmniLight3D.new();lamp.position=at
	lamp.light_color=Color("#ffc17f");lamp.omni_range=radius;lamp.omni_attenuation=1.62
	lamp.light_specular=.27;lamp.light_volumetric_fog_energy=.25
	# Keep warm shrine lanterns lit from far down the stairs, bamboo road & aerial flight (no abrupt blackout at 24-33 m!).
	lamp.distance_fade_enabled=true;lamp.distance_fade_begin=125.;lamp.distance_fade_length=45.
	lamp.shadow_enabled=hero
	if hero:
		lamp.omni_shadow_mode=OmniLight3D.SHADOW_DUAL_PARABOLOID
		lamp.shadow_blur=2.
		lamp.shadow_bias=.042
		lamp.distance_fade_shadow=28.
		lamp.light_size=.040
		lamp.add_to_group("hero_lantern")
	add_child(lamp);lanterns.append(lamp)

func next_preset() -> void:set_preset(PRESET_IDS[(PRESET_IDS.find(preset)+1)%PRESET_IDS.size()],false)
func next_weather() -> void:set_weather(WEATHER_ORDER[(WEATHER_ORDER.find(weather)+1)%WEATHER_ORDER.size()])

func player_point() -> Vector3:
	return observer.global_position if is_instance_valid(observer) and observer.is_inside_tree() else Vector3.ZERO

func zone_mist_mix() -> float:
	return lerpf(.70,1.,smoothstep(18.,25.,-player_point().z))

func update_area() -> void:
	var p:=player_point()
	var guard:=(1.-smoothstep(8.,22.,absf(p.x)))*smoothstep(1.,11.,p.z)*(1.-smoothstep(43.,54.,p.z))
	if absf(guard-stair_shelter)>.002:
		stair_shelter=guard
		if miniature or precipitation.x>.0 or time_mix.w>.0:
			apply_light()

func preset_mix(index:int) -> Vector4:
	if index==1:
		var m:=clampf(mist_mix,0.,1.)
		return Vector4(1.-m,0.,m,0.)
	# Noon (0) and Night (2) are ALWAYS pure presets, completely unaffected by morning mist!
	var target:=Vector4.ZERO
	target[MIX_CHANNEL[index if index in PRESET_IDS else PRESET_IDS[0]]]=1.
	return target

func set_preset(index:int,instant:=false) -> void:
	prior_ray=garden_sun_direction
	time_start=time_mix;preset=index if index in PRESET_IDS else PRESET_IDS[0];progress=1. if instant else 0.
	if preset==1:mist_mix=zone_mist_mix()
	if instant:
		time_mix=preset_mix(preset);last_volume_update=-1000;apply_light()

func set_mist_mix(value:float,live:=true) -> void:
	mist_mix=clampf(value,0.,1.)
	if live and preset==1:
		progress=1.;time_mix=preset_mix(1);time_start=time_mix
		last_volume_update=-1000;apply_light()

func set_weather(index:int) -> void:
	if index not in WEATHER_ORDER:index=0
	if index==weather:return
	weather_start=precipitation;weather=index;weather_progress=0.

func mixed(palette:Array) -> Color:
	var col:=Color(0,0,0,0)
	for i in 4:col+=Color(palette[i])*time_mix[i]
	col.a=1.;return col


var hk_clear:=false
var hk_shafts:=false
var hk_bloom:=false
var hk_coast:=false
var sea_fog:=0.
func set_art_direction(clear:bool,shafts:bool,bloom:bool,coast:bool):
	hk_clear=clear
	hk_shafts=shafts
	hk_bloom=bloom
	hk_coast=coast
	last_volume_state=Vector4(-1.,-1.,-1.,-1.)
	apply_light()
	update_court_shadows()

func apply_light() -> void:
	var rain:=precipitation.x;var snow:=precipitation.y
	var cloud:=clampf(rain+.85*snow,0.,1.)
	var night:=time_mix.w
	var weather_guard:=smoothstep(0.,.84,cloud)
	var noon_sky:=time_mix.x*(1.-weather_guard)
	choose_grade(rain+snow,night)
	# Balance the daylight shoulder independently of the contribution from warm night lamps.
	var dawn:=time_mix.z
	RenderingServer.global_shader_parameter_set("nte_noon_mix",time_mix.x*(1.-cloud))
	# Restored crisp V23C rain contrast so wet granite & ripples keep deep rich texture (no V23D/E milky blowout!).
	env.tonemap_exposure=1.0-.040*snow-.016*dawn+.012*night
	env.glow_hdr_threshold=1.025-.066*dawn+.14*snow-.024*night
	env.glow_intensity=.605+.033*dawn-.066*snow-.064*night
	env.glow_bloom=.124+.018*dawn-.042*snow-.022*night
	# Use the active clock slot, not the red component of time_mix.
	# In particular, a misty morning includes 30% noon colour but no noon angle.
	var warm_amount:=1.-stair_shelter*.83
	var dir:=dial_direction()
	if progress<1.:dir=prior_ray.slerp(dir,smoothstep(0.,1.,progress))
	dir=dir.normalized()
	garden_sun_direction=dir
	RenderingServer.global_shader_parameter_set("garden_sun",garden_sun_direction)
	sun.look_at_from_position(dir*40.,Vector3.ZERO,Vector3.UP)
	var clear_sun:float=(1.-night)*pow(1.-cloud,3.)
	var volume_state:=Vector4(clear_sun,dawn,night,float(cinema))
	var now:=Time.get_ticks_msec()
	var refresh_volume:=(volume_state!=last_volume_state or not dir.is_equal_approx(last_volume_dir)) and (progress>=1. or now-last_volume_update>=480)
	if refresh_volume:
		last_volume_update=now
		last_volume_state=volume_state
		last_volume_dir=dir
		for shaft in bamboo_shafts:
			shaft.visible=clear_sun>.035
			shaft.basis=Basis(Quaternion(Vector3.UP,dir))
			(shaft.material as FogMaterial).density=clear_sun*(.034+.016*dawn+(.042 if cinema else 0.))
	# Grazing sun exposed the PCSS sampling pattern on shallow stone treads.
	var daylight:=smoothstep(0.,.92,time_mix.x+time_mix.z)
	sun.light_angular_distance=.16*night*(1.-cloud)
	sun.shadow_blur=lerpf(.87,1.01,daylight)+.08*rain
	sun.light_color=in_weather(SUN_TINT,Color("#ffefd3"),weather_guard).lerp(Color("#d4e3f2"),cloud*.48)
	sun.light_energy=(SUN_POWER.dot(time_mix)+(2.19-SUN_POWER.x)*time_mix.x*weather_guard)*(1.-.77*rain-.72*snow*.85)
	if miniature:
		sun.light_color=sun.light_color.lerp(Color("#ffd397"),.59*(1.-night))
		sun.light_energy*=1.+.09*warm_amount
	for i in bounce_lamps.size():
		bounce_lamps[i].light_energy=(.85 if i==0 else .48)*(.58+.42*sun.light_energy)*(1.-.88*night)*(1.-.15*rain-.35*snow)
	sun.light_volumetric_fog_energy=lerpf(.92+.46*dawn,.28,cloud)
	env.volumetric_fog_anisotropy=lerpf(.62,.26,cloud)
	env.adjustment_saturation=lerpf(1.09,1.02,rain*(1.-night))
	if snow>.01:env.adjustment_saturation=lerpf(env.adjustment_saturation,.97,snow)
	env.ambient_light_color=in_weather(FILL,Color("#96c2f5"),weather_guard).lerp(Color("#c4d4e4"),cloud*(1.-night*.75)*.48)
	env.ambient_light_energy=AMBIENT.dot(time_mix)+(.51-AMBIENT.x)*time_mix.x*weather_guard+.065*rain*(1.-.68*night)+.065*snow
	if miniature:
		env.ambient_light_color=env.ambient_light_color.lerp(Color("#c9b190"),.31*(1.-night))
		env.ambient_light_energy*=1.-.12*warm_amount
	# Option A: Standard stays clean & rich; Cinema [F9] gives an unmistakable cinematic leap!
	env.adjustment_contrast=1.155 if cinema else 1.075
	sun.shadow_contact_shadows_allow=true
	sun.shadow_contact_shadows_blur=.82 if cinema else 1.2
	if cinema:
		var day=(1.-night)*(1.-cloud*.68)
		env.volumetric_fog_anisotropy=lerpf(.80,.85,dawn)
		sun.light_volumetric_fog_energy*=1.+day*(1.45+.68*dawn)+.45*rain*(1.-night)
		# Warm light is explicit. Keep the amber response in the two historical comparisons.
		var amber:float=day*(.22+.20*dawn)
		var neutral:=clear_sun if not miniature else 0.
		sun.light_color=sun.light_color.lerp(Color("#ffd694"),amber*(1.-neutral))
		var daylight_white:=Color("#fff2e0").lerp(Color("#ffe7c8"),dawn)
		sun.light_color=sun.light_color.lerp(daylight_white,.73*neutral)
		sun.light_energy*=1.0+.14*day
		env.ambient_light_color=env.ambient_light_color.lerp(Color("#8fbbf2"),day*.36)
		env.ambient_light_energy*=1.+.08*day
		env.adjustment_saturation+=.085*(1.-.5*night)-.078*neutral
		env.glow_intensity+=.26*(1.-.45*night)
		env.glow_hdr_threshold=maxf(.86,env.glow_hdr_threshold-.18*(1.-.4*night))
		env.glow_bloom+=.085*(1.-.4*night)
	extras.set_oblique_sky(false,noon_sky,clear_sun)
	extras.set_moon(night)
	if refresh_volume:extras.weather((1.-night)*(1.-cloud*.78),night,dawn,noon_sky,clear_sun)
	var noon:=time_mix.x
	# Restrain sunny noon highlight bloom & exposure under permanent Cinema so courtyard sand & sakura stay rich (never washed white!).
	env.tonemap_exposure=lerpf(env.tonemap_exposure,.885+.015*rain-.025*snow,noon)
	env.glow_hdr_threshold=lerpf(env.glow_hdr_threshold,(1.24 if cinema else 1.32)-.05*rain+.05*snow,noon)
	env.glow_bloom=lerpf(env.glow_bloom,(.072 if cinema else .048)+.018*rain-.018*snow,noon)
	env.glow_intensity=lerpf(env.glow_intensity,(.62 if cinema else .47)+.06*rain,noon)
	if dawn>.01 and not cinema:
		env.glow_hdr_threshold=maxf(env.glow_hdr_threshold,1.14)
		env.glow_bloom=minf(env.glow_bloom,.105)
	env.adjustment_contrast+=.010*snow*(1.-night)-.018*rain*(1.-night)
	var shade:=maxf(rain,night*.86)
	occlusion_weather=shade
	stair_weight=-1.
	env.adjustment_contrast=lerpf(env.adjustment_contrast,1.09,shade)
	env.ambient_light_energy+=.046*rain+.055*night+.025*shade*stair_shelter
	env.ambient_light_color=env.ambient_light_color.lerp(Color("#b6c6d6"),.24*cloud*(1.-night))
	var weather_fog:=Color("#9ab0be").lerp(Color("#cad6dc"),snow).lerp(Color("#354858"),night)
	env.fog_sun_scatter=lerpf((.64 if cinema else .30)+(.18 if cinema else .15)*dawn,.14,cloud)*(1.-night)
	env.fog_light_color=mixed(FOG).lerp(weather_fog,cloud*.74)
	env.volumetric_fog_density=AIR.dot(time_mix)*(1.42 if cinema else 1.0)+rain*.0040+snow*.0102
	if hk_clear:
		# Clear sky key, cooler skylight and an open toe. Preserve the original compass, weather and grading choices.
		var shine:=clampf((1.-cloud)*(1.-night),0.,1.)
		var morning:=clampf(dawn*1.28,0.,1.)
		var silk:=Color("#ffedd6").lerp(Color("#ffd299"),morning)
		if not miniature:sun.light_color=sun.light_color.lerp(silk,.60*shine)
		sun.light_energy*=1.+.016*shine+.048*night
		sun.shadow_blur*=1.+.13*shine
		env.ambient_light_color=env.ambient_light_color.lerp(Color("#a9c9f8"),.21*shine).lerp(Color("#8aafe4"),.055*night)
		env.ambient_light_energy*=1.+.085*shine+.068*night
		env.adjustment_saturation*=1.-.016*shine+.024*night
		env.adjustment_contrast=lerpf(env.adjustment_contrast,1.104+.018*morning,.52*shine)
		env.tonemap_exposure*=1.-.008*shine+.027*night
		env.fog_light_color=env.fog_light_color.lerp(Color("#b5d2ec"),.28*shine*(1.-.76*morning))
		env.fog_sun_scatter*=1.-.34*shine
		env.volumetric_fog_anisotropy*=1.-.104*shine
		env.volumetric_fog_density*=1.-.21*shine*(1.-.44*morning)
	if hk_shafts:
		sun.light_volumetric_fog_energy*=1.+.165*clear_sun
	if hk_bloom:
		env.glow_intensity=lerpf(env.glow_intensity,.65+.025*dawn-.09*snow+.095*night,.65)
		env.glow_bloom=lerpf(env.glow_bloom,.05+.009*rain+.023*night,.70)
		env.glow_hdr_threshold=maxf(1.04,env.glow_hdr_threshold-.069*(1.-snow)*(1.-night))
		# Give highlights narrow shoulders and a restrained long tail on washi lamps.
		for i in 7:env.set_glow_level(i,[.22,.49,.70,.55,.26,.105,.04][i])
	else:
		for i in 7:env.set_glow_level(i,[.05,.19,.42,.74,.86,.55,.24][i])
	fog_phase=env.volumetric_fog_anisotropy
	fog_energy=sun.light_volumetric_fog_energy
	fog_density=env.volumetric_fog_density
	previous_glare_weight=-1.
	forest_relief=-1.
	# Depth mode has a real clear near zone. Its density is end opacity, not inverse metres.
	# The reflection camera copies this profile on installation and follows its density.
	extinction_per_m=.00685*noon+.00265*dawn+.00108*night+.0023*rain+.00195*snow
	env.fog_density=1.-exp(-extinction_per_m*(env.fog_depth_end-env.fog_depth_begin))
	env.volumetric_fog_sky_affect=.12+.16*cloud
	var grey:=Color("#899fb2").lerp(Color("#283342"),night)
	var air_tint:=in_weather(SKY_EDGE,Color("#95cdf8"),weather_guard).lerp(weather_fog,cloud*.78).srgb_to_linear()
	var sun_tint:=sun.light_color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("horizon_scatter",Vector4(air_tint.r,air_tint.g,air_tint.b,cloud))
	RenderingServer.global_shader_parameter_set("ridge_light",Vector4(sun_tint.r,sun_tint.g,sun_tint.b,0.))
	sky_material.set_shader_parameter("to_sun",dir)
	sky_material.set_shader_parameter("sun_colour",sun.light_color)
	sky_material.set_shader_parameter("zenith",in_weather(SKY_TOP,Color("#0967c9"),weather_guard).lerp(grey,cloud*.85))
	sky_material.set_shader_parameter("horizon",in_weather(SKY_EDGE,Color("#95cdf8"),weather_guard).lerp(weather_fog,cloud*.78))
	sky_material.set_shader_parameter("cloud_light",in_weather(CLOUD,Color("#fff6e7"),weather_guard).lerp(weather_fog,cloud*.75))
	sky_material.set_shader_parameter("fair",noon_sky)
	sky_material.set_shader_parameter("dusk",0.)
	sky_material.set_shader_parameter("night",night)
	sky_material.set_shader_parameter("overcast",cloud)
	# This is the density threshold of the cloud map. Lower values fill more sky.
	var fair_threshold:=.565+.008*time_mix.x+.043*time_mix.z
	sky_material.set_shader_parameter("cloud_cover",lerpf(fair_threshold,.225,cloud))
	update_court_shadows()
	for lamp in lanterns:
		lamp.light_energy=1.63*night+.09*cloud
		lamp.visible=lamp.light_energy>.03

# The courtyard's rain veil hides far caster detail. Keep the near penumbra
# and the puddle mirror while only drawing shadows that can be seen here.
func apply_stair_occlusion(at:Vector3) -> void:
	# The long indirect-light kernel sees several stacked risers at once.
	# Shorten it as the traveller enters the stair corridor, independent of V.
	var w:=smoothstep(8.,15.,at.z)*(1.-smoothstep(44.,54.,at.z))
	w*=(1.-smoothstep(4.8,12.,absf(at.x)))*(1.-smoothstep(4.,13.,at.y))
	if absf(w-stair_weight)<.002 and (w==stair_weight or (w>0. and w<1.)):return
	stair_weight=w
	var shade:=occlusion_weather
	env.ssil_radius=lerpf(lerpf(4.6 if cinema else 3.2,3.2,shade),1.20,w)
	env.ssil_intensity=lerpf(lerpf(1.38 if cinema else .76,.78,shade),.46,w)
	env.ssil_normal_rejection=lerpf(.76,1.10,w)
	env.ssao_radius=lerpf(lerpf(1.28 if cinema else 1.,1.,shade),.98,w)
	env.ssao_power=lerpf(1.45,1.31,w)
	env.ssao_intensity=lerpf(lerpf(1.74 if cinema else 1.30,1.35,shade),1.44-.16*shade,w)
	env.ssao_detail=lerpf(lerpf(.62 if cinema else .46,.46,shade),.49-.08*shade,w)
	env.ssao_horizon=lerpf(.06,.079,w)

func update_court_shadows() -> void:
	var eye:=get_viewport().get_camera_3d()
	if not eye: return
	var p:=player_point()
	# Keep blended shadow transitions at comparable distances from the avatar.
	# Only switch between two stable cascades, never resize them during a step.
	var chase:=follow_depth>1. if not chase_splits else follow_depth>.45
	if chase_splits!=chase:
		chase_splits=chase
		var extra:=3.6 if chase else 0.
		sun.directional_shadow_split_1=(12.+extra)/185.
		sun.directional_shadow_split_2=(35.+extra)/185.
		sun.directional_shadow_split_3=.45+extra/185.
	# Follow the eye as well as the traveller. Preserve depth cues in the foothills while
	# preventing camera-height fog and mountain haze from compounding over the cove.
	var seen:=view_origin if view_origin.is_finite() else eye.global_position
	apply_stair_occlusion(seen)
	var sea:=0.
	if hk_coast:
		sea=maxf(smoothstep(119.,157.,-seen.z),smoothstep(78.,123.,-seen.z)*smoothstep(3.,15.,seen.y))*(1.-smoothstep(80.,176.,absf(seen.x)))*(1.-.68*precipitation.x-.55*precipitation.y)
	if absf(sea-sea_fog)>.002 or (sea==0. and sea_fog!=0.):
		sea_fog=sea
		forest_relief=-1.
	var clearing:=maxf(precipitation.x,smoothstep(37.,44.,p.z)*(1.-smoothstep(75.,82.,p.z))*(1.-smoothstep(17.,34.,absf(p.x))))
	# The gate is near the bounce-volume edge. Keep a little depth mist all
	# the way into the open court, tapering before the veranda and indoors.
	var court:=(1.-smoothstep(9.,22.,absf(p.x)))*smoothstep(-13.,-3.,p.z)*(1.-smoothstep(20.,31.,p.z))*(1.-smoothstep(8.,18.,p.y))
	var veil:=court*(1.-time_mix.w)*(1.-smoothstep(.03,.8,precipitation.length()))
	if absf(clearing-forest_relief)>.003 or absf(veil-court_veil)>.002 or absf(follow_depth-last_follow_depth)>.025:
		last_follow_depth=follow_depth
		court_veil=veil
		forest_relief=clearing
		env.fog_depth_begin=15.+11.*clearing-veil*6.+follow_depth
		# Coastal air is a longer, softer ramp than the corridor between trees.
		env.fog_depth_end=206.+sea_fog*246.+follow_depth
		env.fog_depth_curve=1.23+.18*sea_fog
		env.fog_aerial_perspective=.81-.23*sea_fog
		env.fog_density=(1.-exp(-extinction_per_m*191.))*(1.-.33*clearing)*(1.-.41*sea_fog)
		env.fog_height_density=(.039-.016*clearing)*(1.-.98*sea_fog)
		env.fog_height=-11.1-6.8*sea_fog
		previous_glare_weight=-1.
	var open_north:=smoothstep(64.,88.,-p.z)
	var into_sun:=smoothstep(.08,.74,(-eye.global_basis.z).dot(sun.global_basis.z))
	var glare_weight:=clampf((.48*open_north+.85*into_sun*(.55+.45*float(cinema)))*(1.-time_mix.w)*(1.-precipitation.x*.65),0.,.90)
	if absf(glare_weight-previous_glare_weight)>.002:
		env.volumetric_fog_anisotropy=lerpf(fog_phase,.40,glare_weight)
		sun.light_volumetric_fog_energy=fog_energy*(1.-.50*glare_weight)*(1.-.32*sea_fog*time_mix.z)
		env.volumetric_fog_density=fog_density*(1.-.44*glare_weight)*(1.-.39*clearing)*(1.+.11*veil)*(1.-(.51+.386*time_mix.z)*sea_fog)
		previous_glare_weight=glare_weight
	boom_air.visible=follow_depth>.10 and env.volumetric_fog_enabled
	if boom_air.visible:
		# Leave sky, lamps and the density beyond the subject unchanged.
		var reach:=minf(6.4,follow_depth)
		var near_axis:=-eye.global_basis.z
		boom_air.global_transform=Transform3D(eye.global_basis,eye.global_position+near_axis*(reach-.4)*.5)
		boom_air.size=Vector3(reach*2.30+.20,reach*1.50+.20,reach+.4)
		boom_medium.density=-env.volumetric_fog_density*.80*smoothstep(.1,1.,reach)
	# Lock the cascade coverage across the courtyard rim. The first splits are
	# fixed at 12m and 35m and the outer split covers the full flight range.
	var rim:=maxf(absf(p.x)-17.,absf(p.z+4.)-22.)
	var interior:=(1.-smoothstep(-1.,6.,rim))*smoothstep(-4.,0.,p.y)*(1.-smoothstep(12.,18.,p.y))
	env.volumetric_fog_gi_inject=1.-interior*float(cinema)*(1.-.38*veil)
	sun.light_angular_distance=.16*time_mix.w*(1.-precipitation.x)*(1.-interior)

func _physics_process(dt:float) -> void:
	cloud_position+=Vector2(.0000924,.0000302)*dt*(1.+precipitation.x*1.7)
	cloud_update+=dt
	if cloud_update>=.65:
		cloud_update=0.;sky_material.set_shader_parameter("cloud_offset",cloud_position)
	update_area()
	var changing:=progress<1. or weather_progress<1.
	if preset==1:
		var z_mist:=zone_mist_mix()
		if absf(z_mist-mist_mix)>.003 or (z_mist!=mist_mix and (z_mist>=1. or z_mist<=.7)):
			mist_mix=z_mist
			if progress>=1.:
				time_mix=preset_mix(1)
				changing=true
	if progress<1.:
		progress=minf(1.,progress+dt/TIME_DURATION)
		var target:=preset_mix(preset)
		time_mix=time_start.lerp(target,smoothstep(0.,1.,progress))
	if weather_progress<1.:
		weather_progress=minf(1.,weather_progress+dt/WEATHER_DURATION)
		var target:Vector2=[Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN][weather]
		precipitation=weather_start.lerp(target,smoothstep(0.,1.,weather_progress))
	update_court_shadows()
	wetness=move_toward(wetness,precipitation.x,maxf(.022,.09*precipitation.x)*dt)
	coating=move_toward(coating,precipitation.y,(.058 if precipitation.y>coating else .035+.034*precipitation.x)*dt)
	var room_fill:=env.ambient_light_color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("courtyard_fill",Vector3(room_fill.r,room_fill.g,room_fill.b))
	# The first flakes stop wind loads before the ground finishes turning white.
	var air_motion:=1.-smoothstep(.015,.39,maxf(precipitation.y,coating))
	RenderingServer.global_shader_parameter_set("foliage_wind",air_motion)
	RenderingServer.global_shader_parameter_set("shrine_weather",Vector4(wetness,coating,precipitation.x,time_mix.w))
	sky_clock+=dt
	if changing and (sky_clock>=.12 or progress>=1. and weather_progress>=1.):
		sky_clock=0.;apply_light()
