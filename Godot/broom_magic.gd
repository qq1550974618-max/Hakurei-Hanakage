extends MeshInstance3D

const COLOURS=[Color(1.,.70,.19),Color(.62,.32,1.),Color(.21,.70,1.)]
const TIP:=Vector3(.013,.562,-1.50)
var geometry:=ImmediateMesh.new()
var dust:Array[Dictionary]=[]
var rings:Array[Dictionary]=[]
var jump_rings:=0
var brush:Node3D
var rider:Node3D
var smoke:=CPUParticles3D.new()
var gleam_age:=1.
var rng:=RandomNumberGenerator.new()
var drawing:=false
const LEAF_LIMIT:=640
var canopy:=preload("res://canopy_drift.gd").new()
var powder:=preload("res://broom_weather.gd").new()
var airflow_lens:=MeshInstance3D.new()
var air_glass:=ShaderMaterial.new()
var leaf_mesh:=MultiMesh.new()
var leaf_buffer:=PackedFloat32Array()
var wave_pool:Array[MeshInstance3D]=[]
var sound_rings:Array[Dictionary]=[]
var swept:=ImmediateMesh.new()
var swept_mat:=ShaderMaterial.new()
var swept_path:Array[Transform3D]=[]
var path_clock:=0.
var next_wave:=0
var petals:=preload("res://loose_petals.gd").new()
const PETAL_BANDS=[Color("#96ba67"),Color("#f090b4"),Color("#e7507b"),Color("#b996ce"),Color("#f3a487"),Color("#ffe6e3"),Color("#ffbd2e")]
var swirl_clock:=0.
var previous_source:=Vector3.INF
var ghost_wait:=0.
var wave_count:=0
var overtaken:=0

func install(owner_body:Node3D) -> void:
	rng.seed=18393
	rider=owner_body
	add_child(powder)
	mesh=geometry
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb=AABB(Vector3(-175,-60,-265),Vector3(350,190,410))
	var material:=ShaderMaterial.new()
	material.shader=preload("res://dash_star.gdshader")
	material_override=material
	smoke.amount=18;smoke.lifetime=.32;smoke.one_shot=true;smoke.explosiveness=.93
	smoke.local_coords=false;smoke.spread=32.;smoke.gravity=Vector3.UP*.31
	smoke.initial_velocity_min=.5;smoke.initial_velocity_max=1.75
	smoke.scale_amount_min=.36;smoke.scale_amount_max=.84
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.20,.62,1.])
	ramp.colors=PackedColorArray([Color(.83,.76,.68,0.),Color(.89,.82,.71,.14),Color(.78,.75,.77,.085),Color(.68,.74,.78,0.)])
	smoke.color_ramp=ramp
	var fade:=Gradient.new();fade.set_color(1,Color(1,1,1,0))
	var haze:=GradientTexture2D.new();haze.gradient=fade;haze.fill=GradientTexture2D.FILL_RADIAL;haze.fill_from=Vector2(.5,.5);haze.fill_to=Vector2(.99,.5)
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;mat.vertex_color_use_as_albedo=true;mat.albedo_texture=haze
	var quad:=QuadMesh.new();quad.size=Vector2(.31,.23);quad.material=mat
	smoke.mesh=quad;smoke.emitting=false;add_child(smoke)

