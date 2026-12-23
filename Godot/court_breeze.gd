extends Node3D
const Carved=preload("res://carved_garden.gd")

var paper:Array[Node3D]=[]
var plaques:Array[Node3D]=[]
var density_mode:=1
var baked_petals:MultiMeshInstance3D

func set_density(mode:int) -> void:
	density_mode=clampi(mode,0,1)
	layers.density_changed(density_mode)
	RenderingServer.global_shader_parameter_set("petal_ground_fraction",0. if density_mode==0 else .58)
	for emitter in showers:
		emitter.visible=density_mode>0
		emitter.emitting=density_mode>0
	if baked_petals:
		var n:=baked_petals.multimesh.instance_count
		baked_petals.multimesh.visible_instance_count=0 if density_mode==0 else ceili(n*.58)

var showers:Array[GPUParticles3D]=[]
var lighting
var elapsed:=0.
var sakura_points:Array=[]
var blast_centers:Array[Vector3]=[]
var obstacles:Dictionary={}
var bamboo_cells:Dictionary={}
var wake_center:=Vector3.ZERO
var wake_power:=0.
var motes:=GPUParticles3D.new()
var cloth_panels:Array[MeshInstance3D]=[]
const FORECOURT=preload("res://assets/forecourt-garden.scn")

func setup(land:Node3D,layout:Dictionary,light,wind_materials:Array[ShaderMaterial]) -> void:
	lighting=light
	sakura_points=layout.get("court_sakura",[])
	var centers:Dictionary={}
	for tree:MeshInstance3D in land.find_children("Court sakura*","MeshInstance3D",true,false):
		if centers.has(tree.mesh):
			blast_centers.append(tree.to_global(centers[tree.mesh]));continue
		var canopy:=AABB()
		for surface in tree.mesh.get_surface_count():
			var ink:=tree.mesh.surface_get_material(surface)
			if not ink or not ink.resource_name.contains("sakura_raceme"):continue
			var part:=tree.mesh.surface_get_arrays(surface)
			var verts:PackedVector3Array=part[Mesh.ARRAY_VERTEX]
			var local:=AABB(verts[0],Vector3.ZERO)
			for v in verts:local=local.expand(v)
			canopy=local if canopy.size==Vector3.ZERO else canopy.merge(local)
		var bounds:=tree.mesh.get_aabb()
		centers[tree.mesh]=canopy.get_center() if canopy.has_volume() else bounds.get_center()+Vector3.UP*bounds.size.y*.13
		blast_centers.append(tree.to_global(centers[tree.mesh]))
	for i in layout.trees.size():
		var t:Array=layout.trees[i]
		if float(t[1])<74.76:register_post(t[0],layout.tree_floor[i],-float(t[1]),8.)
	for t:Array in layout.hill_trunks:register_post(t[0],t[2],-float(t[1]),t[3])
	for t:Array in layout.bamboo_stems:
		register_post(t[0],t[2],-float(t[1]),t[3])
		var stem:=Vector4(t[0],t[2],-float(t[1]),t[3])
		var cell:=Vector2i(floori(stem.x/4.),floori(stem.z/4.))
		if not bamboo_cells.has(cell):bamboo_cells[cell]=[]
		bamboo_cells[cell].append(t)
	for t:Array in layout.lamps:register_post(t[0],get_parent().surface(t[1]),-float(t[1]),2.46*float(t[2])/.44)
	for side in [-1,1]:register_post(side*2.36,0.,-float(layout.gate_y),4.30)
	for t:Array in sakura_points:register_post(t[0],t[2],-float(t[1]),5.*float(t[3]))
	# Short split cloths hang from the rear beam, clear of the altar and doorway.
	for side in [-1.,1.]:
		var panel:=MeshInstance3D.new()
		var cut:=QuadMesh.new();cut.size=Vector2(.52,.49)
		cut.subdivide_width=14;cut.subdivide_depth=10
		var fabric:=ShaderMaterial.new();fabric.shader=preload("res://altar_cloth.gdshader")
		fabric.set_shader_parameter("fold_phase",1.7*side)
		panel.mesh=cut;panel.material_override=fabric
		add_child(panel);panel.position=Vector3(2.18*side,3.86,-20.93)
		cloth_panels.append(panel)
	var pollen:=ParticleProcessMaterial.new()
	pollen.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX;pollen.emission_box_extents=Vector3(2.5,1.0,1.45)
	pollen.direction=Vector3(.74,.19,.2);pollen.gravity=Vector3(.014,.008,0.)
	pollen.initial_velocity_min=.026;pollen.initial_velocity_max=.13;pollen.spread=46.
	motes.amount=19;motes.lifetime=5.;motes.local_coords=true;motes.preprocess=3.;motes.process_material=pollen
	var mote:=QuadMesh.new();mote.size=Vector2(.009,.009)
	var dust:=StandardMaterial3D.new();dust.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;dust.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;dust.albedo_color=Color(1.,.87,.67,.32)
	mote.material=dust;motes.draw_pass_1=mote;motes.layers=1<<18
	motes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(motes);motes.position=Vector3(-.40,2.42,-15.3)
	var batches:Dictionary={}
	for ob:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		var label:=String(ob.name).to_lower()
		if "shide " in label and "folded white" in label:paper.append(ob)
		elif label.begins_with("ema pendant"):plaques.append(ob)
		elif "tumbled granite" in label or "woodland drift" in label:
			var p:=ob.global_position
			var id:=[floori(p.x/11.),floori(p.z/11.),ob.mesh,ob.get_surface_override_material(0)]
			if not batches.has(id):batches[id]=[]
			batches[id].append(ob)
	var shared:Dictionary={}
	for nodes:Array in batches.values():
		if nodes.size()<3:continue
		var first:MeshInstance3D=nodes[0]
		var inst:=MultiMeshInstance3D.new()
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		var material_key:=[first.mesh,first.get_surface_override_material(0)]
		if not shared.has(material_key):
			var surface_mesh:=first.mesh.duplicate(false) as Mesh
			for surface in surface_mesh.get_surface_count():
				var mat:=first.get_surface_override_material(surface)
				if mat:surface_mesh.surface_set_material(surface,mat)
			shared[material_key]=surface_mesh
		mm.mesh=shared[material_key];mm.instance_count=nodes.size()
		var origin:=first.global_position
		inst.multimesh=mm;inst.name="Garden batch";add_child(inst);inst.global_position=origin
		for i in nodes.size():
			var ob:MeshInstance3D=nodes[i];var tr:=ob.global_transform
			tr.origin-=origin;mm.set_instance_transform(i,tr);ob.hide();ob.queue_free()
	var groups:Dictionary={}
	for site:Array in layout.groundcover_sites:
		var form:=int(site[0])
		var pos:=Vector3(site[1],site[2],site[3])
		var cell:=Vector3i(floori(pos.x/12.),floori(pos.z/12.),form)
		var up:=Vector3(-float(site[7]),1.,-float(site[8])).normalized()
		var align:=Basis(Quaternion(Vector3.UP,up))
		var axes:=align*Basis(Vector3.UP,site[4])*Basis.from_scale(Vector3(site[5],site[6],site[5]))
		if not groups.has(cell):groups[cell]=[]
		groups[cell].append(Transform3D(axes,pos))
	for cell:Vector3i in groups:
		var form:=("Fern"+str(cell.z)) if cell.z<3 else ("Grass"+str((cell.z-3)%3))
		var origin:=Vector3((cell.x+.5)*12.,0.,(cell.y+.5)*12.)
		Carved.plant(self,form,groups[cell],origin)
	var garden:=FORECOURT.instantiate()
	add_child(garden)
	for colony:MultiMeshInstance3D in garden.get_children():
		var label:=String(colony.name)
		if label=="petal":
			var clean:Array[Transform3D]=[]
			var sample_rng:=RandomNumberGenerator.new();sample_rng.seed=16402
			for i in colony.multimesh.instance_count:
				var tr:=colony.multimesh.get_instance_transform(i)
				var pos:=colony.to_global(tr.origin)
				if get_parent().weather_fx.roof_height(pos)>pos.y+.15:continue
				if absf(pos.x)<1.72 and pos.z> -15. and pos.z<11.:continue
				clean.append(tr)
			# Spread the visible quarter across the whole court, even when the bake grouped petals by tree.
			for i in range(clean.size()-1,0,-1):
				var j:=sample_rng.randi_range(0,i);var tmp:=clean[i];clean[i]=clean[j];clean[j]=tmp
			var petals:=MultiMesh.new();petals.transform_format=MultiMesh.TRANSFORM_3D
			petals.mesh=colony.multimesh.mesh;petals.instance_count=clean.size()
			for i in clean.size():petals.set_instance_transform(i,clean[i])
			colony.multimesh=petals;baked_petals=colony;set_density(density_mode)
		if label in ["fieldstone","riverstone"]:
			# The five guide stones are the final records in the original forecourt bake.
			# Their replacements live in carved-sites at the same surveyed centres.
			colony.multimesh.visible_instance_count=colony.multimesh.instance_count-(2 if label=="fieldstone" else 3)
			colony.multimesh.mesh=Carved.meshes["Stone2" if label=="fieldstone" else "Stone5"]
		elif label in ["soft_grass","sedge"]:
			var rows:Array=[]
			for i in colony.multimesh.instance_count:
				var pose:=colony.global_transform*colony.multimesh.get_instance_transform(i)
				if absf(pose.origin.x)<16. and pose.origin.z>=-16. and pose.origin.z<=25.:continue
				rows.append(pose)
			if not rows.is_empty():Carved.plant(self,"Grass0" if label=="soft_grass" else "Grass2",rows,Vector3.ZERO)
			colony.hide();colony.queue_free()
	for other:MultiMeshInstance3D in garden.get_children():
		if other.is_queued_for_deletion():continue
		var original:=other.multimesh.mesh.surface_get_material(0) as ShaderMaterial
		if original and not wind_materials.has(original):wind_materials.append(original)
	add_child(layers);layers.install(get_parent(),layout.lamps)
	var canopies:Dictionary={}
	for point:Array in sakura_points:
		var foot:=Vector3(point[0],point[2],-float(point[1]))
		layers.add_tree(foot,point[3])
		var cell:=Vector3i(floori(foot.x/22.),floori(foot.y/.75),floori(foot.z/24.))
		if not canopies.has(cell):canopies[cell]=[]
		canopies[cell].append(Vector4(foot.x,foot.y,foot.z,point[3]))
	for trees:Array in canopies.values():add_canopy_shower(trees)

