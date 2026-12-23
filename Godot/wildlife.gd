extends Node3D

enum { BUTTERFLY, FIREFLY, KOI, GULL, TIT }
const NAMES := ["Swallowtail","Hotaru","Nishikigoi","BayGull","WhiteCheekedTit"]
const RANGE := [49.,47.,65.,108.,54.]
const MODELS := preload("res://assets/wildlife.glb")

class Creature:
	var home:Vector3
	var pos:Vector3
	var origin:Vector3
	var refuge:Vector3
	var phase:float
	var seed_value:float
	var colour:float
	var size_m:float
	var yaw:float
	var bank:=0.
	var flight:=0.
	var duration:=1.
	var alarm:=0.
	var rest:=0.
	var next_rest:=0.
	var fin_beat:=0.
	var roost_wait:=0.
	var speed:=0.
	var recovering:=false
	var armed:=true

class Colony:
	var kind:int
	var zone:String
	var center:=Vector3.ZERO
	var reach:=0.
	var flock_phase:=0.
	var last_awake:=-1000.
	var away_since:=-1.
	var refuges:Array[Vector3]=[]
	var batch:MultiMeshInstance3D
	var members:Array[Creature]=[]

var colonies:Array[Colony]=[]
var starts:PackedInt32Array=PackedInt32Array([0,0,0,0,0])
var clock:=0.
var step_time:=0.
var glow:=0.
var fire_material:=ShaderMaterial.new()
var game
var channel:Array
var riverbed:PackedFloat32Array
var rng:=RandomNumberGenerator.new()

func setup(world) -> void:
	game=world
	channel=game.layout.stream
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/wildlife-sites.json"))
	riverbed=PackedFloat32Array(data.bed)
	rng.seed=84482
	var prototypes:=MODELS.instantiate()
	var materials:Array[ShaderMaterial]=[]
	for k in NAMES.size():
		var mat:=fire_material if k==FIREFLY else ShaderMaterial.new()
		mat.shader=preload("res://firefly.gdshader") if k==FIREFLY else preload("res://wildlife.gdshader")
		if k!=FIREFLY:mat.set_shader_parameter("species",k)
		materials.append(mat)
	for spec:Dictionary in data.groups:
		var c:=Colony.new();c.kind=int(spec.species);c.zone=spec.zone;c.flock_phase=rng.randf()*TAU
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
		var proto:=prototypes.find_child(NAMES[c.kind],true,false) as MeshInstance3D
		mm.mesh=proto.mesh;mm.instance_count=spec.homes.size()
		c.batch=MultiMeshInstance3D.new();c.batch.name=NAMES[c.kind]+"_"+c.zone
		c.batch.multimesh=mm;c.batch.layers=1<<18;c.batch.material_override=materials[c.kind]
		c.batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c.batch,true);c.batch.hide()
		for row:Array in spec.homes:
			var b:=Creature.new()
			b.home=Vector3(row[0],row[1],row[2]);b.pos=b.home
			b.seed_value=rng.randf();b.phase=rng.randf()*TAU;b.colour=(c.members.size()%3+.5)/3.
			b.yaw=rng.randf()*TAU;b.next_rest=rng.randf_range(.5,6.);b.fin_beat=rng.randf()
			b.size_m=(1.85 if c.kind==BUTTERFLY else 1.)*lerpf([.76,.74,.76,.89,.82][c.kind],[1.1,1.18,1.17,1.15,1.0][c.kind],b.seed_value)
			c.members.append(b);c.center+=b.home
		c.center/=float(c.members.size())
		if c.kind==TIT:
			if c.zone=="bamboo_roost":
				for stem:Array in game.layout.bamboo_stems:
					var tip:Vector3=preload("res://bamboo_verge.gd").stem_point(stem,.71)
					if tip.distance_to(c.center)<16.:c.refuges.append(tip)
			else:
				for tree:Vector4 in game.precinct_wind.layers.trees:
					c.refuges.append(Vector3(tree.x,tree.y+6.7*tree.w,tree.z))
		var box:=AABB(c.members[0].home,Vector3.ZERO)
		for b in c.members:
			c.reach=maxf(c.reach,b.home.distance_to(c.center));box=box.expand(b.home)
		mm.custom_aabb=box.grow(33. if c.kind==GULL else 15.)
		colonies.append(c)
	prototypes.free()

