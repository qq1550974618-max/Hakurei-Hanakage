extends Node3D
# V23D NTE (异环) lush continuous velvet grass carpet, airy white/violet wildflower mist,
# fluffy creamy-gold bottlebrush foxtail sprays, low sunny leafy border mats, soft rounded
# shrubs & Cycles-AO-baked mossy boulders. Zero intrusion onto stairs, paths, basin or courtyard.
const LIB=preload("res://assets/v23d/slope-flora-hq.glb")
const FORMS=["VelvetTurf","MeadowBloom","FoxtailPlume","ShrubMound","MossRock","CloverMat"]
const COUNT=[3,2,2,3,3,2]
const DIST=[[0.,17.,40.,96.],[0.,16.,38.,90.],[0.,20.,46.,98.],[0.,26.,62.,150.],[0.,26.,62.,150.],[0.,16.,38.,84.]]
const SHADE=preload("res://slope_flora.gdshader")
const ROCK=preload("res://slope_bank_rock.gdshader")
const COVER=preload("res://assets/weather-height.png")
const FENCES=[Rect2(-7.87,-59.40,4.85,5.10),Rect2(.03,-48.35,2.65,2.76),Rect2(4.49,-35.16,1.42,4.48)]
const UP=Vector3.UP
var meshes:Dictionary={}
var radii:Dictionary={}
var heights:Dictionary={}
var materials:Array[ShaderMaterial]=[]
var batches:Dictionary={}
var rand:=RandomNumberGenerator.new()
var trail:=PackedVector2Array()
var keep:Array[Vector3]=[]
var grove:Array[Vector2]=[]
var stems:Array[Vector2]=[]
var map:Dictionary
var phys:PhysicsDirectSpaceState3D
var lily:Dictionary={}
var big:Array[Vector3]=[]
var tally:=[[0,0,0,0,0,0],[0,0,0,0,0,0],[0,0,0,0,0,0]]
var holes:=0
var measured:=0
var depth_min:=999.
var density:Dictionary={}
var blooms:=[0,0,0]

static func install(land:Node3D,layout:Dictionary,wind:Array)->void:
	var bed=load("res://slope_flora.gd").new()
	bed.name="SlopeFlora"
	land.add_child(bed)
	bed.global_transform=Transform3D.IDENTITY
	bed.prepare(land,layout,wind)
	bed.settle.call_deferred()

func prepare(land:Node3D,layout:Dictionary,wind:Array)->void:
	map=layout
	rand.seed=230417
	var source:=LIB.instantiate()
	for form:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		var key:=str(form.name)
		var kind:=key.get_slice("_",0)
		meshes[key]=form.mesh
		var radius:float=radii.get(kind,0.)
		var bound:=form.mesh.get_aabb()
		heights[kind]=maxf(heights.get(kind,0.),bound.end.y)
		for v:Vector3 in form.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			radius=maxf(radius,Vector2(v.x,v.z).length())
		radii[kind]=radius
	source.free()
	for k in 6:
		var mat:=ShaderMaterial.new()
		mat.shader=ROCK if k==4 else SHADE
		mat.set_shader_parameter("roof_cover",COVER)
		if k==4:
			mat.set_shader_parameter("rock_map",preload("res://assets/v11-rock-base.jpg"))
			mat.set_shader_parameter("moss_map",preload("res://assets/v11-moss-base.jpg"))
			mat.set_shader_parameter("grain",preload("res://assets/detail-mineral.png"))
		else:
			mat.set_shader_parameter("species",k)
			land.get_parent().highlands.receivers.append(mat)
			wind.append(mat)
		materials.append(mat)
	for a:Array in layout.backtrail:trail.append(Vector2(a[0],-float(a[1])))
	for i in layout.trail_obstacles.size():
		var a:Array=layout.trail_obstacles[i]
		# Keep an open mossy frame around the sculpted Tsukubai basin at (9.96, -37.86) so weeds never bury it.
		var is_basin:bool=absf(float(a[0])-9.96)<.25 and absf(float(a[1])-37.86)<.25
		var safe:=.78 if is_basin else (1.4 if i<3 else (1.10 if i==8 else (1.35 if i==9 else (2.14 if i==12 else 1.15))))
		keep.append(Vector3(a[0],-float(a[1]),safe))
	for a:Array in layout.luminaries:
		if a[3]=="stone":keep.append(Vector3(a[0],a[2],1.55))
	for a:Array in layout.trees:
		var p:=Vector2(a[0],-float(a[1]))
		if absf(p.x)>24.:continue
		if p.y>15. && p.y<40.:grove.append(p)
		if p.y< -23. && p.y> -70.:stems.append(p)
	for o:Node3D in land.find_children("Higanbana*","MeshInstance3D",true,false):
		var p:=Vector2(o.global_position.x,o.global_position.z)
		var c:=Vector2i((p/2.).floor())
		if not lily.has(c):lily[c]=[]
		lily[c].append(p)
	set_meta("red_cells",lily.size())

