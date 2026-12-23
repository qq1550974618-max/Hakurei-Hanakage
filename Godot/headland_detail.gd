extends Node3D
const Nursery=preload("res://woodland_forms.gd")
const Carved=preload("res://carved_garden.gd")

var hill
var rng:=RandomNumberGenerator.new()
var grass:Dictionary={}
var fern:Dictionary={}
var rocks:Dictionary={}
var shore_segments:=0

func build(world) -> void:
	hill=world;rng.seed=138661
	await get_tree().physics_frame
	await get_tree().physics_frame
	var path:Array=hill.get_parent().layout.backtrail
	for i in 198:
		var center:=Vector2(rng.randf_range(-22.,28.),rng.randf_range(56.,94.))
		for j in 7:
			var x:=center.x+rng.randfn(0.,1.26);var n:=center.y+rng.randfn(0.,1.67)
			var leave_path:=false
			for marker:Array in path:
				if Vector2(x,n).distance_squared_to(Vector2(marker[0],marker[1]))<2.4:
					leave_path=true;break
			if leave_path or Vector2(x+7.47,n-67.1).length_squared()<5.5:continue
			var ground_mask:=(1<<14) if n<hill.SEAM else (1<<27)
			var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,90.,-n),Vector3(x,-40.,-n),ground_mask))
			if hit.is_empty() or Vector3(hit.normal).y<.66:continue
			var h:float=hit.position.y
			var foot:=Vector3(x,h-.018,-n)
			var s:=rng.randf_range(.66,1.29)
			if j==0 and i%3==0:place(rocks,foot-Vector3.UP*.09,Vector3(s*1.14,s*.55,s*.76))
			elif j<3:place(fern,foot,Vector3(1.33,1.04,1.33)*s)
			else:place(grass,foot,Vector3(s*1.56,1.22*s,s*1.56))
	plant_forest_edges()
	# Find the coastline from the same triangular terrain interpolant used by flight.
	var foam:=SurfaceTool.new();foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments:Array=[]
	var normals:Dictionary={}
	var joins:Dictionary={}
	for n in range(152,260,4):
		for x in range(-152,152,4):
			var p:=[Vector2(x,n),Vector2(x+4,n),Vector2(x+4,n+4),Vector2(x,n+4)]
			var h:Array[float]=[]
			for q:Vector2 in p:h.append(hill.height_at(q.x,q.y)-hill.SEA)
			var edge:Array[Vector2]=[]
			for k in 4:
				var b:=(k+1)%4
				if is_finite(h[k]) and is_finite(h[b]) and (h[k]>0.)!=(h[b]>0.):edge.append(p[k].lerp(p[b],h[k]/(h[k]-h[b])))
			if edge.size()!=2:continue
			var d:=edge[0].direction_to(edge[1]);var out:=Vector2(-d.y,d.x)
			var mid:=edge[0].lerp(edge[1],.5)
			if hill.height_at(mid.x+out.x,mid.y+out.y)>hill.SEA:out=-out
			segments.append([edge,out])
			for point:Vector2 in edge:
				var knot:=Vector2i((point*256.).round())
				normals[knot]=Vector2(normals.get(knot,Vector2.ZERO))+out
				joins[knot]=int(joins.get(knot,0))+1
			shore_segments+=1
			if rng.randf()>.47:continue
			for k in rng.randi_range(2,5):
				var xy:=mid+out*rng.randf_range(-1.3,2.5)+d*rng.randfn(0.,1.38)
				var height:float=hill.height_at(xy.x,xy.y)
				var s:=rng.randf_range(.32,1.42)
				if height<hill.SEA-1.5:continue
				place(rocks,Vector3(xy.x,height-.09,-xy.y),Vector3(1.4,.76,.98)*s)
	# Adjacent swash strips share both rails even around the curved shelf.
	for segment:Array in segments:
		var ends:Array=segment[0]
		for uv:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			var root:Vector2=ends[int(uv.x)]
			var knot:=Vector2i((root*256.).round())
			var n:Vector2=normals[knot]
			var outward:=n.normalized() if n.length_squared()>.0001 else Vector2(segment[1])
			var xy:=root+outward*(-.12+4.65*uv.y)
			var depth:float=clampf(hill.SEA-hill.height_at(xy.x,xy.y),0.,4.)
			foam.set_color(Color(1.,1.,1.,1. if joins[knot]>1 else 0.))
			foam.set_uv2(Vector2(depth,0.));foam.set_uv(uv)
			foam.add_vertex(Vector3(xy.x,hill.SEA+.052,-xy.y))
	foam.set_color(Color.WHITE);foam.set_uv2(Vector2(.4,0.))
	for reef:Array in hill.sites.reefs:
		var centre:=Vector3(reef[0],hill.SEA+.084,reef[1])
		var radius:float=reef[2]
		for j in 24:
			for corner:Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
				var angle:=TAU*(float(j)+corner.x)/24.
				var dir:=Vector3(cos(angle),0.,sin(angle)*.78)
				var breadth:=radius+.29*corner.y+.047*sin(angle*3.+centre.x)
				foam.set_uv(Vector2(angle/TAU,corner.y));foam.add_vertex(centre+dir*breadth)
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shore_foam.gdshader")
	mat.set_shader_parameter("eddies",preload("res://assets/tidal-shear.png"))
	if shore_segments>0:
		foam.set_material(mat);var tide:=MeshInstance3D.new();tide.mesh=foam.commit();tide.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(tide)
	for tile:Vector2i in rocks:
		var rows:Array=rocks[tile]
		var sets:Dictionary={}
		for i in rows.size():
			var key:=posmod(tile.x+3*tile.y+i,7)
			if not sets.has(key):sets[key]=[]
			sets[key].append(rows[i])
		for k:int in sets:
			Carved.group(self,sets[k],Carved.meshes["Stone"+str(k)],rows[0].origin,0.,120.,"Coast granite")
	for vegetation in [fern,grass]:
		for tile:Vector2i in vegetation:
			var rows:Array=vegetation[tile]
			var form:=("Fern" if is_same(vegetation,fern) else "Grass")+str(posmod(tile.x+tile.y,3))
			Carved.plant(self,form,rows,rows[0].origin)

