# Authored mesh substitutions only. The source nodes own visibility, weather
# materials, light probes, wind controls, collisions and all other interactions.
extends RefCounted
const GARDENER=preload("res://fine_forest.gd")
const TREE_A=preload("res://assets/kozue/arbor.glb")
const TREE_B=preload("res://assets/kozue/ridge.glb")
const BLOSSOM=preload("res://assets/kozue/yamazakura.glb")
const GATE=preload("res://assets/kozue/kamebara.glb")

const SPRING_PETALS=[preload("res://assets/harune/sakura0-normal.png"),preload("res://assets/harune/sakura1-normal.png"),preload("res://assets/harune/sakura2-normal.png")]
const SPRING_CAVITY=[preload("res://assets/harune/sakura0-ao.png"),preload("res://assets/harune/sakura1-ao.png"),preload("res://assets/harune/sakura2-ao.png")]

var previous:=false
var court:Array=[]
var active_plants:=false
var active_hall:=false

func tree_library()->Dictionary:
	var forms:=GARDENER.library(TREE_A)
	forms.merge(GARDENER.library(TREE_B))
	return forms

func bind_court(game:Node):
	var cherries:=GARDENER.library(BLOSSOM)
	var door=GATE.instantiate()
	var post:Mesh=door.mesh if door is MeshInstance3D else door.find_children("*","MeshInstance3D",true,false)[0].mesh
	door.free()
	var trunk_count:=0
	var gate_count:=0
	for node:MeshInstance3D in game.land.find_children("*","MeshInstance3D",true,false):
		if !node.mesh:continue
		var old:=node.mesh
		var key:=old.resource_name.get_slice("_Yamazakura",1)
		var fresh:Mesh
		var gate:=str(node.name).begins_with("Torii |")
		if gate:
			fresh=post
			node.set_instance_shader_parameter("kozue_foot",1.)
			gate_count+=1
		elif !key.is_empty() and cherries.has("Yamazakura"+key):
			fresh=cherries["Yamazakura"+key]
			trunk_count+=1
		else:continue
		if fresh.get_surface_count()!=old.get_surface_count():
			push_error("Surface count changed for "+str(node.name))
			continue
		var overrides:=[]
		for id in old.get_surface_count():
			overrides.append(node.get_surface_override_material(id))
			if not gate and id in [1,2,3]:
				var flowers:=node.get_active_material(id) as ShaderMaterial
				if flowers and flowers.shader and flowers.shader.resource_path.ends_with("/foliage.gdshader"):
					flowers.set_shader_parameter("raceme",true)
					flowers.set_shader_parameter("relief",SPRING_PETALS[id-1])
					flowers.set_shader_parameter("spring_cavity",SPRING_CAVITY[id-1])
			fresh.surface_set_material(id,old.surface_get_material(id))
		court.append([node,old,fresh,gate,overrides])
	print("KOZUE_COURT ",trunk_count," cherries ",gate_count," gates")

func apply(hall:bool,plants:bool):
	active_plants=plants and !previous
	active_hall=hall and !previous
	RenderingServer.global_shader_parameter_set("kozue_art",Vector2(float(active_hall),float(active_plants)))
	for pair in court:
		var ob:MeshInstance3D=pair[0]
		var upgraded:=active_hall if pair[3] else active_plants
		var desired:Mesh=pair[2 if upgraded else 1]
		if ob.mesh==desired:continue
		ob.mesh=desired
		for k in pair[4].size():
			ob.set_surface_override_material(k,pair[4][k])