func path_gap(p:Vector2)->float:
	var gap:=INF
	var a:=trail[0]
	for i in range(1,trail.size()):
		var b:=trail[i]
		gap=minf(gap,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
		a=b
	return sqrt(gap)

func clear_site(p:Vector2,r:float,z:int,k:int)->bool:
	if p.y+r>=-18.5 && p.y-r<=13.8 && absf(p.x)<=11.5+r:return false
	# Hug stair curb tightly without ever intruding onto the granite steps or side curbs (|x| <= 2.95)
	var stair_clear:=2.95 if k in [0,5] else 3.08
	if p.y+r>=14. && p.y-r<=41.8 && absf(p.x)<=stair_clear+r:return false
	if p.y+r>=41. && p.y-r<=79. && absf(p.x+6.4*smoothstep(43.,68.,p.y))<3.15+r*1.06:return false
	if p.y< -19.:
		var gap:=path_gap(p)
		var min_g:=1.45 if k in [0,5] else 1.58
		if gap<min_g+r || gap>18.0:return false
		if k in [2,5] && gap>5.2:return false
		for rect:Rect2 in FENCES:
			if rect.grow(r+.14).has_point(p):return false
		var cell:=Vector2i((p/2.).floor())
		for a in range(-1,2):
			for b in range(-1,2):
				for q:Vector2 in lily.get(cell+Vector2i(a,b),[]):
					# Soft low turf may cushion near spider lilies; tall shrubs/plumes stay clear
					var pad:=.12 if k==0 else .24
					if p.distance_squared_to(q)<(r+pad)*(r+pad):return false
	if z==2:
		var dist:=absf(p.x+6.4*smoothstep(43.,68.,p.y))
		if dist>15. || (k==3 && dist<6.5):return false
		if absf(p.x+6.4)<3.7+r && p.y>68.4-r:return false
		var stream:Array=map.stream[clampi(roundi((p.x+196.)*2.),0,map.stream.size()-1)]
		if p.y+r> -float(stream[1])-float(stream[3])-.35:return false
	for c:Vector3 in keep:
		if absf(c.y-p.y)<r+c.z && p.distance_squared_to(Vector2(c.x,c.y))<pow(c.z+r,2.):return false
	if k in [3,4]:
		for c:Vector3 in big:
			if p.distance_squared_to(Vector2(c.x,c.y))<pow((r+c.z)*.66,2.):return false
	return true

func at(p:Vector2)->Dictionary:
	return phys.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,32.,p.y),Vector3(p.x,-26.,p.y),1<<14))

