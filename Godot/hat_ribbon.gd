extends MeshInstance3D

const PIN:=Vector3(.1142,1.5868,.0937)
const LENGTH:=.158
const LINKS:=12
const SEGMENT:=LENGTH/LINKS
const ORIGIN:=Vector3(-.336,1.32,-.300)
const GRID:=Vector3i(113,81,101)
const CELL:=.006
const HAT:Image=preload("res://assets/hat-contact-field.res")
const HAIR:Image=preload("res://assets/hair-contact-field.res")

var hat_field:=HAT.get_data()
var hair_field:=HAIR.get_data()
var rig:Skeleton3D
var response
var hat_id:int
var head_id:int
var rest_hat:Transform3D
var rest_head:Transform3D
var particles:=PackedVector3Array()
var previous:=PackedVector3Array()
var contact_a:=PackedVector3Array()
var contact_b:=PackedVector3Array()
var contact_r:=PackedFloat32Array()
var obstacles:Array[Vector3i]=[]
var geom:=ImmediateMesh.new()
var last_tick:=-1
var last_strain:=0.
var tip:=PIN
var hat_space:=Transform3D.IDENTITY
var hair_to_hat:=Transform3D.IDENTITY
var hat_to_hair:=Transform3D.IDENTITY

func fit(s:Skeleton3D,modifier,mat:Material) -> void:
	rig=s;response=modifier;mesh=geom;material_override=mat
	hat_id=rig.find_bone("Hat");head_id=rig.find_bone("Head")
	rest_hat=rig.get_bone_global_rest(hat_id).affine_inverse()
	rest_head=rig.get_bone_global_rest(head_id).affine_inverse()
	for side in [".R",".L"]:
		for part in [["UpperArm","Forearm",43],["Forearm","Hand",36],["Hand","MiddleTip",34],["Index","IndexTip",12]]:
			var a:=rig.find_bone(str(part[0])+side);var b:=rig.find_bone(str(part[1])+side)
			if a>=0 and b>=0:obstacles.append(Vector3i(a,b,part[2]))
	particles.resize(LINKS+1);previous.resize(LINKS+1)
	for i in LINKS+1:
		particles[i]=PIN+Vector3(.81,-.36,.46).normalized()*SEGMENT*i
		previous[i]=particles[i]
	custom_aabb=AABB(Vector3(-.60,.45,-.70),Vector3(1.2,1.65,1.4))

func surface(field:PackedByteArray,p:Vector3) -> Vector4:
	var xyz:=(p-ORIGIN)/CELL
	var cell:=Vector3i(xyz.floor())
	if cell.x<0 or cell.y<0 or cell.z<0 or cell.x>=GRID.x-1 or cell.y>=GRID.y-1 or cell.z>=GRID.z-1:return Vector4(0,1,0,.13)
	var f:=xyz-Vector3(cell)
	var sample:=Vector4.ZERO
	for z in 2:
		for y in 2:
			for x in 2:
				var address:=4*(cell.x+x+GRID.x*(cell.y+y+GRID.y*(cell.z+z)))
				var w:=(f.x if x else 1.-f.x)*(f.y if y else 1.-f.y)*(f.z if z else 1.-f.z)
				sample+=Vector4(field[address],field[address+1],field[address+2],field[address+3])*w
	sample/=255.
	return Vector4(sample.x*2.-1.,sample.y*2.-1.,sample.z*2.-1.,sample.w*.16-.04)

func project_surfaces(p:Vector3,margin:float) -> Vector3:
	var q:=surface(hat_field,p)
	if q.w<margin:
		var outward:=Vector3(q.x,q.y,q.z)
		if outward.length_squared()<.01:outward=Vector3(p.x,.15,p.z)
		p+=outward.normalized()*(margin-q.w)
	var hair_p:=hat_to_hair*p
	q=surface(hair_field,hair_p)
	if q.w<margin:
		p+=hair_to_hat.basis*Vector3(q.x,q.y,q.z).normalized()*(margin-q.w)
	for n in contact_a.size():
		var ab:=contact_b[n]-contact_a[n]
		var axis:=contact_a[n]+ab*clampf((p-contact_a[n]).dot(ab)/maxf(.000001,ab.length_squared()),0.,1.)
		var delta:=p-axis
		if delta.length_squared()<pow(contact_r[n]+margin,2.):
			p=axis+delta.normalized()*(contact_r[n]+margin)
	return p

