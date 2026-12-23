extends Node3D

const COVER=preload("res://assets/weather-height.png")
const FIELD=preload("res://weather_field.gdshader")
const STONE=preload("res://shrine_stone.gdshader")
const PREVIOUS_ENTRANCE_STONE=preload("res://haiden_steps_v136.gdshader")
const SURFACE=preload("res://weather_surface.gdshader")
const GROUND=preload("res://court_ground.gdshader")
const EXTERIOR=preload("res://shrine_exterior.gdshader")
const LAMP_PAPER=preload("res://lantern_washi.gdshader")
const RIND=preload("res://tree_rind.gdshader")
const JOINERY=["cedar","darkwood","polished","lacquer","roof","roof_moss"]
const BEDS=["day","night","rain","snow","eaves"]
var camera:Camera3D
var listener:Node3D
var light
var fields:Array[MultiMeshInstance3D]=[]
var materials:Array[ShaderMaterial]=[]
var audio_layers:Array[AudioStreamPlayer]=[]
# The former 29 s loop printed the same take at three pans. Its bed now runs
# continuously. Count the original cue crossings rather than restarting on weather changes.
const HIGH_TIMES:=[3.01534375,12.82396875,22.639375]
const HIGH_GAIN:=.30
const HIGH_TAKES:=[preload("res://assets/v23n/day-high-0.ogg"),
	preload("res://assets/v23n/day-high-1.ogg"),preload("res://assets/v23n/day-high-2.ogg")]
var high_voice:=AudioStreamPlayer.new()
var day_head:=-1.
var cue_counter:=1

func day_crossing(head:float)->int:
	var previous:=day_head
	day_head=head
	if previous<0. or is_equal_approx(previous,head):return -1
	# Ignore sub-frame Ogg clock jitter. A true wrap crosses the 29 second seam.
	if head<previous and previous-head<14.:
		day_head=previous
		return -1
	var chosen:=-1
	for i in HIGH_TIMES.size():
		var mark:float=HIGH_TIMES[i]
		var crossed:bool=(previous<mark and head>=mark) if head>=previous else (mark>previous or mark<=head)
		if not crossed:continue
		if cue_counter in [0,3,6]:chosen=i
		cue_counter=(cue_counter+1)%10
	return chosen

func update_high_voice()->void:
	var bed:=audio_layers[0]
	if not bed.playing:return
	high_voice.volume_db=bed.volume_db+linear_to_db(HIGH_GAIN)
	var cue:=day_crossing(bed.get_playback_position())
	if cue>=0:
		high_voice.stream=HIGH_TAKES[cue]
		high_voice.play()

var river_material:ShaderMaterial
var shelter:=0.
var cover_image:Image
var outside_weights:=PackedFloat32Array()
const OUTDOORS_BUS:=&"Shrine Outdoors"
var wind_pressure:=0.
var wind_filter:AudioEffectLowPassFilter
var owns_outdoors:=false
var wet_probe:ReflectionProbe
var paved_stone:Array[ShaderMaterial]=[]
var deck_probe_center:=Vector3.INF
var eaves_need_floor:=true
var probe_area:=-2
var probe_light:=-2