var layers:=preload("res://cherry_layers.gd").new()
var falling_mesh:ArrayMesh
func add_petal_shower(foot:Vector3,crown_scale:float) -> void:
	blast_centers.append(foot+Vector3.UP*(5.2*crown_scale))
	layers.add_tree(foot,crown_scale)
	add_canopy_shower([Vector4(foot.x,foot.y,foot.z,crown_scale)])

func add_canopy_shower(trees:Array) -> void:
	var origin:=Vector3.ZERO
	for pt:Vector4 in trees:origin+=Vector3(pt.x,pt.y+4.12*pt.w,pt.z)
	origin/=trees.size()
	var box:=AABB(Vector3.ZERO,Vector3(.1,.1,.1))
	var spawn:=Image.create_empty(trees.size()*64,1,false,Image.FORMAT_RGBAF)
	var rng:=RandomNumberGenerator.new()
	rng.seed=7732+int(trees[0].x*53.)
	for i in trees.size():
		var tree:Vector4=trees[i]
		var c:=Vector3(tree.x,tree.y+4.12*tree.w,tree.z)-origin
		box=box.expand(c-Vector3(6.,10.,6.)).expand(c+Vector3(10.,6.,8.))
		for j in 64:
			var offset:=Vector3(rng.randf_range(-2.65,2.65),rng.randf_range(-1.12,1.12),rng.randf_range(-2.48,2.48))*tree.w+c
			spawn.set_pixel(i*64+j,0,Color(offset.x,offset.y,offset.z,1.))
	if not falling_mesh:falling_mesh=petal_mesh()
	var emitter:=GPUParticles3D.new()
	emitter.layers=1<<18;emitter.name="Sakura fall"
	emitter.amount=105*trees.size();emitter.lifetime=7.8;emitter.preprocess=6.2;emitter.local_coords=false
	emitter.visibility_aabb=box
	var flow:=ParticleProcessMaterial.new()
	flow.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	flow.emission_point_texture=ImageTexture.create_from_image(spawn)
	flow.emission_point_count=spawn.get_width()
	flow.direction=Vector3(.81,-.33,.39);flow.spread=38.
	flow.initial_velocity_min=.29;flow.initial_velocity_max=.85
	flow.gravity=Vector3(.105,-.335,.049);flow.damping_min=.095;flow.damping_max=.23
	flow.angular_velocity_min=-86.;flow.angular_velocity_max=117.
	flow.particle_flag_rotate_y=true;flow.scale_min=1.41;flow.scale_max=2.77
	flow.turbulence_enabled=true;flow.turbulence_noise_strength=.63
	flow.turbulence_influence_min=.065;flow.turbulence_influence_max=.21
	emitter.process_material=flow;emitter.draw_pass_1=falling_mesh
	emitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter);emitter.position=origin
	emitter.set_instance_shader_parameter("root_height",trees[0].y)
	emitter.set_instance_shader_parameter("crown_seed",fposmod(origin.x*.37+origin.z*.19,1.))
	showers.append(emitter)