func _physics_process(delta:float) -> void:
	if game==null:return
	clock+=delta;step_time+=delta
	if step_time<1./31.:return
	var dt:=step_time;step_time=0.
	var camera:=get_viewport().get_camera_3d()
	if not camera:return
	var night:float=game.lighting.time_mix.w
	var rain:Vector2=game.lighting.precipitation
	var wet:=maxf(rain.x,rain.y)
	var daylight:=night<.45
	glow=lerpf(glow,smoothstep(.30,.56,night)*(1.-smoothstep(.22,.68,wet)),1.-exp(-dt*5.))
	fire_material.set_shader_parameter("visibility",glow)
	var active:=[daylight and wet<.25,glow>.008,true,daylight and wet<.56,daylight and wet<.64]
	var player:Vector3=game.body.global_position
	var rider:bool=game.air.mounted
	var speed:float=game.air.flight_velocity.length() if rider else game.body.get_real_velocity().length()
	for c in colonies:
		var distance:=camera.global_position.distance_to(c.center)
		c.batch.visible=active[c.kind] and distance<(65. if c.kind==KOI else float(RANGE[c.kind])+c.reach)
		var player_away:=player.distance_to(c.center)>10.+c.reach
		if c.kind==TIT and player_away and c.away_since<0.:c.away_since=clock
		var away_time:=clock-c.away_since if c.away_since>=0. else 0.
		if not player_away:c.away_since=-1.
		if not c.batch.visible:continue
		var waking:=clock-c.last_awake>1.
		if waking:
			for b in c.members:
				if c.kind==TIT and b.roost_wait>0. and away_time>=b.roost_wait:
					b.pos=b.home;b.rest=0.;b.flight=0.;b.recovering=false;b.armed=true
		c.last_awake=clock
		var flock_panic:=false
		if c.kind==TIT and (rider or speed>1.68):
			for b in c.members:
				if b.armed and b.pos.distance_to(player)<(9.5 if rider else 6.5):flock_panic=true;break
		for i in c.members.size():
			var b:=c.members[i]
			var proximity:=b.pos.distance_to(player)
			var hit:=false
			match c.kind:
				BUTTERFLY:hit=proximity<(6.8 if rider else 3.2)
				FIREFLY:hit=speed>.48 and proximity<(5.4 if rider else 2.5)
				KOI:
					var water:=river_row(b.pos.x)
					hit=proximity<5. and ((rider and absf(player.y-water.y)<3.2) or (not rider and player.y<water.y+.18 and player.y>water.y-2.))
				GULL:hit=rider and proximity<14.
				TIT:hit=flock_panic
			if hit and b.armed:startle(c,b,player)
			if not b.armed and b.flight<=0. and not b.recovering and not hit and player.distance_to(b.home)>(9.6 if c.kind==TIT else 6.9):b.armed=true
			update_member(c,b,i,dt,player)