# Only exposed drip edges. Skip the covered portico, the rear passage
# and the overlapping west roof rather than raining through another eave.
func drip_edges(previous:Array)->Array:
	var anchors:Array=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=21822
	for a in previous:
		if a[2]>13.:anchors.append(a)
	for side in [-1.,1.]:
		for j in 12:
			var x:float=side*(2.78+4.92*j/11.+rng.randf_range(-.032,.032))
			anchors.append([x,4.397+.50*pow(absf(x)/7.8,4.),-13.00])
			if side>0. or absf(x)<5.8:anchors.append([x,4.397+.50*pow(absf(x)/7.8,4.),-23.70])
		for j in 21:
			var z:float=-23.32+.494*j+rng.randf_range(-.045,.045)
			if side>0. or z> -17.18:
				anchors.append([7.87*side,4.39+.50*pow(absf(z+18.35)/5.28,4.),z])
		for j in 11:
			var x:float=-10.86+.37*j+rng.randf_range(-.027,.027)
			anchors.append([x,2.67+.061*pow(absf(x+9.)/2.,3.),.82+side*1.51])
		for j in 6:
			var z:float=-.32+.45*j+rng.randf_range(-.03,.03)
			anchors.append([-9.+2.06*side,2.96+.56*(1.-absf(z-.82)/1.45),z])
		for j in 7:
			var x:float=6.65+.45*j+rng.randf_range(-.032,.032)
			anchors.append([x,2.125+.05*pow(absf(x-8.)/1.5,3.),-5.5+.55*side])
		for j in 14:
			var x:float=-14.+.453*j+rng.randf_range(-.033,.033)
			anchors.append([x,2.675,-17.20 if side>0. else -23.49])
	for j in 11:
		var z:float=-23.02+.547*j+rng.randf_range(-.036,.036)
		anchors.append([-14.18,2.73+1.59*(1.-absf(z+20.37)/3.05),z])
	for j in 14:
		var x:float=-2.46+.379*j+rng.randf_range(-.014,.014)
		anchors.append([x,3.309+1.24*exp(-pow(x/1.12,2.))+.28*pow(absf(x)/2.61,3.),-10.16])
	return anchors

# BambooLeaf is the physical canopy. Bind after the garden registers wind.
# Reuse the immutable source and its vertex path, only changing wet gloss.
const GROVE_BASE:Shader=preload("res://cape_flora.gdshader")
const GROVE_RAIN:="""

	// Only the rain film on the grove's physical blades. Keep the authoring material intact.
	float film=shrine_weather.x*(1.-shrine_weather.y);
	if (film>0. && form==2){
		ALBEDO*=mix(vec3(1.),vec3(.84,.94,.80),film);
		EMISSION*=1.-.55*film;
		CLEARCOAT=0.;
		SPECULAR=.14+.025*film;
		ROUGHNESS=mix(.49,.505,film);
	}
"""
var grove_leaf:ShaderMaterial
var grove_wet:Shader

func bind_grove_weather() -> void:
	if not is_inside_tree():return
	var garden=load("res://carved_garden.gd")
	var leaf:ShaderMaterial=garden.finishes.get("BambooLeaf")
	if leaf==null or leaf.shader!=GROVE_BASE or leaf.get_shader_parameter("form")!=2:return
	var source:=GROVE_BASE.code.strip_edges()
	var end_fragment:=source.rfind("}")
	if end_fragment<=source.find("void fragment(") or end_fragment!=source.length()-1:
		push_error("BambooLeaf surface is missing its fragment stage")
		return
	grove_wet=Shader.new()
	grove_wet.code=source.insert(end_fragment,GROVE_RAIN)
	grove_leaf=leaf
	grove_leaf.shader=grove_wet
	grove_leaf.set_shader_parameter("form",2)

