extends Node3D

const WATER_LAYER := 18
const MIRROR_LAYERS := ((1 << 20)-1) & ~(1 << (WATER_LAYER-1))
const DETAIL_LAYER:=19
var mirror_env:Environment
var capture:SubViewport
var lens:Camera3D
var channel
var material:ShaderMaterial
var elapsed:=0.0
var renders:=0
var previous_camera:=Transform3D.IDENTITY
var previous_fov:=-1.
var previous_level:=-INF
var weather
var last_puddle:=-1.
var full_frame_rows:=Vector2(-1.,1.)
var stream_samples:=PackedVector3Array()
var water_spans:=PackedVector4Array()

# Conservative view test in camera space. Each overlapping sphere includes
# both banks, the water height and the entire segment joining its endpoints.
func stream_in_view(camera:Camera3D,pose:Transform3D)->bool:
	if water_spans.is_empty() or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:return true
	var size:=get_viewport().get_visible_rect().size
	if size.y<=0. or size.x<=0.:return true
	var aspect:=size.x/size.y
	var half_angle:=tan(deg_to_rad(camera.fov*.5))
	var slope_y:=half_angle if camera.keep_aspect==Camera3D.KEEP_HEIGHT else half_angle/aspect
	var slope_x:=slope_y*aspect
	var radius_x:=sqrt(1.+slope_x*slope_x)
	var radius_y:=sqrt(1.+slope_y*slope_y)
	var inv:=pose.affine_inverse()
	for span:Vector4 in water_spans:
		var q:=inv*Vector3(span.x,span.y,span.z)
		if q.z>span.w:continue
		if absf(q.x)+q.z*slope_x>span.w*radius_x:continue
		if absf(q.y)+q.z*slope_y>span.w*radius_y:continue
		return true
	return false

func setup(stream,water:ShaderMaterial,climate) -> void:
	process_priority=100
	channel=stream
	weather=climate
	material=water
	if DisplayServer.get_name()=="headless" or not water:
		set_process(false)
		return
	for point in channel.path:
		stream_samples.append(Vector3(point[0],point[2],-float(point[1])))
	var start:=0
	while start+1<stream_samples.size():
		var stop:=start+1
		while stop+1<stream_samples.size() and stream_samples[stop+1].x-stream_samples[start].x<7.:stop+=1
		var bounds:=AABB(stream_samples[start],Vector3.ZERO)
		for i in range(start,stop+1):
			var extent:=Vector3(0.,0.,absf(channel.path[i][3]))
			bounds=bounds.expand(stream_samples[i]-extent).expand(stream_samples[i]+extent)
		var c:=bounds.get_center()
		water_spans.append(Vector4(c.x,c.y,c.z,bounds.size.length()*.5+1.6))
		start=stop
	capture=SubViewport.new()
	capture.world_3d=get_world_3d()
	capture.size=Vector2i(896,504)
	capture.render_target_update_mode=SubViewport.UPDATE_DISABLED
	capture.msaa_3d=Viewport.MSAA_DISABLED
	# The 4-tap reflected image cannot resolve sub-pixel foliage and bevels.
	capture.mesh_lod_threshold=4.0
	capture.use_taa=false
	add_child(capture)
	lens=Camera3D.new()
	# A planar reflection is sampled and projected with this exact rendering-frame transform.
	lens.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.cull_mask=MIRROR_LAYERS & ~(1<<(DETAIL_LAYER-1))
	# The mirror is composited into lit water and stone. Apply scene lighting once.
	mirror_env=climate.light.env.duplicate(false)
	mirror_env.ssil_enabled=false;mirror_env.ssao_enabled=false;mirror_env.ssr_enabled=false
	mirror_env.glow_enabled=false;mirror_env.volumetric_fog_enabled=false
	lens.environment=mirror_env;capture.positional_shadow_atlas_size=0
	capture.add_child(lens)
	lens.current=true
	material.set_shader_parameter("bank_view",capture.get_texture())
	for stone in weather.paved_stone:stone.set_shader_parameter("puddle_view",capture.get_texture())

