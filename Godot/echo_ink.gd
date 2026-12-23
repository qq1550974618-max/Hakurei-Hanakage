extends SubViewport
# Only updates after a footfall or while the impressions are dissolving.
const EMPTY=Vector4(1.,1.,-1.,-1.)
var ink:=ShaderMaterial.new()
var trail:=PackedVector4Array()
var ages:=PackedFloat32Array()
var cursor:=0
var live:=false
var tick:=0.
var total:=0

func setup():
	size=Vector2i(384,384)
	disable_3d=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	trail.resize(20)
	ages.resize(20)
	var plane:=ColorRect.new()
	plane.size=Vector2(size)
	plane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink.shader=preload("res://snow_echo.gdshader")
	plane.material=ink
	add_child(plane)
	RenderingServer.global_shader_parameter_set("echo_impression",get_texture())
	clear()

func clear():
	RenderingServer.global_shader_parameter_set("echo_rect",EMPTY)
	ages.fill(12.)
	live=false

func add_pair(p:Vector3,q:Vector3,heading:Vector3):
	var side:float=1. if cursor%4==0 else -1.
	var dir:=Vector2(heading.x,heading.z).rotated(side*.089)
	trail[cursor]=Vector4(p.x,p.z,dir.x,dir.y)
	trail[cursor+1]=Vector4(q.x,q.z,dir.x,dir.y)
	ages[cursor]=0.
	ages[cursor+1]=0.
	total+=1
	cursor=(cursor+2)%20
	live=true
	tick=0.
	draw_steps()

func advance(dt:float,quick:bool):
	if not live:return
	for i in 20:ages[i]+=dt*(6.8 if quick else 1.)
	tick+=dt
	if tick>=.068:
		draw_steps()
		tick=0.

func draw_steps():
	var area:=Vector4(INF,INF,-INF,-INF)
	var pressure:=PackedFloat32Array()
	pressure.resize(20)
	for i in 20:
		if ages[i]>=5.8:continue
		var a:=trail[i]
		area=Vector4(minf(area.x,a.x-.21),minf(area.y,a.y-.21),maxf(area.z,a.x+.21),maxf(area.w,a.y+.21))
		pressure[i]=(1.-smoothstep(3.65,5.8,ages[i]))*smoothstep(-.046,.094,ages[i])
	if not is_finite(area.x):
		clear()
		return
	ink.set_shader_parameter("marks",trail)
	ink.set_shader_parameter("opacity",pressure)
	ink.set_shader_parameter("region",area)
	RenderingServer.global_shader_parameter_set("echo_rect",area)
	render_target_update_mode=SubViewport.UPDATE_ONCE