func petal_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline:=PackedVector3Array([Vector3(0,.002,.019),Vector3(-.006,.001,.010),Vector3(-.012,.002,.002),Vector3(-.014,.003,-.007),Vector3(-.013,.0035,-.013),Vector3(-.009,.004,-.018),Vector3(-.004,.004,-.0185),Vector3(0,.003,-.0148),Vector3(.005,.004,-.019),Vector3(.010,.004,-.0175),Vector3(.014,.003,-.013),Vector3(.015,.0026,-.006),Vector3(.013,.002,.003),Vector3(.007,.001,.012)])
	# A few blossoms leave the branch with two petals still joined at the stem.
	var stem:=outline[0]
	var opening:=Basis(Vector3.UP,-.93)*Basis(Vector3.FORWARD,.58)
	for petal in 2:
		for i in outline.size():
			for p:Vector3 in [Vector3(0,-.001,0),outline[(i+1)%outline.size()],outline[i]]:
				st.set_uv(Vector2(p.x/.032+.5,clampf((.019-p.z)/.038,0.,1.)))
				var n:=Vector3(-p.x*13.,1.,-p.z*4.).normalized()
				st.set_normal(n if petal==0 else opening*n)
				st.set_color(Color(1. if petal==0 else 0.,1.,1.))
				st.add_vertex(p if petal==0 else stem+opening*(p-stem)*.84)
	var mat:=ShaderMaterial.new();mat.shader=preload("res://cherry_petal.gdshader")
	mat.set_shader_parameter("petal_roof",preload("res://assets/weather-height.png"))
	st.set_material(mat);return st.commit()

