extends Node3D

# Blue shale and curled leaves follow the collision surface. No solid scatter on the path.
var drifting:GPUParticles3D
var viewer:Node3D
var trail_host:Node3D
var rng:=RandomNumberGenerator.new()

static func stem_point(row:Array,t:float) -> Vector3:
	var width:=float(row[4])*2./.0086
	var shift:=Vector3(.202*pow(t,2.18)*width,0.,.025*sin(t*4.+float(row[6]))*t*t*width)
	var p:=Vector3(row[0],float(row[2])+t*float(row[3]),-float(row[1]))+shift.rotated(Vector3.UP,float(row[5]))
	var side:=signf(float(row[0])+6.4*smoothstep(43.,68.,-float(row[1])))
	var reach:=.37+1.97*(.5+.5*sin(float(row[0])*.97-float(row[1])*.59+.81*sin(-float(row[1])*.19)))
	var phase:=float(row[0])*.97-float(row[1])*.59+.81*sin(-float(row[1])*.19)
	var aisle:=absf(float(row[0])+6.4*smoothstep(43.,68.,-float(row[1])))
	reach-=(1.35+.14*sin(phase*1.6))*(1.-smoothstep(5.6,8.2,aisle))
	p.x+=(-side*reach-cos(float(row[5]))*.202*width)*pow(t,2.18)
	var tip:=smoothstep(.78,.99,t)*.034*(1.+.30*sin(float(row[6])*3.))*width
	p+=Vector3(tip,0.,tip*.65*sin(t*5.+float(row[6]))).rotated(Vector3.UP,float(row[5]))
	var road:float=-6.4*smoothstep(43.,68.,p.z)
	var clearance:=side*(p.x-road)
	p.x+=side*maxf(0.,2.50-clearance)*(1.-smoothstep(4.5,6.5,t*float(row[3])))
	return p

func install_vintage_dressing(land:Node3D) -> void:
	var original:=land.find_child("River gravel 0",true,false) as MeshInstance3D
	var scan:=original.mesh.surface_get_material(0) as StandardMaterial3D
	var vintage_dressing:=preload("res://assets/v23n2/v17-road-dressing.glb").instantiate()
	vintage_dressing.name="V17RoadDressing"
	add_child(vintage_dressing)
	var coatings:Dictionary={}
	for part:MeshInstance3D in vintage_dressing.find_children("*","MeshInstance3D",true,false):
		var kind:=1 if str(part.name).begins_with("DrySasa") else (2 if str(part.name).begins_with("EdgeSlate") else 0)
		if not coatings.has(kind):
			var coating:=ShaderMaterial.new()
			coating.shader=preload("res://v17_grit.gdshader")
			coating.set_shader_parameter("kind",kind)
			if kind==1:
				coating.set_shader_parameter("husk_normal",preload("res://assets/komichi/husk-normal.png"))
				coating.set_shader_parameter("husk_ao",preload("res://assets/komichi/husk-ao.png"))
				coating.set_shader_parameter("husk_emit",preload("res://assets/komichi/husk-emit.png"))
			coating.set_shader_parameter("mineral",preload("res://assets/v11-granite-base.jpg"))
			if kind==0 and scan:
				coating.set_shader_parameter("scan_color",scan.albedo_texture)
				coating.set_shader_parameter("scan_normal",scan.normal_texture)
			coatings[kind]=coating
		part.material_override=coatings[kind]
		part.layers=1<<18
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# One surface for sight, footsteps and litter. Only the two approach sills need
# a separate skin where the fixed stair and bridge heights meet the forest floor.
static func install_sills(land:Node3D) -> void:
	# These scans were baked over the old raised path. Leave the separate
	# creek/bridge granite untouched. The new inlays rest on the walkable surface.
	for old:MeshInstance3D in land.find_children("River gravel *","MeshInstance3D",true,false):
		if str(old.name).trim_prefix("River gravel ").is_valid_int():
			old.hide()
	for old:MeshInstance3D in land.find_children("Road | loose river pebbles*","MeshInstance3D",true,false):
		old.hide()
	var lane := land.find_child("Lower road |*",true,false) as MeshInstance3D
	var scene:Node = preload("res://assets/v23j/road-sills.glb").instantiate()
	var apron := scene.find_child("SillAprons",true,false) as MeshInstance3D
	if scene is MeshInstance3D:
		apron = scene
	var finish := lane.mesh.surface_get_material(0)
	lane.mesh = apron.mesh
	lane.mesh.surface_set_material(0, finish)
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.free()
	var base := StaticBody3D.new()
	base.name = "RoadSills"
	base.collision_layer = 1 | (1<<14)
	base.collision_mask = 0
	var skin := CollisionShape3D.new()
	skin.shape = lane.mesh.create_trimesh_shape()
	base.add_child(skin)
	lane.add_child(base)

