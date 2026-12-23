extends Node3D
const Nursery=preload("res://woodland_forms.gd")

static func bank_granite(placed:bool) -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.shader=preload("res://creek_stone.gdshader")
	material.set_shader_parameter("mineral",preload("res://assets/v21d/v21d_mikage_granite_albedo.jpg"))
	material.set_shader_parameter("grain_normal",preload("res://assets/v21d/v21d_mikage_granite_normal.jpg"))
	material.set_shader_parameter("lamina_normal",preload("res://assets/kishi/lamina-normal.png"))
	material.set_shader_parameter("lamina_ao",preload("res://assets/kishi/lamina-ao.png"))
	material.set_shader_parameter("lamina_detail",preload("res://assets/kishi/lamina-emit.png"))
	material.set_shader_parameter("placed_stone",placed)
	if placed:
		material.set_shader_parameter("snow_cover",preload("res://assets/weather-height.png"))
	return material

# Group by reach so the main and reflected cameras cull distant river sections separately.
func build() -> void:
	var stream:=FileAccess.open("res://assets/creek-cobbles.bin",FileAccess.READ)
	var records:=stream.get_buffer(stream.get_length()).to_float32_array()
	var sites:=FileAccess.get_file_as_bytes("res://assets/kishi/rush-sites.bin").to_float32_array()
	var excluded:Dictionary={}
	var root_count:=0
	var sand_count:=0
	for i in range(0,sites.size(),6):
		var tag:=int(sites[i+3])
		if tag>=0:continue
		var off:=int(sites[i])*9
		if tag==-2:
			records[off+1]=sites[i+1]
			continue
		excluded[off]=true
		if tag==-1:root_count+=1
		if tag==-3:sand_count+=1
	set_meta("root_clearance",root_count)
	set_meta("sand_pockets",sand_count)
	var chunks:Dictionary={}
	var cull:=0;var deep:=0
	var bridge:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json")).bridge
	var south:float=-bridge[1]+bridge[2]*.5
	var north:float=south-bridge[2]
	for offset in range(0,records.size(),9):
		# Keep shoreline & bank cobbles; omit deep mid-channel spheres that read as floating dark spots through misty water.
		if excluded.has(offset):
			cull+=1;continue
		if records[offset+8]<-.15:
			deep+=1;continue
		var x:=absf(records[offset]-float(bridge[0]))
		var z:=records[offset+2]
		var reach_pad:=1.58*maxf(records[offset+3],maxf(records[offset+4],records[offset+5]))
		if x<=2.46+reach_pad and ((z>=north-.91-reach_pad and z<=north+1.96+reach_pad) or (z>=south-1.96-reach_pad and z<=south+.91+reach_pad)):
			cull+=1;continue
		var reach:=Vector3i(floori(records[offset]/24.),floori(records[offset+2]/24.),(offset/9)%8)
		if not chunks.has(reach):chunks[reach]=PackedInt32Array()
		chunks[reach].append(offset)
	var material:=bank_granite(false)
	var library:=preload("res://assets/v21e3/creek-cobbles-hq.glb").instantiate()
	var forms:Array[Mesh]=[]
	for i in 8:
		var model:=library.find_child("Rill"+str(i),true,false) as MeshInstance3D
		model.mesh.surface_set_material(0,material);model.mesh.resource_name=str(model.name)
		forms.append(model.mesh)
	library.free()
	set_meta("batch_counts",[records.size()/9,deep,cull,records.size()/9-deep-cull])
	for reach:Vector3i in chunks:
		var shape:=forms[reach.z]
		var indices:PackedInt32Array=chunks[reach]
		var cluster:=MultiMesh.new()
		cluster.transform_format=MultiMesh.TRANSFORM_3D;cluster.use_colors=true
		Nursery.note(shape.resource_name,indices.size())
		cluster.mesh=shape;cluster.instance_count=indices.size()
		for i in indices.size():
			var o:=indices[i]
			var tint:=records[o+7]
			var bank_d:=records[o+8]
			var flat_y:=lerpf(.52,1.,smoothstep(-.15,.18,bank_d))
			var size:=Vector3(records[o+3],records[o+4]*flat_y,records[o+5])
			var basis:=Basis(Vector3.UP,records[o+6])*Basis(Vector3.RIGHT,(tint-.5)*.25)
			var pos:=Vector3(records[o],records[o+1],records[o+2])
			cluster.set_instance_transform(i,Transform3D(basis.scaled_local(size),pos))
			cluster.set_instance_color(i,Color(tint,1.-smoothstep(-.2,.7,bank_d),tint*.73,1.))
		var node:=MultiMeshInstance3D.new()
		node.layers=1<<18;node.multimesh=cluster;node.visibility_range_end=74.;node.visibility_range_end_margin=9.
		node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	plant_banks.call_deferred()
	plant_sedge.call_deferred(sites)

