extends Node3D
# Local ornament library, directly exported from three source scenes.
const VERGE=preload("res://komore.gd")
const CHISEL=preload("res://assets/omote/flow-stone.glb")
var streamers:Array=[]
var granite:Material
var stone_id:=-1
const FESTOON=preload("res://assets/omote/maku-akari.glb")
var pool:Array=[]
var last_light:=-1.
const WORKS=preload("res://assets/omote/courtyard-craft.glb")
const DRIFT=preload("res://assets/omote/hanabira.glb")
const HANG=preload("res://assets/omote/sakura-pendants.glb")
const RELIEF=preload("res://omote_surface.gdshader")
const SILK=preload("res://assets/omote/silk-normal.png")
const SILK_AO=preload("res://assets/omote/silk-ao.png")
const GOLD=preload("res://assets/hanakage/gold-normal.png")
const GOLD_AO=preload("res://assets/hanakage/gold-ao.png")
const BED=preload("res://assets/omote/hanabira-mask.png")
const BED_N=preload("res://assets/omote/hanabira-normal.png")
const BED_AO=preload("res://assets/omote/hanabira-ao.png")
const SWATCH={
	"Hachi":[11,.238,.224,.196,.007,.79],
	"Keta":[11,.208,.201,.183,.002,.82],
	"Washi":[12,.964,.936,.883,0.,.77],
	"Maku":[8,.046,.059,.137,.027,.671],
	"Ori":[9,.917,.762,.441,.277,.509],
	"Akari":[10,.94,.803,.576,.012,.641],
	"Kodai":[1,.169,.08,.034,.69,.46],
	"Koban":[1,.69,.356,.088,.72,.37],
	"Niiro":[1,.032,.109,.108,.44,.465],
	"Shu":[2,.56,.036,.018,.04,.63],
	"Usukin":[1,.92,.61,.205,.62,.33],
	"Sugi":[3,.442,.206,.081,.0,.71],
	"Ink":[6,.905,.692,.47,.00,.67],
	"Ruri":[2,.016,.192,.179,.026,.52],
	"Kozo":[0,.912,.781,.589,.0,.71],
	"Hinoki":[4,.735,.44,.165,.017,.46],
	"Lacquer":[1,.21,.032,.014,.229,.34],
	"Gofun":[0,.962,.872,.74,.0,.41],
	"Ai":[2,.025,.071,.136,.019,.54],
	"Basalt":[0,.143,.154,.135,.05,.74],
	"Akane":[2,.694,.146,.134,.018,.52],
	"Hanabira":[5,.96,.63,.774,0.,.639],
	"Shiraume":[5,.99,.843,.901,0.,.66],
	"Rose":[5,.812,.287,.427,0.,.633],
	"Pollen":[0,.96,.54,.093,.12,.421],
	"Sprig":[0,.096,.026,.014,.03,.737],
	"Leaf":[7,.212,.289,.054,.0,.61]
}
var game
var leader
var previous:=false
var craft:=Node3D.new()
var flowers:=Node3D.new()
var cache:Dictionary={}
var wishes:Array=[]
var racemes:Array=[]
var rafts:Array=[]
var chimes:Array=[]
var mute:=ShaderMaterial.new()
var hishaku:MeshInstance3D
var old_dipper:Material
var ladle_id:=-1
var head:=0.
var wind:=true
var witness:=-1
var court_count:=0
var old_ink:Texture2D
var is_hall:=false
var is_spring:=false
func add_library(source:PackedScene,data:Dictionary):
	var master:=source.instantiate()
	for n:MeshInstance3D in master.find_children("*","MeshInstance3D",true,false):
		data[str(n.name)]=[n.mesh,n.transform]
	master.free()

func surface(key:String,place:int)->ShaderMaterial:
	var id:=str(place)+key
	if cache.has(id):return cache[id]
	assert(SWATCH.has(key),key)
	var shade:Array=SWATCH[key]
	var mat:=ShaderMaterial.new()
	mat.shader=RELIEF
	mat.resource_name="花影拾遗 / "+key
	mat.set_shader_parameter("pigment",Vector3(shade[1],shade[2],shade[3]))
	mat.set_shader_parameter("rough",shade[5])
	mat.set_shader_parameter("solid",shade[4])
	mat.set_shader_parameter("family",shade[0])
	mat.set_shader_parameter("flower",place!=0)
	mat.set_shader_parameter("low",place==1)
	mat.set_shader_parameter("floating",place==2)
	mat.set_shader_parameter("sheltered",place==0)
	mat.set_shader_parameter("variant",float(key.length()%7)/6.)
	if shade[0] in [2,8,9,12]:
		mat.set_shader_parameter("relief_tex",SILK)
		mat.set_shader_parameter("shadow_tex",SILK_AO)
	elif shade[0]==1:
		mat.set_shader_parameter("relief_tex",GOLD)
		mat.set_shader_parameter("shadow_tex",GOLD_AO)
	elif shade[0]==6:
		mat.set_shader_parameter("paper_tex",old_ink)
	cache[id]=mat
	return mat