func setup(cam:Camera3D,lighting,land:Node3D,player:Node3D,layout:Dictionary) -> void:
	camera=cam;light=lighting;listener=player
	if DisplayServer.get_name()!="headless":
		wet_probe=ReflectionProbe.new()
		wet_probe.name="Wet surface reflections"
		wet_probe.visible=false
		wet_probe.box_projection=true
		wet_probe.max_distance=61.
		wet_probe.enable_shadows=false
		wet_probe.cull_mask=((1<<20)-1) & ~(1<<17)
		wet_probe.update_mode=ReflectionProbe.UPDATE_ONCE
		wet_probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
		add_child(wet_probe)
	cover_image=COVER.get_image()
	if cover_image.is_compressed():cover_image.decompress()
	RenderingServer.global_shader_parameter_set("rain_classic_mix",0.0)
	install_surfaces(land)
	bind_grove_weather.call_deferred()
	layout.eave_drips=drip_edges(layout.eave_drips)
	var rng:=RandomNumberGenerator.new();rng.seed=192063
	for i in 7:
		var mat:=ShaderMaterial.new();mat.shader=FIELD
		mat.set_shader_parameter("kind",i);mat.set_shader_parameter("cover",COVER)
		mat.set_shader_parameter("low_spots",preload("res://assets/court-ground-packed.png"))
		mat.set_shader_parameter("contact_ground",preload("res://assets/rain-contact.png"))
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_custom_data=true
		multi.mesh=QuadMesh.new()
		multi.instance_count=[1520,1500,0,860,0,288,layout.eave_drips.size()*14][i]
		var seeds:=Color.WHITE
		for j in multi.instance_count:
			var drop:=Transform3D.IDENTITY
			if i!=6 or j%7==0:seeds=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
			if i==6:
				var anchor:Array=layout.eave_drips[j/14]
				var strand:float=float((j%14)/7)-.5
				drop.origin=Vector3(anchor[0]+.045*strand,anchor[1],anchor[2]+.016*strand)
				seeds.b=.4
			multi.set_instance_transform(j,drop)
			multi.set_instance_custom_data(j,seeds)
		var field:=MultiMeshInstance3D.new();field.multimesh=multi;field.material_override=mat
		field.layers=1<<17 # Camera-local precipitation is excluded from reflection cameras.
		field.custom_aabb=AABB(Vector3(-340,-70,-340),Vector3(680,265,680))
		field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(field);field.hide();fields.append(field);materials.append(mat)
	var bus:=AudioServer.get_bus_index(OUTDOORS_BUS)
	if bus<0:
		AudioServer.add_bus();bus=AudioServer.bus_count-1
		AudioServer.set_bus_name(bus,OUTDOORS_BUS)
		wind_filter=AudioEffectLowPassFilter.new()
		wind_filter.cutoff_hz=19000.;wind_filter.resonance=.55
		AudioServer.add_bus_effect(bus,wind_filter)
		owns_outdoors=true
	high_voice.bus=OUTDOORS_BUS
	high_voice.volume_db=-80.
	add_child(high_voice)
	for name in BEDS:
		var layer:=AudioStreamPlayer.new()
		if name in ["day","night"]:layer.bus=OUTDOORS_BUS
		var source:String="res://assets/v23n/day-grove.ogg" if name=="day" else "res://assets/ambience/"+name+".ogg"
		var stream:=load(source) as AudioStreamOggVorbis
		if stream:stream.loop=true;layer.stream=stream
		layer.volume_db=-80.;add_child(layer);audio_layers.append(layer)
		if stream and DisplayServer.get_name()!="headless":layer.play(rng.randf_range(0.,stream.get_length()*.79))
	outside_weights.resize(BEDS.size())

