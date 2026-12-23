extends Node3D

const DEPTH_COUNT:=3
var density_mode:=1
var ground_batches:Array[MultiMeshInstance3D]=[]

func density_changed(mode:int) -> void:
	density_mode=clampi(mode,0,1)
	for batch in ground_batches:
		var n:=batch.multimesh.instance_count
		batch.multimesh.visible_instance_count=0 if density_mode==0 else ceili(n*.58)

var trees:Array[Vector4]=[]
var beds:Dictionary={}
var clouds:Dictionary={}
var near_layer:=MultiMeshInstance3D.new()
var soft:=ShaderMaterial.new()
var eye_petals:Array[Vector3]=[]
var rng:=RandomNumberGenerator.new()
var age:=0.
var face:Node3D
var actor:Node3D
var lamp_sites:Array

func install(game:Node3D,lamps:Array) -> void:
	actor=game;face=game.body;lamp_sites=lamps
	rng.seed=138033
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	soft.shader=preload("res://petal_depth.gdshader")
	quad.material=soft
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=quad;mm.instance_count=DEPTH_COUNT
	for i in DEPTH_COUNT:
		mm.set_instance_custom_data(i,Color(rng.randf(),0.,0.));eye_petals.append(Vector3.INF)
	near_layer.layers=1<<18;near_layer.multimesh=mm;near_layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(near_layer);near_layer.hide()
	# Collision bodies have entered the space before the first planting query.
	await get_tree().physics_frame
	await get_tree().physics_frame
	plant()

func add_tree(p:Vector3,s:float) -> void:
	trees.append(Vector4(p.x,p.y,p.z,s))

func rosette(flowering:bool) -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=5 if flowering else 10
	for cluster in count:
		var a:=rng.randf()*TAU
		var r:=sqrt(rng.randf())*(.31 if flowering else .36)
		var middle:=Vector3(cos(a)*r,rng.randf_range(-.10,.10) if flowering else rng.randf()*.004,sin(a)*r)
		var orientation:=Basis.from_euler(Vector3(rng.randf_range(-.85,.85) if flowering else .055,rng.randf()*TAU,.24 if flowering else 0.))
		for lobe in (5 if flowering else 1):
			var basis:=orientation*Basis(Vector3.UP,lobe*TAU/5.)
			var size:=rng.randf_range(.036,.060) if flowering else rng.randf_range(.027,.050)
			var shape:=[Vector3.ZERO,Vector3(-.39,.07,.47),Vector3(-.33,.16,.90),Vector3(-.12,.21,1.),Vector3(0,.16,.81),Vector3(.17,.21,1.),Vector3(.40,.11,.70),Vector3(.33,.03,.35)]
			var hue:=rng.randf()
			for j in range(1,shape.size()-1):
				for k in [0,j,j+1]:
					var q:Vector3=shape[k]
					st.set_color(Color(hue,1,1));st.set_uv(Vector2(.5+q.x,q.z))
					st.set_normal((basis*Vector3(-q.x*.21,1.,-.16*q.z)).normalized())
					st.add_vertex(middle+basis*q*size)
	var m:=ShaderMaterial.new();m.shader=preload("res://petal_bed.gdshader");m.set_shader_parameter("flowering",flowering)
	st.set_material(m);st.index();return st.commit()

func append(at:Vector3,axis:Basis,buckets:Dictionary) -> void:
	var cell:=Vector2i(floori(at.x/12.),floori(at.z/12.))
	if not buckets.has(cell):buckets[cell]=[]
	buckets[cell].append(Transform3D(axis,at))

func sheltered(p:Vector3) -> bool:
	if absf(p.x)>53. or -p.z>81. or -p.z< -83.:return false
	return actor.weather_fx.roof_height(p)>p.y+.15

func plant_patch(p:Vector3,scale_m:float) -> void:
	if sheltered(p):return
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.65,p-Vector3.UP*1.9)
	ray.exclude=[actor.body.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or Vector3(hit.normal).y<.80 or absf(Vector3(hit.position).y-p.y)>1.:return
	if sheltered(hit.position):return
	var up:Vector3=hit.normal
	var b:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng.randf()*TAU)
	append(Vector3(hit.position)+up*.009,b.scaled_local(Vector3.ONE*scale_m),beds)

func show_clusters(groups:Dictionary,mesh:Mesh,end:float) -> void:
	for cell:Vector2i in groups:
		var draws:Array=groups[cell]
		var tile:=Vector3(cell.x*12.,0.,cell.y*12.)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=draws.size()
		for i in draws.size():
			var tr:Transform3D=draws[i];tr.origin-=tile
			mm.set_instance_transform(i,tr)
		var inst:=MultiMeshInstance3D.new();inst.layers=1<<18;inst.multimesh=mm;inst.position=tile
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end=end;inst.visibility_range_end_margin=5.;add_child(inst)
		if groups==beds:ground_batches.append(inst)

