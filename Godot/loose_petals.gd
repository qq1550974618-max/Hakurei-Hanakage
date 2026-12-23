extends RefCounted

# Dense live indices point into a fixed pool. Deleting a leaf never shifts the arrays.
var positions:=PackedVector3Array()
var velocities:=PackedVector3Array()
var colors:=PackedColorArray()
var phase:=PackedFloat32Array()
var age:=PackedFloat32Array()
var lifetime:=PackedFloat32Array()
var lift_time:=PackedFloat32Array()
var size_m:=PackedFloat32Array()
var widths:=PackedFloat32Array()
var ids:=PackedInt32Array()
var medium:=PackedByteArray()
var live:=0
var released:=0
var field_count:=0
var canopy_count:=0
var free_count:=0

func setup(capacity:int) -> void:
	positions.resize(capacity)
	velocities.resize(capacity)
	colors.resize(capacity)
	phase.resize(capacity)
	age.resize(capacity)
	lifetime.resize(capacity)
	lift_time.resize(capacity)
	size_m.resize(capacity)
	widths.resize(capacity)
	ids.resize(capacity)
	medium.resize(capacity)
	for i in capacity:ids[i]=i

func emit(at:Vector3,speed:Vector3,tint:Color,size:float,width:float,lift:float,life:float,seed:float,source:int) -> void:
	if live>=ids.size():return
	var id:=ids[live]
	live+=1
	released+=1
	positions[id]=at
	velocities[id]=speed
	colors[id]=tint
	phase[id]=seed
	age[id]=0.
	lifetime[id]=life
	lift_time[id]=lift
	size_m[id]=size
	widths[id]=width
	medium[id]=source
	if source==0:field_count+=1
	else:canopy_count+=1

func release(centre:Vector3,forward:Vector3) -> int:
	var released:=0
	for i in live:
		var k:=ids[i]
		if age[k]<lift_time[k] and centre.distance_squared_to(positions[k])<49.:
			lift_time[k]=age[k]
			velocities[k]+=forward*.28+Vector3.UP*1.15
			released+=1
	return released

func advance(dt:float,mesh:MultiMesh,at:Vector3,coating:float,buffer:PackedFloat32Array,rider_vel:Vector3=Vector3.ZERO) -> void:
	if live==0:
		mesh.visible_instance_count=0
		return
	var i:=0
	var bounds:=AABB(at,Vector3.ZERO)
	free_count=0
	var rider_speed:=rider_vel.length()
	var active_stream:=smoothstep(2.4,6.5,rider_speed)
	var fwd:=rider_vel/maxf(rider_speed,.001)
	var right:=fwd.cross(Vector3.UP)
	if right.length_squared()<.01:right=Vector3.RIGHT
	else:right=right.normalized()
	var wake_up:=right.cross(fwd).normalized()
	while i<live:
		var k:=ids[i]
		age[k]+=dt
		var t:=age[k]
		if t>=lifetime[k] or (coating>.45 and medium[k]==0 and widths[k]<.55):
			if medium[k]==0:field_count-=1
			else:canopy_count-=1
			live-=1
			ids[i]=ids[live]
			ids[live]=k
			continue
		var p:=positions[k]
		var seed_value:=phase[k]
		var v:=velocities[k]
		var lt:=lift_time[k]
		if t<lt:
			# Brief slipstream entrainment: lifted flower petals travel WITH the rider at nearly
			# the same forward speed in a gentle buoyant vortex, then smoothly peel off behind
			# (and coast forward past Marisa by inertia whenever she brakes or stops!).
			var u:=t/maxf(lt,.001)
			var is_field:=medium[k]==0
			var rel:=p-at
			var dist_sq:=rel.length_squared()
			var follow_band:=(1.-smoothstep(.32,1.,u))*active_stream*(1.-smoothstep(4.8,44.,dist_sq))
			if is_field and follow_band>.01:
				var hand:=1. if fmod(seed_value,2.)>=1. else -1.
				var spin_a:=seed_value+t*5.2*hand
				var swirl_r:=1.35+.85*sin(seed_value*2.7)
				var swirl_vel:=(right*cos(spin_a)+wake_up*sin(spin_a)*0.68)*swirl_r
				var speed_match:=.94+.13*sin(seed_value*1.9)
				var target_v:=rider_vel*speed_match+swirl_vel+Vector3.UP*(1.65+1.15*sin(seed_value*3.1))*(1.-u*.75)
				v=v.lerp(target_v,1.-exp(-dt*6.2*follow_band))
			elif medium[k]==1 or medium[k]==2:
				var c_band:=follow_band*.58
				if c_band>.01:
					v=v.lerp(rider_vel*(.86+.12*sin(seed_value))+Vector3.UP*1.1*(1.-u),1.-exp(-dt*3.8*c_band))
			v.y+=dt*((4.2 if is_field else 6.0)+2.1*sin(seed_value))*(1.-u)
		else:
			free_count+=1
			# Gradual aerodynamic drag after leaving the slipstream so petals glide forward by inertia
			# before dispersing into lazy fluttering 3D curl-wind waves.
			var post_t:=t-lt
			var drag_rate:=lerpf(.46,1.32,smoothstep(0.,1.05,post_t)) if medium[k]==0 else 1.28
			var drag:=1.-exp(-drag_rate*dt)
			var wind:=Vector3(cos(.76*p.y+.53*t+seed_value)-sin(.65*p.z-.87*t),
				.41*sin(.68*p.z+.83*t+seed_value)-.39*cos(.72*p.x-.64*t),
				sin(.57*p.x+.74*t+seed_value)-cos(.84*p.y+.62*t))
			v+=(Vector3(.64,-.68,.25)+wind*1.42-v)*drag
			v.y-=.78*dt
		p+=v*dt
		positions[k]=p
		velocities[k]=v
		bounds=bounds.expand(p)
		var angle:=seed_value+t*(5.8+2.6*sin(seed_value))
		var scale_m:=size_m[k]
		var rot:=Basis.from_euler(Vector3(.65*sin(angle*1.19),angle,.79*angle)).scaled_local(Vector3(scale_m*widths[k],scale_m,scale_m))
		var c:=colors[k]
		var o:=i*16
		buffer[o]=rot.x.x;buffer[o+1]=rot.y.x;buffer[o+2]=rot.z.x;buffer[o+3]=p.x
		buffer[o+4]=rot.x.y;buffer[o+5]=rot.y.y;buffer[o+6]=rot.z.y;buffer[o+7]=p.y
		buffer[o+8]=rot.x.z;buffer[o+9]=rot.y.z;buffer[o+10]=rot.z.z;buffer[o+11]=p.z
		buffer[o+12]=c.r;buffer[o+13]=c.g;buffer[o+14]=c.b
		buffer[o+15]=smoothstep(0.,.075,t)*(1.-smoothstep(.74,1.,t/lifetime[k]))
		i+=1
	mesh.custom_aabb=bounds.grow(.28)
	mesh.buffer=buffer
	mesh.visible_instance_count=live