func install_surfaces(land:Node3D) -> void:
	var seen:Dictionary={}
	var pieces:=land.find_children("*","MeshInstance3D",true,false)
	# The retaining courses precede the treads in the GLB. Sample the native granite first.
	var tread_source:BaseMaterial3D
	for piece:MeshInstance3D in pieces:
		if not piece.mesh or not String(piece.name).to_lower().begins_with("steps | sixty"):continue
		for i in piece.mesh.get_surface_count():
			var raw:=piece.mesh.surface_get_material(i) as BaseMaterial3D
			if raw and raw.resource_name.to_lower()=="granite":
				tread_source=raw
				break
		if tread_source:break
	for ob:MeshInstance3D in pieces:
		if ob.mesh==null:continue
		var label:=str(ob.name).to_lower()
		if label.begins_with("stream | flowing"):
			var water:=ShaderMaterial.new()
			water.shader=preload("res://stream.gdshader")
			ob.material_override=water;river_material=water
			ob.set_layer_mask_value(1,false);ob.set_layer_mask_value(18,true);ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if label.begins_with("stream | tumbled") or label.begins_with("river gravel") or label.begins_with("rounded bank stones"):
			ob.layers=1<<18
		var road:=label.begins_with("lower road") or label.begins_with("backtrailtread")
		var paving:=label.begins_with("sando")
		if paving:
			ob.set_layer_mask_value(1,false);ob.set_layer_mask_value(18,true)
		var previous_entrance := label == "haidenstepsprevious"
		var entrance := previous_entrance or label == "haidenstepscurrent"
		var step:=entrance or label.begins_with("steps |") or "shrine steps" in label or "stone treads" in label or "service stair" in label
		var fitted:=paving or step or "worship bay" in label or "porch framework" in label or "plaque stand" in label
		var carving:="ishidoro" in label or "temizuya" in label or label.begins_with("torii |")
		var relief_carving:="ishidoro" in label or label.begins_with("temizuya |")
		var joinery:=label.begins_with("haiden |") or label.begins_with("compound |") or label.begins_with("temizuya |") or label.begins_with("precinct | ema")
		for indoor_piece in ["accessible worship","offering table","visitor bench","low cabinets","preparation shelf","open back door","veranda stool","bound rice"]:
			if indoor_piece in label:joinery=false
		for index in ob.mesh.get_surface_count():
			var orig:=ob.mesh.surface_get_material(index) as BaseMaterial3D
			if orig==null:continue
			var name:=orig.resource_name.to_lower()
			if label.begins_with("stream | tumbled") and name=="hand split valley granite":
				if not seen.has("stream_bank_granite"):
					seen["stream_bank_granite"]=preload("res://creek_cobbles.gd").bank_granite(true)
				ob.set_surface_override_material(index,seen["stream_bank_granite"])
				continue
			if name=="v15_bamboo_litter":
				if not seen.has(name):
					var litter:=ShaderMaterial.new();litter.shader=preload("res://bamboo_floor.gdshader");seen[name]=litter
				ob.set_surface_override_material(index,seen[name]);continue
			if "madake" in label and name in ["bamboo_culm","bamboo_nodes","bamboo_branch"]:
				var mat_key:="madake_"+name
				if not seen.has(mat_key):
					var skin:=ShaderMaterial.new()
					skin.shader=preload("res://bamboo_skin.gdshader")
					skin.set_shader_parameter("twig",name=="bamboo_branch")
					skin.set_shader_parameter("fibres",preload("res://assets/detail-wood.png"))
					seen[mat_key]=skin
				ob.set_surface_override_material(index,seen[mat_key])
				continue
			var core:=name=="lanternpaper" and (label.begins_with("haiden") or label.begins_with("toro |"))
			core=core or (name=="cream" and ("ishidoro" in label or "stopping places" in label))
			var straw:=name in ["straw","strawdark","strawlight"] and label.begins_with("haiden")
			var rind:=name=="bark" or "trunk" in name or name=="fir_tree_01_bark"
			var family:=JOINERY.find(name) if joinery else -1
			if core or straw or rind or family>=0:
				var roots:=label.begins_with("root flare")
				var species:=1 if "sakura" in label else (0 if "cedar" in label or "cryptomeria" in label or "sugi" in label or "fir_tree" in name else 2)
				var tassels:="bound rice" in label
				var finish_key:=[orig,core,straw,rind,roots,species if rind else 0,tassels,family]
				if not seen.has(finish_key):
					var finish:=ShaderMaterial.new()
					if core:
						finish.shader=LAMP_PAPER
						finish.set_shader_parameter("paper",preload("res://assets/washi-lamp-finish.png"))
					elif rind:
						finish.shader=RIND
						finish.set_shader_parameter("rind",preload("res://assets/tree-rind-finish.png"))
						finish.set_shader_parameter("roots",roots)
						finish.set_shader_parameter("species",species)
						if orig.albedo_texture:
							finish.set_shader_parameter("has_ink",true)
							finish.set_shader_parameter("original_bark",orig.albedo_texture)
						if orig.normal_texture:
							finish.set_shader_parameter("has_relief",true)
							finish.set_shader_parameter("source_relief",orig.normal_texture)
					else:
						finish.shader=EXTERIOR
						finish.set_shader_parameter("surface_micro",preload("res://assets/detail-wood.png"))
						finish.set_shader_parameter("wood_base",preload("res://assets/v11-cedar-base.jpg"))
						finish.set_shader_parameter("wood_detail",preload("res://assets/v11-cedar-detail.jpg"))
						finish.set_shader_parameter("family",6 if straw else family)
						finish.set_shader_parameter("cover",COVER)
						finish.set_shader_parameter("finish",preload("res://assets/rice-straw-fibres.png") if straw else preload("res://assets/hinoki-grain-finish.png"))
						if not straw:finish.set_shader_parameter("joinery_contact",preload("res://assets/hinoki-joint-contact.png"))
						finish.set_shader_parameter("straw_tone",.79 if name=="strawdark" else (1.18 if name=="strawlight" else 1.))
						finish.set_shader_parameter("tassels",tassels)
					seen[finish_key]=finish
				ob.set_surface_override_material(index,seen[finish_key])
				continue
			if name=="water" and label.begins_with("temizuya"):
				var basin_water:=ShaderMaterial.new()
				basin_water.shader=preload("res://temizu_water.gdshader")
				ob.set_surface_override_material(index,basin_water)
				continue
			var lantern:=name in ["cream","washi"] and ("lantern" in label or "toro" in label or "tsuridoro" in label or "ishidoro" in label)
			var bark:=name=="bark" or name.begins_with("tree_small_02_") or name.begins_with("fir_tree_01_")
			var trail_stone:=name in ["hand split valley granite","trail sockets | damp loam","damp moss bedding"]
			if name not in ["gravel","trailsoil","earth","moss","rock","granite","roof","roof_moss","cedar","plaster","patina","bamboo_culm","bamboo_nodes","darkwood","polished","lacquer","copper","brass","iron","gold","bamboo","riverbed","wet_shale","ceramic","tatami","washi","paper","screenpaper","lanternpaper","trail_pebble0","trail_pebble1","trail_pebble2","river_pebble_scan"] and not trail_stone and not lantern and not bark:continue
			var terrain:=label.begins_with("terrain")
			var moss_cap:=name=="moss" and ("shoulder stones" in label or "moss margins" in label)
			var travel:=paving or (step and "shoulder" not in label)
			var stone:=name in ["granite","rock"] or moss_cap
			var stair_kind:=2 if label.begins_with("steps | retaining") else (1 if label.begins_with("steps | sixty") else 0)
			var key:=[orig,stair_kind,road,terrain,lantern,fitted,carving,relief_carving,moss_cap,travel,paving,previous_entrance]
			if not seen.has(key):
				var mat:=ShaderMaterial.new();mat.shader=SURFACE
				if terrain or road or (paving and name=="trailsoil"):
					mat.shader=preload("res://approach_joints.gdshader") if paving else GROUND
					if not paving:
						mat.set_shader_parameter("surface_micro",preload("res://assets/detail-mineral.png"))
						mat.set_shader_parameter("grove_micro",preload("res://assets/v23j/grove-relief.webp"))
						mat.set_shader_parameter("loam_normal",preload("res://assets/komichi/loam-normal.png"))
						mat.set_shader_parameter("loam_ao",preload("res://assets/komichi/loam-ao.png"))
						mat.set_shader_parameter("loam_emit",preload("res://assets/komichi/loam-emit.png"))
						if road:mat.set_shader_parameter("sill_clearance",preload("res://assets/v23n2/sill-clearance.png"))
					bind_petal_litter(mat)
					mat.set_shader_parameter("gravel_base",preload("res://assets/v11-gravel-base.jpg"))
					mat.set_shader_parameter("gravel_detail",preload("res://assets/v11-gravel-detail.jpg"))
					mat.set_shader_parameter("soil_base",preload("res://assets/v11-soil-base.jpg"))
					mat.set_shader_parameter("soil_detail",preload("res://assets/v11-soil-detail.jpg"))
					mat.set_shader_parameter("moss_base",preload("res://assets/v11-moss-base.jpg"))
					mat.set_shader_parameter("brush",preload("res://assets/court-ground-packed.png"))
					bind_creek_bed(mat)
					mat.set_shader_parameter("bank_coverage",preload("res://assets/upstream-bank.png"))
					mat.set_shader_parameter("land_cover",preload("res://assets/floodplain-cover.png"))
					mat.set_shader_parameter("roof_cover",COVER)
					mat.set_shader_parameter("path_surface",road)
					mat.set_shader_parameter("joint_bed",paving and name=="trailsoil")
					if not paving and not road:paved_stone.append(mat)
					seen[key]=mat
					ob.set_surface_override_material(index,mat)
					continue
				if stone:
					mat.shader=PREVIOUS_ENTRANCE_STONE if previous_entrance else (preload("res://approach_stone.gdshader") if paving else STONE)
					if mat.shader==STONE:
						mat.set_shader_parameter("stair_kind",stair_kind)
						mat.set_shader_parameter("stone_lamp","ishidoro" in label or "toro |" in label)
					if paving:paved_stone.append(mat)
					if not previous_entrance:
						if not paving:mat.set_shader_parameter("surface_micro",preload("res://assets/detail-mineral.png"))
						mat.set_shader_parameter("shrine_carving",relief_carving)
						mat.set_shader_parameter("gathers_petals",paving)
						if paving:bind_petal_litter(mat)
						mat.set_shader_parameter("mineral_base",preload("res://assets/v11-granite-base.jpg"))
						mat.set_shader_parameter("mineral_detail",preload("res://assets/v11-granite-detail.jpg"))
					if stair_kind==2 and tread_source:
						mat.set_shader_parameter("stone_colour",tread_source.albedo_texture)
						mat.set_shader_parameter("stone_surface",tread_source.normal_texture)
					elif moss_cap:
						mat.set_shader_parameter("stone_colour",preload("res://assets/hakurei_rock-graded.jpg"))
						mat.set_shader_parameter("stone_surface",preload("res://assets/ishidatami-carved-surface.png"))
					else:
						mat.set_shader_parameter("stone_colour",orig.albedo_texture)
						mat.set_shader_parameter("stone_surface",orig.normal_texture)
					mat.set_shader_parameter("roof_cover",COVER)
					mat.set_shader_parameter("fitted",fitted)
					mat.set_shader_parameter("carved",carving or name=="rock")
					mat.set_shader_parameter("moss_cap",moss_cap)
					mat.set_shader_parameter("travelled",travel)
					seen[key]=mat
					ob.set_surface_override_material(index,mat)
					continue
				if orig.albedo_texture:mat.set_shader_parameter("albedo_map",orig.albedo_texture)
				if orig.normal_texture:mat.set_shader_parameter("normal_map",orig.normal_texture)
				if orig.roughness_texture:mat.set_shader_parameter("rough_map",orig.roughness_texture)
				mat.set_shader_parameter("cover",COVER)
				mat.set_shader_parameter("tint",orig.albedo_color);mat.set_shader_parameter("roughness",orig.roughness)
				mat.set_shader_parameter("metallic",orig.metallic)
				var relief:=orig.normal_scale if orig.normal_texture else 0.
				if name in ["roof","roof_moss"]:relief*=.51
				elif name=="wet_shale":relief=.19 if orig.normal_texture else 0.
				mat.set_shader_parameter("normal_strength",relief)
				mat.set_shader_parameter("channel",clampi(orig.roughness_texture_channel,0,3))
				mat.set_shader_parameter("lantern",lantern)
				mat.set_shader_parameter("trail_stone",trail_stone)
				mat.set_shader_parameter("culm",name.begins_with("bamboo"))
				if name.begins_with("bamboo"):
					mat.set_shader_parameter("cane_base",preload("res://assets/v11-bamboo-base.jpg"))
					mat.set_shader_parameter("cane_detail",preload("res://assets/v11-bamboo-detail.jpg"))
				mat.set_shader_parameter("timber",name in ["cedar","darkwood","polished","lacquer"])
				mat.set_shader_parameter("ceramic_glaze",name=="ceramic")
				mat.set_shader_parameter("paper_fibre",name in ["paper","washi","screenpaper","lanternpaper"] or lantern)
				mat.set_shader_parameter("metal_fitting",name in ["brass","copper","gold","iron"])
				mat.set_shader_parameter("loose_shingle",name=="river_pebble_scan")
				mat.set_shader_parameter("copper_roof",name in ["roof","roof_moss","patina"])
				seen[key]=mat
			ob.set_surface_override_material(index,seen[key])

