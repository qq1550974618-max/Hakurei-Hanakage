extends Node

const PORCH=preload("res://assets/hanakage/porch-metalwork.glb")
const MATERIALS=["Kuromi","Keshi","Rokusho","Shu","Aokin"]
const EFFECTS=["hall","plants","sky","coast","light","shade","beams","glow","focus","glisten"]
var game
var kozue=preload("res://kozue_detail.gd").new()
var omote=preload("res://omote.gd").new()
var grove
var fine:Node3D
var flags:Dictionary={}
var before:=false
var legacy:=false
var hall_id:=-1
var sea_id:=-1
var focus_mix:=0.
var last_eye:=Vector3.INF
var dress=[]
var detail_assets={}
var picture=Node3D.new()
var inset:Node3D
var local_lights:Array[OmniLight3D]=[]
var last_energy:=-1.
func install(main,study):
	game=main
	grove=study
	for opt in EFFECTS:flags[opt]=true
	game.add_child(picture)
	picture.name="花影 · 工艺与风景"
	add_hall()
	add_islets()
	setup_flora()
	game.add_child(omote)
	omote.install(game,self)
	kozue.bind_court(game)
	apply_all()
	print("HANAKAGE_READY ",flags.size()," metal=",fine.get_child_count()," local=",local_lights.size())
func enabled(name_id:String)->bool:
	return not before and not legacy and bool(flags.get(name_id,false))
func weight(name_id:String)->float:
	return 1. if enabled(name_id) else 0.
const TERRACES=preload("res://assets/hanakage/seaward.glb")
var cliffs:Node3D
var shorewalls:StaticBody3D
func add_islets():
	cliffs=TERRACES.instantiate()
	picture.add_child(cliffs)
	shorewalls=StaticBody3D.new()
	shorewalls.name="入江 · 海食崖"
	picture.add_child(shorewalls)
	shorewalls.collision_mask=0
	var facies:=ShaderMaterial.new()
	facies.shader=preload("res://hk_schist.gdshader")
	facies.set_shader_parameter("slate",preload("res://assets/v11-rock-base.jpg"))
	facies.set_shader_parameter("lichen",preload("res://assets/v11-moss-base.jpg"))
	facies.set_shader_parameter("faults",preload("res://assets/hanakage/strata-normal.png"))
	facies.set_shader_parameter("occlusion",preload("res://assets/hanakage/strata-ao.png"))
	for obj:MeshInstance3D in cliffs.find_children("*","MeshInstance3D",true,false):
		obj.material_override=facies
		obj.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		# Only the two headlands overlap the flight boundary. Bind the exact authored surfaces.
		if not obj.name.begins_with("Mitsuiwa"):
			var wall:=CollisionShape3D.new()
			wall.shape=obj.mesh.create_trimesh_shape()
			shorewalls.add_child(wall)
			wall.global_transform=obj.global_transform
	var sea:=game.find_child("CoveSurface",true,false) as MeshInstance3D
	if sea and sea.material_override:
		sea.material_override.set_shader_parameter("shelf_tide",preload("res://assets/hanakage/tidal-mark.png"))
	else:push_error("CoveSurface missing in Hanakage")
	print("HANAKAGE_COVE ",cliffs.get_child_count()," meshes / ",shorewalls.get_child_count()," headlands")
func add_hall():
	fine=PORCH.instantiate()
	fine.name="拝殿 · 錺金具"
	picture.add_child(fine)
	var mats:Dictionary={}
	for node:MeshInstance3D in fine.find_children("*","MeshInstance3D",true,false):
		if node.name=="Bell rope bindings":game.prayer_ropes.attach_bell_part(node)
		node.visibility_range_end=66.
		node.visibility_range_end_margin=7.
		node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in node.mesh.get_surface_count():
			var t:=node.mesh.surface_get_material(i).resource_name.get_slice(" ",0)
			if not mats.has(t):
				var mat:=ShaderMaterial.new()
				mat.shader=preload("res://hk_metal.gdshader")
				mat.set_shader_parameter("metal_id",maxi(0,MATERIALS.find(t)))
				mat.set_shader_parameter("hammer",preload("res://assets/hanakage/gold-normal.png"))
				mat.set_shader_parameter("cuts",preload("res://assets/hanakage/gold-ao.png"))
				mats[t]=mat
			node.set_surface_override_material(i,mats[t])
	# These are the positions of the existing four lanterns, no extra lamp housings.
	for side in [-1.,1.]:
		for row in 2:
			var lamp:=OmniLight3D.new()
			lamp.name="和紙の反射"+str(local_lights.size())
			lamp.position=Vector3(1.62*side,3.07+row*.26,-11.85-1.73*row)
			lamp.light_color=Color("#ffc073")
			lamp.omni_range=2.32
			lamp.omni_attenuation=1.23
			lamp.light_indirect_energy=0.
			lamp.light_volumetric_fog_energy=.12
			lamp.light_specular=.52
			lamp.light_energy=0.
			lamp.shadow_enabled=false
			picture.add_child(lamp);local_lights.append(lamp)
