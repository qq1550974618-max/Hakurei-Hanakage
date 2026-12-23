extends Node
# All visible plant meshes are direct Blender exports. Only the source placements are partitioned here.
const ROW=preload("res://fine_forest.gd")
const WOOD=preload("res://assets/grove/field-grove.glb")
const TALL=preload("res://assets/grove/tall-grove.glb")
const FLORA=preload("res://assets/grove/spring-botany.glb")
const CONTACT=preload("res://grove_response.gd")
const SIDE:=4.0
const ROOT_FIXES=[Vector3(85.905,.63,-56.262),Vector3(93.373,.65,-7.879),Vector3(87.,1.075,-147.)]
var game
var hill
var enabled:=true
var field
var tree_sets:Array=[]
var conifers:Dictionary={}
var plants:Dictionary={}
var variants:Dictionary={}
var tiles:Dictionary={}
var pool:Array=[]
var capacity:Dictionary={}
var drawn:Dictionary={}
var active:Dictionary={}
var brush_materials:Array[ShaderMaterial]=[]
var last:=Vector3.INF
var scanned:=0
var roots_changed:=0
var overlay:PanelContainer
var label:Label
var tag_end:=0.
var look_index:=-1
var flower_count:=0
var grass_count:=0

func install(host:Node):
	game=host;hill=game.highlands
	process_priority=91
	var branches:Dictionary=ROW.library(WOOD)
	branches.merge(ROW.library(TALL))
	for node:MultiMeshInstance3D in host.find_children("*","MultiMeshInstance3D",true,false):
		if not node.has_meta("crown_master"):continue
		var lod:=0 if node.visibility_range_begin<1. else (1 if node.visibility_range_begin<60. else 2)
		var key:=str(node.get_meta("crown_master"))+"_L"+str(lod)
		if not branches.has(key):
			push_error("Missing tree master "+key)
			continue
		var newer:Mesh=branches[key]
		var older:Mesh=node.multimesh.mesh
		if newer.get_surface_count()!=2:push_error("Invalid surfaces "+key);continue
		if not variants.has(key):
			newer.surface_set_material(0,older.surface_get_material(0))
			newer.surface_set_material(1,older.surface_get_material(1))
			variants[key]=newer
			if key.begins_with("Sugi"):
				var dye:=older.surface_get_material(1) as ShaderMaterial
				if dye:conifers[dye]=dye.get_shader_parameter("ink")
		var rooted:Dictionary={}
		for j in node.multimesh.instance_count:
			var tr:=node.multimesh.get_instance_transform(j)
			var at:Vector3=node.to_global(tr.origin)
			for fix:Vector3 in ROOT_FIXES:
				if absf(at.x-fix.x)>.02 or absf(at.z-fix.z)>.02:continue
				var soil:=tr;soil.origin.y-=fix.y
				rooted[j]=[tr,soil]
				if lod==0:roots_changed+=1
		tree_sets.append([node,older,newer,rooted])
		if lod==0:scanned+=node.multimesh.instance_count
	plants=ROW.library(FLORA)
	var study:=ShaderMaterial.new()
	study.shader=preload("res://grove_flower.gdshader")
	study.set_shader_parameter("micro",preload("res://assets/grove/botanic-normal.png"))
	study.set_shader_parameter("cavity",preload("res://assets/grove/botanic-ao.png"))
	hill.receivers.append(study)
	for m:Mesh in plants.values():m.surface_set_material(0,study)
	for mat:ShaderMaterial in hill.receivers:
		if mat.shader and mat.shader.resource_path.get_file() in ["highland_ground.gdshader","spring_field.gdshader","wildflower.gdshader","meadow_blade.gdshader"]:
			brush_materials.append(mat)
	for group:MultiMeshInstance3D in hill.find_children("*","MultiMeshInstance3D",false,false):
		var mat:=group.material_override as ShaderMaterial
		if not mat or mat.shader.resource_path.get_file()!="spring_field.gdshader":continue
		partition(group)
	# Each patch can have contributions from several original batches. Build the
	# immutable distance pairs only once, after all the contributions are in.
	for packet:Array in tiles.values():
		var src:PackedFloat32Array=packet[0]
		var limits:=PackedVector2Array()
		limits.resize(src.size()/16)
		var bases:=PackedVector3Array()
		bases.resize(limits.size())
		var y0:=INF
		var y1:=-INF
		for j in limits.size():
			bases[j]=Vector3(src[j*16+3],src[j*16+7],src[j*16+11])
			var seed:=src[j*16+14]
			limits[j]=Vector2(6.25+3.*fposmod(31.223*seed,1.),13.2+5.4*fposmod(47.317*seed,1.))
			y0=minf(y0,src[j*16+7])
			y1=maxf(y1,src[j*16+7])
		packet.append(limits)
		packet.append(bases)
		packet.append(AABB(Vector3(-3.25,y0-1.15,-3.25),Vector3(6.5,y1-y0+2.95,6.5)))
	field=CONTACT.new();add_child(field)
	var mats:int=field.setup(game)
	_build_hud()
	toggle(true)
	print("FIELD_STUDY models=",plants.size()," trees=",scanned," groups=",tree_sets.size()," stem_types=",branches.size()," root_fixes=",roots_changed," grass=",grass_count," flowers=",flower_count," tiles=",tiles.size()," live=",mats)
	# Keep the bridge spawn. The meadow remains available with F7.
	overlay.hide()
	tag_end=0.
	game.hanakage=preload("res://hanakage.gd").new()
	game.hanakage.name="Hanakage"
	game.add_child(game.hanakage)
	game.hanakage.install(game,self)

