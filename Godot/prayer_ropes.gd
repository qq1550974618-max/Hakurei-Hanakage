extends Node3D

const STANDARD=preload("res://assets/shrine-bell.wav")
const THIRD=preload("res://assets/kaze/third.wav")
# Pivot at the upper hook. Both imported meshes share this rest space.
const PIN:=Vector3(1.18,3.80,-12.70)
const SOUND_AT:=Vector3(1.18,3.28,-12.70)
const SPAN:=1.87
const BELL_LENGTH:=2.42
const BELL_UNIT:=3.5
const BELL_REACH:=36.
var bell:=AudioStreamPlayer3D.new()
var chime:=AudioStreamPlayer3D.new()
var bell_mesh:MeshInstance3D
var bell_parts:Array[MeshInstance3D]=[]
var rest_frames:Array[Transform3D]=[]
var cord_meshes:Array[MeshInstance3D]=[]
var paper:Array[Node3D]=[]
var paper_pins:=PackedVector3Array()
var displacement:=[Vector3.ZERO,Vector3.ZERO]
var velocity:=[Vector3.ZERO,Vector3.ZERO]
var touching:=[false,false]
var strikes:=0
var cooldown:=0.
var awake:=false
var game

func install(owner) -> void:
	game=owner
	for ob:MeshInstance3D in game.land.find_children("*","MeshInstance3D",true,false):
		var tag:=String(ob.name).to_lower()
		if "hand braided shimenawa" in tag:
			bell_mesh=ob
			attach_bell_part(ob)
		elif "laid shimenawa" in tag or "bound rice tassels" in tag or "haidencapitalandcoffer" in tag:cord_meshes.append(ob)
		elif "folded white washi" in tag:
			paper.append(ob);paper_pins.append(ob.position)
	add_child(bell);bell.position=SOUND_AT;bell.stream=STANDARD
	bell.unit_size=BELL_UNIT;bell.max_distance=BELL_REACH;bell.volume_db=-7.
	add_child(chime);chime.position=SOUND_AT;chime.stream=THIRD
	chime.unit_size=bell.unit_size;chime.max_distance=bell.max_distance;chime.volume_db=-8.2

func current_hit(index:int,spheres:Array[Vector4]) -> Vector3:
	var offset:Vector3=displacement[index]
	var correction:=Vector3.ZERO
	for sphere in spheres:
		var center:=Vector3(sphere.x,sphere.y,sphere.z)
		var site:=Vector3.ZERO
		var w:=0.
		var radius:=sphere.w
		if index==1:
			var end:=PIN+Vector3.DOWN*BELL_LENGTH+offset
			site=Geometry3D.get_closest_point_to_segment(center,PIN,end)
			w=clampf((PIN.y-site.y)/BELL_LENGTH,.04,1.)
			radius+=.056
		else:
			var x:=clampf(center.x,-SPAN,SPAN)
			w=maxf(.035,1.-pow(x/SPAN,2.))
			site=Vector3(x,3.45-.37*w,-11.015)+offset*w
			radius+=.09
			# The lower tips can be reached without touching the high horizontal rope.
			for pin in paper_pins:
				if absf(pin.x-center.x)<.19 and center.y<site.y:
					var anchor:=pin+offset*(1.-pow(pin.x/SPAN,2.))
					var sheet:=Geometry3D.get_closest_point_to_segment(center,anchor,anchor+Vector3.DOWN*.55)
					if sheet.distance_squared_to(center)<site.distance_squared_to(center):site=sheet
		var d:=site-center
		if index==1:d.y=0.
		else:d.x=0.
		var depth:=radius-d.length()
		if depth>0.:
			var n:=d.normalized() if d.length_squared()>.00001 else Vector3.BACK
			correction+=n*(depth/maxf(.28,w))
	return correction.limit_length(.65)

# Share the gentler mid-distance rolloff across both recordings.
# Preserve the near reference and let Godot handle direction and the final fade.
func sync_bell_distance() -> void:
	var camera:=get_viewport().get_camera_3d()
	if not camera:return
	var meters:=bell.global_position.distance_to(camera.global_position)
	var radius:=BELL_UNIT*lerpf(1.,1.5,smoothstep(3.5,14.,meters))
	bell.unit_size=radius
	chime.unit_size=radius

func _physics_process(dt:float) -> void:
	if not game or not bell_mesh:return
	cooldown=maxf(0.,cooldown-dt)
	if bell.playing or chime.playing:sync_bell_distance()
	var near:bool=absf(game.body.position.x)<4.8 and absf(game.body.position.z+11.8)<4.
	if not near and not awake:return
	var spheres:Array[Vector4]=[]
	if near:
		for h:float in [.53,.96,1.40]:
			var p:Vector3=game.body.position+Vector3.UP*h
			spheres.append(Vector4(p.x,p.y,p.z,.24 if h<1.3 else .205))
		if game.air.mounted:
			for dist:float in [-1.12,-.54,.35,.99]:
				var p:Vector3=game.air.broom.to_global(Vector3(0.,.60,dist))
				spheres.append(Vector4(p.x,p.y,p.z,.15))
	awake=false
	for i in 2:
		var v:Vector3=velocity[i]
		var x:Vector3=displacement[i]
		v+=(-x*(82. if i==0 else 30.)-v*(9.8 if i==0 else 4.8))*dt
		x+=v*dt
		displacement[i]=x
		var push:=current_hit(i,spheres)
		if push.length_squared()>.000001:
			x+=push
			v+=push.limit_length(.15)*5.
			if i==1 and not touching[i] and cooldown<=0.:
				strikes+=1
				sync_bell_distance()
				if strikes%3==0:
					bell.stop()
					chime.play()
				else:bell.play()
				cooldown=1.2
			touching[i]=true
		elif v.length_squared()<.012 or not near:touching[i]=false
		x=x.limit_length(.86 if i==1 else .66)
		if i==1:x.y=BELL_LENGTH-sqrt(maxf(.001,BELL_LENGTH*BELL_LENGTH-Vector2(x.x,x.z).length_squared()))
		if x.length_squared()+v.length_squared()<.000001:x=Vector3.ZERO;v=Vector3.ZERO
		awake=awake or x!=Vector3.ZERO or v!=Vector3.ZERO
		displacement[i]=x;velocity[i]=v
		if i==1:swing_bell(x)
		else:
			for ob in cord_meshes:deform(ob,x)
			for j in paper.size():paper[j].position=paper_pins[j]+x*maxf(0.,1.-pow(paper_pins[j].x/SPAN,2.))

func attach_bell_part(ob:MeshInstance3D) -> void:
	bell_parts.append(ob)
	rest_frames.append(global_transform.affine_inverse()*ob.global_transform)

# The fittings straddle the cup, grip and lower wrap. A common rigid
# transform keeps all three on the braid without shearing the bronze.
func swing_bell(offset:Vector3) -> void:
	var down:Vector3=(Vector3.DOWN*BELL_LENGTH+offset).normalized()
	var turn:=Basis(Quaternion(Vector3.DOWN,down))
	var swing:=Transform3D(turn,PIN-turn*PIN)
	var pivot:=global_transform*swing
	for j in bell_parts.size():
		bell_parts[j].global_transform=pivot*rest_frames[j]
	bell.position=swing*SOUND_AT
	chime.position=bell.position

func deform(ob:MeshInstance3D,v:Vector3) -> void:
	ob.set_blend_shape_value(0,v.x);ob.set_blend_shape_value(1,v.y);ob.set_blend_shape_value(2,v.z)