static func on_old_road(at:Vector3,radius:float) -> bool:
	var pad:=Vector2(radius,radius)
	var bamboo:=Rect2(Vector2(-22,34)-pad,Vector2(36,54)+2.*pad)
	if bamboo.has_point(Vector2(at.x,at.z)):return true
	var z:=clampf(at.z,12.,105.)
	var center:=-6.4*smoothstep(43.,68.,z)
	return Vector2(at.x-center,at.z-z).length()<=6.5+radius

# Select the base of the actual bark surface once per maple mesh. Eight rim
# samples account for banking ground; a trunk already touching soil stays put.
static func root_rim(mesh:Mesh) -> PackedVector3Array:
	var bark:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bottom:=INF
	for p in bark:
		bottom=minf(bottom,p.y)
	var rim:=PackedVector3Array()
	for i in 8:
		var angle:=TAU*float(i)/8.
		var direction:=Vector2(cos(angle),sin(angle))
		var farthest:=-INF
		var selected:=Vector3.ZERO
		for p in bark:
			if p.y>bottom+.045:
				continue
			var reach:=direction.dot(Vector2(p.x,p.z))
			if reach>farthest:
				farthest=reach
				selected=p
		rim.append(selected)
	return rim

func seat_terrace_maples(space:PhysicsDirectSpaceState3D) -> void:
	var rims:Dictionary={}
	var seated:=0
	var ray:=PhysicsRayQueryParameters3D.new()
	ray.collision_mask=1<<14
	ray.hit_back_faces=true
	for node in get_parent().get_children():
		var stand:=node as MultiMeshInstance3D
		if not stand or not stand.multimesh:
			continue
		var batch:=stand.multimesh
		var mesh:=batch.mesh
		if not mesh or not mesh.resource_name.contains("Momiji | layered autumn crown"):
			continue
		if not rims.has(mesh):
			rims[mesh]=root_rim(mesh)
		var feet:PackedVector3Array=rims[mesh]
		for i in batch.instance_count:
			var local:=batch.get_instance_transform(i)
			var world:=stand.global_transform*local
			var lowest:=INF
			var highest:=-INF
			for p in feet:
				var root_point:=world*p
				ray.from=root_point+Vector3.UP*5.
				ray.to=root_point-Vector3.UP*8.
				var hit:=space.intersect_ray(ray)
				if hit.is_empty():
					lowest=-INF
					break
				var gap:float=root_point.y-hit.position.y
				lowest=minf(lowest,gap)
				highest=maxf(highest,gap)
			if lowest>.025:
				local.origin=stand.to_local(world.origin-Vector3.UP*(highest+.04))
				batch.set_instance_transform(i,local)
				seated+=1
	set_meta("seated_terrace_maples",seated)