func attach_piece(data:Dictionary,label:String,parent:Node3D,place:=0,local:=false,shadows:=true)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.name=label
	var unit:Array=data[label]
	n.mesh=unit[0]
	if not local:n.transform=unit[1]
	n.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	if not shadows:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if place!=0 or label in ["MakuLeft","MakuRight","Tsuritoro","KaeruHooks","Suzune","Hana","Koi","SuzuneString","PavilionShoes"]:
		n.visibility_range_end=[53.,18.,15.,23.][place]
		n.visibility_range_end_margin=3.
		n.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for j in n.mesh.get_surface_count():
		var ref:String=n.mesh.surface_get_material(j).resource_name.trim_prefix("Omote_")
		n.set_surface_override_material(j,surface(ref,place))
	parent.add_child(n)
	return n

func shrine_plate(row:MeshInstance3D,data:Dictionary,signs:Node3D):
	var tag:=str(row.name).trim_prefix("Ema pendant ").replace("-","_")
	if not data.has("Wish_"+tag):return
	for j in row.mesh.get_surface_count():
		var take:=row.get_active_material(j)
		if take is BaseMaterial3D and take.resource_name.contains("Votive"):
			old_ink=take.albedo_texture
	if old_ink==null:
		var label:=row.get_active_material(2) as BaseMaterial3D
		if label:old_ink=label.albedo_texture
	var label:="Fortune" if tag=="1_3" else "Feast" if tag=="1_4" else "Prayer_"+tag
	var first:=signs.get_node(label) as Node3D
	first.owner=null
	for child in first.find_children("*","",true,false):child.owner=null
	signs.remove_child(first)
	first.transform=Transform3D.IDENTITY
	row.add_child(first)
	var code:int=(int(tag.get_slice("_",1))+int(tag.get_slice("_",0))*3)%7
	var key:String=["Red","Lake","Red","Red","Ink","Red","Lake"][code]
	var second:=attach_piece(data,"Cord_"+key,row,0,true)
	wishes.append([row,row.layers,first,second])

func setup_approach(data:Dictionary):
	var signs:=preload("res://assets/kaze/wishes.glb").instantiate() as Node3D
	for obj:MeshInstance3D in game.find_children("*","MeshInstance3D",true,false):
		if not obj.mesh:continue
		var id:=str(obj.name)
		if id.begins_with("Ema pendant "):
			shrine_plate(obj,data,signs)
		elif id.begins_with("Court sakura "):
			var variant_id:=obj.mesh.resource_name.right(1)
			if data.has("Sakura_"+variant_id):
				var tips:=attach_piece(data,"Sakura_"+variant_id,obj,3,true,false)
				racemes.append(tips)
				if data.has("Pistils_"+variant_id):
					var pistils:=attach_piece(data,"Pistils_"+variant_id,obj,3,true,false)
					pistils.visibility_range_end=7.4
					pistils.visibility_range_end_margin=1.75
					racemes.append(pistils)
				for j in obj.mesh.get_surface_count():
					var leaves:=obj.get_active_material(j) as ShaderMaterial
					if leaves and leaves.shader and leaves.shader.resource_path.ends_with("foliage.gdshader"):
						var local:=leaves.duplicate(false) as ShaderMaterial
						local.set_shader_parameter("omote_yoshino",true)
						obj.set_surface_override_material(j,local)
		elif id.begins_with("Haiden | shide "):
			var code:=id.trim_prefix("Haiden | shide ").left(1).to_int()-1
			if code>=0 and code<3:
				var strip:=attach_piece(data,"Washi_"+str(code),obj,0,true)
				streamers.append([obj,obj.layers,strip])
		elif id.begins_with("Temizuya | "):
			for j in obj.mesh.get_surface_count():
				var mx:=obj.mesh.surface_get_material(j)
				if mx and mx.resource_name=="B14_BasinGranite":
					granite=obj.get_surface_override_material(j);stone_id=j
				if mx and mx.resource_name=="B14_Hishaku":
					hishaku=obj;old_dipper=obj.get_surface_override_material(j);ladle_id=j
		if id.begins_with("Terrain | forest floor"):
			for j in obj.mesh.get_surface_count():
				var sand:=obj.get_active_material(j) as ShaderMaterial
				if not sand or not sand.shader or not sand.shader.resource_path.ends_with("court_ground.gdshader"):continue
				sand.set_shader_parameter("omote_patch",BED)
				sand.set_shader_parameter("omote_fold",BED_N)
				sand.set_shader_parameter("omote_contact",BED_AO)
				sand.set_shader_parameter("omote_precinct",true)
				VERGE.ground_parameters(sand)
				court_count+=1
	signs.free()

