extends RefCounted

# Queue the courtyard's two reflection pipeline variants during world loading.
# No material samples the temporary view. The live targets, lights and time stay untouched.
static func prime(scene:Node3D,weather,mirror)->void:
	if not is_instance_valid(weather.wet_probe) or not is_instance_valid(mirror.lens):return
	if DisplayServer.get_name()=="headless":return
	var view:=SubViewport.new()
	view.name="Courtyard pipeline warmup"
	view.world_3d=scene.get_world_3d()
	view.size=Vector2i(320,180)
	view.positional_shadow_atlas_size=0
	view.mesh_lod_threshold=2.8
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.gui_disable_input=true
	scene.add_child(view)
	view.add_to_group(&"courtyard_warmup")
	var eye:=Camera3D.new()
	eye.cull_mask=mirror.lens.cull_mask
	eye.environment=mirror.mirror_env
	eye.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	eye.far=76.
	eye.fov=83.
	view.add_child(eye)
	eye.look_at_from_position(Vector3(0,-1.4,6.4),Vector3(0,1.4,-10.),Vector3.UP)
	eye.current=true
	var cube:=weather.wet_probe.duplicate(0) as ReflectionProbe
	cube.size=Vector3(38,17,49)
	cube.position=Vector3(0,3.6,.9)
	cube.intensity=.0001
	cube.visible=true
	scene.add_child(cube)
	cube.add_to_group(&"courtyard_warmup")
	var casters:Array[OmniLight3D]=[]
	for lantern in scene.get("lighting").lanterns:
		if not lantern.shadow_enabled or absf(lantern.global_position.z)>22.:continue
		var lamp:=lantern.duplicate(0) as OmniLight3D
		lamp.light_energy=.0001
		lamp.visible=true
		lamp.light_indirect_energy=0.
		scene.add_child(lamp)
		lamp.add_to_group(&"courtyard_warmup")
		lamp.global_transform=lantern.global_transform
		casters.append(lamp)
	# Give the six cubemap faces and filtered roughness levels time to finish.
	# Switch only the private render target from the planar pass to the camera sample count.
	for i in 32:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(view):return
		if i==0:eye.look_at_from_position(Vector3(0,1.8,7.),Vector3(0,1.4,-10.),Vector3.UP)
		if i==2:
			view.positional_shadow_atlas_size=1024
			view.msaa_3d=scene.get_viewport().msaa_3d
			view.use_taa=scene.get_viewport().use_taa
			view.mesh_lod_threshold=scene.get_viewport().mesh_lod_threshold
			eye.environment=null
			var main:=scene.get_viewport().get_camera_3d()
			if main:eye.cull_mask=main.cull_mask
		if i==15:eye.look_at_from_position(Vector3(0,1.8,-3.),Vector3(0,2.5,14.),Vector3.UP)
		if i==17:eye.look_at_from_position(Vector3(.2,2.,-7.),Vector3(0.,2.,-15.),Vector3.UP)
		if i==20:eye.look_at_from_position(Vector3(0,1.8,7.),Vector3(0,1.4,-10.),Vector3.UP)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.queue_free()
	cube.queue_free()
	for lamp in casters:
		if is_instance_valid(lamp):lamp.queue_free()