func partition(node:MultiMeshInstance3D):
	var source:PackedFloat32Array=node.multimesh.buffer
	var origin:=node.global_position
	var count:=node.multimesh.instance_count
	if source.size()!=count*16:push_error("Unexpected plant transform format");return
	var common:Dictionary={}
	for q in count:
		var i:=q*16
		var x:=source[i+3]+origin.x
		var z:=source[i+11]+origin.z
		var blossom:=source[i+12]>.5
		var tile:=Vector3i(floori(x/SIDE),floori(z/SIDE),int(blossom))
		if not common.has(tile):common[tile]=PackedFloat32Array()
		var arr:PackedFloat32Array=common[tile]
		var item:=source.slice(i,i+16)
		item[3]=x-(tile.x+.5)*SIDE
		item[11]=z-(tile.y+.5)*SIDE
		item[7]+=origin.y
		arr.append_array(item)
		common[tile]=arr
		if blossom:flower_count+=1
		else:grass_count+=1
	for tile:Vector3i in common:
		if not tiles.has(tile):
			var kind:="Bowl" if tile.z else "Sward"
			kind+=str(posmod(11*tile.x+7*tile.y,3))
			tiles[tile]=[PackedFloat32Array(),[plants[kind+"_L0"],plants[kind+"_L1"],plants[kind+"_L2"]],0.,0.]
		var packet:Array=tiles[tile]
		var data:PackedFloat32Array=packet[0]
		data.append_array(common[tile])
		packet[0]=data
		# Use the actual mean elevation of the patch on slopes.
		var sum_y:=0.
		for h in range(7,data.size(),16):sum_y+=data[h]
		packet[2]=sum_y*16./data.size()
		packet[3]=float(posmod(tile.x*37+tile.y*101,23))/22.-.5

func _build_hud():
	overlay=PanelContainer.new()
	game.ui.add_child(overlay)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_CENTER_TOP)
	overlay.grow_horizontal=Control.GROW_DIRECTION_BOTH
	overlay.offset_top=25.;overlay.offset_bottom=76.
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color(.032,.089,.078,.91);skin.set_corner_radius_all(10)
	skin.content_margin_left=22;skin.content_margin_right=22;skin.content_margin_top=10;skin.content_margin_bottom=10
	overlay.add_theme_stylebox_override("panel",skin)
	label=Label.new();label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",game.quality_readout.get_theme_font("font"))
	label.add_theme_font_size_override("font_size",22)
	overlay.add_child(label)

func show_mode():
	label.text=("花木试作" if enabled else "V23N2 原版")+"   ·   F6 对照    F7 花田    F5 树冠    F4 草坡"
	if game.free_view.current and look_index>=0:
		label.text+= "    ·    "+["杉枝正面","杉枝侧后","石阶林缘","阔叶近景"][look_index]+"   H 返回"
	label.modulate=Color("d2f5d9") if enabled else Color("f4d8ad")
	overlay.show();tag_end=6.