func startle(c:Colony,b:Creature,player:Vector3) -> void:
	b.armed=false;b.recovering=false;b.rest=0.;b.origin=b.pos
	var away:=Vector3(b.pos.x-player.x,0.,b.pos.z-player.z)
	if away.length_squared()<.02:away=Vector3(cos(b.phase),0.,sin(b.phase))
	away=away.normalized()
	if game.air.mounted:
		var wind:Vector3=game.air.flight_velocity.slide(Vector3.UP)
		away=(away+wind.normalized()*.65).normalized()
	var distance:float=[3.2,1.55,2.8,9.,4.8][c.kind]
	b.refuge=b.pos+away*(distance*(.88+.24*b.seed_value))+Vector3.UP*[1.55,.91,-.29,4.5,5.4][c.kind]
	b.duration=lerpf([1.8,1.5,2.2,2.,1.05][c.kind],[3.,2.5,3.5,3.7,1.55][c.kind],b.seed_value)
	b.flight=b.duration;b.alarm=1.;starts[c.kind]+=1
	if c.kind==TIT:
		var best:=INF
		for perch in c.refuges:
			var delta:=perch-b.pos
			var cost:=delta.length()-2.7*delta.normalized().dot(away)
			if cost<best:
				best=cost;b.refuge=perch+Vector3(.43*cos(b.phase),.2*b.seed_value,.45*sin(b.phase))
		b.roost_wait=rng.randf_range(18.,30.);b.rest=b.roost_wait

# Centerline and conservative bed clearance are sampled from the same creek as the water surface.
func river_row(x:float) -> Vector4:
	var index:=clampf((x-float(channel[0][0]))/(float(channel[1][0])-float(channel[0][0])),0.,channel.size()-1.001)
	var i:=floori(index);var f:=index-i
	var a:Array=channel[i];var d:Array=channel[i+1]
	return Vector4(-lerpf(a[1],d[1],f),lerpf(a[2],d[2],f)+.018,lerpf(a[3],d[3],f),lerpf(riverbed[i],riverbed[i+1],f))

func swim(b:Creature,c:Colony,i:int) -> Vector3:
	var p:=clock*.125+c.flock_phase
	var x:=b.home.x+4.8*sin(p+.072*i)
	var q:=river_row(x)
	var offset:=sin(p*1.7+b.phase)*.11*q.z+(i-1)*.27
	return Vector3(x,maxf(q.w,q.y-(.285+.105*sin(p*1.4+b.phase))),q.x+offset)