const GARDENER=preload("res://fine_forest.gd")
const COROLLA=preload("res://assets/hanakage/corolla.glb")
const HERBS=preload("res://assets/hanakage/wild-herbs.glb")
var tile_sets:Array=[]
var tea_ready:=false
var plant_mode:=-1
var plant_count:int=0
var retained_bamboo:int=0
var branch_paint:Dictionary={}
func setup_flora():
	var lib:=GARDENER.library(COROLLA)
	var donor:Material=grove.plants.values()[0].surface_get_material(0)
	for form:Mesh in lib.values():form.surface_set_material(0,donor)
	var styles:Dictionary={}
	for cell:Vector3i in grove.tiles:
		var source:Array=grove.tiles[cell]
		var key:=("Bowl" if cell.z else "Sward")+str(posmod(11*cell.x+7*cell.y,3))
		if not styles.has(key):styles[key]=[lib[key+"_L0"],lib[key+"_L1"],lib[key+"_L2"]]
		tile_sets.append([source,source[1],styles[key]])
	setup_horizon(lib,donor)
	setup_branches()
	setup_borders()
# Static coarse batches share the near plants' authored placements and per-plant seeds.
# Only the Blender L3 mesh changes. The shader keeps both representations full height.
var horizon:=Node3D.new()
var far_count:=0
func setup_horizon(lib:Dictionary,donor:ShaderMaterial):
	horizon.name="FarCorollas"
	grove.hill.add_child(horizon)
	var paint:ShaderMaterial=donor.duplicate(false)
	paint.set_shader_parameter("horizon",true)
	grove.hill.receivers.append(paint)
	var groups:Dictionary={}
	for cell:Vector3i in grove.tiles:
		if cell.z==0:continue
		var variant:=posmod(11*cell.x+7*cell.y,3)
		var k:=Vector3i(floori(cell.x/5.),floori(cell.y/5.),variant)
		if not groups.has(k):groups[k]=PackedFloat32Array()
		var data:PackedFloat32Array=grove.tiles[cell][0].duplicate()
		var shift:Vector2=Vector2(cell.x-k.x*5-2,cell.y-k.y*5-2)*grove.SIDE
		for i in range(0,data.size(),16):
			data[i+3]+=shift.x
			data[i+11]+=shift.y
		var packed:PackedFloat32Array=groups[k]
		packed.append_array(data)
		groups[k]=packed
	for k:Vector3i in groups:
		var buf:PackedFloat32Array=groups[k]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=lib["Bowl%d_L3"%k.z]
		mm.instance_count=buf.size()/16
		mm.buffer=buf
		far_count+=mm.instance_count
		var part:=MultiMeshInstance3D.new()
		part.layers=1<<18
		part.multimesh=mm
		part.material_override=paint
		part.position=Vector3(k.x+.5,0.,k.y+.5)*(5.*grove.SIDE)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end=182.
		horizon.add_child(part)
	print("HARUNE_HORIZON ",far_count," / ",grove.flower_count," flowers · ",groups.size()," batches")