func simulate() -> void:
	var tick:=Engine.get_physics_frames()
	if last_tick==tick:return
	last_tick=tick
	var dt:=minf(.032,1./Engine.physics_ticks_per_second)
	hat_space=rig.get_bone_global_pose(hat_id)*rest_hat
	var hat_inverse:=hat_space.affine_inverse()
	hair_to_hat=hat_inverse*rig.get_bone_global_pose(head_id)*rest_head
	hat_to_hair=hair_to_hat.affine_inverse()
	contact_a.clear();contact_b.clear();contact_r.clear()
	for bone in obstacles:
		var a:=hat_inverse*rig.get_bone_global_pose(bone.x).origin
		var b:=hat_inverse*rig.get_bone_global_pose(bone.y).origin
		if minf(a.distance_to(PIN),b.distance_to(PIN))>.48:continue
		contact_a.append(a);contact_b.append(b);contact_r.append(float(bone.z)*.001)
	var speed:float=response.seat_mix*response.speed_air
	var gust:float=response.trim_pressure
	var aim:=Vector3(.77,-.52,.35).lerp(Vector3(.72+.10*response.load_side,.11+.13*gust,-.80),speed).normalized()
	# The root stays pinned to the knot. A short air impulse reaches the free end through the links.
	var sling:float=response.sling_recoil*response.seat_mix
	aim=(aim+Vector3(0.,.12,-.34)*sling).normalized()
	var fall:float=response.freefall
	aim=aim.lerp(Vector3(.82,.43,.18).normalized(),fall*.72).normalized()
	var gravity:Vector3=(rig.global_basis*hat_space.basis).orthonormalized().transposed()*Vector3.DOWN
	for i in range(1,LINKS+1):
		var t:=float(i)/LINKS
		var at:=particles[i];var momentum:=(at-previous[i])*.91
		previous[i]=at
		var stream:=(aim*3.+gravity*.90)*(.25+.75*t)
		stream.y+=response.jump_float*1.6*t
		stream.y+=(.10+.55*speed+.42*fall)*sin(t*6.5-response.clock*(7.1+gust*2.))
		stream.z+=.15*t*sin(response.clock*4.6-t*3.)
		var guide:=PIN+aim*(SEGMENT*i)+Vector3.UP*.010*sin(PI*t)
		particles[i]=at+momentum+dt*dt*(stream+(guide-at)*lerpf(73.,21.,t))
	for pass_index in 6:
		particles[0]=PIN
		for i in range(1,LINKS+1):
			var delta:=particles[i]-particles[i-1]
			var error:=delta.normalized()*(delta.length()-SEGMENT)
			var share:=0. if i==1 else .45
			particles[i-1]+=error*share;particles[i]-=error*(1.-share)
			var width:=half_width(i)
			particles[i]=project_surfaces(particles[i],.001+width*smoothstep(0.,.31,float(i)/LINKS))
	tip=particles[LINKS];last_strain=0.
	geom.clear_surfaces();geom.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var crosswise:=Vector3(-.52,.18,.83).normalized()
	for i in LINKS+1:
		var tangent:=(particles[mini(i+1,LINKS)]-particles[maxi(i-1,0)]).normalized()
		crosswise=crosswise.slide(tangent).normalized()
		if crosswise.length_squared()<.1:crosswise=Vector3.UP.cross(tangent).normalized()
		var n:=tangent.cross(crosswise).normalized()
		var t:=float(i)/LINKS
		if i>0:last_strain=maxf(last_strain,absf(particles[i].distance_to(particles[i-1])-SEGMENT))
		for flank in [-1.,1.]:
			var point:=particles[i]+crosswise*half_width(i)*float(flank)
			if i==LINKS and flank<0.:point-=tangent*.008
			if i>0:point=project_surfaces(point,.0016)
			geom.surface_set_uv(Vector2((flank+1.)*.5,t))
			geom.surface_set_normal((hat_space.basis*(n+crosswise*float(flank)*.16)).normalized())
			geom.surface_add_vertex(hat_space*point)
	geom.surface_end()

func half_width(i:int) -> float:
	var t:=float(i)/LINKS
	return lerpf(.0075,.017,smoothstep(0.,.25,t))-.003*smoothstep(.77,1.,t)

