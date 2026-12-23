extends MeshInstance3D

const FADE_SECONDS:=1.55
var ribbon:=ImmediateMesh.new()
var material:=ShaderMaterial.new()
var path:=PackedVector3Array()
var times:=PackedFloat32Array()
var clock:=0.
var active:=false
var gate:=Vector3.INF
var normal_axis:=Vector3.FORWARD
var radius:=2.55
var progress:=0.
var direction:=1.
var gate_opened_at:=-1.
var last_sample:=0.
var exit_time:=-1.

func _ready() -> void:
	top_level=true
	global_transform=Transform3D.IDENTITY
	mesh=ribbon
	material.shader=preload("res://loop_glow.gdshader")
	material_override=material
	custom_aabb=AABB(Vector3(-490.,-100.,-480.),Vector3(980.,330.,960.))
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_process(false)

func begin() -> void:
	path.clear();times.clear();ribbon.clear_surfaces()
	active=true;clock=0.;progress=0.;gate_opened_at=-1.;gate=Vector3.INF;last_sample=0.
	exit_time=-1.
	set_process(true)
	show()

func stop_sampling() -> void:
	if not active:return
	active=false
	exit_time=clock

func sample_bristles(tip:Vector3,exit_center:Vector3,axis:Vector3,u:float,clear:float,side:float) -> void:
	if not active:return
	progress=u;direction=side
	if path.is_empty() or tip.distance_squared_to(path[-1])>.018:
		path.append(tip);times.append(clock);last_sample=clock
	# Condense the last part of the trailing light into a gate at the exit.
	if not gate.is_finite() and u>=.59 and clear>.78:
		gate=exit_center;normal_axis=axis.normalized();radius=2.55*clear;gate_opened_at=clock

func edge_pair(center:Vector3,width:Vector3,alpha:float,u:float) -> void:
	for j in 2:
		ribbon.surface_set_uv(Vector2(u,float(j)))
		ribbon.surface_set_color(Color(0.,1.,1.,alpha))
		ribbon.surface_add_vertex(center+width*(2.*j-1.))

func _process(dt:float) -> void:
	clock+=dt
	material.set_shader_parameter("age",clock)
	ribbon.clear_surfaces()
	if clock-last_sample>FADE_SECONDS+.08:
		active=false;hide();set_process(false);return
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	var first:=0
	while first<times.size() and clock-times[first]>FADE_SECONDS:first+=1
	if path.size()-first>=2:
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var previous_side:=Vector3.ZERO
		for j in range((path.size()-first-1)*3+1):
			var i:=mini(first+j/3,path.size()-2)
			var f:=float(j-(i-first)*3)/3.
			var pre:=path[maxi(first,i-1)]
			var p:=path[i];var q:=path[i+1]
			var post:=path[mini(path.size()-1,i+2)]
			var center:=p.cubic_interpolate(q,pre,post,f)
			var tangent:=p.cubic_interpolate(q,pre,post,minf(1.,f+.025))-p.cubic_interpolate(q,pre,post,maxf(0.,f-.025))
			var side:=tangent.cross(camera.global_position-center).normalized()
			if side.length_squared()<.25:side=previous_side
			if previous_side.dot(side)<0.:side=-side
			previous_side=side
			var born:=lerpf(times[i],times[i+1],f)
			var t:=clampf((clock-born)/FADE_SECONDS,0.,1.)
			var near_fade:=smoothstep(.8,2.1,-camera.to_local(center).z)
			edge_pair(center,side*(.13+.065*sin(PI*t)),near_fade*(1.-smoothstep(.38,1.,t))*.87,born*.73)
		ribbon.surface_end()
	if not gate.is_finite():return
	var right:=normal_axis.cross(Vector3.UP).normalized()*direction
	var rise:=right.cross(normal_axis).normalized()*direction
	var grown:=smoothstep(.59,.93,progress)
	var scatter:=smoothstep(0.,.58,clock-exit_time) if exit_time>=0. else 0.
	var fade:=(1.-scatter)*(1.-smoothstep(.91,1.62,clock-gate_opened_at))
	if grown<.015 or fade<.005:return
	# Negative space between the arcs leaves room for the five-point constellations.
	for arc in 5:
		var arc_t:=float(arc)/5.
		if grown<=arc_t:break
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in 17:
			var t:=float(j)/16.
			var fraction:=arc_t+minf(.177,grown-arc_t)*t
			var phi:=TAU*fraction-.34*PI
			var radial:=right*cos(phi)+rise*sin(phi)
			var pulse:=.83+.17*sin(phi*3.-clock*4.)
			var center:=gate+radial*radius*(1.+.018*sin(3.*phi)+scatter*.17)+normal_axis*.13*sin(2.*phi)
			edge_pair(center,radial*(.088+.058*pulse),.59*fade*sin(PI*t)*pulse,fraction)
		ribbon.surface_end()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for star in 32:
		var f:=fposmod(float(star)/32.+.042*(clock-gate_opened_at),1.)
		var phi:=f*TAU-.34*PI
		var visible:=smoothstep(0.,.068,grown-f)*fade
		var radial:=right*cos(phi)+rise*sin(phi)
		var jitter:=sin(star*6.77)
		var center:=gate+radial*(radius+.14*jitter+scatter*(.36+.35*absf(jitter)))+normal_axis*(.11*sin(phi*2.)+.45*scatter*jitter)
		var size:=(.033+.032*absf(jitter)+(.063 if star%5==0 else 0.))*(1.-.45*scatter)
		for j in 10:
			var a:=phi+clock*.53+j*PI/5.
			var b:=a+PI/5.
			var p:=center+size*(.36 if j%2 else 1.)*(camera.global_basis.x*cos(a)+camera.global_basis.y*sin(a))
			var q:=center+size*(1. if j%2 else .36)*(camera.global_basis.x*cos(b)+camera.global_basis.y*sin(b))
			for point:Vector3 in [center,p,q]:
				ribbon.surface_set_uv(Vector2(f,.5 if point==center else .36))
				ribbon.surface_set_color(Color(1.,1.,1.,visible*(1. if point==center else .62)))
				ribbon.surface_add_vertex(point)
	ribbon.surface_end()
