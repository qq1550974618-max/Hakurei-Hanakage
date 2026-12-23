extends Node

const SIDE:=256
const SPAN:=52.
const CELL:=SPAN/SIDE
const MAX_IMPULSES:=12
const DOMAIN:=preload("res://assets/water-domain.png")
var buffers:Array[SubViewport]=[]
var passes:Array[ShaderMaterial]=[]
var surface:ShaderMaterial
var front:=0
var origin:=Vector2.INF
var target:=Vector2.ZERO
var near_water:=false
var active:=false
var clock:=0.
var hits:=PackedVector4Array()
var shapes:=PackedVector4Array()
var injected:=0
var steps:=0
var secondary_impacts:=0

func setup(material:ShaderMaterial) -> void:
	surface=material
	if DisplayServer.get_name()=="headless" or not surface:
		set_process(false)
		return
	for i in 2:
		var buffer:=SubViewport.new()
		buffer.name="RiverWave%d"%i
		buffer.size=Vector2i(SIDE,SIDE)
		buffer.disable_3d=true
		buffer.use_hdr_2d=true
		buffer.transparent_bg=true
		buffer.gui_disable_input=true
		buffer.world_2d=World2D.new()
		buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
		buffer.render_target_clear_mode=SubViewport.CLEAR_MODE_NEVER
		add_child(buffer)
		var pass_material:=ShaderMaterial.new()
		pass_material.shader=preload("res://river_wave_step.gdshader")
		pass_material.set_shader_parameter("domain_map",DOMAIN)
		var quad:=ColorRect.new()
		quad.size=Vector2(SIDE,SIDE)
		quad.material=pass_material
		buffer.add_child(quad)
		buffers.append(buffer)
		passes.append(pass_material)
	process_priority=50

func track(at:Vector3,wet:bool) -> void:
	target=Vector2(at.x,at.z)
	near_water=wet

func impulse(at:Vector3,axis:Vector2,height:float,radius:float,foam:float,aspect:=1.) -> void:
	if buffers.is_empty() or not near_water or hits.size()>=MAX_IMPULSES:return
	hits.append(Vector4(at.x,at.z,height,radius))
	shapes.append(Vector4(axis.x,axis.y,foam,aspect))
	injected+=1

func _process(dt:float) -> void:
	clock+=dt
	if not near_water:
		if active:
			surface.set_shader_parameter("wave_active",false)
			active=false
		hits.clear()
		shapes.clear()
		return
	var next_origin:=(target/ CELL).round()*CELL-Vector2.ONE*(SPAN*.5)
	var reset:=not active or not origin.is_finite() or next_origin.distance_to(origin)>SPAN*.65
	var read_offset:=(next_origin-origin)/SPAN if not reset else Vector2.ZERO
	var back:=1-front
	passes[front].set_shader_parameter("previous_state",null)
	var writer:=passes[back]
	writer.set_shader_parameter("previous_state",buffers[front].get_texture())
	writer.set_shader_parameter("origin",next_origin)
	writer.set_shader_parameter("scroll",read_offset)
	writer.set_shader_parameter("clear_history",reset)
	writer.set_shader_parameter("step_seconds",minf(dt,.029))
	writer.set_shader_parameter("sim_clock",clock)
	writer.set_shader_parameter("impact_count",hits.size())
	if not hits.is_empty():
		hits.resize(MAX_IMPULSES)
		shapes.resize(MAX_IMPULSES)
		writer.set_shader_parameter("impacts",hits.duplicate())
		writer.set_shader_parameter("impulse_shape",shapes.duplicate())
	hits.clear()
	shapes.clear()
	buffers[back].render_target_update_mode=SubViewport.UPDATE_ONCE
	front=back
	origin=next_origin
	active=true
	steps+=1
	surface.set_shader_parameter("wave_state",buffers[front].get_texture())
	surface.set_shader_parameter("wave_origin",origin)
	surface.set_shader_parameter("wave_active",true)