func setup_air(broom:Node3D) -> void:
	# Open side panels follow the shaft. Their end and side edges both fade to zero.
	var corners:=[Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]
	var lens:=SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		for rib in 10:
			for arc in 8:
				for corner:Vector2i in corners:
					var u:float=(rib+corner.x)/10.
					var v:float=(arc+corner.y)/8.
					var theta:=lerpf(-1.12,1.22,v)
					var radius:=.048+.106*sin(u*PI)
					var pt:=Vector3(side*cos(theta)*radius,.845+sin(theta)*radius,1.11-u*.79)
					lens.set_uv(Vector2(u,v));lens.add_vertex(pt)
	airflow_lens.mesh=lens.commit()
	air_glass.shader=preload("res://air_refraction.gdshader")
	airflow_lens.material_override=air_glass
	airflow_lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	broom.add_child(airflow_lens);airflow_lens.hide()

	var stream:=MeshInstance3D.new()
	stream.mesh=swept;swept_mat.shader=preload("res://wake_core.gdshader")
	stream.material_override=swept_mat
	stream.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)
	var circle:=SurfaceTool.new();circle.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 80:
		for corner:Vector2i in corners:
			var t:float=(i+corner.x)/80.
			circle.set_uv(Vector2(t,corner.y));circle.add_vertex(Vector3(cos(t*TAU),sin(t*TAU),0.))
	var annulus:=circle.commit()
	var mist:=ShaderMaterial.new();mist.shader=preload("res://air_ripple.gdshader")
	for i in 10:
		var wave:=MeshInstance3D.new();wave.mesh=annulus;wave.material_override=mist
		wave.custom_aabb=AABB(Vector3(-4.,-4.,-.55),Vector3(8.,8.,1.1))
		wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wave);wave.hide();wave_pool.append(wave)
	var lamina:=SurfaceTool.new();lamina.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half in 2:
		for corner:Vector2i in corners:
			var x:float=(half+corner.x)*.5
			lamina.set_uv(Vector2(x,corner.y));lamina.set_normal(Vector3(.30 if half==0 else -.30,0.,.95))
			lamina.add_vertex(Vector3(x-.5,corner.y-.5,.13*(1.-absf(2.*x-1.))))
	var leaf:=lamina.commit()
	var paint:=ShaderMaterial.new();paint.shader=preload("res://vortex_leaf.gdshader")
	leaf.surface_set_material(0,paint)
	leaf_mesh.transform_format=MultiMesh.TRANSFORM_3D;leaf_mesh.use_colors=true
	leaf_mesh.mesh=leaf;leaf_mesh.instance_count=LEAF_LIMIT+canopy.RESERVE;leaf_mesh.visible_instance_count=0
	leaf_buffer.resize((LEAF_LIMIT+canopy.RESERVE)*16)
	petals.setup(LEAF_LIMIT+canopy.RESERVE)
	var batch:=MultiMeshInstance3D.new();batch.multimesh=leaf_mesh
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(batch)

func swept_trail(dt:float,mounted:bool,broom:Node3D,power:float,travel_m:float) -> void:
	if not mounted or power<.055:
		if not swept_path.is_empty():
			swept.clear_surfaces();swept_path.clear()
		path_clock=0.
		return
	var frame:=broom.global_transform.orthonormalized()
	frame.origin=broom.to_global(TIP)
	path_clock+=dt
	if not swept_path.is_empty() and frame.origin.distance_squared_to(swept_path[0].origin)>25.:swept_path.clear()
	if path_clock>=.016 or swept_path.is_empty():
		swept_path.push_front(frame);path_clock=fmod(path_clock,.016)
		if swept_path.size()>37:swept_path.pop_back()
	swept.clear_surfaces()
	if swept_path.size()<3:return
	swept_mat.set_shader_parameter("power",power*.84)
	swept_mat.set_shader_parameter("travel_m",travel_m)
	# One open tapered volume follows the recorded tail trajectory when the rider turns.
	var rings:=mini(20,swept_path.size())
	for facet in 10:
		swept.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in rings:
			var t:=float(j)/float(rings-1)
			var mark:=swept_path[j]
			var radius:float=(.14+.13*sin(PI*t))*pow(1.-t,.72)
			for edge in 2:
				var angle:float=TAU*(facet+edge)/10.
				var radial:Vector3=mark.basis.x*cos(angle)+mark.basis.y*sin(angle)
				swept.surface_set_uv(Vector2(t,(facet+edge)/10.))
				swept.surface_set_normal(radial)
				swept.surface_add_vertex(mark.origin+radial*radius)
		swept.surface_end()

func draw_charge(velocity:Vector3) -> void:
	if not brush:return
	var tip:=brush.to_global(Vector3(0.,.78,.78))
	for i in 32:
		var theta:=TAU*i/32.
		var radial:=brush.global_basis.x*cos(theta)+brush.global_basis.y*sin(theta)
		var displacement:=radial*(.74+.20*sin(theta*3.))-brush.global_basis.z*.34
		add_star(tip+displacement,velocity-displacement/.18,.195,.034+.012*(i%3),Color(1.,.92,.70,.96))