func plant(z:int,k:int,p:Vector2,forced:=-1)->bool:
	var variant:=rand.randi_range(0,COUNT[k]-1) if forced<0 else forced
	var key:String=FORMS[k]+str(variant)
	var size:=rand.randf_range(.86,1.14)
	if k==0:size=rand.randf_range(.92,1.18)
	elif k==5:size=rand.randf_range(.84,1.18)
	var sy:=rand.randf_range(.86,1.12)
	if z==2:sy=rand.randf_range(.62,.80);size*=.78
	if z==0 && p.y<18. && k in [3,4]:sy*=.70;size*=.80
	var margin:float=[.06,.08,.12,.055,.0,.06][k]
	# Use tight clearance check radius (turf/clover outer soft tips may feather cleanly to curb edge)
	var radius:float=radii[key]*size*(.82 if k==0 else .86 if k in [1,5] else 1.0)
	var h:float=heights[key]*sy
	var cell:=Vector2i(p.floor())
	if k==0:
		# Tight overlapping velvet spacing (.34^2 -> seamless continuous grass ocean!)
		for i in range(-1,2):
			for j in range(-1,2):
				for q:Vector2 in density.get(cell+Vector2i(i,j),[]):
					if p.distance_squared_to(q)<.34:return false
	if not clear_site(p,radius+margin,z,k):return false
	var soil:=at(p)
	if soil.is_empty():holes+=1;return false
	var n:Vector3=soil.normal
	if n.y<(.58 if k==4 else .66):return false
	if z==2 && soil.position.y< -10.94:return false
	var u:=UP.lerp(n,.76).normalized()
	if not clear_site(p,radius+margin+h*sqrt(maxf(.0,1.-u.y*u.y))*.65,z,k):return false
	var b:=Basis(Quaternion(UP,n))*Basis(UP,rand.randf_range(0.,TAU))
	b.y=u
	b=b.scaled_local(Vector3(size,sy,size))
	var burial:=rand.randf_range(.024,.038)
	if k==3:burial=rand.randf_range(.045,.065)
	if k==4:burial=rand.randf_range(.174,.238)
	var frame:=Transform3D(b,soil.position-UP*burial)
	if k==4:
		var best:=INF
		for lod in 3:
			var lowest:=Vector3(0.,INF,0.)
			var form:Mesh=meshes[key+"_L"+str(lod)]
			for v:Vector3 in form.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var t:=frame*v
				if t.y<lowest.y:lowest=t
			var foot:=at(Vector2(lowest.x,lowest.z))
			if foot.is_empty():holes+=1;return false
			best=minf(best,foot.position.y-lowest.y)
		if best<.103:frame.origin.y-=.103-best;best=.103
		depth_min=minf(depth_min,best)
	if k in [3,4]:big.append(Vector3(p.x,p.y,radius))
	if k==0:
		if not density.has(cell):density[cell]=[]
		density[cell].append(p)
	var chunk:=Vector2i((p/17.).floor())
	var batch:=str(z)+"."+str(chunk.x)+"."+str(chunk.y)+"."+key
	if not batches.has(batch):batches[batch]=[]
	var pigment:=float(variant) if k==1 else rand.randf()
	batches[batch].append([frame,Color(float(z==2),pigment,DIST[k][3],margin),k,key])
	if k==1 && variant==0:blooms[z]+=1
	tally[z][k]+=1;measured+=1
	return true

func candidate(z:int,k:int,iteration:int)->Vector2:
	var side:float=1. if rand.randi()%2 else -1.
	if z==0:
		if k==3 && grove.size()>0 && iteration%4!=0:
			return grove[rand.randi()%grove.size()]+Vector2.from_angle(rand.randf()*TAU)*1.12
		var point:=Vector2(side*rand.randf_range(3.55,21.0),rand.randf_range(14.5 if k!=2 else 17.5,40.8))
		if k==4:
			point.x=side*rand.randf_range(4.46,8.6)
			point.y=rand.randf_range(20.4,38.0)
		elif k==1:point.x=side*rand.randf_range(3.65,14.5)
		elif k==2:point.x=side*rand.randf_range(3.65,9.2)
		elif k==5:point.x=side*rand.randf_range(3.55,7.2)
		return point
	if z==1:
		if k==3 && stems.size()>0 && iteration%3!=0:
			return stems[rand.randi()%stems.size()]+Vector2.from_angle(rand.randf()*TAU)*1.20
		if (k==0 || k==3) && iteration%7==1:return Vector2(side*rand.randf_range(12.2,24.2),rand.randf_range(-19.,13.6))
		var idx:=rand.randi_range(0,trail.size()-2)
		var direction:=(trail[idx+1]-trail[idx]).normalized()
		var d:float
		if k==2:d=rand.randf_range(1.95,4.45)
		elif k==5:d=rand.randf_range(1.75,4.10)
		elif k==1:d=2.1+pow(rand.randf(),1.45)*9.8
		else:d=1.8+pow(rand.randf(),1.35)*15.2
		return trail[idx].lerp(trail[idx+1],rand.randf())+direction.orthogonal()*side*d
	var y:=rand.randf_range(42.65,76.8)
	return Vector2(-6.4*smoothstep(43.,68.,y)+side*rand.randf_range(4.0 if k==0 else 6.8,14.6),y)

func patch(z:int,k:int,amount:int)->void:
	var i:=0
	while tally[z][k]<amount && i<amount*22:
		i+=1
		var pos:=candidate(z,k,i)
		var count:=rand.randi_range(4,7) if k==1 else (rand.randi_range(3,5) if k in [2,5] else 1)
		var hue:=0 if rand.randf()<.56 else 1
		for t in count:
			if k==1:
				if blooms[z]>=roundi(.56*amount):hue=1
				elif tally[z][k]-blooms[z]>=roundi(.44*amount):hue=0
			var p:=pos
			if t!=0:p+=Vector2.from_angle(2.40*t)*(.42+.22*t)
			if z==0 && (p.y<14. || p.y>41.8 || absf(p.x)>23. || absf(p.x)<3.2):continue
			if z==1 && (p.y< -74. || (p.y> -21. && (p.y< -20. || absf(p.x)<12.0 || absf(p.x)>24.5 || p.y>14.))):continue
			if plant(z,k,p,hue if k==1 else -1) && tally[z][k]>=amount:break

