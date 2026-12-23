extends Node3D
# Snow-weather exclusive sitting Fumo-style Cirno snowman (琪露诺 Fumo 雪人版)
# standing in front of Haiden's east veranda beside the front-right stone lantern (V23F).
# Authored in Blender 5.2 (琪露诺Fumo雪人精雕.blend).
const ASSET := preload("res://assets/v23h/cirno-snowman.glb")
const PLACE_XZ := Vector2(4.95, -10.45)
const FACE_YAW := -0.44

var host
var model:Node3D
var blocker:StaticBody3D
var blocker_shape:CollisionShape3D
var snow_amount:=-1.0

func install(game) -> void:
	host = game
	name = "CirnoSnowmanSpot"
	var y:float = sample_ground(PLACE_XZ)
	position = Vector3(PLACE_XZ.x, y, PLACE_XZ.y)
	rotation.y = FACE_YAW
	model = ASSET.instantiate()
	model.name = "CirnoSnowmanModel"
	add_child(model)
	refine_materials(model)
	blocker = StaticBody3D.new()
	blocker.name = "CirnoSnowmanCollider"
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	blocker_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.44; cyl.height = 1.06
	blocker_shape.shape = cyl
	blocker_shape.position.y = 0.53
	blocker.add_child(blocker_shape)
	add_child(blocker)
	set_snow_visible(false, true)
	call_deferred("reseat")

func reseat() -> void:
	await get_tree().physics_frame
	if not is_instance_valid(self): return
	position.y = sample_ground(PLACE_XZ)

func sample_ground(xz:Vector2) -> float:
	if not is_inside_tree(): return 0.0
	var space := get_world_3d().direct_space_state
	if not space: return 0.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 4.0, xz.y), Vector3(xz.x, -4.0, xz.y), (1 << 14) | (1 << 25))
	var hit := space.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else 0.0

func refine_materials(root:Node3D) -> void:
	for ob:MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not ob.mesh: continue
		ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in ob.mesh.get_surface_count():
			var raw := ob.mesh.surface_get_material(i) as StandardMaterial3D
			if not raw: continue
			var m := raw.duplicate() as StandardMaterial3D
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			var nm := raw.resource_name
			if nm == "SnowMound":
				m.albedo_color = Color(0.82, 0.89, 0.95, 1.0)
				m.roughness = 0.87
				m.metallic_specular = 0.28
				m.backlight_enabled = true
				m.backlight = Color(0.22, 0.36, 0.52, 1.0)
			elif nm in ["SnowBody", "FumoWhiteTrim"]:
				m.albedo_color = Color(0.90, 0.95, 0.99, 1.0)
				m.roughness = 0.82
				m.metallic_specular = 0.34
				m.backlight_enabled = true
				m.backlight = Color(0.24, 0.38, 0.54, 1.0)
				m.rim_enabled = true
				m.rim = 0.20
				m.rim_tint = 0.40
			elif nm == "FumoFace":
				# Preserve crisp packed 1024x1024 Cirno Fumo smug face texture!
				m.albedo_color = Color(0.96, 0.98, 1.0, 1.0)
				m.roughness = 0.78
				m.metallic_specular = 0.22
				m.normal_scale = 0.14
				m.backlight_enabled = true
				m.backlight = Color(0.20, 0.32, 0.45, 1.0)
				m.rim_enabled = true
				m.rim = 0.16
				m.rim_tint = 0.35
			elif nm in ["FumoHairCyan", "FumoHairShadow"]:
				# Pure sparkling white packed snow sculpting the iconic Cirno Fumo bob hair locks!
				m.albedo_color = Color(0.93, 0.96, 0.99, 1.0) if nm == "FumoHairCyan" else Color(0.87, 0.92, 0.97, 1.0)
				m.roughness = 0.84
				m.metallic_specular = 0.32
				m.backlight_enabled = true
				m.backlight = Color(0.24, 0.38, 0.54, 1.0)
				m.rim_enabled = true
				m.rim = 0.22
				m.rim_tint = 0.45
			elif nm in ["FumoBowBlue", "FumoBowDark", "FumoDressBlue", "FumoRedBow"]:
				# Pure snow-white sculpted head-bow & chest-bow (matching real yukidaruma snow sculpture!)
				m.albedo_color = Color(0.92, 0.95, 0.99, 1.0) if nm != "FumoBowDark" else Color(0.85, 0.91, 0.96, 1.0)
				m.roughness = 0.85
				m.metallic_specular = 0.30
				m.backlight_enabled = true
				m.backlight = Color(0.22, 0.36, 0.52, 1.0)
				m.rim_enabled = true
				m.rim = 0.22
				m.rim_tint = 0.45
			elif nm == "SnowPebble":
				m.albedo_color = Color(0.11, 0.12, 0.14, 1.0)
				m.roughness = 0.68
				m.metallic_specular = 0.36
			elif nm == "SnowTwig":
				m.albedo_color = Color(0.25, 0.17, 0.10, 1.0)
				m.roughness = 0.88
				m.metallic_specular = 0.14
			elif nm == "CirnoIceWing":
				# Soft pale icy snow-blue 6-shard Cirno wings (dreamy frosted snow-ice matching pale snow-blue eyes!)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(0.66, 0.86, 0.99, 0.72)
				m.roughness = 0.24
				m.metallic = 0.02
				m.metallic_specular = 0.80
				m.clearcoat_enabled = true
				m.clearcoat = 0.65
				m.clearcoat_roughness = 0.14
				m.emission_enabled = true
				m.emission = Color(0.56, 0.80, 0.96, 1.0)
				m.emission_energy_multiplier = 0.16
				m.rim_enabled = true
				m.rim = 0.50
				m.rim_tint = 0.68
				ob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif nm == "SlateFace":
				m.albedo_color = Color(0.95, 0.97, 0.98, 1.0)
				m.roughness = 0.84
				m.metallic_specular = 0.16
			ob.set_surface_override_material(i, m)

func set_snow_visible(show_it:bool, force:bool=false) -> void:
	var target := 1.0 if show_it else 0.0
	if not force and is_equal_approx(snow_amount, target): return
	snow_amount = target
	visible = show_it
	if blocker_shape:
		blocker_shape.disabled = not show_it

func _physics_process(_dt:float) -> void:
	if not host or not host.lighting: return
	var active:bool = host.lighting.weather == 2 or host.lighting.coating > 0.28
	set_snow_visible(active)