func toggle(on:bool):
	enabled=on
	field.enabled=on
	for dye:ShaderMaterial in conifers:
		dye.set_shader_parameter("ink",preload("res://assets/grove/hinoki-sprig.png") if on else conifers[dye])
	for entry in tree_sets:
		var mm:MultiMesh=entry[0].multimesh
		mm.mesh=entry[2 if on else 1]
		for j in entry[3]:
			mm.set_instance_transform(j,entry[3][j][int(on)])
	for shader in brush_materials:shader.set_shader_parameter("botany_visible",on)
	if not on:
		for k in active.keys():release_cell(k)
	last=Vector3.INF
	if on:update_flowers()
	show_mode()

# Keep exact placement buffers. Each bloom has a stable pair of switch distances.
# A cell only manages storage. Never switch the mesh for all of its plants at once.
var changes:=0
var most_in_cell:=0

func retire(holder:MultiMeshInstance3D):
	holder.hide()
	pool.append(holder)

func release_cell(cell:Vector3i):
	for holder in active[cell][3]:
		if holder:retire(holder)
	active.erase(cell)

func borrow(center:Vector3)->MultiMeshInstance3D:
	var node:MultiMeshInstance3D
	if pool.is_empty():
		node=MultiMeshInstance3D.new()
		node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		node.multimesh=mm
		node.layers=1<<18
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hill.add_child(node)
	else:node=pool.pop_back()
	node.global_position=Vector3(center.x,0.,center.z)
	return node

func refresh_meshes(cell:Vector3i):
	if not active.has(cell):return
	for i in 3:
		var node:MultiMeshInstance3D=active[cell][3][i]
		if node:node.multimesh.mesh=tiles[cell][1][i]

