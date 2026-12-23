extends Node

# Local swept probes and damped rebound for the study field.
const STEP := .10
const N := 128
var enabled:=true
var game
var hill
var springs:Dictionary={}
var drives:Dictionary={}
var previous:Dictionary={}
var materials:Array[ShaderMaterial]=[]
var tex:ImageTexture
var image:Image
var heading:=Vector2(0.,-1.)
var high:=0.
var busy_usec:=0
var furthest:=0
var resets:=0
var last_center:=Vector3.INF
var applied:=false
var contact_weight:=1.

func setup(main) -> int:
	game=main;hill=game.highlands
	image=Image.create_empty(N,N,false,Image.FORMAT_RGH)
	tex=ImageTexture.create_from_image(image)
	for mat:ShaderMaterial in hill.receivers:
		if not mat.shader or not mat.shader.resource_path.get_file() in ["wildflower.gdshader","spring_field.gdshader","meadow_blade.gdshader","meadow_awn.gdshader","grove_flower.gdshader","sunfield.gdshader"]:continue
		mat.set_shader_parameter("petal_response",tex)
		materials.append(mat)
	process_physics_priority=90
	return materials.size()

func push_contact(id:String,point:Vector3,radius:float,gain:float,moving:float):
	var b:=Vector2(point.x,point.z)
	var a:Vector2=previous.get(id,b)
	previous[id]=b
	if gain<.005:return
	if a.distance_squared_to(b)>4.:a=b
	var diff:=b-a
	var inv:=1./maxf(.0000001,diff.length_squared())
	var lateral:=Vector2(-heading.y,heading.x)
	var low:=((a.min(b)-Vector2.ONE*radius)/STEP).floor()
	var top:=((a.max(b)+Vector2.ONE*radius)/STEP).ceil()
	for iz in range(int(low.y),int(top.y)+1):
		for ix in range(int(low.x),int(top.x)+1):
			var key:=Vector2i(ix,iz)
			var d:=Vector2(key)*STEP-a
			d-=diff*clampf(d.dot(diff)*inv,0.,1.)
			var r:=d.length()/radius
			if r>=1.:continue
			var side:=d.dot(lateral)
			var strength:=gain*(1.-smoothstep(.14,1.,r))
			var normal:Vector2=(d+lateral*(.055 if side>0. else -.055)).normalized()
			var apart:Vector2=(lateral*(1. if side>0. else -1.)+.19*heading).normalized()
			var force:Vector2=normal.lerp(apart,moving).normalized()*strength
			var old:Vector2=drives.get(key,Vector2.ZERO)
			if old.length_squared()<force.length_squared():drives[key]=force
			if not springs.has(key):springs[key]=Vector4.ZERO

func bend_at(key:Vector2i)->Vector2:
	var v:Vector4=springs.get(key,Vector4.ZERO)
	return Vector2(v.x,v.y)

func _physics_process(dt:float):
	var now:=Time.get_ticks_usec()
	var p:Vector3=game.body.global_position
	var vel:Vector3=game.body.get_real_velocity()
	var plane:=Vector2(vel.x,vel.z)
	if plane.length()>.25:heading=plane.normalized()
	if last_center.distance_squared_to(p)>16.:
		resets+=1
		springs.clear();previous.clear()
	last_center=p
	drives.clear()
	var move:=smoothstep(.12,1.5,plane.length())
	var active:bool=-p.z>76. and -p.z<244. and p.x> -232. and p.x<138. 
	var desired:=1.-smoothstep(5.2,10.4,plane.length()) if game.air.mounted else 1.
	contact_weight=move_toward(contact_weight,desired,dt*2.7)
	active=active and contact_weight>.001
	if not active or not enabled:
		if applied:
			for mat in materials:mat.set_shader_parameter("patch_center",Vector4.ZERO)
			springs.clear();previous.clear()
			applied=false
		return
	applied=true
	if game.air.mounted:
		var height:float=game.air.clearance
		# Low-speed downwash acts on stems even when the brush is above them.
		var airflow:=move*(1.-smoothstep(.9,1.85,height))
		var pulse:=smoothstep(4.,13.,plane.length())
		push_contact("wind",p,.88+.62*pulse,(.68+.27*pulse)*airflow,.93)
		for j in 5:
			var local:=Vector3(.01,.56,-1.66)+Vector3(-.01,.15,2.90)*float(j)/4.
			var wood:Vector3=game.air.broom.to_global(local)
			var above:float=wood.y-hill.height_at(wood.x,-wood.z)
			push_contact("brush"+str(j),wood,.46 if j==0 else .32,(1.-smoothstep(.66,1.03,above))*.93,.73*move)
	else:
		var lift:=1.-smoothstep(.29,.80,p.y-hill.height_at(p.x,-p.z))
		push_contact("skirt",p,.76,.90*lift,.78*move)
		for foot in game.feet:
			var sole:Vector3=game.skeleton.to_global(game.skeleton.get_bone_global_pose(game.feet[foot]).origin)
			var gap:float=sole.y-hill.height_at(sole.x,-sole.z)
			push_contact(str(foot),sole,.39,.97*(1.-smoothstep(.18,.52,gap)),.24*move)
	image.fill(Color(0.,0.,0.,0.))
	var n:=maxi(1,ceili(dt*90.))
	var h:=dt/n
	for coord:Vector2i in springs.keys():
		var r:=Vector2(coord)*STEP-Vector2(p.x,p.z)
		if maxf(absf(r.x),absf(r.y))>5.96:
			springs.erase(coord)
			continue
		var state:Vector4=springs[coord]
		var x:=Vector2(state.x,state.y)
		var v:=Vector2(state.z,state.w)
		var target:Vector2=drives.get(coord,Vector2.ZERO)
		var hold:=target.length_squared()>.0001 and (target.length_squared()>.83*x.length_squared() or x.dot(target)<0.)
		var omega:=34. if hold else 8.0+float(absi(coord.x*13+coord.y*23)%11)*.14
		var damping:=.83 if hold else .59
		# The contact releases at the edge of the collider. Keep residual energy bounded.
		if not hold and x.dot(v)<0. and v.length_squared()>9.*x.length_squared():
			v=v.limit_length(maxf(1.15,3.*x.length()))
		for step in n:
			v+=((target-x)*(omega*omega)-2.*omega*damping*v)*h
			x+=v*h
		if not hold and x.length_squared()<.000004 and v.length_squared()<.00015:
			springs.erase(coord)
			continue
		x=x.limit_length(1.02)
		high=maxf(high,x.length())
		springs[coord]=Vector4(x.x,x.y,v.x,v.y)
		image.set_pixel(posmod(coord.x,N),posmod(coord.y,N),Color(x.x,x.y,0.,1.))
	tex.update(image)
	furthest=maxi(furthest,springs.size())
	for mat in materials:
		mat.set_shader_parameter("patch_center",Vector4(p.x,p.y,p.z,contact_weight))
	busy_usec=Time.get_ticks_usec()-now
