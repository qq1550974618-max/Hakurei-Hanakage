extends SubViewport

const LIFE:=4.62
const EMPTY:=Vector4(1.,1.,-1.,-1.)
var radii:=PackedFloat32Array()
var points:=PackedVector4Array()
var ink:=ShaderMaterial.new()
var last_write:=-10.
var refreshed:=-10.
var active:=false
var total:=0
var rect:=EMPTY

func setup() -> void:
	size=Vector2i(384,384);disable_3d=true;use_hdr_2d=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	points.resize(32);radii.resize(32)
	var surface:=ColorRect.new()
	surface.size=Vector2(size);surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink.shader=preload("res://snow_stations.gdshader")
	surface.material=ink;add_child(surface)
	RenderingServer.global_shader_parameter_set("snow_impression",get_texture())
	clear_track()

func clear_track() -> void:
	radii.fill(0.)
	active=false;last_write=-10.;rect=EMPTY
	RenderingServer.global_shader_parameter_set("snow_rect",EMPTY)

func station(slot:int,pos:Vector3,stamp:float,radius:float) -> void:
	radii[slot]=radius
	points[slot]=Vector4(pos.x,pos.y,pos.z,stamp)
	if radius>0.:
		last_write=stamp;total+=1;active=true
	if active:refresh(stamp)

func refresh(stamp:float) -> void:
	if not active:return
	if stamp-last_write>=LIFE:
		clear_track();return
	var box:=Vector4(INF,INF,-INF,-INF)
	for i in radii.size():
		var p:=points[i];var r:=radii[i]*1.48+.18
		if radii[i]<=0. or stamp-p.w>=LIFE:continue
		box=Vector4(minf(box.x,p.x-r),minf(box.y,p.z-r),maxf(box.z,p.x+r),maxf(box.w,p.z+r))
	if not is_finite(box.x):clear_track();return
	rect=box;refreshed=stamp
	ink.set_shader_parameter("stations",points);ink.set_shader_parameter("width_m",radii)
	ink.set_shader_parameter("terrain_rect",box);ink.set_shader_parameter("now",stamp)
	RenderingServer.global_shader_parameter_set("snow_rect",box)
	render_target_update_mode=SubViewport.UPDATE_ONCE