# Fixed, surveyed beds. Layout edits and missing cache fall back to the same physics solve.
const BEDS:="res://assets/kozue/terrace.bin"
func restore_beds()->bool:
	if !FileAccess.file_exists(BEDS) || FileAccess.get_sha256("res://assets/layout.json")!="c669acb5d0c41f1e4469924b7da93d5daee8a5ee6cc184a4b56f219f58ad9cba":return false
	var bytes:=FileAccess.get_file_as_bytes(BEDS)
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	if digest.finish().hex_encode()!="067b53386f2acb5973bf3abac869585180b52b29d9b2e990e7ba8a03e8c8d9aa":return false
	var record=bytes_to_var(bytes)
	if !(record is Array) or record.size()!=6 or !(record[0] is Dictionary):return false
	batches=record[0]
	tally=record[1]
	holes=record[2]
	measured=record[3]
	depth_min=record[4]
	set_meta("survey",true)
	finish_beds(record[5])
	return true

func settle()->void:
	await get_tree().physics_frame
	if restore_beds():return
	phys=get_world_3d().direct_space_state
	# Dense staggered velvet carpet grid along both stair flanks (zero bare-earth holes!)
	for side:float in [-1.,1.]:
		for row in 36:
			for col in 24:
				var jitter:=rand.randf_range(-.14,.14)
				var x:=3.72+.74*col+.16*sin(row*1.19)+jitter
				var y:=14.35+.75*row+.14*sin(.72*col)+rand.randf_range(-.14,.14)
				plant(0,0,Vector2(x*side,y))
	patch(0,0,1680)
	plant(0,4,Vector2(-5.66,19.96),1)
	plant(0,4,Vector2(-7.13,20.18),0)
	plant(0,4,Vector2(-4.92,22.02),2)
	patch(0,4,23);patch(0,3,48);patch(0,1,240);patch(0,2,96);patch(0,5,120)
	# Dense velvet carpet along backtrail flanks (follows trail ribbons first so shoulders are unbroken plush grass!)
	for seg in trail.size()-1:
		var a:=trail[seg]; var b:=trail[seg+1]
		var dir:=(b-a).normalized(); var perp:=dir.orthogonal()
		for step in 3:
			var c:=a.lerp(b,(float(step)+.35)/3.)
			for side:float in [-1.,1.]:
				for ring in 8:
					var dist_o:=2.15+.82*ring+rand.randf_range(-.18,.18)
					plant(1,0,c+perp*(side*dist_o)+dir*rand.randf_range(-.22,.22))
	patch(1,4,16);patch(1,3,56);patch(1,0,2150);patch(1,1,290);patch(1,2,148);patch(1,5,155)
	# Keep bamboo grove understory quiet & breathable like V17A
	patch(2,0,420);patch(2,3,10)
	finish_beds(lily.size())

func finish_beds(lilies:int)->void:
	for batch:String in batches:mount(batch,batches[batch])
	set_meta("tally",tally)
	set_meta("holes",holes)
	set_meta("rocks",depth_min)
	print("SLOPE_LOADED ",tally," ",measured," placements ",batches.size()*3," passes missing ",holes," depth ",depth_min," lily ",lilies," surveyed ",has_meta("survey"))
	batches.clear();density.clear();big.clear();lily.clear();map={};phys=null

func mount(label:String,rows:Array)->void:
	var k:int=rows[0][2]
	var kind:String=rows[0][3]
	var pivot:Vector3=rows[0][0].origin
	var extent:=AABB(Vector3.ZERO,Vector3.ZERO)
	for row:Array in rows:extent=extent.expand(row[0].origin-pivot)
	extent=extent.grow(1.85 if k in [3,4] else 1.25)
	for l in 3:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=meshes[kind+"_L"+str(l)]
		mm.instance_count=rows.size()
		mm.custom_aabb=extent
		for i in rows.size():
			var tr:Transform3D=rows[i][0]
			tr.origin-=pivot
			mm.set_instance_transform(i,tr)
			mm.set_instance_custom_data(i,rows[i][1])
		var node:=MultiMeshInstance3D.new()
		node.name=label.replace(".","_")+"_L"+str(l)
		node.position=pivot
		node.multimesh=mm
		node.layers=1<<18
		node.material_override=materials[k]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k in [3,4] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_begin=DIST[k][l]
		node.visibility_range_end=DIST[k][l+1]
		node.visibility_range_begin_margin=.0 if not l else .45
		node.visibility_range_end_margin=.45 if l<2 else 1.4
		node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(node)