func place(group:Dictionary,foot:Vector3,size_m:Vector3) -> void:
	var stone:=is_same(group,rocks)
	if Nursery.exclude(foot.x,foot.z,"headland rocks" if stone else "headland herb",stone):return
	var tile:=Vector2i(floori(foot.x/20.),floori(foot.z/20.))
	if not group.has(tile):group[tile]=[]
	group[tile].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(size_m),foot))


func plant_forest_edges() -> void:
	var shrubs:Array[Transform3D]=[]
	var litter:Array[Transform3D]=[]
	var placement:=RandomNumberGenerator.new();placement.seed=200314
	for zone in [Rect2(-21,8,15,34),Rect2(6,7,15,36),Rect2(-56,-127,30,33),Rect2(26,-122,26,36)]:
		for cluster in 14:
			var center:=Vector2(zone.position.x+placement.randf()*zone.size.x,zone.position.y+placement.randf()*zone.size.y)
			for j in 6:
				var p:=center+Vector2(placement.randfn(0.,1.09),placement.randfn(0.,1.31))
				if absf(p.x)<4.65 or (p.y<0. and absf(p.x)<17.):continue
				if p.y>=42. and p.y<=78. and absf(p.x-hill.get_parent().road_x(-p.y))<2.55:continue
				var blocked:=false
				for lamp:Array in hill.get_parent().layout.luminaries:
					if lamp[3]=="stone" and p.distance_squared_to(Vector2(lamp[0],lamp[2]))<5.8:blocked=true;break
				if blocked:continue
				if j>=3 and Nursery.exclude(p.x,p.y,"margins"):continue
				var h:float=hill.height_at(p.x,-p.y)
				if not is_finite(h):
					var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,80.,p.y),Vector3(p.x,-45.,p.y),1<<14))
					if hit.is_empty() or Vector3(hit.normal).y<.70:continue
					h=hit.position.y
				var pos:=Vector3(p.x,h-.027,p.y)
				var s:=placement.randf_range(.56,1.02)
				if j<2:place(fern,pos,Vector3(s*1.05,s*.77,s))
				elif j==2:place(rocks,pos-Vector3.UP*.068,Vector3(.66,.32,.51)*s)
				elif j==3:shrubs.append(Transform3D(Basis(Vector3.UP,placement.randf()*TAU).scaled_local(Vector3(.63,.71,.65)*s),pos))
				else:litter.append(Transform3D(Basis(Vector3.UP,placement.randf()*TAU).scaled_local(Vector3(.74,.18,.68)*s),pos))
	for rows in [shrubs,litter]:
		if rows.is_empty():continue
		var form:String="Camellia0" if is_same(rows,shrubs) else "LitterLeaf"
		Carved.group(self,rows,Carved.meshes[form],rows[0].origin,0.,72.,"Forest margin "+form)