func plant_banks() -> void:
	const Garden=preload("res://carved_garden.gd")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space:=get_world_3d().direct_space_state
	seat_terrace_maples(space)
	var data:=FileAccess.get_file_as_bytes("res://assets/river-bank-clumps.bin").to_float32_array()
	var groves:Dictionary={}
	var grounded:=PackedInt32Array([0,0,0,0])
	var rock_finish:=ShaderMaterial.new()
	rock_finish.shader=preload("res://river_outcrop.gdshader")
	rock_finish.set_shader_parameter("mineral",preload("res://assets/v11-rock-base.jpg"))
	rock_finish.set_shader_parameter("moss",preload("res://assets/v11-moss-base.jpg"))
	rock_finish.set_shader_parameter("relief",preload("res://assets/v11-rock-detail.jpg"))
	for i in range(0,data.size(),6):
		var at:=Vector3(data[i],data[i+1],data[i+2])
		var radius:=2.25*data[i+4]+.30
		if on_old_road(at,radius):continue
		var form:=int(data[i+3])
		var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*60.,at-Vector3.UP*38.,1<<14)
		var hit:=space.intersect_ray(ray)
		if hit.is_empty():continue
		var face:=Vector3(hit.normal)
		if face.y<.42:continue
		at.y=Vector3(hit.position).y-.040
		var variant:=posmod(floori(data[i+5]*10.),3) if form==0 else 0
		var batch:=Vector4i(floori(at.x/26.),floori(at.z/26.),form,variant)
		if not groves.has(batch):groves[batch]=[]
		var size:=Vector3(.94,.58,.72) if form==0 else Vector3(.85,.91,.85)
		var twist:=Basis(Vector3.UP,data[i+5])
		if form==0:
			twist=Basis(Quaternion(Vector3.UP,face.normalized()))*twist
			at-=face*(.23*data[i+4])
		if on_old_road(at,radius):continue
		groves[batch].append(Transform3D(twist.scaled_local(size*data[i+4]),at))
		grounded[form]+=1
	set_meta("grounded_bank_groups",grounded)
	for tile:Vector4i in groves:
		var rows:Array=groves[tile]
		if rows.is_empty():continue
		var origin:Vector3=rows[0].origin
		if tile.z==1 or tile.z==2:
			Garden.plant(self,"Fern1" if tile.z==1 else "Grass1",rows,origin)
		else:
			var name_:String="Cliff"+str(tile.w) if tile.z==0 else "Camellia0"
			var batch:=Garden.group(self,rows,Garden.meshes[name_],origin,0.,89.,"Creek bank "+name_)
			batch.layers=1<<18
			if tile.z==0:
				batch.material_override=rock_finish
				batch.set_meta("bank_rock",true)

# Only transforms are stored in the site file. The blade meshes come directly
# from Blender and share the meadow's wind and wake.
func plant_sedge(sites:PackedFloat32Array) -> void:
	var forms:=preload("res://assets/kishi/carex.glb").instantiate()
	var sedge:=ShaderMaterial.new()
	sedge.shader=preload("res://kishi_sedge.gdshader")
	sedge.set_shader_parameter("rush_detail",preload("res://assets/kishi/rush-emit.png"))
	sedge.set_shader_parameter("rush_normal",preload("res://assets/kishi/rush-normal.png"))
	sedge.set_shader_parameter("rush_ao",preload("res://assets/kishi/rush-ao.png"))
	var by_tile:Dictionary={}
	for off in range(0,sites.size(),6):
		var variant:=int(sites[off+3])
		if variant<0:continue
		var x:=sites[off]
		var z:=sites[off+2]
		var h:=sites[off+4]
		var tile:=Vector3i(floori(x/36.),floori(z/36.),variant)
		if not by_tile.has(tile):by_tile[tile]=[]
		by_tile[tile].append(Transform3D(Basis(Vector3.UP,sites[off+5]).scaled(Vector3.ONE*h),Vector3(x,sites[off+1],z)))
	var count:=0
	for tile:Vector3i in by_tile:
		var form:=forms.find_child("Carex"+str(tile.z),true,false) as MeshInstance3D
		var transforms:Array=by_tile[tile]
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=form.mesh
		batch.instance_count=transforms.size()
		for j in transforms.size():batch.set_instance_transform(j,transforms[j])
		count+=transforms.size()
		var patch:=MultiMeshInstance3D.new()
		patch.name="Sedge_%d_%d_%d"%[tile.x,tile.y,tile.z]
		patch.layers=1<<18
		patch.multimesh=batch
		patch.material_override=sedge
		patch.extra_cull_margin=.45
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.visibility_range_end=62.
		patch.visibility_range_end_margin=10.
		patch.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(patch)
	forms.free()
	set_meta("bank_sedge",count)
