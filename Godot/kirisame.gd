extends Node3D

const SHOP=preload("res://assets/kiri/kirisame.glb")
const GRADE=preload("res://assets/kiri/forest-grade.glb")
const SURVEY=preload("res://kiri_survey.gd")
var lighting
var panes:StandardMaterial3D
var fanlights:Array[StandardMaterial3D]=[]
var last_night:=-2.

static func align_road(land:Node3D,layout:Dictionary):
	var ref:=GRADE.instantiate()
	var replacement:MeshInstance3D=ref.find_child("SouthWoodland*",true,false)
	var ground:=land.find_child("Terrain*forest floor*",true,false) as MeshInstance3D
	var soil:=ground.get_active_material(0)
	ground.mesh=replacement.mesh
	ground.mesh.surface_set_material(0,soil)
	ref.free()
	var anchors:Dictionary={}
	for row in SURVEY.ROOTS:anchors[Vector2i(roundi(row[0]*10.),roundi(row[1]*10.))]=row
	var seated:=0
	var remaining:=anchors.duplicate()
	for node:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		if not (node.name.begins_with("Valley | far") or node.name.begins_with("Momiji |") or node.name.begins_with("Stream | tumbled")):continue
		var p:=node.global_position
		var key:=Vector2i(roundi(p.x*10.),roundi(p.z*10.))
		if not anchors.has(key):
			if p.z<89.73 or p.z>134. or p.x< -33. or p.x>13.:continue
			for k in remaining:
				if Vector2(remaining[k][0]-p.x,remaining[k][1]-p.z).length()<.025:
					key=k
					break
			if not anchors.has(key):continue
		remaining.erase(key)
		var site:Array=anchors[key]
		node.global_position=Vector3(site[2],site[3],site[4])
		node.rotate_y(float(site[6]))
		node.scale*=float(site[5])
		seated+=1
	for pt in SURVEY.PATCHES:
		var site:Array=layout.groundcover_sites[pt[0]]
		site[2]=pt[1];site[7]=pt[2];site[8]=pt[3]
	for pt in SURVEY.SPRIGS:layout.groundcover_sites.append(pt)
	print("KIRI_UNMATCHED ",remaining)
	print("KIRI_SITE ",seated,"/",anchors.size()," groundcover=",SURVEY.PATCHES.size())

var actor:CharacterBody3D
var west:=AnimatableBody3D.new()
var east:=AnimatableBody3D.new()
var orbiters:Array[Node3D]=[]
var lamp_pool:Array[OmniLight3D]=[]
var chime:=AudioStreamPlayer3D.new()
var entry:=0.
var dwell:=0.
var spin:=0.
const SITE:=Vector3(-12.45,-10.55,108.3)
const AXIS:=PI-.71

static func local_point(p:Vector3)->Vector3:
	return (p-SITE).rotated(Vector3.UP,-AXIS)

# Match the valley of the three dormers to the Blender spline.
static func gable(v:Vector3,center:float,end:float,width:float,eave:float,tip:float)->float:
	var t:=absf(v.x-center)/width
	if t>1. or v.z<.12 or v.z>end+.31:return -INF
	var left:=0.
	var right:=1.
	for i in 7:
		var u:=(left+right)*.5
		if u-.086*sin(TAU*u)<t:left=u
		else:right=u
	return eave+(tip-eave)*(1.-(left+right)*.5)*(1.-.51*(end-v.z)/(end-.12))+.065

static func roof_at(p:Vector3)->float:
	var v:=local_point(p)
	var roof:=-INF
	if absf(v.x)<4.49 and absf(v.z)<3.56:
		roof=6.73-absf(v.z)*.949
	if v.z>.12 and v.z<3.91:
		roof=maxf(roof,gable(v,0.,3.574,1.426,4.065,7.512))
		roof=maxf(roof,gable(v,-2.692,3.172,.934,3.962,5.93))
		roof=maxf(roof,gable(v,2.714,3.334,.912,3.858,5.692))
	if absf(v.x)<1.81 and v.z>2.63 and v.z<4.736:
		roof=maxf(roof,3.92-.682*absf(v.x))
	if Vector2(v.x+3.948,v.z+.745).length_squared()<1.34:
		roof=maxf(roof,5.45)
	return SITE.y+roof

static func indoors(p:Vector3)->bool:
	var v:=local_point(p)
	return absf(v.x)<3.885 and absf(v.z)<2.885 and v.y<3.62 and v.y>-.05

static func on_boards(p:Vector3)->bool:
	var v:=local_point(p)
	return v.y>.245 and v.y<3.4 and ((absf(v.x)<3.885 and absf(v.z)<2.91) or (absf(v.x)<1.61 and v.z>2.855 and v.z<4.51))

