extends Camera3D

const WALK_SPEED := 5.0
const FAST_SPEED := 16.0
const MOUSE_GAIN := .0026

var pending_pan:=Vector2.ZERO

func enter(source: Camera3D, from_eyes: bool) -> void:
	pending_pan=Vector2.ZERO
	global_transform = source.global_transform.orthonormalized()
	if from_eyes:
		global_position -= global_basis.z * .62
	rotation.z = 0.
	fov = source.fov
	near = source.near
	attributes = source.attributes
	far = source.far
	make_current()

func pan(relative: Vector2) -> void:
	pending_pan+=relative

func axis(positive: Key, negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func travel(dt: float) -> void:
	rotation.y = wrapf(rotation.y - pending_pan.x * MOUSE_GAIN, -PI, PI)
	rotation.x = clampf(rotation.x - pending_pan.y * MOUSE_GAIN, deg_to_rad(-88.), deg_to_rad(88.))
	pending_pan=Vector2.ZERO
	var motion := global_basis.x * axis(KEY_D, KEY_A) - global_basis.z * axis(KEY_W, KEY_S)
	motion += Vector3.UP * axis(KEY_SPACE, KEY_CTRL)
	var speed := FAST_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	global_position += motion.limit_length(1.) * speed * dt
