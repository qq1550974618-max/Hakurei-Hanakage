extends RefCounted

const AREA := "res://assets/v21d/"
const RELIEF := preload("res://mountain_finish.gdshader")
const WASHI := preload("res://mountain_washi.gdshader")
const STONE := preload("res://shrine_stone.gdshader")
const WOOD := preload("res://shrine_exterior.gdshader")
const HALL := preload("res://haiden_finish.gdshader")
const WEATHER := preload("res://weather_surface.gdshader")
const CORE := preload("res://lantern_washi.gdshader")
const GROUPS := ["haiden |", "temizuya |", "precinct | carved ishidoro",
	"precinct | ishidoro", "toro |", "backtrail | stopping places"]
const QUARRIED := ["granite", "rock", "b14_basingranite", "b14_chiselled", "b14_granite", "b14_waterline"]
const COPPER := ["roof", "roof_moss", "copper", "brass", "iron", "gold", "patina", "b14_pavilionbronze"]
const PAVILION := {"b14_pavilioncedar":"cedar", "b14_rafterend":"darkwood", "b14_bamboo":"bamboo",
	"b14_bamboonode":"bamboo", "b14_hishaku":"cedar", "b14_pavilionbronze":"patina"}
const SUMMIT := {"mountain mikage":"granite-graded", "mountain foundation":"granite-graded",
	"mountain cedar":"cedar", "mountain smoked":"darkwood", "mountain verdigris":"patina", "mountain oilcup":"iron"}
const METAL := {"brass":.78,"gold":.84,"iron":.69,"copper":.53,"roof":.18,"roof_moss":.15,"patina":.32}

static func finish_map(key:String)->Texture2D:
	return load(AREA+key+".png") as Texture2D

static func build(tag:String, source:ShaderMaterial)->ShaderMaterial:
	var mat:ShaderMaterial
	if tag in ["mountain silk","mountain ember"]:
		mat=ShaderMaterial.new()
		mat.shader=WASHI
		mat.set_shader_parameter("paper",preload("res://assets/hakurei_lanternpaper.jpg"))
		mat.set_shader_parameter("fibres",preload("res://assets/washi-lamp-finish.png"))
		mat.set_shader_parameter("ember",tag=="mountain ember")
		mat.render_priority=1 if tag=="mountain silk" else 0
		return mat
	if tag=="cream" and source and source.shader==CORE:
		mat=source.duplicate()
		mat.set_shader_parameter("paper",finish_map("tone-cream"))
		return mat
	if tag in ["granite","rock"] and source and source.shader in [STONE,preload("res://haiden_steps_v136.gdshader")]:
		mat=source.duplicate()
		mat.set_shader_parameter("stone_colour",finish_map("tone-"+tag+"-graded"))
		mat.set_shader_parameter("stone_surface",finish_map("stone-surface"))
		if source.shader==STONE:
			mat.set_shader_parameter("mineral_base",finish_map("tone-v11-granite-base"))
			mat.set_shader_parameter("mineral_detail",finish_map("stone-cut"))
		return mat
	if tag in ["cedar","darkwood","polished","lacquer"] and source:
		var tree:="dark" if tag=="darkwood" else "cedar"
		if source.shader==WOOD:
			mat=source.duplicate()
			mat.set_shader_parameter("finish",finish_map(tree+"-surface"))
			mat.set_shader_parameter("wood_base",finish_map("tone-v11-cedar-base"))
			mat.set_shader_parameter("wood_detail",finish_map(tree+"-cut"))
			return mat
		if source.shader==HALL:
			# Keep the polished boards' join spacing and wax reflectance.
			mat=source.duplicate()
			mat.set_shader_parameter("wood",finish_map("tone-v11-cedar-base"))
			mat.set_shader_parameter("fibres",finish_map(tree+"-surface"))
			return mat
	if tag=="paper" and source and source.shader==WEATHER:
		mat=source.duplicate()
		mat.set_shader_parameter("albedo_map",finish_map("tone-paper"))
		mat.set_shader_parameter("normal_map",preload("res://assets/hakurei_washi-n.jpg"))
		mat.set_shader_parameter("rough_map",preload("res://assets/hakurei_washi-r.png"))
		return mat
	var pigment:String=SUMMIT.get(tag,PAVILION.get(tag,tag))
	if tag in QUARRIED:
		pigment="v11-rock-base" if tag=="b14_granite" else "v11-granite-base"
	elif not SUMMIT.has(tag) and not PAVILION.has(tag) and not tag in COPPER and not tag in ["pine1","bamboo","cedar","darkwood","polished","paper"]:
		return null
	var series:="shrine_cedar"
	var kind:=1
	if tag in QUARRIED or tag in ["mountain mikage","mountain foundation"]:
		kind=0
		series="mikage_granite"
	elif METAL.has(pigment):
		kind=2
		series="shrine_patina"
	elif pigment=="darkwood":
		series="shrine_darkwood"
	mat=ShaderMaterial.new()
	mat.shader=RELIEF
	mat.set_shader_parameter("finish",kind)
	mat.set_shader_parameter("pigment",finish_map("tone-"+pigment))
	mat.set_shader_parameter("relief",load(AREA+"v21d_"+series+"_normal.jpg"))
	mat.set_shader_parameter("satin",finish_map("v21d_"+series+"_rough"))
	mat.set_shader_parameter("cover",preload("res://assets/weather-height.png"))
	if tag=="mountain mikage":mat.set_shader_parameter("base_tone",Vector3(0.95,0.94,0.91))
	mat.set_shader_parameter("has_cavity",tag in ["mountain mikage","mountain foundation"])
	mat.set_shader_parameter("metal",METAL.get(pigment,0.))
	mat.set_shader_parameter("pavilion",tag.begins_with("b14_"))

	if pigment=="paper":
		mat.set_shader_parameter("relief",preload("res://assets/hakurei_washi-n.jpg"))
		mat.set_shader_parameter("satin",preload("res://assets/hakurei_washi-r.png"))
	return mat

static func install(land:Node3D)->void:
	var shared:Dictionary={}
	for ob:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		var label:=String(ob.name).to_lower()
		if not ob.mesh or not GROUPS.any(func(prefix):return label.begins_with(prefix)):continue
		for i in ob.mesh.get_surface_count():
			var original:=ob.mesh.surface_get_material(i)
			if original==null:continue
			var tag:=original.resource_name.to_lower()
			if tag in ["roof","roof_moss","b14_pavilionbronze"]:continue
			var lantern:="ishidoro" in label or label.begins_with("toro |") or tag=="mountain mikage"
			var source:=ob.get_active_material(i) as ShaderMaterial
			var key:=[tag,source,lantern]
			if not shared.has(key):
				var mat:=build(tag,source)
				if mat and lantern and mat.shader in [STONE,RELIEF]:mat.set_shader_parameter("lamp_grain",true)
				if mat:mat.resource_name="Mikage · "+tag
				shared[key]=mat
			if shared[key]:ob.set_surface_override_material(i,shared[key])
