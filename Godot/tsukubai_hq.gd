extends Node3D
# High-poly sculpted Japanese Zen Tsukubai (山泉蹲踞精雕) replacing the low-poly backtrail cylinder (V23F).
# Authored in Blender 5.2 (山泉蹲踞精雕.blend).
const ASSET := preload("res://assets/v23n2/mountain-spring.glb")
const SURF_SHADER := preload("res://tsukubai_surface.gdshader")
const WATER_SHADER := preload("res://temizu_water.gdshader")
const GRANITE_COL := preload("res://assets/v21d/v21d_mikage_granite_albedo.jpg")
const GRANITE_NRM := preload("res://assets/v21d/v21d_mikage_granite_normal.jpg")
const MOSS_COL := preload("res://assets/v11-moss-base.jpg")
const WOOD_GRAIN := preload("res://assets/detail-wood.png")

const PLACE_POS := Vector3(9.96, 1.32, -37.86)
const SPOUT_HIT_XZ := Vector2(10.034, -37.870)

var splash_node:MeshInstance3D
var splash_rest:=Vector3.ZERO
var splash_pivot:=Vector3.ZERO
var clock:=0.0

func install() -> void:
	name = "TsukubaiHQ"
	position = PLACE_POS
	var model := ASSET.instantiate() as Node3D
	model.name = "TsukubaiModel"
	add_child(model)
	var kinds := {
		"TsukubaiBasinStone": 0,
		"TsukubaiRimWet": 1,
		"TsukubaiRock": 2,
		"TsukubaiPebble": 3,
		"TsukubaiBedMud": 4,
		"TsukubaiMoss": 5,
		"TsukubaiBambooGreen": 6,
		"TsukubaiBambooInner": 7,
		"TsukubaiTwine": 8,
		"TsukubaiLadleBamboo": 9,
	}
	var cache:Dictionary = {}
	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	water_mat.set_shader_parameter("basin_center", Vector2(PLACE_POS.x, PLACE_POS.z))
	water_mat.set_shader_parameter("spout_xz", SPOUT_HIT_XZ)
	water_mat.set_shader_parameter("basin_half", Vector2(0.34, 0.31))
	water_mat.set_shader_parameter("round_basin", true)

	var basin := ShaderMaterial.new()
	basin.shader=preload("res://spring_granite.gdshader")
	basin.set_shader_parameter("granite",preload("res://assets/v11-granite-base.jpg"))
	basin.set_shader_parameter("fine_grain",GRANITE_COL)
	basin.set_shader_parameter("rock_normal",GRANITE_NRM)
	basin.set_shader_parameter("bake_normal",preload("res://assets/v23n2/spring-granite-normal.png"))
	basin.set_shader_parameter("bake_ao",preload("res://assets/v23n2/spring-granite-ao.png"))
	basin.set_shader_parameter("moss",MOSS_COL)
	var jet := ShaderMaterial.new()
	jet.shader=preload("res://spring_stream.gdshader")
	var runoff := jet.duplicate() as ShaderMaterial
	runoff.set_shader_parameter("film",true)
	var splash_mat := StandardMaterial3D.new()
	splash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splash_mat.albedo_color = Color(0.76, 0.87, 0.88, 0.46)
	splash_mat.roughness = 0.06
	splash_mat.metallic_specular = 0.95
	splash_mat.emission_enabled = false
	splash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for ob:MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not ob.mesh: continue
		if ob.name == "ChozubachiHandcut":
			ob.material_override=basin
			continue
		if ob.name == "KakeiRunningJet" or ob.name == "RimRunoffFilm":
			ob.material_override=jet if ob.name == "KakeiRunningJet" else runoff
			ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if ob.name == "TsukubaiSplashCrown":
			splash_node = ob
			splash_rest = ob.position
			splash_pivot = ob.get_aabb().get_center()
			ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ob.set_surface_override_material(0, splash_mat)
			continue
		if ob.name == "TsukubaiWaterMesh":
			ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ob.set_surface_override_material(0, water_mat)
			continue
		ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in ob.mesh.get_surface_count():
			var raw := ob.mesh.surface_get_material(i)
			if not raw: continue
			var nm := raw.resource_name
			if kinds.has(nm):
				var k:int = 10 if ob.name == "BowlInnerPebbles" else kinds[nm]
				if not cache.has(k):
					var sm := ShaderMaterial.new()
					sm.shader = SURF_SHADER
					sm.set_shader_parameter("kind", k)
					sm.set_shader_parameter("granite_albedo", GRANITE_COL)
					sm.set_shader_parameter("granite_normal", GRANITE_NRM)
					sm.set_shader_parameter("moss_albedo", MOSS_COL)
					sm.set_shader_parameter("wood_grain", WOOD_GRAIN)
					cache[k] = sm
				ob.set_surface_override_material(i, cache[k])

func _process(dt:float) -> void:
	if splash_node:
		clock += dt
		var pulse := 1.0 + 0.09 * sin(clock * 15.5) + 0.05 * cos(clock * 23.0)
		splash_node.scale = Vector3(.81*pulse, .75 + .19 * (.5 + .5 * sin(clock * 19.2)), .81*pulse)
		splash_node.rotation.y = clock * 1.9
		splash_node.position = splash_rest + splash_pivot - splash_node.basis * splash_pivot + Vector3.UP * (-.004 + .0015 * sin(clock * 17.4))