const HK_LOW=preload("res://assets/hanakage/leaf-vault.glb")
const HK_HIGH=preload("res://assets/hanakage/leaf-ridge.glb")
const OAK=preload("res://assets/hanakage/konara-spray.png")
const OAK_N=preload("res://assets/hanakage/konara-normal.png")
var branches:Array=[]
func setup_branches():
	var library:=GARDENER.library(HK_LOW)
	library.merge(GARDENER.library(HK_HIGH))
	var refined:Dictionary=kozue.tree_library()
	var donors:Dictionary={}
	for key:String in grove.variants:
		var original:Mesh=grove.variants[key]
		var dye:=original.surface_get_material(1) as ShaderMaterial
		if dye:
			var is_sugi:=bool(dye.get_shader_parameter("needle"))
			dye.set_shader_parameter("spring_normal",preload("res://assets/harune/sugi-normal.png") if is_sugi else preload("res://assets/harune/konara-normal.png"))
			dye.set_shader_parameter("spring_ao",preload("res://assets/harune/sugi-ao.png") if is_sugi else preload("res://assets/harune/konara-ao.png"))
		if dye and not bool(dye.get_shader_parameter("needle")) and not branch_paint.has(dye):
			branch_paint[dye]=dye.get_shader_parameter("ink")
			dye.set_shader_parameter("lamina",OAK_N)
		if not refined.has(key):
			push_error("Missing tree "+key)
			continue
		var made:Mesh=library.get(key,original)
		var new_form:Mesh=refined[key]
		new_form.surface_set_material(0,original.surface_get_material(0))
		new_form.surface_set_material(1,original.surface_get_material(1))
		made.surface_set_material(0,original.surface_get_material(0))
		made.surface_set_material(1,original.surface_get_material(1))
		donors[original]=[made,new_form]
	for entry in grove.tree_sets:
		if donors.has(entry[2]):
			var node:MultiMeshInstance3D=entry[0]
			branches.append([node.multimesh,entry[2],donors[entry[2]][0],donors[entry[2]][1],batch_center(node),node.visibility_range_begin,node.visibility_range_end])
	print("HANAKAGE_GROVE ",donors.size()," forms ",branches.size()," batches ",branch_paint.size()," broadleaf inks")
func branch_state(on:bool):
	for dye:ShaderMaterial in branch_paint:
		dye.set_shader_parameter("ink",OAK if on else branch_paint[dye])
	if not grove.enabled:
		waiting_wood.clear()
		wood_target=-1
		return
	var index:=3 if kozue.active_plants else (2 if on else 1)
	if wood_target==index:return
	wood_target=index
	queue_batches(branches,waiting_wood,index)

# A change of finish should not move or re-allocate a single flower.
# Prioritise the near, visible LOD. Drain hidden and distant ranges over
# the next few frames. A new toggle always discards the old request.
var waiting_dress:Array=[]
var waiting_wood:Array=[]
var waiting_fields:Array[Vector3i]=[]

func refresh_field(cell:Vector3i)->void:
	grove.refresh_meshes(cell)

var wood_target:=-1

func batch_center(node:MultiMeshInstance3D)->Vector3:
	var mm:=node.multimesh
	var bounds:=mm.custom_aabb
	if bounds.has_volume():return node.global_transform*bounds.get_center()
	if mm.instance_count>0:return node.global_transform*mm.get_instance_transform(0).origin
	return node.global_position

func queue_batches(items:Array,pending:Array,index:int)->void:
	pending.clear()
	var camera:Camera3D=get_viewport().get_camera_3d()
	var immediate:=!tea_ready or camera==null
	var at:Vector3=Vector3.ZERO if immediate else game.scene_eye()
	for pair in items:
		var mm:MultiMesh=pair[0]
		if mm.mesh==pair[index]:continue
		if !immediate:
			var dist:=at.distance_to(pair[4])
			if dist+3.<pair[5] or (pair[6]>0. and dist>pair[6]+4.) or (dist>30. and camera.is_position_behind(pair[4])):
				pending.append(pair)
				continue
		mm.mesh=pair[index]

func finish_batches(pending:Array,index:int,budget:int)->int:
	var n:=mini(budget,pending.size())
	for j in n:
		var pair:Array=pending.pop_back()
		pair[0].mesh=pair[index]
	return budget-n

