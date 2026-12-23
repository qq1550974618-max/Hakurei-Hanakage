extends Node3D
const Nursery=preload("res://woodland_forms.gd")

const SEA := -11.5
const SEAM := 74.76
const FIELD := preload("res://spring_field.gdshader")
const LAND := preload("res://assets/highlands.glb")
const MARKS := 32
const RECOVERY := 2.85
var drift_map:Image
var sites:Dictionary
var xs:PackedFloat32Array
var rows:PackedFloat32Array
var heights:PackedFloat32Array
var snow_track:=preload("res://snow_tracks.gd").new()
var marks:=PackedVector4Array()
var radii:=PackedFloat32Array()
var receivers:Array[ShaderMaterial]=[]
var clock:=0.
var cursor:=0
var written:=0
var last_sample:=-10.
var last_pos:=Vector3.INF
var bounds_active:=false
var awn_count:=0
var contact_petals:=GPUParticles3D.new()
var pollen:=GPUParticles3D.new()
var patch_count:=0
var plant_count:=0
var deck:=Vector3.ZERO
var entry:=Vector3.ZERO
var tea_places:Array[Vector3]=[]
var tea_parasol:Node3D
var sun_heads:ShaderMaterial
var ocean_bench:=Vector3.ZERO
var tree_sites:Array[Vector3]=[]