func plant_shoulder(game) -> void:
	viewer=game.body
	trail_host=game
	install_vintage_dressing(game.land)
	install_leaf_fall()
	await get_tree().physics_frame
	var space:=get_world_3d().direct_space_state
	# Continue the historical fern/grass placement sequence exactly.
	rng.seed=193939
	rng.state=8545040035053380935
	for kind in ["Fern","Grass"]:
		var fern:bool=kind=="Fern"
		var poses:Array[Transform3D]=[]
		var count:int=124 if fern else 84
		var attempts:=0
		while poses.size()<count and attempts<count*12:
			var side:float=-1. if attempts%2==0 else 1.
			attempts+=1
			var north:=rng.randf_range(-69.5,-45.0)
			var edge:float=rng.randf_range(2.78,5.25) if fern else rng.randf_range(3.25,5.85)
			var cove:float=.26*sin(north*.74+side*1.3)+.14*cos(north*1.42)
			var road:float=game.road_x(north)
			var x:float=road+side*(edge+cove)
			var clearance:float=2.70+.16*sin(north*.85) if fern else 3.16
			if absf(x-road)<clearance:continue
			var top:=Vector3(x,3.,-north)
			var ray:=PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*32.,1<<14)
			ray.exclude=[game.body.get_rid()]
			var hit:=space.intersect_ray(ray)
			if hit.is_empty() or Vector3(hit.normal).y<.72:continue
			var sc:=rng.randf_range(.67,1.42)
			var rot:=Basis(Vector3.UP,rng.randf()*TAU)
			var n:=Vector3(hit.normal).normalized()
			var surface:=Basis(Quaternion(Vector3.UP,n))*rot
			var h_mul:=.86 if fern else .76
			poses.append(Transform3D(surface.scaled_local(Vector3(sc,sc*h_mul,sc)),hit.position+n*.006))
		var groups:Dictionary={}
		for i in poses.size():
			var variant:=str(kind)+str(i%3)
			var key:=[variant,floori(poses[i].origin.z/8.)]
			if not groups.has(key):groups[key]=[]
			groups[key].append(poses[i])
		for key:Array in groups:
			var section:Array=groups[key]
			preload("res://carved_garden.gd").plant(self,key[0],section,section[0].origin)

func install_leaf_fall() -> void:
	var library:=preload("res://assets/v21e5/verge-litter.glb").instantiate()
	var leaf:=library.find_child("SasaLeaf3",true,false) as MeshInstance3D
	var blade:Mesh=leaf.mesh.duplicate()
	library.free()
	var coating:=ShaderMaterial.new();coating.shader=preload("res://bamboo_fall.gdshader")
	blade.surface_set_material(0,coating)
	var flow:=ParticleProcessMaterial.new()
	flow.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents=Vector3(4.5,.85,5.7)
	flow.direction=Vector3(.24,-.64,.43);flow.spread=52.
	flow.initial_velocity_min=.36;flow.initial_velocity_max=.81
	flow.gravity=Vector3(.042,-.29,.025);flow.damping_min=.13;flow.damping_max=.26
	flow.angular_velocity_min=-67.;flow.angular_velocity_max=107.;flow.particle_flag_rotate_y=true
	flow.turbulence_enabled=true;flow.turbulence_noise_strength=.49
	flow.turbulence_influence_min=.09;flow.turbulence_influence_max=.26
	flow.scale_min=.71;flow.scale_max=1.26
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color(.03,.6,.1),Color(.91,.88,.3)])
	var palette:=GradientTexture1D.new();palette.gradient=gradient
	flow.color_initial_ramp=palette
	drifting=GPUParticles3D.new();drifting.name="GroveLeafFall"
	drifting.layers=1<<18;drifting.amount=88;drifting.lifetime=5.6;drifting.preprocess=1.8
	drifting.local_coords=false;drifting.emitting=false;drifting.visible=false
	drifting.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drifting.visibility_aabb=AABB(Vector3(-10.,-12.,-12.),Vector3(20.,18.,24.))
	drifting.process_material=flow;drifting.draw_pass_1=blade;add_child(drifting)

func _process(_dt:float) -> void:
	if not drifting or not viewer:return
	var eye:Vector3=trail_host.scene_eye()
	var z:=eye.z
	var road:float=-6.4*smoothstep(43.,68.,z)
	var active:=z>=44. and z<=76. and absf(eye.x-road)<13. and eye.y<11.
	if active:
		drifting.global_position=Vector3(road,-3.8,z)
		if not drifting.emitting:
			drifting.visible=true;drifting.restart();drifting.emitting=true
	elif drifting.visible:
		drifting.emitting=false;drifting.visible=false