func setup_borders():
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():return
	var wild:=GARDENER.library(HERBS)
	var seen:Dictionary={}
	var unique:Dictionary={}
	for node:MultiMeshInstance3D in game.find_children("*","MultiMeshInstance3D",true,false):
		var mm:=node.multimesh
		if not mm or not mm.mesh or seen.has(mm):continue
		var old:=mm.mesh
		var name_id:=old.resource_name.trim_prefix("slope-flora-hq_").trim_prefix("cape-flora_")
		if not wild.has(name_id):continue
		var sm:=node.material_override as ShaderMaterial
		if not sm:sm=old.surface_get_material(0) as ShaderMaterial
		if not sm or not sm.shader:continue
		var type_id:=sm.shader.resource_path.get_file()
		if type_id not in ["slope_flora.gdshader","carved_herb.gdshader"]:continue
		# Preserve the approved shoulders of the bamboo walk including all overlapping batches.
		var in_grove:=false
		for j in mm.instance_count:
			var at:=node.global_transform*mm.get_instance_transform(j).origin
			if at.z>40.0 and at.z<79.8 and absf(at.x)<14.5:in_grove=true;break
		if in_grove:
			retained_bamboo+=1
			continue
		seen[mm]=true
		var upgraded:Mesh=wild[name_id]
		if not node.material_override:
			var key=[old,sm]
			if not unique.has(key):
				var linked:=upgraded.duplicate() as Mesh
				linked.surface_set_material(0,sm)
				unique[key]=linked
			upgraded=unique[key]
		if not detail_assets.has(sm):
			detail_assets[sm]=true
			sm.set_shader_parameter("hk_ribs",preload("res://assets/grove/botanic-normal.png"))
			sm.set_shader_parameter("hk_occlusion",preload("res://assets/grove/botanic-ao.png"))
		node.set_instance_shader_parameter("hk_batch",1.)
		dress.append([mm,old,upgraded,null,batch_center(node),node.visibility_range_begin,node.visibility_range_end])
		if plant_mode==1:mm.mesh=upgraded
		if node.visibility_range_begin<.01:plant_count+=mm.instance_count
	tea_ready=true
	print("HANAKAGE_HERBS ",wild.size()," forms / ",dress.size()," batches / ",plant_count," near / protected ",retained_bamboo)
func flower_state(on:bool):
	horizon.visible=on
	if plant_mode==int(on):return
	plant_mode=int(on)
	var index:=2 if on else 1
	for entry in tile_sets:entry[0][1]=entry[index]
	waiting_fields.clear()
	var camera:=get_viewport().get_camera_3d()
	for cell:Vector3i in grove.active:
		var live:Array=grove.active[cell]
		if live[1]==0 or camera==null:
			refresh_field(cell)
			continue
		var center:Vector3=live[0].global_position
		center.y=grove.tiles[cell][2]
		if camera.is_position_behind(center):waiting_fields.push_front(cell)
		elif live[1]==1:refresh_field(cell)
		else:waiting_fields.append(cell)
	queue_batches(dress,waiting_dress,index)
func apply_all():
	omote.apply_art()
	RenderingServer.global_shader_parameter_set("hk_art",Vector4(weight("hall"),weight("plants"),weight("sky"),weight("coast")))
	RenderingServer.global_shader_parameter_set("hk_fx",Vector4(weight("light"),weight("shade"),weight("beams"),weight("glisten")))
	fine.visible=enabled("hall")
	cliffs.visible=enabled("coast")
	shorewalls.collision_layer=1 if cliffs.visible else 0
	if grove.enabled==legacy:grove.toggle(not legacy)
	flower_state(enabled("plants"))
	kozue.apply(omote.is_hall,omote.is_spring)
	branch_state(enabled("plants"))
	last_energy=-1.
	update_lamps()
	game.lighting.sky_material.set_shader_parameter("hanakage_clouds",weight("sky"))
	for fog:FogVolume in game.find_children("*","FogVolume",true,false):
		var veil:=fog.material as ShaderMaterial
		if veil and veil.shader and veil.shader.resource_path.ends_with("/grove_shafts.gdshader"):
			veil.set_shader_parameter("petal_shafts",weight("beams"))
	game.lighting.set_art_direction(enabled("light"),enabled("beams"),enabled("glow"),enabled("coast"))
	if not enabled("focus"):focus_mix=0.
	game.frame_lens()
func update_lamps():
	var level:float=.14+.42*game.lighting.time_mix.w+.065*game.lighting.precipitation.x
	if not enabled("hall"):level=0.
	if absf(level-last_energy)>.002:
		for lamp in local_lights:
			lamp.visible=level>0.
			lamp.light_energy=level
		last_energy=level