func star_nucleus(progress:float,velocity:Vector3) -> void:
	if not brush:return
	var t:=clampf(progress,0.,1.)
	var tip:=brush.to_global(Vector3(0.,.78,.78))
	var radius:=lerpf(.36,.016,smoothstep(0.,.95,t))
	var phi:=t*TAU*2.1
	for i in 2:
		var a:=phi+i*PI
		var offset:Vector3=(brush.global_basis.x*cos(a)+brush.global_basis.y*sin(a))*radius
		add_star(tip+offset,velocity-offset*9.,.060,.022+.042*t,Color(1.,.86,.48,.90))
	if progress>=.82:add_star(tip,velocity,.055,.092,Color(1.,.98,.82,.96))

func pressure_wave(velocity:Vector3,double_ring:bool,delay:=0.) -> void:
	if not brush:return
	var n:=velocity.normalized() if velocity.length_squared()>.04 else brush.global_basis.z.normalized()
	var pos:=brush.to_global(Vector3(0.,.92,.68))
	for tier in (2 if double_ring else 1):
		var wave:=wave_pool[next_wave];next_wave=(next_wave+1)%wave_pool.size()
		wave.hide();wave.global_position=pos-n*.26*tier
		wave.look_at(wave.global_position-n,Vector3.UP if absf(n.y)<.95 else Vector3.RIGHT)
		wave.set_instance_shader_parameter("radius_m",3.10+.65*tier if double_ring else rng.randf_range(1.95,2.54))
		wave.set_instance_shader_parameter("width_m",.48+.06*tier if double_ring else .078)
		wave.set_instance_shader_parameter("strength",.74 if double_ring else .22)
		wave.set_instance_shader_parameter("seed",rng.randf()*TAU)
		sound_rings.append({"node":wave,"age":-delay-tier*.032,"life":.36 if double_ring else .40})
	wave_count+=1

func ghost_stars(velocity:Vector3) -> void:
	var p:=brush.to_global(Vector3(0.,.77,-.72));var axis:=velocity.normalized()
	for i in 14:
		var spread:=Vector3(rng.randf_range(-.30,.30),rng.randf_range(-.22,.26),rng.randf_range(-.26,.26))
		add_star(p-axis*(i*.24)+spread,axis*(2.2-i*.15)+spread,.24+i*.036,.038+.054*(1.-float(i)/14.),Color(1.,.88,.54,.78-.04*i))
	ghost_wait=.15

func release_swirl(velocity:Vector3) -> void:
	if brush:overtaken+=petals.release(brush.global_position,velocity)
	if brush:
		pressure_wave(velocity,false)
		for i in 6:
			add_star(brush.to_global(Vector3(rng.randf_range(-.48,.48),.83,-.55)),velocity*1.09+Vector3.UP*.6,.59,.028,Color(1.,.89,.64,.48))