func register_post(x:float,y:float,z:float,height:float) -> void:
	var cell:=Vector2i(floori(x/6.),floori(z/6.))
	if not obstacles.has(cell):obstacles[cell]=[]
	obstacles[cell].append(Vector4(x,y,z,height))

func bamboo_pressure(p:Vector3,radius:float) -> Vector3:
	var cell:=Vector2i(floori(p.x/4.),floori(p.z/4.))
	var push:=Vector3.ZERO
	for dx in range(-1,2):
		for dz in range(-1,2):
			for stem:Array in bamboo_cells.get(cell+Vector2i(dx,dz),[]):
				if p.y<float(stem[2])-.25 or p.y>float(stem[2])+float(stem[3])+1.:continue
				var h:=clampf((p.y-float(stem[2]))/float(stem[3]),0.,1.)
				var cane:=preload("res://bamboo_verge.gd").stem_point(stem,h)
				var delta:=Vector3(p.x-cane.x,0.,p.z-cane.z)
				var d:=delta.length()
				if d<radius:push+=delta/maxf(.02,d)*(radius-d)+Vector3.UP*(radius-d)*.27
	return push.limit_length(radius)

func nearest_post(p:Vector3) -> Vector3:
	var cell:=Vector2i(floori(p.x/6.),floori(p.z/6.))
	var result:=Vector3.INF
	var best:=25.
	for dx in range(-1,2):
		for dz in range(-1,2):
			for post:Vector4 in obstacles.get(cell+Vector2i(dx,dz),[]):
				var at:=Vector3(post.x,clampf(p.y,post.y,post.y+post.w),post.z)
				var distance:=p.distance_squared_to(at)
				if distance<best:best=distance;result=at
	return result