func illuminate(data:Dictionary):
	for label in ["MakuLeft","MakuRight","KaeruHooks"]:attach_piece(data,label,craft)
	for sign_x in [-1.,1.]:
		for small in [false,true]:
			var x:float=sign_x*1.245+8. if small else sign_x*5.94
			var q:float=.585 if small else 1.
			var fixture:=attach_piece(data,"Tsuritoro",craft,0,true)
			fixture.position=Vector3(x,2.25,-5.18) if small else Vector3(x,3.665,-13.744)
			fixture.scale=Vector3.ONE*q
			var warm:=OmniLight3D.new()
			warm.name="KozoGlow"
			warm.position=fixture.position+Vector3(0.,-.482*q,-.039*q)
			warm.omni_range=1.85 if small else 3.28
			warm.omni_attenuation=1.57
			warm.light_color=Color("#ffd398") if small else Color("#ffc185")
			warm.light_specular=.46
			warm.light_indirect_energy=0.
			warm.distance_fade_enabled=true
			warm.distance_fade_begin=31.
			warm.distance_fade_length=10.
			craft.add_child(warm);pool.append([warm,.53 if small else .79])
	# A gentle reflected patch lights the column and the shaded maple under the western eave.
	var return_light:=OmniLight3D.new()
	return_light.name="PondBounce"
	return_light.position=Vector3(-9.0,1.65,1.09)
	return_light.omni_range=2.59
	return_light.omni_attenuation=1.97
	return_light.light_color=Color("#adcbd2")
	return_light.light_specular=.52
	return_light.light_indirect_energy=0.
	return_light.distance_fade_enabled=true
	return_light.distance_fade_begin=21.
	return_light.distance_fade_length=8.
	craft.add_child(return_light);pool.append([return_light,-1.])
	glimmer()
func glimmer():
	var late:float=game.lighting.time_mix.w
	var clouds:float=maxf(game.lighting.precipitation.x,game.lighting.precipitation.y)
	var energy:=.124+.681*late+.14*clouds
	if absf(last_light-energy)<.001:return
	last_light=energy
	for item in pool:
		item[0].light_energy=energy*item[1] if item[1]>0. else lerpf(.095,.144,late)

func install(main,holder):
	game=main;leader=holder
	name="花影拾遗"
	craft.name="亭台金工";flowers.name="枝垂与落花"
	add_child(craft);add_child(flowers)
	flowers.add_child(VERGE.new())
	var data:Dictionary={}
	for source in [WORKS,DRIFT,HANG,FESTOON,CHISEL]:add_library(source,data)
	mute.shader=preload("res://omote_replace.gdshader")
	setup_approach(data)
	illuminate(data)
	attach_piece(data,"PavilionShoes",craft)
	if hishaku:attach_piece(data,"Hishaku",craft)
	if stone_id>=0 and granite:
		var carved:=attach_piece(data,"Hachi",craft)
		var cut:=granite.duplicate(false) as ShaderMaterial
		cut.set_shader_parameter("has_cavity",true)
		carved.set_surface_override_material(0,cut)
		var feet:=attach_piece(data,"KeptBasin",craft)
		feet.set_surface_override_material(0,granite)
	for j in range(2):
		var cap:=attach_piece(data,"Suzune",craft,0,true)
		cap.position=Vector3(-10.095 if j==0 else -7.905,2.346,1.746)
		var line:=attach_piece(data,"SuzuneString",cap,0,true)
		line.position=Vector3(0.,-.173,0.)
		var tag:=attach_piece(data,"Koi" if j==0 else "Hana",line,0,true)
		chimes.append([cap,line,tag])
	for key:String in data:
		if key.begins_with("PetalDrift_"):attach_piece(data,key,flowers,1,false,true)
		elif key.begins_with("Raft_"):
			var petal:=attach_piece(data,key,flowers,2,false,false)
			rafts.append([petal,petal.position,float(int(key.trim_prefix("Raft_")))])
	print("OMOTE_READY plates=",wishes.size()," ink=",old_ink!=null," chimes=",chimes.size()," ladles=",ladle_id," crown_layers=",racemes.size()," rafts=",rafts.size()," floor=",court_count," paper=",streamers.size()," stone=",stone_id)
	if old_ink==null or wishes.size()!=15 or ladle_id<0 or racemes.size()!=18 or court_count==0 or granite==null or streamers.size()!=3:push_error("OMOTE_BINDING_MISMATCH")