func position3(a:Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

var field_layout
func setup(forest:Node3D,water:ShaderMaterial,wind_materials:Array) -> void:
	sites=field_layout.source if field_layout else JSON.parse_string(FileAccess.get_file_as_string("res://assets/highlands.json"))
	xs=PackedFloat32Array(sites.xs);rows=PackedFloat32Array(sites.north)
	heights=FileAccess.get_file_as_bytes("res://assets/hill-heights.bin").to_float32_array()
	deck=position3(sites.deck);entry=position3(sites.meadow)
	var scenery:Node3D=LAND.instantiate()
	add_child(scenery)
	var ground:MeshInstance3D=scenery.get_node("HighlandsGround")
	var earth:=ShaderMaterial.new()
	earth.shader=preload("res://highland_ground.gdshader")
	preload("res://shrine_weather.gd").bind_petal_litter(earth)
	var drifts:=preload("res://assets/meadow-drifts.png")
	drift_map=drifts.get_image()
	if drift_map.is_compressed():drift_map.decompress()
	earth.set_shader_parameter("drift_map",drifts)
	earth.set_shader_parameter("moss",preload("res://assets/hakurei_moss-graded.jpg"))
	earth.set_shader_parameter("rock",preload("res://assets/hakurei_rock-graded.jpg"))
	earth.set_shader_parameter("sward",preload("res://assets/hill-sward.png"))
	earth.set_shader_parameter("upland_grain",preload("res://assets/upland-relief.png"))
	earth.set_shader_parameter("cliff_base",preload("res://assets/v11-rock-base.jpg"))
	earth.set_shader_parameter("cliff_detail",preload("res://assets/v11-rock-detail.jpg"))
	earth.set_shader_parameter("gravel_base",preload("res://assets/v11-gravel-base.jpg"))
	earth.set_shader_parameter("surface_micro",preload("res://assets/detail-mineral.png"))
	earth.set_shader_parameter("loam_base",preload("res://assets/v11-soil-base.jpg"))
	earth.set_shader_parameter("loam_detail",preload("res://assets/v11-soil-detail.jpg"))
	preload("res://shrine_weather.gd").bind_creek_bed(earth)
	ground.material_override=earth
	var ocean:MeshInstance3D=scenery.get_node("CoveSurface")
	ocean.material_override=water;ocean.layers=1<<17;ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var solids:=StaticBody3D.new()
	add_child(solids)
	for label in ["HighlandsGround","MossBoulders","HinokiDeck"]:
		var item:MeshInstance3D=scenery.get_node(label)
		var part:=CollisionShape3D.new()
		part.shape=item.mesh.create_trimesh_shape()
		if label=="HighlandsGround":
			var earth_body:=StaticBody3D.new()
			earth_body.name="NorthernGround";earth_body.collision_layer=1|(1<<27)
			add_child(earth_body);earth_body.add_child(part)
		else:solids.add_child(part)
		if label=="MossBoulders":item.hide()
		if label=="HinokiDeck":item.material_override=preload("res://carved_garden.gd").cape_material("Pile")
	scenery.get_node("GraniteLamp").hide()
	var pier:=preload("res://assets/cape-terrace.glb").instantiate()
	pier.name="HinokiLookout";add_child(pier);pier.position=deck
	var pier_finishes:Dictionary={}
	for piece:MeshInstance3D in pier.find_children("*","MeshInstance3D",true,false):
		for j in piece.mesh.get_surface_count():
			var finish:=piece.mesh.surface_get_material(j) as StandardMaterial3D
			if not finish:continue
			var tag:=finish.resource_name
			if not tag.begins_with("Shio "):
				piece.set_surface_override_material(j,preload("res://carved_garden.gd").cape_material(tag))
				continue
			finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if tag not in ["Shio Coastal granite","Shio Bleached cypress","Shio Bench heartwood","Shio Oil finished cypress","Shio Tarred beams"]:continue
			if not pier_finishes.has(finish):
				var plank:=ShaderMaterial.new()
				plank.shader=preload("res://pier.gdshader")
				plank.set_shader_parameter("face",finish.albedo_texture)
				plank.set_shader_parameter("relief",finish.normal_texture)
				plank.set_shader_parameter("cavities",finish.ao_texture)
				plank.set_shader_parameter("tint",finish.albedo_color)
				plank.set_shader_parameter("roughness",finish.roughness)
				plank.set_shader_parameter("stone",tag=="Shio Coastal granite")
				pier_finishes[finish]=plank
			piece.set_surface_override_material(j,pier_finishes[finish])
		if String(piece.name) in ["DeckBoards","SeaBench","Stonework","EntrySteps","Lantern","Mooring","Framing"]:
			var contact:=CollisionShape3D.new()
			contact.shape=piece.mesh.create_trimesh_shape()
			solids.add_child(contact);contact.global_transform=piece.global_transform
	var probe:=ReflectionProbe.new()
	probe.name="Cape lantern reflection";probe.box_projection=true;probe.size=Vector3(10.,5.2,10.5)
	probe.max_distance=26.;probe.intensity=.46;probe.cull_mask=1;probe.enable_shadows=true
	probe.mesh_lod_threshold=3.;probe.update_mode=ReflectionProbe.UPDATE_ONCE
	add_child(probe);probe.position=deck+Vector3(0.,1.4,0.)
	ocean_bench=deck+Vector3(.27,0.,-.72)
	for rail:Array in sites.rails:
		var wall:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=Vector3(rail[3],rail[4],rail[5]);wall.shape=box
		wall.position=position3(rail);solids.add_child(wall)
	for i in sites.trees.size():
		var s:Array=sites.trees[i]
		var original:=forest.find_child("Court sakura 1" if s[4]=="sakura" else "Sugi | upper woodland_001",true,false) as MeshInstance3D
		if not original:continue
		var tree:=original.duplicate() as MeshInstance3D
		add_child(tree);tree.position=position3(s);tree.rotation.y=float(s[0])*.15;tree.scale*=float(s[3])
		tree_sites.append(tree.position)
		add_trunk(solids,sites.trees_contacts[i])
	build_woodland(forest,solids)
	marks.resize(MARKS);radii.resize(MARKS)
	add_child(snow_track);snow_track.setup()
	receivers.append(earth)
	for mat:ShaderMaterial in wind_materials:
		if mat.get_shader_parameter("on_ground")==true:receivers.append(mat)
	build_field()
	build_suns()
	var headland:=preload("res://headland_detail.gd").new()
	headland.name="HeadlandDetail";add_child(headland);headland.build(self)

func add_trunk(solids:StaticBody3D,foot:Array) -> void:
	var trunk:=CylinderShape3D.new()
	trunk.height=foot[3];trunk.radius=foot[4]
	var shape:=CollisionShape3D.new();shape.shape=trunk
	shape.position=position3(foot)+Vector3.UP*(trunk.height*.5)
	solids.add_child(shape)

func build_woodland(forest:Node3D,solids:StaticBody3D) -> void:
	for species in 2:
		var pattern:="Sugi | upper woodland_001" if species==0 else "Mountain oak | grove 163"
		var tree:=forest.find_child(pattern,true,false) as MeshInstance3D
		if not tree:continue
		var mesh:=tree.mesh.duplicate() as ArrayMesh

		if tree.mesh.has_meta("tree_form"):mesh.set_meta("tree_form",tree.mesh.get_meta("tree_form"))
		for i in mesh.get_surface_count():
			var canopy:=tree.get_active_material(i)
			if canopy:mesh.surface_set_material(i,canopy)
		var stands:={}
		for index in sites.woods.size():
			var site:Array=sites.woods[index]
			if int(site[4])!=species:continue
			var p:=position3(site)
			var key:=Vector2i(floori(p.x/32.),floori(p.z/32.))
			if not stands.has(key):stands[key]=[]
			var template_scale:Vector3=tree.scale if species==0 else Vector3(3.28975391,3.61918354,3.28975391)
			var scl:Vector3=template_scale*float(site[3])
			stands[key].append(Transform3D(Basis(Vector3.UP,float(site[5])).scaled_local(scl),p))
			add_trunk(solids,sites.woods_contacts[index])
		for group:Array in stands.values():
			var stand:=MultiMeshInstance3D.new();var batch:=MultiMesh.new()
			batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=mesh;batch.instance_count=group.size()
			for i in group.size():batch.set_instance_transform(i,group[i])
			stand.multimesh=batch;stand.visibility_range_end=228.;stand.visibility_range_end_margin=16.;add_child(stand)

func height_at(x:float,n:float) -> float:
	if n<rows[0] or n>rows[-1] or x<xs[0] or x>xs[-1]:return -INF
	var i:=clampi(xs.bsearch(x)-1,0,xs.size()-2)
	var j:=clampi(rows.bsearch(n)-1,0,rows.size()-2)
	var u:float=(x-xs[i])/(xs[i+1]-xs[i]);var v:float=(n-rows[j])/(rows[j+1]-rows[j])
	var k:=j*xs.size()+i
	var a:=heights[k];var b:=heights[k+1];var c:=heights[k+xs.size()];var d:=heights[k+xs.size()+1]
	return a+(b-a)*u+(c-a)*v if u+v<=1. else d+(c-d)*(1.-u)+(b-d)*(1.-v)

func sea_at(pos:Vector3) -> float:
	if -pos.z<152. or absf(pos.x)>210. or -pos.z>263.:return -INF
	var h:=height_at(pos.x,-pos.z)
	return SEA+.012 if is_finite(h) and h<SEA+.012 else -INF

func field_draw(x:float,n:float,salt:int) -> float:
	var value:=posmod(floori((x+260.)*31.)*251+floori((n-60.)*29.)*997+salt,65521)
	return float(posmod(value*8191,65521))/65521.

func band_at(p:Vector3) -> int:
	var n:=-p.z
	if n<SEAM or n>264. or p.x< -240. or p.x>144.:return -1
	if absf(p.x-deck.x)<1.57 and p.z-deck.z>2.4 and p.z-deck.z<6.01:return -1
	var ground:=height_at(p.x,n)
	if not is_finite(ground) or ground<SEA+1.8 or p.y-ground>7.5:return -1
	var plot_zone:=preload("res://field_layout.gd").sun_area(p.x,p.z)
	if plot_zone!=0:return 6 if plot_zone==2 else -1
	var path_x:=-7.5+5.2*sin((n-69.)*.074)+2.6*sin((n-76.)*.157)+.122*(n-76.)
	if absf(p.x-path_x)<1.25 or Vector2(p.x-deck.x,p.z-deck.z).length_squared()<20.25:return -1
	var texel:=Vector2((p.x+240.)*511./384.,(n-72.)*255./192.)
	var a:=Vector2i(texel.floor()).clamp(Vector2i.ZERO,Vector2i(510,254))
	var f:=(texel-Vector2(a)).clamp(Vector2.ZERO,Vector2.ONE)
	var low:=drift_map.get_pixel(a.x,a.y).lerp(drift_map.get_pixel(a.x+1,a.y),f.x)
	var high:=drift_map.get_pixel(a.x,a.y+1).lerp(drift_map.get_pixel(a.x+1,a.y+1),f.x)
	var field:=low.lerp(high,f.y)
	if field.b<.5:return -1
	var ix:=clampi(xs.bsearch(p.x)-1,0,xs.size()-2)
	var iz:=clampi(rows.bsearch(n)-1,0,rows.size()-2)
	var dx:=xs[ix+1]-xs[ix];var dn:=rows[iz+1]-rows[iz]
	var k:=iz*xs.size()+ix
	var lower:=(p.x-xs[ix])/dx+(n-rows[iz])/dn<=1.
	var sx:float=(heights[k+1]-heights[k] if lower else heights[k+xs.size()+1]-heights[k+xs.size()])/dx
	var sn:float=(heights[k+xs.size()]-heights[k] if lower else heights[k+xs.size()+1]-heights[k+1])/dn
	if 1./sqrt(1.+sx*sx+sn*sn)<.84:return -1
	if field_draw(p.x,n,1627)>=field.r:return 0
	var dye:=field.g+(field_draw(p.x,n,7303)-.5)*.026
	for i in 4:
		if dye<=float(sites.dye_cuts[i]):return [1,2,4,3][i]
	return 5

func cut_blades() -> ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new();rng.seed=68516
	for i in 17:
		var angle:=rng.randf_range(0.,TAU);var radius:=sqrt(rng.randf())*.69
		var foot:=Vector3(cos(angle)*radius,0.,sin(angle)*radius)
		var facing:=rng.randf_range(0.,TAU)
		var lean:=Vector3(cos(facing),0.,sin(facing))
		var width:=lean.cross(Vector3.UP)*rng.randf_range(.012,.027)
		var height:=rng.randf_range(.23,.56);var tint:=rng.randf()
		st.set_uv2(Vector2(foot.x,foot.z));st.set_color(Color(1.,tint,0.))
		for indices in [[0,2,1],[1,2,3],[2,4,3],[3,4,5],[4,6,5]]:
			for k:int in indices:
				var t:float=[0.,.42,.78,1.][k/2]
				var sign_x:=1. if k%2==0 else -1.
				var point:=foot+Vector3.UP*height*t+lean*(.19*t*t)+width*sign_x*(1.-t*t)
				st.set_uv(Vector2(sign_x*.5+.5,t));st.set_normal((Vector3.UP+lean*.65).normalized());st.add_vertex(point)
	st.index();return st.commit()

func tuft_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three flared, arched sprays expose their foliage even from overhead.
	for panel in 3:
		var angle:=panel*PI/3.
		var axis:=Vector3(cos(angle),0.,sin(angle))
		var bend:=axis.cross(Vector3.UP)
		for j in 2:
			for c in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
				var t:float=(j+c.y)*.5
				var u:float=c.x*2.-1.
				var p:=axis*u*.61*(.84+.16*t)+Vector3.UP*(t*(.80+.033*panel)-.035)
				p+=bend*(.43*t*t+.10*u*u*t-.09)
				st.set_uv2(Vector2(axis.x*u*.61*.84-bend.x*.09,axis.z*u*.61*.84-bend.z*.09));st.set_uv(Vector2(c.x,1.-t));st.set_normal((Vector3.UP+bend*.28).normalized());st.add_vertex(p)
	st.index();return st.commit()

func flower_heads() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var angle:=float(i)*2.39996
		var head:=Vector3(cos(angle)*(.14+.071*i),.49+.063*i,sin(angle)*(.14+.071*i))
		var direction:=Vector3(cos(angle)*.53,.79,sin(angle)*.53).normalized()
		var side:=direction.cross(Vector3.FORWARD).normalized()
		var other:=direction.cross(side)
		var base:=Vector3(head.x*.53,0.,head.z*.53)
		st.set_uv2(Vector2(base.x,base.z))
		for p:Vector3 in [base-Vector3.RIGHT*.004,head,base+Vector3.RIGHT*.004]:
			st.set_color(Color(0,1,0));st.set_uv(Vector2(.5,.33));st.set_normal(side);st.add_vertex(p)
		for whorl in 2:
			var petals:=6 if whorl==0 else 5
			var radius:=.084 if whorl==0 else .052
			var inset:=direction*.024*whorl
			for petal in petals:
				var phi:=angle+TAU*petal/petals+whorl*.47
				var ray:=side*cos(phi)+other*sin(phi)
				var across:=direction.cross(ray)
				var points:=[head+inset,head+inset+(ray*.55-across*.38+direction*.10)*radius,head+inset+(ray*.55+across*.38+direction*.10)*radius,head+inset+(ray*.93-across*.21+direction*.26)*radius,head+inset+(ray*.93+across*.21+direction*.26)*radius,head+inset+(ray+direction*.23)*radius]
				var uvs:=[Vector2(.5,0),Vector2(0,.52),Vector2(1,.52),Vector2(.14,.91),Vector2(.86,.91),Vector2(.5,1)]
				for j in [0,2,1,1,2,3,2,4,3,3,4,5]:
					var uv:Vector2=uvs[j]
					st.set_color(Color(1,1.-.30*whorl,0));st.set_uv(uv)
					st.set_normal((direction-ray*(.38-.27*uv.y)+across*(uv.x-.5)*.73).normalized());st.add_vertex(points[j])
		for petal in 5:
			var hub:=head+direction*.030
			var phi:=TAU*petal/5.
			for p:Vector3 in [hub,hub+(side*cos(phi)+other*sin(phi))*.012,hub+(side*cos(phi+TAU/5.)+other*sin(phi+TAU/5.))*.012]:
				st.set_color(Color(1,1,1));st.set_uv(Vector2(.5,.67));st.set_normal(direction);st.add_vertex(p)
	st.index()
	return st.commit()

func awn_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stalk in 2:
		var foot:=Vector3(float(stalk)*.15-.04,0.,float(stalk)*.08)
		var top:=foot+Vector3(.10+stalk*.045,1.+stalk*.045,.06)
		var neck:=foot.lerp(top,.72)
		for side in 2:
			var w:Vector3=[Vector3.RIGHT,Vector3.FORWARD][side]*.008
			for v:Vector3 in [foot-w,neck-w,neck+w,foot-w,neck+w,foot+w,neck-w,top,neck+w]:
				st.set_normal(Vector3.UP);st.set_uv(Vector2(.5,v.y));st.add_vertex(v)
		for i in 11:
			var u:=float(i)/11.
			var at:=neck.lerp(top,u)
			var angle:=i*2.39996+stalk
			var dir:=Vector3(cos(angle),0.,sin(angle))
			var side:=dir.cross(Vector3.UP)*.012*(1.-.55*u)
			var hull:=at+dir*.025+Vector3.UP*.025
			var tip:=at+dir*(.082-.032*u)+Vector3.UP*(.078-.031*u)
			for v:Vector3 in [at,hull+side,tip,at,tip,hull-side]:
				st.set_normal((Vector3.UP+dir*.42).normalized());st.set_uv(Vector2(.5,v.y));st.add_vertex(v)
	st.index()
	return st.commit()

func setup_pollen() -> void:
	add_child(contact_petals)
	contact_petals.amount=42;contact_petals.lifetime=1.65;contact_petals.local_coords=false;contact_petals.emitting=false
	contact_petals.randomness=.65
	contact_petals.visibility_aabb=AABB(Vector3(-8.,-3.,-8.),Vector3(16.,8.,16.))
	var breeze:=ParticleProcessMaterial.new()
	breeze.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_RING
	breeze.emission_ring_radius=1.15;breeze.emission_ring_inner_radius=.30;breeze.emission_ring_height=.45
	breeze.emission_ring_axis=Vector3.UP
	breeze.direction=Vector3(.22,1.,.16);breeze.spread=78.
	breeze.initial_velocity_min=1.05;breeze.initial_velocity_max=2.85
	breeze.radial_velocity_min=.75;breeze.radial_velocity_max=2.25
	breeze.tangential_accel_min=-1.6;breeze.tangential_accel_max=1.6
	breeze.damping_min=.85;breeze.damping_max=1.45
	breeze.gravity=Vector3(.38,-.62,.24)
	breeze.scale_min=.68;breeze.scale_max=.92
	breeze.angular_velocity_min=-185.;breeze.angular_velocity_max=195.
	var card:=QuadMesh.new();card.size=Vector2(.066,.090)
	var petal:=ShaderMaterial.new();petal.shader=preload("res://contact_petal.gdshader")
	card.material=petal;contact_petals.process_material=breeze;contact_petals.draw_pass_1=card
	contact_petals.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pollen)
	pollen.name="逆光花粉"
	pollen.amount=64;pollen.lifetime=4.8;pollen.local_coords=false;pollen.emitting=false
	pollen.visibility_aabb=AABB(Vector3(-19.,-7.,-19.),Vector3(38.,16.,38.))
	var flow:=ParticleProcessMaterial.new()
	flow.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX;flow.emission_box_extents=Vector3(12.,1.8,12.)
	flow.direction=Vector3(.7,.2,-.2);flow.spread=43.;flow.gravity=Vector3.ZERO
	flow.initial_velocity_min=.13;flow.initial_velocity_max=.44
	var age:=Gradient.new();age.set_color(0,Color(1.,1.,1.,0.));age.set_color(1,Color.WHITE)
	var ramp:=GradientTexture1D.new();ramp.gradient=age;flow.color_ramp=ramp
	pollen.process_material=flow
	var sprite:=QuadMesh.new();sprite.size=Vector2(.025,.029)
	var dust:=ShaderMaterial.new();dust.shader=preload("res://meadow_pollen.gdshader");sprite.material=dust
	pollen.draw_pass_1=sprite;pollen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_suns() -> void:
	var layout:=preload("res://assets/kaze/sunfield.glb").instantiate() as Node3D
	var plot:=Node3D.new()
	plot.name="Sunflowers"
	add_child(plot)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://sunfield.gdshader")
	sun_heads=mat
	var count:=0
	var cells:Dictionary={}
	for stem:MeshInstance3D in layout.find_children("*","MeshInstance3D",true,false):
		if count==0:
			var finish:=stem.mesh.surface_get_material(0) as BaseMaterial3D
			mat.set_shader_parameter("botanical",finish.albedo_texture)
			mat.set_shader_parameter("veins",finish.normal_texture)
			mat.set_shader_parameter("cavity",finish.ao_texture)
		var cell:=[stem.mesh,floori(stem.position.x/12.),floori(stem.position.z/12.)]
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(stem.transform)
		count+=1
	for cell:Array in cells:
		var poses:Array=cells[cell]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=cell[0];mm.instance_count=poses.size()
		for k in poses.size():mm.set_instance_transform(k,poses[k])
		var bed:=MultiMeshInstance3D.new()
		bed.multimesh=mm;bed.layers=1<<18
		bed.material_override=mat;bed.extra_cull_margin=1.82
		bed.visibility_range_end=180.
		plot.add_child(bed)
	layout.free()
	receivers.append(mat)
	var seat:=preload("res://assets/kaze/teatime.glb").instantiate() as Node3D
	seat.name="TeaGarden";add_child(seat)
	tea_parasol=seat.find_child("Parasol*",true,false) as Node3D
	seat.position=Vector3(-158.,height_at(-158.,233.75),-233.75)
	var solid:=StaticBody3D.new()
	seat.add_child(solid)
	for offset in [0.,-1.30,1.30]:
		var center:=Vector3(offset,.027*signf(offset),0.)
		if offset!=0.:tea_places.append(seat.position+center)
		var part:=CollisionShape3D.new()
		var outline:=CylinderShape3D.new()
		outline.radius=.53 if offset==0. else .373
		outline.height=.74 if offset==0. else 1.058
		part.shape=outline;part.position=center+Vector3.UP*(outline.height*.5)
		solid.add_child(part)
	print("SUN_PLOT ",count," cells=",cells.size()," seeds=",Nursery.clipped.get("sun_plot",0))