static func bind_petal_litter(mat:ShaderMaterial) -> void:
	mat.set_shader_parameter("petal_roof",COVER)
	mat.set_shader_parameter("sakura_density",preload("res://assets/sakura-deposition.png"))
	mat.set_shader_parameter("fallen_petals",preload("res://assets/sakura-petal-litter.png"))

func roof_height(p:Vector3) -> float:
	if absf(p.x+12.45)<6.12 and p.z>98.95 and p.z<111.65:
		var ceiling:=preload("res://kirisame.gd").roof_at(p)
		if is_finite(ceiling):return ceiling
		return -10.56
	var uv:=(Vector2(p.x,-p.z)+Vector2(54.,84.))/Vector2(108.,166.)
	var ix:=clampi(floori(uv.x*cover_image.get_width()),0,cover_image.get_width()-1)
	var iy:=clampi(floori(uv.y*cover_image.get_height()),0,cover_image.get_height()-1)
	var c:=cover_image.get_pixel(ix,iy)
	return (c.r*(65280./65535.)+c.g*(255./65535.))*54.-16.

func sample_eave_floors() -> void:
	var mm:=fields[6].multimesh
	var world:=get_world_3d().direct_space_state
	for j in range(0,mm.instance_count,7):
		var anchor:=mm.get_instance_transform(j).origin
		var ray:=PhysicsRayQueryParameters3D.create(anchor-Vector3.UP*.15,anchor-Vector3.UP*28.,1)
		# The shader falls vertically, including at steep porch steps.
		if listener is CollisionObject3D:ray.exclude=[listener.get_rid()]
		var hit:=world.intersect_ray(ray)
		var floor_y:float=hit.position.y if not hit.is_empty() else minf(0.,anchor.y-.25)
		var data:=mm.get_instance_custom_data(j)
		data.b=clampf((floor_y+32.)/80.,0.,1.)
		for i in 7:mm.set_instance_custom_data(j+i,data)
	eaves_need_floor=false