func apply_art():
	is_hall=leader.enabled("hall") and not previous
	is_spring=leader.enabled("plants") and not previous
	wind=leader.enabled("glisten") and not previous
	craft.visible=is_hall
	flowers.visible=is_spring
	for row in wishes:
		row[0].layers=0
		row[2].visible=true;row[3].visible=true
	for n in racemes:n.visible=is_spring
	for row in streamers:
		row[0].layers=0 if is_hall else row[1]
		row[2].visible=is_hall
	if hishaku and stone_id>=0 and granite:hishaku.set_surface_override_material(stone_id,mute if is_hall else granite)
	if hishaku:hishaku.set_surface_override_material(ladle_id,mute if is_hall else old_dipper)
	RenderingServer.global_shader_parameter_set("omote_art",Vector4(float(is_hall),float(is_spring),float(wind),float(not previous and leader.enabled("light"))))
	animate_at(head)

func _process(delta:float):
	if is_hall:glimmer()
	if not wind or not (is_spring or is_hall):return
	var cam:=get_viewport().get_camera_3d()
	if cam==null or cam.global_position.distance_squared_to(Vector3(-9.,1.,.82))>940.:return
	head+=minf(delta,.12)
	animate_at(head)

func animate_at(t:float):
	var lift:float=(1.+.48*game.lighting.precipitation.x) if wind else 0.
	if is_hall:
		for j in chimes.size():
			var r:Array=chimes[j]
			var h:=t*1.4+float(j)*3.87
			var phase:=1.5*h+.48*sin(.81*h)
			var gust:=lift*(.54+.34*sin(.62*h)+.12*sin(1.1*h))
			r[0].rotation=Vector3(-cos(phase)*.044,0.,sin(phase)*.108)*gust
			r[1].rotation=Vector3(-cos(phase-.31)*.076,0.,sin(phase-.3)*.21)*gust
			r[2].rotation=Vector3(-cos(phase-.37)*.081,(-.19 if j==1 else .22)+sin(h*.44)*.41*lift,sin(phase-.54)*.10*gust)
	if is_spring:
		for row in rafts:
			var h:float=row[2]*2.367
			var a:float=t*(.35+.035*sin(h))+h
			var q:Vector3=row[1]
			var span:=Vector2(q.x+9.80,q.z-.776)
			var ring:=exp(-3.2*span.length())*sin(46.*span.length()-7.8*t)
			row[0].position=q+Vector3(.024*sin(a),ring*.0022+.00017,.014*cos(1.42*a))*lift
			row[0].rotation=Vector3(.032*ring,sin(.76*a)*.49,.02*ring)*lift

func close_study():
	witness=(witness+1)%8
	if game.free_view.current:game.toggle_free_camera()
	game.start_at(-12.)
	game.set_first_person(false)
	game.toggle_free_camera()
	var frame:Array=[
		[Vector3(7.59,1.63,-4.22),Vector3(7.98,1.46,-5.44),46.],
		[Vector3(-9.36,2.02,2.87),Vector3(-10.088,2.095,1.74),38.],
		[Vector3(-8.37,1.28,1.68),Vector3(-8.87,.701,.87),50.],
		[Vector3(2.52,.527,2.38),Vector3(3.05,-.04,1.21),47.],
		[Vector3(3.393,2.77,1.16),Vector3(4.047,3.064,.666),37.],
		[Vector3(9.29,1.63,-2.49),Vector3(7.92,1.48,-5.4),57.],
		[Vector3(-8.97,.89,2.96),Vector3(-9.,.51,1.14),52.],
		[Vector3(4.74,2.36,-10.52),Vector3(4.36,3.03,-14.06),41.]
	][witness]
	game.free_view.fov=frame[2]
	game.free_view.look_at_from_position(frame[0],frame[1],Vector3.UP)
	game.free_view.reset_physics_interpolation()
	game.fx.previous_forward=-game.free_view.global_basis.z
	leader.show_help()