func build_field() -> void:
	var flowers:=preload("res://assets/spring-botany.png")
	var mat:=ShaderMaterial.new();mat.shader=FIELD;mat.set_shader_parameter("flowers",flowers)
	receivers.append(mat)
	var clump:=tuft_mesh()
	var heads:=flower_heads()
	var blades:=cut_blades()
	var awns:=awn_mesh()
	var straw:=ShaderMaterial.new();straw.shader=preload("res://meadow_awn.gdshader");receivers.append(straw)
	setup_pollen()
	var leaf_finish:=ShaderMaterial.new();leaf_finish.shader=preload("res://meadow_blade.gdshader");receivers.append(leaf_finish)
	var petal_finish:=ShaderMaterial.new();petal_finish.shader=preload("res://wildflower.gdshader")
	receivers.append(petal_finish)
	var partition:=0
	if !field_layout:
		field_layout=preload("res://field_layout.gd").new()
		field_layout.build(sites.chunks)
	for reason:String in field_layout.clipped:
		Nursery.clipped[reason]=int(Nursery.clipped.get(reason,0))+field_layout.clipped[reason]
	for chunk:Array in sites.chunks:
		var data:Array=field_layout.sectors[partition]
		var count:=int(chunk[2])
		var groups:Array=data[0]
		var fine:PackedFloat32Array=data[1]
		var gold:PackedFloat32Array=data[2]
		var picked:PackedFloat32Array=data[3]
		patch_count+=1;plant_count+=count
		partition+=1
		for lod in 2:
			if groups[lod].is_empty():continue
			var field:=MultiMeshInstance3D.new();field.name="Flowers_%s_%s_%s"%[chunk[0],chunk[1],lod]
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=clump
			mm.instance_count=groups[lod].size()/16;mm.buffer=groups[lod]
			mm.custom_aabb=AABB(Vector3(-13.2,float(chunk[3])-.5,-13.2),Vector3(26.4,float(chunk[4])-float(chunk[3])+2.4,26.4))
			field.layers=1<<18;field.multimesh=mm;field.material_override=mat;field.position=Vector3(chunk[0],0,chunk[1])
			field.visibility_range_end=178. if lod==0 else 104.
			field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(field)
		if not fine.is_empty():
			Nursery.note("MeadowTuft",fine.size()/16)
			var blades_batch:=MultiMesh.new();blades_batch.transform_format=MultiMesh.TRANSFORM_3D;blades_batch.use_custom_data=true
			blades_batch.mesh=blades;blades_batch.instance_count=fine.size()/16;blades_batch.buffer=fine
			blades_batch.custom_aabb=AABB(Vector3(-13.2,float(chunk[3])-.55,-13.2),Vector3(26.4,float(chunk[4])-float(chunk[3])+2.4,26.4))
			var grass:=MultiMeshInstance3D.new();grass.multimesh=blades_batch;grass.material_override=leaf_finish
			grass.position=Vector3(chunk[0],0,chunk[1]);grass.layers=1<<18;grass.visibility_range_end=65.
			grass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(grass)
		if not gold.is_empty():
			var ears:=MultiMesh.new();ears.transform_format=MultiMesh.TRANSFORM_3D;ears.use_custom_data=true
			ears.mesh=awns;ears.instance_count=gold.size()/16;ears.buffer=gold
			ears.custom_aabb=AABB(Vector3(-13.2,float(chunk[3])-.5,-13.2),Vector3(26.4,float(chunk[4])-float(chunk[3])+3.4,26.4))
			var stand:=MultiMeshInstance3D.new();stand.multimesh=ears;stand.material_override=straw
			stand.layers=1<<18;stand.visibility_range_end=88.;stand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stand.position=Vector3(chunk[0],0.,chunk[1]);add_child(stand);awn_count+=ears.instance_count
		if not picked.is_empty():
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
			mm.mesh=heads;mm.instance_count=picked.size()/16;mm.buffer=picked
			mm.custom_aabb=AABB(Vector3(-13.2,float(chunk[3])-.5,-13.2),Vector3(26.4,float(chunk[4])-float(chunk[3])+2.4,26.4))
			var patch:=MultiMeshInstance3D.new();patch.name="Flower cups"
			patch.layers=1<<18;patch.multimesh=mm;patch.material_override=petal_finish
			patch.position=Vector3(chunk[0],0,chunk[1]);patch.visibility_range_end=95.;patch.visibility_range_end_margin=0.
			patch.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(patch)
	field_layout=null