static func shelter_mix(p:Vector3)->float:
	var v:=local_point(p)
	if v.y>4.15 or v.y<-.6:return 0.
	return (1.-smoothstep(3.58,4.,absf(v.x)))*(1.-smoothstep(2.44,3.27,absf(v.z)))*(1.-smoothstep(3.2,4.15,v.y))

func solid(body:PhysicsBody3D,p:Vector3,size:Vector3,xrot:=0.) -> void:
	var hit:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	hit.shape=box
	hit.position=p
	hit.rotation.x=xrot
	body.add_child(hit)

func barriers(house:StaticBody3D):
	# One continuous plane over the floorboards, one gentle ramp along the stone treads.
	solid(house,Vector3(0,.145,0),Vector3(7.94,.584,5.912))
	solid(house,Vector3(0,3.568,0),Vector3(7.608,.185,5.457))
	solid(house,Vector3(0,.151,3.435),Vector3(3.192,.486,1.256))
	solid(house,Vector3(0,.078,4.504),Vector3(2.098,.182,1.199),.406)
	solid(house,Vector3(0,.338,3.008),Vector3(1.72,.146,.447),.133)
	# Open entrance. The lintel is independent of the swinging leaves.
	solid(house,Vector3(0,1.972,-2.737),Vector3(7.73,3.495,.245))
	solid(house,Vector3(0,3.012,2.817),Vector3(1.79,1.257,.47))
	for s in [-1.,1.]:
		solid(house,Vector3(s*3.78,1.962,0),Vector3(.264,3.493,5.742))
		solid(house,Vector3(s*2.359,1.994,2.765),Vector3(3.105,3.45,.347))
		solid(house,Vector3(s*1.393,1.436,4.284),Vector3(.26,2.79,.267))
		solid(house,Vector3(s*2.44,.758,3.462),Vector3(1.665,1.51,.773))
		solid(house,Vector3(s*2.411,.91,2.238),Vector3(2.016,.955,.893))
		solid(house,Vector3(s*2.209,1.76,-2.302),Vector3(2.236,2.666,.557))
		solid(house,Vector3(s*2.619,.233,4.076),Vector3(1.154,.46,.586))
	solid(house,Vector3(3.155,1.064,-.031),Vector3(.996,1.26,3.64))
	solid(house,Vector3(-2.543,.912,-.061),Vector3(.883,.944,3.291))
	var tea_top:=CylinderShape3D.new()
	tea_top.radius=.495
	tea_top.height=.792
	var tea_hit:=CollisionShape3D.new()
	tea_hit.position=Vector3(1.871,.833,0.)
	tea_hit.shape=tea_top
	house.add_child(tea_hit)
	for side in [-1.,1.]:
		solid(house,Vector3(1.871,.935,side*.828),Vector3(.482,.995,.50))
	var drum:=CylinderShape3D.new()
	drum.radius=.815
	drum.height=1.239
	var hit:=CollisionShape3D.new()
	hit.position=Vector3(0,1.051,-.54)
	hit.shape=drum
	house.add_child(hit)
	var dial:=SphereShape3D.new()
	dial.radius=.535
	var globe:=CollisionShape3D.new()
	globe.position=Vector3(0,2.03,-.54)
	globe.shape=dial
	house.add_child(globe)
	for leaf in [west,east]:
		var hand:=1. if leaf==west else -1.
		leaf.name="WestHinge" if hand>0. else "EastHinge"
		leaf.collision_layer=1
		leaf.collision_mask=0
		leaf.sync_to_physics=false
		leaf.position=Vector3(-hand*.814,0,2.792)
		add_child(leaf)
		solid(leaf,Vector3(hand*.406,1.417,0),Vector3(.804,1.948,.12))

func lamp(p:Vector3,color:Color,power:float,reach:float,night_gain:float):
	var node:=OmniLight3D.new()
	node.position=p
	node.light_color=color
	node.light_energy=power
	node.omni_range=reach
	node.omni_attenuation=1.39
	node.light_specular=.49
	if is_equal_approx(p.x,-1.842):
		node.shadow_enabled=true
		node.omni_shadow_mode=OmniLight3D.SHADOW_CUBE
		node.shadow_bias=.039
		node.shadow_normal_bias=.27
		node.light_size=.078
		node.distance_fade_shadow=9.
	node.set_meta("base",power)
	node.set_meta("extra",night_gain)
	node.distance_fade_enabled=true
	node.distance_fade_begin=18.
	node.distance_fade_length=12.
	add_child(node)
	lamp_pool.append(node)