func assign_plants(cell:Vector3i,center:Vector3,p:Vector3,d:float):
	var record:Array=tiles[cell]
	var live:Array=active.get(cell,[])
	# A buffered fringe is already at the outer tier. No per-stem work on it.
	if d>23. and not live.is_empty() and live[1]==2:return
	var source:PackedFloat32Array=record[0]
	var count:=source.size()/16
	var fresh:=live.is_empty()
	if fresh:
		live=[null,2,PackedByteArray(),[null,null,null],Vector3.INF,0.]
	elif d<=23. and p.distance_squared_to(live[4])<live[5]:
		return
	var levels:PackedByteArray=live[2]
	var dirty:=fresh
	if fresh:levels.resize(count)
	var switched:=0
	live[4]=p
	live[5]=0.
	if d>23.:
		levels.fill(2)
		dirty=true
	else:
		var eye:=p-Vector3(center.x,0.,center.z)
		var limits:PackedVector2Array=record[4]
		var bases:PackedVector3Array=record[5]
		var safe:=INF
		for j in count:
			var range_m:=bases[j].distance_to(eye)
			var radii:=limits[j]
			var near_at:=radii.x
			var mid_at:=radii.y
			if not fresh:
				near_at+=.34 if levels[j]==0 else -.34
				mid_at+=.52 if levels[j]<2 else -.52
			var tier:=0 if range_m<near_at else (1 if range_m<mid_at else 2)
			# No member can cross its next hysteresis limit until the eye has
			# moved at least this far. Include the reverse direction after a swap.
			if tier==0:safe=minf(safe,radii.x+.34-range_m)
			elif tier==1:safe=minf(safe,minf(range_m-radii.x+.34,radii.y+.52-range_m))
			else:safe=minf(safe,range_m-radii.y+.52)
			if levels[j]==tier:continue
			levels[j]=tier
			dirty=true
			if not fresh:switched+=1
		live[5]=safe*safe
	if not dirty:return
	changes+=switched
	most_in_cell=maxi(most_in_cell,switched)
	var bands:=[PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
	if d>23.:bands[2]=source.duplicate()
	else:
		var head:=0
		for i in range(1,count+1):
			if i<count and levels[i]==levels[head]:continue
			bands[levels[head]].append_array(source.slice(head*16,i*16))
			head=i
	live[2]=levels
	live[1]=3
	for i in 3:
		var holder:MultiMeshInstance3D=live[3][i]
		var data:PackedFloat32Array=bands[i]
		if data.is_empty():
			if holder:retire(holder)
			live[3][i]=null
			continue
		var newborn:=holder==null
		if newborn:
			holder=borrow(center)
			live[3][i]=holder
		var mm:=holder.multimesh
		if newborn:
			mm.mesh=record[1][i]
			mm.custom_aabb=record[6]
		# Reserve the whole cell, retaining the GPU allocation across promotions.
		# The hidden tail never draws and fixed local bounds avoid readbacks.
		var used:=data.size()/16
		var slots:int=capacity.get(holder,0)
		if slots<count:
			slots=nearest_po2(count)
			capacity[holder]=slots
			mm.instance_count=slots
			drawn[holder]=-1
		if data.size()!=slots*16:data.resize(slots*16)
		mm.buffer=data
		if drawn.get(holder,-1)!=used:
			mm.visible_instance_count=used
			drawn[holder]=used
		if newborn:holder.show()
		if live[1]>i:
			live[1]=i
			live[0]=holder
	active[cell]=live

# Placements never change after partition. Rebuild the 4 m broad phase only
# when a boundary is crossed. A direct test still governs each stem.
var focus_cell:=Vector2i(99999,99999)
var nearby:Array[Vector3i]=[]
var centers:=PackedVector3Array()

func update_flowers():
	if not get_viewport().get_camera_3d():return
	var p:Vector3=game.scene_eye()
	if last.distance_squared_to(p)<.0324:return
	last=p
	if p.z>=-38. or p.z<=-286.:
		if not active.is_empty():
			for k in active.keys():release_cell(k)
		return
	var focus:=Vector2i(floori(p.x/SIDE),floori(p.z/SIDE))
	if focus_cell!=focus:
		focus_cell=focus
		nearby.clear()
		centers.clear()
		for iz in range(focus.y-10,focus.y+11):
			for ix in range(focus.x-10,focus.x+11):
				for type_id in 2:
					var cell:=Vector3i(ix,iz,type_id)
					if not tiles.has(cell):continue
					nearby.append(cell)
					centers.append(Vector3((ix+.5)*SIDE,tiles[cell][2],(iz+.5)*SIDE))
		for cell:Vector3i in active.keys():
			if absi(cell.x-focus.x)>10 or absi(cell.y-focus.y)>10:release_cell(cell)
	for i in nearby.size():
		var cell:=nearby[i]
		var center:=centers[i]
		var d:=center.distance_to(p)
		if d<=(38. if cell.z else 33.):assign_plants(cell,center,p,d)
		elif active.has(cell):release_cell(cell)

func _process(dt:float):
	if not game:return
	if enabled:update_flowers()
	if tag_end>0.:
		tag_end-=dt
		if tag_end<=0.:overlay.hide()

func visit(x:float,north:float,heading:float):
	if game.free_view.current:game.toggle_free_camera()
	look_index=-1
	game.start_at(north);game.set_first_person(false)
	game.body.position=Vector3(x,hill.height_at(x,north)+.09,-north)
	game.yaw=heading;game.pitch=(-.06 if heading>1. else .32);game.pitch_override=12.;game.hard_camera=true
	game.reset_cut_interpolation();hill.reset_marks()
	show_mode()
func to_field():visit(-15.,96.,0.)
func show_tree():
	var index:=(look_index+1)%4
	if index<2:visit(2.5,92.,2.5)
	else:visit(-15.,96.,0.)
	look_index=index
	if index==2:game.start_at(-24.)
	if index==3:game.start_at(54.)
	game.toggle_free_camera()
	var camera:Camera3D=game.free_view
	var focus:=Vector3(8.48,16.8,-84.03)
	var eye:=focus+Vector3(-1.3,1.4,-8.2)
	match index:
		1:eye=focus+Vector3(-6.,4.2,-2.)
		2:
			eye=Vector3(.26,8.52,23.)
			focus=Vector3(7.26,8.2,20.)
		3:
			eye=Vector3(12.12,20.4,-52.)
			focus=Vector3(4.32,18.,-55.75)
	camera.fov=54.
	camera.look_at_from_position(eye,focus,Vector3.UP)
	camera.reset_physics_interpolation()
	game.fx.previous_forward=-camera.global_basis.z
	show_mode()

func _input(ev):
	if not game or not ev is InputEventKey or not ev.pressed or ev.echo:return
	if game.setting_panel.visible:return
	match ev.physical_keycode:
		KEY_F7:to_field()
		KEY_F5:show_tree()
		KEY_F4:visit(-28.5,87.,0.)
		_:return
	if game.hanakage:game.hanakage.show_help()
	get_viewport().set_input_as_handled()