func reset_marks() -> void:
	snow_track.clear_track()
	radii.fill(0.)
	cursor=0;last_pos=Vector3.INF;last_sample=-10.
	update_bounds()

func update_bounds() -> void:
	var box:=Vector4(INF,INF,-INF,-INF)
	bounds_active=false
	for i in MARKS:
		if radii[i]<.01 or clock-marks[i].w>RECOVERY:continue
		bounds_active=true
		var r:=radii[i]+1.;var mark:=marks[i]
		box=Vector4(minf(box.x,mark.x-r),minf(box.y,mark.z-r),maxf(box.z,mark.x+r),maxf(box.w,mark.z+r))
	if not bounds_active:box=Vector4(1.,1.,-1.,-1.)
	RenderingServer.global_shader_parameter_set("meadow_bounds",box)
	for material in receivers:
		material.set_shader_parameter("wake_trail",marks);material.set_shader_parameter("wake_radius",radii)

func track(dt:float,p:Vector3,speed:float,mounted:bool,clearance:float,pressure:float,snowy:=false) -> void:
	clock+=dt
	if bounds_active:RenderingServer.global_shader_parameter_set("meadow_clock",clock)
	if last_pos.is_finite() and last_pos.distance_squared_to(p)>100.:reset_marks()
	var flowers:=(-p.z>79. and -p.z<157. and absf(p.x)<59. and clearance<7.)
	contact_petals.emitting=speed>1.80 and (not mounted or clearance<3.6) and not snowy and band_at(p)>=0
	if contact_petals.emitting:contact_petals.position=p+Vector3.UP*(.28 if not mounted else -clampf(clearance*.45,.15,1.2))
	pollen.emitting=flowers
	if flowers:pollen.position=p+Vector3.UP*.86
	if snow_track.active and clock-snow_track.refreshed>=.12:snow_track.refresh(clock)
	# Retain all 32 shared stations for the entire 4.62 s after the final snow pass.
	if clock-last_sample<(.156 if snowy or snow_track.active else .095):return
	if speed>.45 and (not mounted or clearance<lerpf(5.0,8.2,pressure)) and (not last_pos.is_finite() or p.distance_squared_to(last_pos)>.007):
		var radius:=lerpf(.65,1.05,smoothstep(.8,3.8,speed))
		if mounted:radius=lerpf(2.20,3.65,smoothstep(3.,14.,speed))+1.35*pressure
		marks[cursor]=Vector4(p.x,p.y,p.z,clock);radii[cursor]=radius
		if snowy or snow_track.active:
			snow_track.station(cursor,p-Vector3.UP*clearance,clock,lerpf(.72,1.92,smoothstep(5.5,31.,speed)) if snowy else 0.)
		cursor=(cursor+1)%MARKS;last_sample=clock;last_pos=p;written+=1
		RenderingServer.global_shader_parameter_set("meadow_clock",clock)
		update_bounds()
	elif bounds_active and clock-last_sample>RECOVERY:update_bounds()