func install(game:Node3D):
	name="Kirisame"
	lighting=game.lighting
	actor=game.body
	game.add_child(self)
	position=SITE
	rotation.y=AXIS
	var home:Node3D=SHOP.instantiate()
	add_child(home)
	var house:=StaticBody3D.new()
	house.collision_layer=1|(1<<14)
	house.collision_mask=0
	add_child(house)
	barriers(house)
	var surfaces:=0
	var seen:={}
	for part:MeshInstance3D in home.find_children("*","MeshInstance3D",true,false):
		var id:=String(part.name).left(2)
		for i in part.mesh.get_surface_count():
			var m:=part.get_active_material(i) as StandardMaterial3D
			if not m:continue
			surfaces+=1
			if seen.has(m):continue
			seen[m]=true
			m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			match m.resource_name:
				"Tideglass sapphire","Tideglass sea green","Tideglass opal":
					m.emission_enabled=true
					m.emission=m.albedo_color
					fanlights.append(m)
				"Amber panes":
					panes=m
					m.emission_enabled=true
					m.emission=Color(1.,.66,.28)
				"Gold leaf":
					m.emission_enabled=true
					m.emission=Color(.94,.64,.26)
					m.emission_energy_multiplier=.28
				"Leaded bottle glass":
					m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color=Color(.68,.82,.84,.105)
				"Beeswax flame","Glass · teal tonic","Glass · wild plum":
					m.emission_enabled=true
					m.emission=m.albedo_color
					m.emission_energy_multiplier=2.26 if m.resource_name=="Beeswax flame" else .38
		if id=="15" or id=="16":
			part.reparent(west if id=="15" else east,true)
		elif id=="22":orbiters.append(part)
		elif id in ["04","09"] or (id in ["30","31","32"] and "turned" in part.name) or (id in ["03","07"] and ("12_0" in part.name or "12.0" in part.name or "16_0" in part.name or "16.0" in part.name)):
			var hit:=CollisionShape3D.new()
			hit.shape=part.mesh.create_trimesh_shape()
			house.add_child(hit)
			hit.global_transform=part.global_transform
	for s in [-1.,1.]:
		lamp(Vector3(s*1.56,2.12,4.62),Color("#ffba68"),.11,3.42,1.67)
		lamp(Vector3(s*1.842,2.493,-.26),Color("#ffcb8d"),1.89 if s<0 else 1.09,4.64,.47)
		lamp(Vector3(s*2.311,1.746,2.167),Color("#ffc283"),.68,2.71,.98)
	lamp(Vector3(0,2.224,-.283),Color("#ffd175"),.64,2.12,.3)
	lamp(Vector3(.027,2.686,-1.523),Color("#acdafa"),.99,3.94,-.51)
	lamp(Vector3(2.93,1.936,.41),Color("#6ee5fa"),.32,1.65,.095)
	chime.stream=preload("res://assets/kiri/lintel.wav")
	chime.position=Vector3(0,2.51,2.46)
	chime.volume_db=-19.
	chime.unit_size=1.65
	chime.max_distance=9.
	add_child(chime)
	_process(0.)
	print("ATELIER ",surfaces," colliders=",house.get_child_count()," panels=",west.get_child_count()-1,"/",east.get_child_count()-1," orbit=",orbiters.size()," panes=",is_instance_valid(panes))

func _physics_process(dt:float):
	if not actor:return
	var v:=to_local(actor.global_position)
	# A wider hold zone lets the player stop, sidestep, reverse or back out safely.
	var near:bool=absf(v.x)<1.126 and v.z>.916 and v.z<5.14 and v.y<2.32 and v.y>-.28
	if near and not get_parent().air.mounted:
		if entry==0. and dwell<=0.:chime.play()
		dwell=.79
	elif dwell>0. and absf(v.x)<1.204 and v.z>1.392 and v.z<4.11 and v.y<2.284:
		dwell=.79
	else:dwell=maxf(0.,dwell-dt)
	var target:=1. if dwell>0. else 0.
	if entry!=target:
		entry=move_toward(entry,target,dt*(2.84 if target>0. else 1.58))
		var arc:=smoothstep(0.,1.,entry)*1.619
		west.rotation.y=arc
		east.rotation.y=-arc

func _process(dt):
	spin=fmod(spin+dt*.193,TAU)
	for ring in orbiters:ring.rotation.y=spin
	var moon:float=lighting.time_mix.w
	if absf(last_night-moon)<.002:return
	last_night=moon
	for tile in fanlights:tile.emission_energy_multiplier=.11+.96*moon
	if panes:panes.emission_energy_multiplier=.27+moon*1.82
	for light in lamp_pool:
		light.light_energy=float(light.get_meta("base"))+moon*float(light.get_meta("extra"))