func update_member(c:Colony,b:Creature,i:int,dt:float,player:Vector3) -> void:
	var t:=clock+b.phase
	var target:=b.home
	var pose:=0.
	var pitch:=0.
	var bank:=0.
	var fleeing:=b.flight>0.
	var k:=0.
	if fleeing:
		b.flight=maxf(0.,b.flight-dt)
		k=1.-b.flight/b.duration
		if b.flight==0.:b.recovering=true
	b.alarm=move_toward(b.alarm,1. if fleeing else 0.,dt*2.2)
	match c.kind:
		BUTTERFLY:
			if not fleeing and not b.recovering:
				b.next_rest-=dt
				if b.next_rest<=0. and b.rest<=0.:
					b.rest=rng.randf_range(1.5,3.5);b.next_rest=b.rest+rng.randf_range(5.,11.)
			target+=Vector3(1.03*sin(t*1.22),1.15+.45*sin(t*1.74),.55*sin(t*2.44))
			if b.rest>0.:
				b.rest=maxf(0.,b.rest-dt);target=b.home+Vector3.UP*.42;pose=smoothstep(.06,.42,b.rest)
			if fleeing:
				target=b.origin.lerp(b.refuge,1.-pow(1.-k,2.))+Vector3(.32*sin(TAU*k*2.),.38*sin(PI*k),.33*sin(TAU*k*2.+b.phase))*sin(PI*k)
				bank=.42*sin(k*12.)
			if b.recovering and b.pos.distance_to(target)<.44:b.recovering=false
		FIREFLY:
			target+=Vector3(.54*sin(.63*t+b.phase),1.12+.61*sin(.41*t+b.phase)+.18*sin(.91*t),.48*cos(.51*t))
			if fleeing:
				var r:=.45*sin(PI*k)
				target=b.origin.lerp(b.refuge,smoothstep(0.,1.,k))+Vector3(cos(k*13.)*r,.25*sin(PI*k),sin(k*13.)*r)
			if b.recovering and b.pos.distance_to(target)<.25:b.recovering=false
		KOI:
			target=swim(b,c,i)
			if fleeing:
				var eased:=1.-pow(1.-k,3.2)
				var x:=lerpf(b.origin.x,b.refuge.x+signf(b.refuge.x-b.origin.x)*1.25,eased)
				var q:=river_row(x)
				var depth:=lerpf(q.y-b.origin.y,.58+.10*b.seed_value,eased)
				target=Vector3(x,maxf(q.w,q.y-depth),lerpf(b.origin.z,q.x+.24*sin(b.phase+k*3.),eased))
			if b.recovering and b.pos.distance_to(target)<.38:b.recovering=false
		GULL:
			var ang:=t*(.12+.045*b.seed_value)+b.phase
			var swoop:=pow(maxf(0.,cos(t*.097+b.phase)),14.)
			target+=Vector3((16.+7.*b.seed_value)*cos(ang),1.9*sin(ang*2.)-swoop*(b.home.y-7.5),14.*sin(ang))
			bank=.23+.13*sin(ang);pose=smoothstep(.19,.69,sin(t*1.08+b.phase))
			if fleeing:
				target=b.origin.lerp(b.refuge,smoothstep(0.,1.,k))+Vector3.UP*1.6*sin(PI*k);bank+=.56*sin(PI*k);pose=1.
			if b.recovering and b.pos.distance_to(target)<.8:b.recovering=false
		TIT:
			var hop:=maxf(0.,sin(t*3.1+.7))*smoothstep(.56,.86,sin(t*.87))
			target.y+=.075*hop
			if c.zone=="sando" or c.zone=="ema":target.x+=.084*sin(t*1.55)*hop
			if fleeing:
				target=b.origin.lerp(b.refuge,smoothstep(0.,1.,k))+Vector3.UP*.98*sin(PI*k)
				pose=1.;pitch=-.24*sin(PI*k)
			elif b.recovering:
				if player.distance_to(b.home)<10.:b.rest=b.roost_wait
				b.rest=maxf(0.,b.rest-dt)
				target=b.refuge if b.rest>0. else b.home
				if b.rest<=0.:
					pose=clampf(b.pos.distance_to(target)*1.4,0.,1.)
					if b.pos.distance_to(target)<.065:b.recovering=false
	var previous:=b.pos
	var response:=18. if fleeing else (1.25 if b.recovering else 7.)
	b.pos=b.pos.lerp(target,1.-exp(-dt*response))
	if c.kind==KOI:
		var water:=river_row(b.pos.x)
		b.pos.y=clampf(b.pos.y,minf(water.w,water.y-.17),water.y-.16)
	var dir:=(b.pos-previous)/maxf(dt,.001)
	b.speed=dir.length()
	if dir.x*dir.x+dir.z*dir.z>.001:
		b.yaw=lerp_angle(b.yaw,atan2(dir.x,dir.z),1.-exp(-dt*(11. if fleeing else 6.)))
	if c.kind==KOI:
		pitch=-clampf(atan2(dir.y,maxf(.1,Vector2(dir.x,dir.z).length())),-.42,.4)
		b.fin_beat=fposmod(b.fin_beat+dt*(1.18+minf(7.,b.speed*1.6)+3.9*b.alarm),1.);pose=b.fin_beat
	b.bank=lerpf(b.bank,bank,1.-exp(-dt*5.))
	var basis:=Basis.from_euler(Vector3(pitch,b.yaw,b.bank)).scaled_local(Vector3.ONE*b.size_m)
	c.batch.multimesh.set_instance_transform(i,Transform3D(basis,b.pos))
	var animation:=b.alarm
	if c.kind==BUTTERFLY:
		b.fin_beat=fposmod(b.fin_beat+dt*1.5*b.alarm,1.);animation=b.fin_beat
	c.batch.multimesh.set_instance_custom_data(i,Color(b.seed_value,b.colour,animation,pose))