func air_debris(dt:float,at:Vector3,velocity:Vector3,power:float,blossom:bool,among_plants:bool,turn:float,band:=-1,clearance:=1.,coating:=0.) -> void:
	if previous_source.is_finite() and at.distance_squared_to(previous_source)>900.:
		petals.live=0;petals.field_count=0;petals.canopy_count=0;petals.free_count=0
		swirl_clock=0.
	previous_source=at
	ghost_wait=maxf(0.,ghost_wait-dt)
	if power>.65 and ghost_wait<=0.:ghost_stars(velocity)
	var speed:=velocity.length()
	var field_flight:=band>=0 and clearance<=2.6
	var lift:=among_plants and ((field_flight and speed>3.) or (band<0 and power>.38 and speed>5.2))
	var cruise:=smoothstep(3.,13.,speed)
	var axis:=Vector3(velocity.x,0.,velocity.z).normalized()
	if axis.length_squared()<.1:axis=Vector3.FORWARD
	var side:=axis.cross(Vector3.UP)
	if lift:
		var target:=LEAF_LIMIT if field_flight else 128
		swirl_clock+=dt*(lerpf(265.,350.,cruise) if field_flight else 65.)
		var births:=mini(int(swirl_clock),maxi(0,target-petals.field_count))
		swirl_clock=fmod(swirl_clock,1.)
		for i in births:
			var flower:=blossom and rng.randf()<.85
			if coating>.45 and not flower:continue
			var tint:Color=PETAL_BANDS[clampi(band,1,6)] if flower else PETAL_BANDS[0]
			tint=tint.lerp(Color("#ffe8de") if flower else Color("#73944f"),rng.randf_range(.05,.40))
			var lateral:=rng.randf_range(-2.25,2.25)
			var place:=at+axis*rng.randf_range(-.95,1.25)+side*lateral
			place.y=at.y-clearance+rng.randf_range(.12,.38)
			if flower and band>0 and absf(place.x+158.)<32. and absf(place.z+230.)<13.34:
				if preload("res://field_layout.gd").in_sun_patch(place.x,place.z):
					tint=PETAL_BANDS[6].lerp(Color("#ffec95"),rng.randf_range(.05,.42))
					place.y+=.56
				elif band==6:tint=PETAL_BANDS[1]
			# Slipstream entrainment: lifted petals initially match rider speed and glide alongside Marisa!
			var v:=velocity*rng.randf_range(.94,1.08)+side*(signf(lateral)*rng.randf_range(.60,1.80))+Vector3.UP*rng.randf_range(1.65,3.20)
			var lift_sec:=rng.randf_range(.55,.95) if field_flight else rng.randf_range(.32,.52)
			petals.emit(place,v,tint.srgb_to_linear(),rng.randf_range(.062,.084),.84 if flower else .46,lift_sec,rng.randf_range(2.25,3.15),rng.randf()*TAU,0)
	else:swirl_clock=0.
	petals.advance(dt,leaf_mesh,at,coating,leaf_buffer,velocity)

func add_star(pos:Vector3,vel:Vector3,life:float,size_m:float,colour:Color,spiral:=false) -> void:
	dust.append({"pos":pos,"vel":vel,"age":0.,"life":life,"size":size_m,"colour":colour,"angle":rng.randf_range(0.,TAU),"spin":rng.randf_range(-4.2,4.2),"spiral":spiral})

func cue(gesture:String,loose_dust:=false) -> void:
	if not brush:return
	var axis:=brush.global_basis.z.normalized()
	var pos:=rider.global_position
	match gesture:
		"jump":
			jump_rings+=1
			pos+=Vector3.UP*.028
			rings.append({"p":pos,"n":Vector3.UP,"age":0.,"life":.34,"radius":.30})
			for i in 9:
				var angle:=TAU*(i+rng.randf_range(-.22,.22))/9.
				var out:=Vector3(cos(angle),0.,sin(angle))
				add_star(pos+out*.085,out*rng.randf_range(.18,.47)+Vector3.UP*rng.randf_range(.56,1.24),rng.randf_range(.25,.46),rng.randf_range(.023,.052),Color(1.,.93,.78))
		"mount":
			gleam_age=0.
			pos+=Vector3.UP*.58
			rings.append({"p":pos,"n":Vector3.UP,"age":0.,"life":.48,"radius":.74})
			for i in 22:
				add_star(pos,Vector3.ZERO,.33+.11*(i%4),.033+.014*(i%3),COLOURS[0].lerp(Color.WHITE,(i%3)*.16),true)
				dust[-1].angle=TAU*i/22.
		"release":
			pos=brush.to_global(TIP)
			smoke.global_position=pos;smoke.direction=-axis;smoke.restart();smoke.emitting=true
			for i in 22:
				var drift:=-axis*rng.randf_range(.6,2.7)+Vector3(rng.randf_range(-.8,.8),rng.randf_range(-.28,.95),rng.randf_range(-.5,.5))
				add_star(pos+drift*.07,drift,rng.randf_range(.19,.36),rng.randf_range(.022,.060),COLOURS[i%3].lerp(COLOURS[0],.68))
		"land":
			pos+=Vector3.UP*.025
			if loose_dust:
				smoke.global_position=pos
				smoke.direction=Vector3.UP
				smoke.restart();smoke.emitting=true
			rings.append({"p":pos,"n":Vector3.UP,"age":0.,"life":.36,"radius":.47})
			for i in 12:
				var dir:=Vector3(cos(TAU*i/12.),0.,sin(TAU*i/12.))
				add_star(pos+dir*.065,dir*rng.randf_range(.52,1.46)+Vector3.UP*rng.randf_range(.4,1.1),rng.randf_range(.20,.35),rng.randf_range(.018,.038),COLOURS[0])

