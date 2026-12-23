extends "res://explore.gd"

var anime_view:=preload("res://anime_view.gd").new()
var landmark_surface:=preload("res://landmark_surface.gd").new()
var cirno_snowman:=preload("res://cirno_snowman.gd").new()
var tsukubai_hq:=preload("res://tsukubai_hq.gd").new()

func _ready() -> void:
	super()
	add_child(anime_view);anime_view.install(self)
	add_child(cirno_snowman);cirno_snowman.install(self)
	add_child(tsukubai_hq);tsukubai_hq.install()
	finish_landmarks()
	add_child(landmark_surface)
	landmark_surface.install(self)
	preload("res://woodland_shading.gd").install(self)
	DisplayServer.window_set_title(ProjectSettings.get_setting("application/config/name"))


# A first view from the bamboo path can expose reflected, shadowed and
# alpha-covered materials in the same frame. Draw those combinations once
# during startup. This camera owns its viewport and never becomes the player's.
func prepare_landscape_pipelines() -> void:
	var scene_view:=get_viewport()
	var staging:=SubViewport.new()
	staging.size=Vector2i(256,144)
	staging.world_3d=get_world_3d()
	staging.msaa_3d=scene_view.msaa_3d
	staging.use_taa=scene_view.use_taa
	staging.positional_shadow_atlas_size=512
	staging.mesh_lod_threshold=.18
	staging.gui_disable_input=true
	staging.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(staging)
	var lens:=Camera3D.new()
	staging.add_child(lens)
	lens.current=true
	lens.cull_mask=sensor.cull_mask
	lens.fov=88.
	lens.far=sensor.far
	var shots:=[
		[Vector3(8.,7.,-106.),Vector3(12.,3.,-142.),3],
		[Vector3(-2.,-4.,54.),Vector3(-7.,-3.,66.),3],
		[Vector3(.1,1.65,6.),Vector3(-1.,.05,-4.),3],
		[Vector3(.45,1.65,-6.7),Vector3(0.,2.6,-14.5),2],
		[Vector3(-136.,5.,-123.),Vector3(-72.,3.,-121.),2],
		[Vector3(.7,3.,-13.4),Vector3(-9.,1.3,.8),10],
		[Vector3(-6.,-7.7,64.),Vector3(18.,-4.,81.),4],
		[Vector3(-6.,-7.7,64.),Vector3(-29.,-5.,81.),4],
		[Vector3(-6.,-7.7,64.),Vector3(-9.,2.,2.),5],
		[Vector3(-6.,-7.7,64.),Vector3(12.,-4.,44.),4],
	]
	# Warm the same dual-paraboloid and clustered-light variants as the night
	# courtyard without advancing the day, touching save data or moving the player.
	var lights:Array[OmniLight3D]=[]
	for source in lighting.lanterns:
		if not source.is_in_group("hero_lantern"):continue
		var fill:=OmniLight3D.new()
		fill.light_energy=.00001
		fill.omni_range=source.omni_range
		fill.light_size=source.light_size
		fill.shadow_enabled=true
		fill.omni_shadow_mode=source.omni_shadow_mode
		fill.shadow_blur=source.shadow_blur
		staging.add_child(fill)
		fill.position=source.global_position
		lights.append(fill)
	for shot:Array in shots:
		lens.look_at_from_position(shot[0],shot[1],Vector3.UP)
		for frame in int(shot[2]):
			staging.render_target_update_mode=SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
	# Prepare the actual rain materials in a second world. Neither the player
	# camera nor the mirror can see the droplets or inherit the wet state.
	var weather_stage:=SubViewport.new()
	weather_stage.size=staging.size
	weather_stage.msaa_3d=scene_view.msaa_3d
	weather_stage.use_taa=scene_view.use_taa
	weather_stage.own_world_3d=true
	weather_stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(weather_stage)
	var rain_camera:=Camera3D.new()
	weather_stage.add_child(rain_camera)
	rain_camera.look_at_from_position(Vector3(.1,1.65,6.),Vector3(-1.,.05,-4.),Vector3.UP)
	for index in [0,2,3,5,6]:
		var field:=MultiMeshInstance3D.new()
		field.multimesh=weather_fx.fields[index].multimesh
		field.custom_aabb=weather_fx.fields[index].custom_aabb
		field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var warm_material:=weather_fx.materials[index].duplicate() as ShaderMaterial
		warm_material.set_shader_parameter("eye",rain_camera.position)
		warm_material.set_shader_parameter("strength",1.)
		field.material_override=warm_material
		weather_stage.add_child(field)
	weather_stage.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	for fill in lights:fill.queue_free()
	weather_stage.queue_free()
	staging.queue_free()

func finish_landmarks() -> void:
	var timber:=ShaderMaterial.new()
	timber.shader=preload("res://landmark_wood.gdshader")
	timber.set_shader_parameter("wood",preload("res://assets/landmark-finish/old-hinoki.jpg"))
	timber.set_shader_parameter("relief",preload("res://assets/landmark-finish/old-hinoki-n.jpg"))
	timber.set_shader_parameter("pores",preload("res://assets/landmark-finish/old-hinoki-r.png"))
	var bridge_wood:=timber.duplicate() as ShaderMaterial
	bridge_wood.set_shader_parameter("wood",preload("res://assets/landmark-finish/bridge-hinoki-color.jpg"))
	bridge_wood.set_shader_parameter("relief",preload("res://assets/landmark-finish/bridge-hinoki-normal.jpg"))
	bridge_wood.set_shader_parameter("pores",preload("res://assets/landmark-finish/bridge-hinoki-rough.png"))
	var shoji:=ShaderMaterial.new()
	shoji.shader=timber.shader;shoji.set_shader_parameter("shoji",true)
	shoji.set_shader_parameter("wood",preload("res://assets/hakurei_screenpaper.jpg"))
	for mask in ["*timber footbridge*","*west residential*"]:
		var ob:=land.find_child(mask,true,false) as MeshInstance3D
		if not ob or not ob.mesh:continue
		for i in ob.mesh.get_surface_count():
			var original:=ob.mesh.surface_get_material(i)
			if not original:continue
			if original.resource_name=="Aged hinoki heartwood":ob.set_surface_override_material(i,timber)
			elif original.resource_name=="Bridge deck | silvery worn hinoki":ob.set_surface_override_material(i,bridge_wood)
			elif original.resource_name=="West wing shoji":ob.set_surface_override_material(i,shoji)
