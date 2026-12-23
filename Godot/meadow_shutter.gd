extends MeshInstance3D

# Camera-local colour pass. Its footprint follows the ground under the moving broom.
var finish:=ShaderMaterial.new()
var strength:=0.0
var field_anchor:=Vector3.ZERO
var ground_slope:=Vector2.ZERO

func setup(view:Camera3D) -> void:
	name="MeadowFlightShutter"
	var screen:=QuadMesh.new()
	screen.size=Vector2(2,2)
	mesh=screen
	finish.shader=preload("res://meadow_shutter.gdshader")
	finish.render_priority=-120
	finish.set_shader_parameter("flower_beds",preload("res://assets/meadow-drifts.png"))
	material_override=finish
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	layers=1<<17
	view.add_child(self)
	position=Vector3(0,0,-1)
	extra_cull_margin=2.0
	hide()

func follow(dt:float, mounted:bool, velocity:Vector3, broom:Node3D, view:Camera3D, hills) -> void:
	if not mounted or not view.current or not hills:
		strength=0.0
		hide()
		return
	var rider:=broom.global_position
	var north:=-rider.z
	var speed:=Vector2(velocity.x,velocity.z).length()
	var target:=0.0
	if speed>.35 and north>=hills.SEAM and north<=264. and rider.x>=-240. and rider.x<=144.:
		var floor_y:float=hills.height_at(rider.x,north)
		var foot:=Vector3(rider.x,floor_y,rider.z)
		if is_finite(floor_y) and hills.band_at(foot)>=0:
			var nx:float=hills.height_at(rider.x+.70,north)
			var nz:float=hills.height_at(rider.x,north-.70)
			if is_finite(nx) and is_finite(nz):
				field_anchor=foot
				ground_slope=Vector2(nx-floor_y,nz-floor_y)/.70
				var height_gain:=1.0-smoothstep(2.6,8.0,rider.y-floor_y)
				target=height_gain*smoothstep(.55,3.5,speed)*(.27+.73*smoothstep(3.0,17.5,speed))
	strength=lerpf(strength,target,1.0-exp(-dt*(8.0 if target>strength else 12.0)))
	visible=strength>.012
	if visible:
		finish.set_shader_parameter("ground_anchor",field_anchor)
		finish.set_shader_parameter("slope",ground_slope)
		finish.set_shader_parameter("velocity_world",velocity)
		finish.set_shader_parameter("broom_inverse",broom.global_transform.affine_inverse())
		finish.set_shader_parameter("gain",strength)
