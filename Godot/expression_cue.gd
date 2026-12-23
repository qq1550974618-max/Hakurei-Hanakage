extends RefCounted
## A glance has one rise, a short acknowledgement, then a quieter resting pose.
## Two thresholds and an absence timer prevent retriggering at the edge of view.
var engaged := false
var absent := 1.0
var age := 0.0
var lift := 0.0
var warmth := 0.0
var nod := 0.0
var shift_in := 1.35
var linger := 0.0
var fixation := Vector2.ZERO
var glance := Vector2.ZERO
var eyes := Vector2.ZERO
const EYE_LIMIT := Vector2(.036, .014) # UV2 units, matched to the painted eye opening.

func advance(delta: float, contact: float) -> void:
	if contact < .22:
		absent += delta
		if absent >= .65:
			engaged = false
	elif contact > .55:
		absent = 0.0
		if not engaged:
			engaged = true
			age = 0.0
			linger = 0.0
			shift_in = 1.48
	if engaged:
		age += delta
	var weight := contact if engaged else 0.0
	lift = weight * smoothstep(.04, .19, age) * (1.0 - smoothstep(.25, .64, age))
	warmth = weight * smoothstep(.20, .54, age) * (1.0 - smoothstep(1.10, 2.05, age))
	nod = weight * smoothstep(.10, .27, age) * (1.0 - smoothstep(.27, .61, age))

# Keep the face still during each short saccade. Only a fraction reaches the neck.
func look(delta: float, aim: Vector2, freedom: float, rng: RandomNumberGenerator) -> Vector2:
	shift_in -= delta
	linger = maxf(0., linger - delta)
	if shift_in <= 0.:
		linger = rng.randf_range(.52, .94)
		shift_in = linger + rng.randf_range(1.46, 3.12)
		var side := -1. if rng.randf() < .5 else 1.
		if side * fixation.x > 0. and rng.randf() < .54:
			side = -side
		fixation = Vector2(side * rng.randf_range(.023, .031), rng.randf_range(-.007, .010))
	# Do not oppose a deliberate look to one side or hit a hard stop mid-glance.
	var room := 1. - smoothstep(.005, .032, absf(aim.x))
	var offset := fixation * clampf(freedom, 0., 1.) * room * smoothstep(0., .10, linger)
	glance = glance.lerp(offset, 1. - exp(-32. * delta))
	eyes = eyes.lerp((aim + glance).clamp(-EYE_LIMIT, EYE_LIMIT), 1. - exp(-32. * delta))
	return eyes