func near_blossoms(p:Vector3) -> bool:
	for t:Array in sakura_points:
		if p.distance_squared_to(Vector3(t[0],t[2]+3.,-float(t[1])))<55.:return true
	return false

func local_wind(p:Vector3) -> float:
	return wake_power*(1.-smoothstep(1.2,8.8,p.distance_to(wake_center)))

func _physics_process(dt:float) -> void:
	if not lighting:return
	elapsed+=dt
	var active_view:=get_viewport().get_camera_3d()
	motes.visible=active_view!=null and active_view.global_position.distance_squared_to(motes.global_position)<100. and lighting.time_mix.w<.55
	motes.emitting=motes.visible
	var wet:float=lighting.precipitation.length()
	var breeze:float=(.83+.37*sin(elapsed*.39))*(1.+.42*wet)
	for panel in cloth_panels:
		panel.material_override.set_shader_parameter("gust",local_wind(panel.global_position))
	for i in paper.size():
		var kick:=local_wind(paper[i].global_position)
		paper[i].rotation.x=breeze*(.075*sin(elapsed*1.79+i*.54)+.035*sin(elapsed*3.11+i*.93))+kick*(.24+.12*sin(elapsed*12.+i*.8))
		paper[i].rotation.z=.037*sin(elapsed*1.25+.8*i)
		var cord=get_parent().prayer_ropes
		if cord.awake:
			paper[i].rotation.x+=.39*cord.displacement[0].z+.038*cord.velocity[0].z
	for i in plaques.size():
		plaques[i].rotation.x=-.018+breeze*(.042*sin(elapsed*1.57+i*.63)+.019*sin(elapsed*2.38+i))+.18*local_wind(plaques[i].global_position)*sin(elapsed*8.6+i)
		plaques[i].rotation.z=.023*sin(elapsed*1.12+i*.58)
	for i in showers.size():
		var emitter:=showers[i]
		var eye:=get_viewport().get_camera_3d()
		var depth:=eye.global_position.distance_to(emitter.global_position) if eye else 0.
		emitter.visible=density_mode>0 and depth<58.;emitter.emitting=emitter.visible
		if not emitter.visible:continue
		var breeze_wave:=(.48+.51*smoothstep(-.44,.75,sin(elapsed*.72+i*.82)))*(1.-smoothstep(34.,58.,depth))
		var rain:float=maxf(lighting.wetness,lighting.precipitation.x*.67)
		var rain_flow:=lerpf(1.,.095,smoothstep(.015,.46,rain))
		emitter.amount_ratio=clampf(breeze_wave-.56*lighting.precipitation.y,.13,1.)*rain_flow*.62