func rain_gain_at(point:Vector3) -> float:
	if point.z>96.:
		return lerpf(1.,.56,preload("res://kirisame.gd").shelter_mix(point))
	var north:=-point.z
	var walls:=(1.-smoothstep(5.20,5.66,absf(point.x)))*smoothstep(14.71,15.83,north)*(1.-smoothstep(21.72,22.12,north))
	var room_height:=smoothstep(.45,.88,point.y)*(1.-smoothstep(3.82,4.29,point.y))
	return lerpf(1.,.84,walls*room_height)

func _physics_process(dt:float) -> void:
	if wet_probe and camera:
		update_wet_probe()
	if not camera:return
	if eaves_need_floor:sample_eave_floors()
	var eye:=camera.global_position
	var target:=smoothstep(.08,.62,roof_height(eye)-eye.y)
	shelter=lerpf(shelter,target,1.-exp(-dt*3.))
	var rain:float=light.precipitation.x;var snow:float=light.precipitation.y
	for i in fields.size():
		var amount:float=snow if i==1 else rain
		fields[i].visible=amount>.001 and i!=4 and i!=2
		if fields[i].visible:
			materials[i].set_shader_parameter("eye",eye)
			materials[i].set_shader_parameter("strength",amount)
	var night:float=light.time_mix.w
	var outdoor:=1.-.52*shelter
	var nature:float=1.-.77*rain-.56*snow
	var gains:=[(.17+.56*(1.-night))*nature*outdoor,(.055+.69*night)*nature*outdoor*.28*(1.-.20*night),rain*.87*.25*rain_gain_at(listener.global_position),snow*.70*outdoor*.22,rain*(.12+.63*shelter)*.26]
	if wind_filter:
		wind_filter.cutoff_hz=lerpf(19000.,2400.,wind_pressure)
		gains[0]*=1.-.48*wind_pressure;gains[1]*=1.-.48*wind_pressure
	for i in audio_layers.size():
		outside_weights[i]=lerpf(outside_weights[i],gains[i],1.-exp(-dt*1.85))
		audio_layers[i].volume_db=linear_to_db(maxf(.0001,outside_weights[i]))
	update_high_voice()