func plant() -> void:
	for t in trees:
		var foot:=Vector3(t.x,t.y,t.z)
		for i in 88:
			var a:=rng.randf()*TAU
			var r:=lerpf(.39,4.28,pow(rng.randf(),1.44))*t.w
			plant_patch(foot+Vector3(cos(a)*r,0,sin(a)*r),rng.randf_range(.79,1.36))
		for i in 56:
			var a:=rng.randf()*TAU;var r:=sqrt(rng.randf())*2.6
			var h:=3.0+1.33*(1.-r*r/7.)+rng.randf_range(-.53,.70)
			append(foot+Vector3(cos(a)*r,h,sin(a)*r)*t.w,Basis(Vector3.UP,a).scaled_local(Vector3.ONE*t.w*rng.randf_range(.87,1.7)),clouds)
	for lamp:Array in lamp_sites:
		var floor_y:float=actor.surface(lamp[1])
		for i in 14:
			var a:=rng.randf()*TAU;var r:=rng.randf_range(.28,.95)
			plant_patch(Vector3(lamp[0]+r*cos(a),floor_y,-float(lamp[1])+r*sin(a)),1.18)
	for side in [-1.,1.]:
		for i in 52:
			var north:=rng.randf_range(-8.,12.)
			plant_patch(Vector3(float(side)*(1.60+.14*sin(north*-.79)+rng.randfn(0.,.24)),actor.surface(north),-north),rng.randf_range(.88,1.31))
	show_clusters(beds,rosette(false),29.);show_clusters(clouds,rosette(true),38.)
	density_changed(density_mode)

func _physics_process(dt:float) -> void:
	var eye:=get_viewport().get_camera_3d()
	if not eye or not face:return
	var observer:Vector3=actor.scene_eye()
	var inside:=false
	for t in trees:
		if observer.distance_squared_to(Vector3(t.x,t.y+3.,t.z))<155.*t.w*t.w:inside=true;break
	inside=inside or (absf(observer.x)<11. and observer.z> -13. and observer.z<14. and observer.y<11.)
	var rain:float=actor.lighting.wetness
	var visibility:=1.-smoothstep(.035,.15,rain)
	soft.set_shader_parameter("rain_visibility",visibility)
	if density_mode==0 or not inside or visibility<=.0001 or sheltered(eye.global_position):
		if near_layer.visible:eye_petals.fill(Vector3.INF);near_layer.hide()
		return
	near_layer.show();age+=dt
	var rect:=get_viewport().get_visible_rect().size
	var head:=face.global_position+Vector3.UP*1.48
	var uv:=eye.unproject_position(head)/rect if not eye.is_position_behind(head) else Vector2(-3.,-3.)
	soft.set_shader_parameter("face_uv",uv)
	soft.set_shader_parameter("protected_radius",Vector2(.092,.145)*clampf(3.8/maxf(.5,eye.global_position.distance_to(head)),.7,2.5))
	var mm:=near_layer.multimesh
	var box:=AABB(eye.global_position,Vector3.ZERO)
	for i in DEPTH_COUNT:
		var p:=eye_petals[i]
		var respawn:=not p.is_finite()
		if not respawn:
			p+=Vector3(.46+.27*sin(age*.78),-.31+.14*sin(age+i),.09)*dt
			var local:=eye.to_local(p)
			respawn=local.z> -1. or local.z< -4.5
			if not respawn:
				var screen:=eye.unproject_position(p)/rect
				respawn=screen.x<-.14 or screen.x>1.14 or screen.y<-.17 or screen.y>1.17
		if respawn:
			var border:=rng.randf_range(.006,.105)
			var screen:=Vector2(border if i%2==0 else 1.-border,rng.randf_range(-.05,1.04))
			p=eye.project_position(screen*rect,rng.randf_range(1.08,4.42))
		eye_petals[i]=p;box=box.expand(p)
		var sz:=.069+.012*sin(i*6.63)
		var coord:=eye.unproject_position(p)/rect
		if sheltered(p) or (coord.x>.18 and coord.x<.82 and coord.y>.14 and coord.y<.86):sz=.00001
		var b:=eye.global_basis*Basis.from_euler(Vector3(.52*sin(age*1.4+i),.42*cos(age+i),age*.57+i))*Basis.from_scale(Vector3(sz*.78,sz,sz))
		mm.set_instance_transform(i,Transform3D(b,p))
		if respawn:mm.reset_instance_physics_interpolation(i)
	mm.custom_aabb=box.grow(.19)