func _process(dt:float):
	if not game:return
	for i in mini(20,waiting_fields.size()):refresh_field(waiting_fields.pop_back())
	if not waiting_wood.is_empty() or not waiting_dress.is_empty():
		var remaining:=finish_batches(waiting_wood,wood_target,450)
		finish_batches(waiting_dress,plant_mode+1,remaining)
	update_lamps()
	if enabled("focus"):
		var cam:=get_viewport().get_camera_3d()
		if cam:
			var eye:Vector3=game.scene_eye()
			# Only use the horizon lens on the seaward slope, the deck and open water.
			var travel:=smoothstep(104.,133.,-eye.z)
			var goal:=travel*maxf(smoothstep(4.,15.,eye.y),smoothstep(123.,156.,-eye.z))
			var cut:=not last_eye.is_finite() or eye.distance_squared_to(last_eye)>81.
			last_eye=eye
			var blend:=goal if cut or travel<=0. else lerpf(focus_mix,goal,1.-exp(-dt*4.8))
			if absf(blend-goal)<.0001:blend=goal
			if focus_mix!=blend:
				focus_mix=blend
				game.frame_lens()
func compare_now():
	omote.previous=false
	before=not before if not legacy else false
	legacy=false
	apply_all();show_help()
func show_help():
	grove.show_mode()
	var caption:="花影拾遗" if kozue.previous else "竹径"
	if before:caption="上版花木"
	if legacy:caption="V23N2"
	if omote.previous:caption="花影原版"
	grove.label.text=caption+"   ·   F3 拜殿   F4 草坡   F5 树冠   F7 花田   F10 海岬    ·    Ctrl+F10 细节对比    F6 对比"
	if game.free_view.current:grove.label.text+="    H 返回"
func postcard(coast:bool):
	var eye:Vector3
	var look:Vector3
	var fov:=52.
	if coast:
		sea_id=(sea_id+1)%4
		hall_id=-1
		var d:Vector3=game.highlands.ocean_bench
		grove.visit(d.x,-d.z,0.)
		game.body.position=d+Vector3(0.,.29,1.9)
		game.reset_cut_interpolation()
		match sea_id:
			0:
				eye=d+Vector3(0.,1.71,0.)
				look=d+Vector3(0.,1.02,-10.)
			1:
				eye=d+Vector3(-12.,17.,36.)
				look=d+Vector3(5.,3.,-14.)
				fov=57.
			2:
				eye=d+Vector3(-5.8,9.5,-28.)
				look=d+Vector3(7.,5.,-88.)
				fov=62.
			3:
				eye=Vector3(-9.5,16.6,-122.)
				look=Vector3(-2.5,23.1,-144.)
				fov=65.
	else:
		hall_id=(hall_id+1)%5
		sea_id=-1
		if game.free_view.current:game.toggle_free_camera()
		game.start_at(-18. if hall_id==4 else -12.)
		game.set_first_person(false)
		match hall_id:
			0:eye=Vector3(0.,1.75,8.3);look=Vector3(0.,3.45,-12.);fov=54.
			1:eye=Vector3(1.1,1.63,-2.1);look=Vector3(-.6,2.35,-12.);fov=54.
			2:eye=Vector3(2.25,2.1,-7.9);look=Vector3(0.,2.6,-12.);fov=58.
			3:eye=Vector3(11.2,10.2,-.6);look=Vector3(0.,3.65,-13.8);fov=54.
			4:eye=Vector3(0.,2.7,16.5);look=Vector3(0.,3.8,-10.);fov=50.
	game.toggle_free_camera()
	game.free_view.fov=fov
	game.free_view.look_at_from_position(eye,look,Vector3.UP)
	game.free_view.reset_physics_interpolation()
	game.fx.previous_forward=-game.free_view.global_basis.z
	show_help()
func _input(event):
	if not game or not event is InputEventKey or not event.pressed or event.echo or game.setting_panel.visible:return
	match event.physical_keycode:
		KEY_F3:
			if event.ctrl_pressed:omote.close_study()
			else:postcard(false)
		KEY_F10:
			if event.ctrl_pressed:
				legacy=false;before=false;omote.previous=false
				kozue.previous=not kozue.previous
				apply_all();show_help()
			else:postcard(true)
		KEY_F6:
			if event.ctrl_pressed:
				omote.previous=not omote.previous and not (before or legacy)
				before=false;legacy=false
				apply_all();show_help()
			elif event.shift_pressed:
				omote.previous=false
				legacy=not legacy
				before=false
				apply_all();show_help()
			else:compare_now()
		_:return
	get_viewport().set_input_as_handled()