func _process(dt:float) -> void:
	if not is_instance_valid(capture):return
	elapsed+=dt
	var main:=get_viewport().get_camera_3d()
	if not main:return
	var camera_transform:=main.get_camera_transform()
	var eye:=camera_transform.origin
	var closest:=Vector3.INF
	var distance:=INF
	# Samples are ordered by X. Squared X distance is a lower bound on the full
	# planar distance, so the nearest sample is exact on both sides of the river.
	if not stream_samples.is_empty():
		var mid:=0
		if stream_samples.size()>1:
			mid=clampi(roundi((eye.x-stream_samples[0].x)/(stream_samples[1].x-stream_samples[0].x)),0,stream_samples.size()-1)
		for side in [-1,1]:
			var i:=mid if side==-1 else mid+1
			while i>=0 and i<stream_samples.size():
				var center:=stream_samples[i]
				var dx:=eye.x-center.x
				if dx*dx>distance:break
				var dz:=eye.z-center.z
				var offset:=dx*dx+dz*dz
				if offset<distance:
					distance=offset;closest=center
				i+=side
	if channel.highlands and eye.z< -136.:
		# Project onto a nearby point of the curved shoreline even when viewed from the land.
		for dz in [0.,-9.,-21.,-36.]:
			for dx in [0.,-9.,9.,-22.,22.]:
				var probe:=eye+Vector3(dx,0.,dz)
				var y:float=channel.highlands.sea_at(probe)
				var d2:=float(dx*dx+dz*dz)
				if is_finite(y) and d2<distance:
					distance=d2;closest=Vector3(probe.x,y-.018,probe.z)
	var visibility:float=(1.-smoothstep(30.,55.,sqrt(distance)))*(1.-smoothstep(12.,34.,abs(eye.y-closest.y)))
	# The broad court path and the river do not occupy the same plane. Give the
	# single reflection capture to the nearby wet path only inside the courtyard.
	var court:float=smoothstep(.16,.61,weather.light.wetness)*(1.-smoothstep(9.,16.,absf(eye.x)))*(1.-smoothstep(13.,20.,absf(eye.z)))*(1.-smoothstep(6.,13.,eye.y))
	if distance<64.:court=0.
	var pavement:=court>.002
	# Wet paving filters four mirrored samples. Use coarser mesh LODs in that capture.
	var reflection_lod:=2.8 if pavement else 4.0
	if capture.mesh_lod_threshold!=reflection_lod:capture.mesh_lod_threshold=reflection_lod
	if absf(court-last_puddle)>.001 or (court==0. and last_puddle!=0.):
		last_puddle=court
		for stone in weather.paved_stone:stone.set_shader_parameter("puddle_view_weight",court)
	material.set_shader_parameter("mirror_amount",0. if pavement else visibility)
	if pavement:visibility=court
	if visibility<.002:return
	var level:=.047 if pavement else closest.y+.018
	var moved:=not camera_transform.is_equal_approx(previous_camera) or absf(main.fov-previous_fov)>.001 or absf(level-previous_level)>.003
	# Water distortion runs on the main view every frame. Let the background
	# reflection rest between captures when the camera only has idle sway.
	# Compare with the last *rendered* pose so even tiny pans accumulate.
	var near_still:=eye.distance_squared_to(previous_camera.origin)<.0036 and camera_transform.basis.z.dot(previous_camera.basis.z)>.999987 and camera_transform.basis.x.dot(previous_camera.basis.x)>.999987
	var stable:=near_still and absf(level-previous_level)<.003 and absf(main.fov-previous_fov)<.02
	var river_interval:=.125 if stable and eye.z>=-136. else .065
	if not (pavement and moved) and elapsed<(.18 if pavement else river_interval):return
	if not pavement and eye.z>=-136. and not stream_in_view(main,camera_transform):return
	var viewport:=get_viewport()
	# The 1280x720 interface and the native 2K scene have independent sizes.
	var area:=Vector2(viewport.get_texture().get_size())*viewport.scaling_3d_scale
	# Flat paving resolves fine silhouettes. The creek's refracted, rippling
	# reflection has a substantially lower spatial bandwidth.
	var width:=clampi(roundi(area.x*(.38 if pavement else .25)),320,768 if pavement else 576)
	elapsed=0.
	previous_fov=main.fov
	previous_camera=camera_transform;previous_level=level
	var ambient:Environment=weather.light.env
	# Keep the private capture in step with the actual sky. Reassigning the sky resource
	# at every camera movement repeatedly invalidates its radiance cache.
	if mirror_env.sky!=ambient.sky:mirror_env.sky=ambient.sky
	if mirror_env.tonemap_mode!=ambient.tonemap_mode:mirror_env.tonemap_mode=ambient.tonemap_mode
	if mirror_env.tonemap_exposure!=ambient.tonemap_exposure:mirror_env.tonemap_exposure=ambient.tonemap_exposure
	if mirror_env.background_mode!=ambient.background_mode:mirror_env.background_mode=ambient.background_mode
	if mirror_env.background_energy_multiplier!=ambient.background_energy_multiplier:mirror_env.background_energy_multiplier=ambient.background_energy_multiplier
	if mirror_env.ambient_light_source!=ambient.ambient_light_source:mirror_env.ambient_light_source=ambient.ambient_light_source
	if mirror_env.ambient_light_sky_contribution!=ambient.ambient_light_sky_contribution:mirror_env.ambient_light_sky_contribution=ambient.ambient_light_sky_contribution
	if mirror_env.ambient_light_color!=ambient.ambient_light_color:mirror_env.ambient_light_color=ambient.ambient_light_color
	if mirror_env.ambient_light_energy!=ambient.ambient_light_energy:mirror_env.ambient_light_energy=ambient.ambient_light_energy
	if mirror_env.fog_enabled!=ambient.fog_enabled:mirror_env.fog_enabled=ambient.fog_enabled
	if mirror_env.fog_density!=ambient.fog_density:mirror_env.fog_density=ambient.fog_density
	if mirror_env.fog_light_color!=ambient.fog_light_color:mirror_env.fog_light_color=ambient.fog_light_color
	if mirror_env.fog_light_energy!=ambient.fog_light_energy:mirror_env.fog_light_energy=ambient.fog_light_energy
	if mirror_env.fog_sky_affect!=ambient.fog_sky_affect:mirror_env.fog_sky_affect=ambient.fog_sky_affect
	RenderingServer.global_shader_parameter_set("river_clip",0. if pavement else 1.)
	RenderingServer.global_shader_parameter_set("shrine_waterline",level)
	var forward:Vector3=-camera_transform.basis.z
	var up:Vector3=camera_transform.basis.y
	forward.y=-forward.y;up.y=-up.y
	eye.y=2.*level-eye.y
	lens.global_transform=Transform3D(Basis.looking_at(forward,up),eye)
	var far_plane:=minf(main.far,lerpf(76.,49.,weather.light.wetness) if pavement else (460. if eye.z< -136. else 91.))
	frame_reflector(main,width,area,level,far_plane)
	var project:=lens.get_camera_projection()*Projection(lens.get_camera_transform().affine_inverse())
	if pavement:
		for stone in weather.paved_stone:stone.set_shader_parameter("puddle_project",project)
	else:material.set_shader_parameter("bank_project",project)
	capture.render_target_update_mode=SubViewport.UPDATE_ONCE
	renders+=1

