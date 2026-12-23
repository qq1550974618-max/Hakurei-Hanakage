extends Node3D

var powder:Array[GPUParticles3D]=[]
var crystals:Array[GPUParticles3D]=[]
var dust:GPUParticles3D
var snow_strength:=0.
var dry_strength:=0.
var snow_ticks:=0
var dust_ticks:=0
var last_pos:=Vector3.INF

func emitter(kind:int,count:int,life:float) -> GPUParticles3D:
	var node:=GPUParticles3D.new()
	var flow:=ParticleProcessMaterial.new()
	flow.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents=Vector3(.25,.12,.42)
	flow.gravity=Vector3.DOWN*[1.25,4.1,.18][kind]
	flow.scale_min=.52;flow.scale_max=1.48;flow.spread=[27.,34.,19.][kind]
	var mat:=ShaderMaterial.new();mat.shader=preload("res://swept_powder.gdshader");mat.set_shader_parameter("grain_kind",kind)
	var quad:=QuadMesh.new();quad.size=[Vector2(.80,.71),Vector2(.072,.095),Vector2(.89,.41)][kind];quad.material=mat
	node.process_material=flow;node.draw_pass_1=quad;node.amount=count;node.lifetime=life
	node.fixed_fps=30;node.local_coords=false;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_aabb=AABB(Vector3(-26,-7,-26),Vector3(52,17,52))
	node.emitting=false;node.layers=1<<18;add_child(node)
	return node

func _ready() -> void:
	for wing in 2:
		powder.append(emitter(0,116,1.18));crystals.append(emitter(1,148,.94))
	dust=emitter(2,58,.74)

func drive(node:GPUParticles3D,strength:float,where:Vector3,direction:Vector3,speed:float) -> void:
	if strength<=.001:
		if node.emitting:node.emitting=false
		return
	node.global_position=where;node.amount_ratio=strength
	var flow:=node.process_material as ParticleProcessMaterial
	flow.direction=direction.normalized();flow.initial_velocity_min=speed*.68;flow.initial_velocity_max=speed*1.26
	if not node.emitting:node.emitting=true

func update(pos:Vector3,velocity:Vector3,clearance:float,snow:bool,dry:bool) -> void:
	if last_pos.is_finite() and pos.distance_squared_to(last_pos)>225.:
		for list in [powder,crystals,[dust]]:
			for n:GPUParticles3D in list:
				n.restart();n.emitting=false
	last_pos=pos
	var speed:=velocity.length()
	snow_strength=(.21+.79*smoothstep(8.,29.,speed)) if snow else 0.
	dry_strength=(.15+.37*smoothstep(6.,22.,speed)) if dry else 0.
	var axis:=velocity.slide(Vector3.UP).normalized();var wing:=axis.cross(Vector3.UP)
	var foot:=pos-Vector3.UP*clearance
	for i in 2:
		var side:=wing*(1. if i else -1.)
		var spray:=side*(.45+.61*snow_strength)-axis*.55+Vector3.UP*(.44+.48*snow_strength)
		var origin:=foot+side*.52-axis*.45+Vector3.UP*.18
		drive(powder[i],snow_strength,origin,spray,1.7+3.3*snow_strength)
		drive(crystals[i],snow_strength*.85,origin,spray+Vector3.UP*.17,2.1+4.*snow_strength)
	drive(dust,dry_strength,foot+Vector3.UP*.10-axis*.48,Vector3.UP*.15-axis*.68,1.28)
	if snow:snow_ticks+=1
	if dry:dust_ticks+=1