func triangle(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color) -> void:
	if not drawing:geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES);drawing=true
	geometry.surface_set_color(ca);geometry.surface_add_vertex(a)
	geometry.surface_set_color(cb);geometry.surface_add_vertex(b)
	geometry.surface_set_color(cc);geometry.surface_add_vertex(c)

func tick(dt:float) -> void:
	if not brush:return
	gleam_age+=dt
	geometry.clear_surfaces();drawing=false
	var camera:=get_viewport().get_camera_3d()
	if not camera:return
	var right:=camera.global_basis.x;var up:=camera.global_basis.y
	for i in range(dust.size()-1,-1,-1):
		var d:=dust[i];d.age+=dt
		var t:float=d.age/d.life
		if t>=1.:dust.remove_at(i);continue
		var center:Vector3=d.pos+d.vel*d.age+Vector3.DOWN*.74*d.age*d.age
		if d.spiral:
			var angle:float=d.angle+2.8*t
			center=rider.global_position+Vector3.UP*(.38+.54*t)+Vector3(cos(angle),0.,sin(angle))*(.72*(1.-t)+.07)
		var tint:Color=d.colour;tint.a*=.79*(1.-smoothstep(.55,1.,t))
		var core:=tint.lightened(.47)
		var arms:=4 if i%3==0 else 5
		var scale:float=d.size*(1.-.62*t)
		for j in 2*arms:
			var aa:float=d.angle+d.spin*d.age+PI*j/arms
			var ab:=aa+PI/arms
			var a:=center+(cos(aa)*right+sin(aa)*up)*scale*(.35 if j%2 else 1.)
			var b:=center+(cos(ab)*right+sin(ab)*up)*scale*(1. if j%2 else .35)
			triangle(center,a,b,core,tint,tint)
	for i in range(sound_rings.size()-1,-1,-1):
		var wave:=sound_rings[i];wave.age+=dt
		if wave.age<0.:continue
		if wave.age>=wave.life:
			wave.node.hide();sound_rings.remove_at(i)
		else:
			wave.node.show();wave.node.set_instance_shader_parameter("life",wave.age/wave.life)
	for i in range(rings.size()-1,-1,-1):
		var ring:=rings[i];ring.age+=dt
		if ring.age<0.:continue
		var t:float=ring.age/ring.life
		if t>=1.:rings.remove_at(i);continue
		var n:Vector3=ring.n;var h:=n.cross(Vector3.UP if absf(n.y)<.92 else Vector3.RIGHT).normalized();var v:=n.cross(h)
		var p:Vector3=ring.p;var radius:float=ring.radius*(.10+.90*(1.-pow(1.-t,2.)))
		var tint:Color=ring.get("colour",Color(1.,.77,.32,.66));tint.a*=1.-t
		var clear:=Color(tint.r,tint.g,tint.b,0.)
		for j in 48:
			var a:Vector3=h*cos(TAU*j/48.)+v*sin(TAU*j/48.)
			var b:Vector3=h*cos(TAU*(j+1)/48.)+v*sin(TAU*(j+1)/48.)
			var inner:=radius-.029*(1.-t)
			triangle(p+a*inner,p+b*inner,p+b*radius,clear,clear,tint)
			triangle(p+a*inner,p+b*radius,p+a*radius,clear,tint,tint)
	if drawing:geometry.surface_end()