func frame_reflector(main:Camera3D,width:int,area:Vector2,level:float,far_plane:float) -> void:
	# Only rays crossing the water plane can be sampled in the main image.
	# Crop the unused rows before rasterization and retain the original texel density.
	var projection:=main.get_camera_projection()
	var tangent:=Vector2(1./absf(projection.x.x),1./absf(projection.y.y))
	var axes:=lens.global_basis
	var submerged:=level-lens.global_position.y
	var rows:=Vector2(-1.,1.)
	if submerged>.10 and absf(axes.y.y)>.45 and main.projection==Camera3D.PROJECTION_PERSPECTIVE:
		var boundary:=(axes.z.y+maxf(0.,submerged-.25)/far_plane)/(axes.y.y*tangent.y)
		var guard:=absf(axes.x.y/axes.y.y)*tangent.x/tangent.y+.105
		var edge:=boundary+guard if axes.y.y<0. else -boundary+guard
		var prior:=full_frame_rows.y if axes.y.y<0. else -full_frame_rows.x
		# Quantized heights with hysteresis avoid reallocation while walking.
		var cut:=.36 if edge<(.35 if prior<.5 else .26) else (.66 if edge<(.65 if prior<.8 else .55) else 1.)
		if axes.y.y<0.:rows.y=cut
		else:rows.x=-cut
	full_frame_rows=rows
	var fraction:=(rows.y-rows.x)*.5
	var size:=Vector2i(width,maxi(120,roundi(width*area.y/maxf(area.x,1.)*fraction)))
	if capture.size!=size:capture.size=size
	if fraction>.999:
		lens.keep_aspect=main.keep_aspect
		lens.set_perspective(main.fov,main.near,far_plane)
	else:
		lens.keep_aspect=Camera3D.KEEP_HEIGHT
		lens.set_frustum(2.*fraction*tangent.y*main.near,Vector2(0.,(rows.y+rows.x)*.5*tangent.y*main.near),main.near,far_plane)