func update_wet_probe() -> void:
	var p:=listener.global_position
	var area:=-1
	var weight:=0.
	if light.wetness>.001 and light.coating<.55:
		var border:=maxf(absf(p.x)-16.,absf(p.z)-21.)
		weight=(1.-smoothstep(0.,6.,border))*(1.-smoothstep(10.,16.,p.y))
		if weight>.0:area=0
		elif deck_probe_center.is_finite():
			weight=1.-smoothstep(13.,20.,p.distance_to(deck_probe_center))
			if weight>.0:area=1
	if area!=probe_area:
		probe_area=area;probe_light=light.preset
		wet_probe.visible=area>=0
		if wet_probe.visible:
			wet_probe.size=Vector3(38,17,49) if area==0 else Vector3(21,14,21)
			wet_probe.global_position=Vector3(0,3.6,.9) if area==0 else deck_probe_center+Vector3.UP*2.1
	wet_probe.intensity=.82*weight*light.wetness*(1.-smoothstep(.18,.55,light.coating))

func _exit_tree() -> void:
	if grove_leaf and grove_leaf.shader==grove_wet:
		grove_leaf.shader=GROVE_BASE
		grove_leaf.set_shader_parameter("form",2)
	var bus:=AudioServer.get_bus_index(OUTDOORS_BUS)
	high_voice.stop()
	high_voice.stream=null
	if owns_outdoors and bus>0:AudioServer.remove_bus(bus)
	for layer in audio_layers:
		if is_instance_valid(layer):
			layer.stop()
			layer.stream=null

static func bind_creek_bed(mat:ShaderMaterial) -> void:
	mat.set_shader_parameter("bank_contact",preload("res://assets/kishi/bank-contact.png"))
	mat.set_shader_parameter("bar_detail",preload("res://assets/kishi/bar-emit.png"))
	mat.set_shader_parameter("bar_normal",preload("res://assets/kishi/bar-normal.png"))
	mat.set_shader_parameter("bar_ao",preload("res://assets/kishi/bar-ao.png"))
	mat.set_shader_parameter("creek_chart",preload("res://assets/creek-chart.png"))
	mat.set_shader_parameter("cobble_colour",preload("res://assets/creek-cobble-colour.jpg"))
	mat.set_shader_parameter("cobble_relief",preload("res://assets/creek-cobble-relief.png"))
	mat.set_shader_parameter("creek_verge_cover",preload("res://assets/hakurei_moss-graded.jpg"))
	mat.set_shader_parameter("bank_rock_base",preload("res://assets/v11-rock-base.jpg"))