# Blend the outward component into an inward one across the last seven metres, keeping tangential steering.
static func boundary_turn(pos:Vector3,heading:float) -> float:
	var inward:=Vector2(smoothstep(222.,237.,-pos.x)-smoothstep(138.,153.,pos.x),smoothstep(236.,251.,-pos.z)-smoothstep(98.,113.,pos.z))
	var strength:=minf(1.,inward.length())
	if strength<.001:return 0.
	inward=inward.normalized()
	var forward:=Vector2(sin(heading),cos(heading))
	if forward.dot(inward)>.40:return 0.
	var tangent:=Vector2(-inward.y,inward.x)
	if tangent.dot(forward)<-.001 or (absf(tangent.dot(forward))<=.001 and tangent.dot(Vector2(-pos.x,-54.-pos.z))<0.):
		tangent=-tangent
	var aim:=inward*.76+tangent*.65
	return clampf(angle_difference(heading,atan2(aim.x,aim.y))*1.55,-1.31,1.31)*strength

static func guide(pos:Vector3,velocity:Vector3,speed:float) -> Vector3:
	var v:=velocity
	for axis in [0,2]:
		var hi:=155. if axis==0 else 115.
		var lo:=-239. if axis==0 else -253.
		var sign_out:=1. if pos[axis]>(lo+hi)*.5 else -1.
		var gap:=hi-pos[axis] if sign_out>0 else pos[axis]-lo
		if gap>=7.:continue
		var weight:=1.-smoothstep(0.,7.,gap)
		var along:=v[axis]*sign_out
		if along>0.:v[axis]-=sign_out*along*weight
		v[axis]-=sign_out*maxf(0.,minf(4.,maxf(.9,speed*.28))+minf(along,0.))*weight
	return v
