extends Node3D

var pockets:Array[FogVolume]=[]
var bounce:VoxelGI
const RIDGE_SLICES:=512
const RIDGE_ROWS:=20

var enhanced:=false
var skylight:SpotLight3D
var stair_moon:Array[OmniLight3D]=[]
func set_quality(enabled:bool) -> void:
	enhanced=enabled
	if bounce:bounce.visible=true

func ridge_point(a:float,row:int,band:int) -> Vector3:
	var u:=float(row)/(RIDGE_ROWS-1)
	var b:=float(band)
	var turn:=a+.24*sin(3.*a+b*1.51)+.071*sin(8.*a-b)
	var envelope:=.53+.24*sin(5.*turn+b*2.3)+.13*cos(9.*turn-b)+.07*sin(19.*turn+b)+.035*cos(39.*a-b)
	var summit:=23.+b*13.+envelope*(45.+b*6.)
	var crest:=.74+.064*sin(6.*a+b)
	var rise:=smoothstep(0.,crest,u)*(1.-smoothstep(crest,1.,u)*.68)
	var folds:=sin(19.*turn+b+u*2.)+.39*sin(39.*a-u*3.4+b)
	var radius:=328.+115.*b+u*(82.+b*3.)+22.*sin(4.*turn+b)+7.4*folds
	var spine:=sin(13.*turn-5.*u+b)+.46*sin(27.*turn+6.*u+b)
	var gullies:=pow(absf(spine)*.68,.75)-.43
	var tooth:=sin(41.*turn+b+.63*sin(17.*turn))+.39*sin(77.*a-b*1.7)
	var height:=lerpf(-38.,summit,rise)+(folds*7.8+17.*gullies)*sin(PI*u)+(.09*summit*sin(17.*turn+b)+2.8*tooth)*rise
	return Vector3(cos(a)*radius,height,sin(a)*radius-61.)

func build() -> void:
	name="林间逆光与远山"
	var ridges:=MeshInstance3D.new()
	ridges.name="山岚 · 三重山脊"
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in 3:
		for i in RIDGE_SLICES:
			var a:=TAU*i/RIDGE_SLICES
			for row in RIDGE_ROWS:
				var p:=ridge_point(a,row,band)
				var across:=ridge_point(a+.006,row,band)-ridge_point(a-.006,row,band)
				var climb:=ridge_point(a,mini(row+1,RIDGE_ROWS-1),band)-ridge_point(a,maxi(0,row-1),band)
				var normal:=across.cross(climb).normalized()
				if normal.y<0.:normal=-normal
				st.set_normal(normal)
				st.set_uv(Vector2(band,float(row)/(RIDGE_ROWS-1)))
				st.add_vertex(p)
		for i in RIDGE_SLICES:
			for row in RIDGE_ROWS-1:
				var j:=(band*RIDGE_SLICES+i)*RIDGE_ROWS+row
				var k:=(band*RIDGE_SLICES+(i+1)%RIDGE_SLICES)*RIDGE_ROWS+row
				for idx in [j,k,k+1,j,k+1,j+1]:st.add_index(idx)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://distant_ridges.gdshader")
	mat.set_shader_parameter("wooded_relief",preload("res://assets/ridge-erosion.png"))
	ridges.mesh=st.commit();ridges.material_override=mat
	ridges.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ridges)
	for entry in [[Vector3(-.5,5.8,5.),Vector3(29.,13.,35.)],[Vector3(4.,5.,-30.),Vector3(23.,12.,32.)],[Vector3(-7.,12.,-61.),Vector3(35.,18.,27.)],[Vector3(-35.,8.,-110.),Vector3(42.,12.,34.)],[Vector3(.0,2.2,23.),Vector3(24.,12.,26.)]]:
		var fog:=FogVolume.new()
		fog.shape=RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		fog.size=entry[1];fog.position=entry[0]
		var veil:=ShaderMaterial.new()
		veil.shader=preload("res://grove_shafts.gdshader")
		fog.visible=false;fog.material=veil;add_child(fog);pockets.append(fog)
	# Sunlight scattered through the open south-west canopy. It is local
	# to the flight of steps and occluded by the same branches as the sun.
	skylight=SpotLight3D.new()
	skylight.name="鸟居 · 林冠散射补光"
	skylight.visible=false
	skylight.shadow_enabled=true
	skylight.light_color=Color("#ffeed4")
	skylight.light_indirect_energy=0.
	skylight.light_volumetric_fog_energy=.045
	skylight.light_specular=.12
	skylight.spot_attenuation=.015
	skylight.spot_angle_attenuation=2.6
	skylight.shadow_bias=.025
	skylight.shadow_normal_bias=.98
	skylight.shadow_blur=1.2
	add_child(skylight)
	set_opening(Vector3(-12.76,21.,40.06))
	if ResourceLoader.exists("res://assets/courtyard-irradiance.res"):
		bounce=VoxelGI.new()
		bounce.position=Vector3(0.,6.,-4.)
		bounce.size=Vector3(42.,16.,52.)
		bounce.data=preload("res://assets/courtyard-irradiance.res")
		add_child(bounce)
		bounce.data.interior=false
	# Diffuse skylight under the two dark canopy spans. The wet steps use no specular fill.
	for point in [Vector3(-2.,3.8,19.8),Vector3(2.,-.4,32.6)]:
		var moon:=OmniLight3D.new()
		moon.name="StepsMoonBounce"
		moon.position=point
		moon.light_color=Color("#b4cbea")
		moon.light_specular=0.
		moon.light_indirect_energy=0.
		moon.light_volumetric_fog_energy=0.
		moon.omni_range=15.5
		moon.omni_attenuation=.74
		moon.visible=false
		stair_moon.append(moon)
		add_child(moon)

func set_moon(night:float) -> void:
	for moon in stair_moon:
		moon.light_energy=.68*night
		moon.visible=night>.005

func set_opening(src:Vector3)->void:
	skylight.look_at_from_position(src,Vector3(0.,-1.5,24.5),Vector3.UP)
	var reach:=src.distance_to(Vector3(0.,-1.,24.5))
	skylight.spot_range=reach*1.92
	skylight.spot_angle=rad_to_deg(atan(17.5/reach))

func set_oblique_sky(oblique:bool,noon:float,clear_sun:float) -> void:
	var energy:=4.65*noon*clear_sun if oblique else 0.
	if not is_equal_approx(skylight.light_energy,energy):skylight.light_energy=energy
	skylight.visible=oblique and energy>.002

func weather(day:float,night:float,dawn:float,noon:float,clear_sun:float) -> void:
	for i in pockets.size():
		var w:=clear_sun*(.16+.64*dawn) if i<3 else clear_sun*(.12+.24*dawn)
		if i==4:w=clear_sun*(.86*noon+.28*dawn)
		# Option A: Standard stays clean; Cinema [F9] strongly amplifies golden Tyndall shafts.
		w*=(2.18 if enhanced else .48)
		pockets[i].visible=w>.0001
		pockets[i].material.set_shader_parameter("daylight",w)
		pockets[i].material.set_shader_parameter("morning",maxf(dawn,0.42 if enhanced else 0.0))
		if i<2:pockets[i].material.set_shader_parameter("open_court",day)
	if bounce and bounce.data:
		var energy:=lerpf(.42,1.22 if enhanced else .68,day)*(1.-.26*night)
		if absf(bounce.data.energy-energy)>.005:bounce.data.energy=energy
