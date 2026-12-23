extends SkeletonModifier3D

var surface
var reimu:=false
var probes:Array=[]
var supporting:=[false,false]
var active_contact:=false

func _process_modification_with_delta(_dt:float) -> void:
	active_contact=false
	var game=surface.game
	var p:Vector3=game.reimu.position if reimu else game.body.position
	if not surface.near_landmark(p):return
	var rig:=get_skeleton()
	var driver=game.reimu.animation if reimu else game.air.physics_cloth
	if driver.joints.is_empty():return
	if not reimu and not driver.stairs.contact_enabled:return
	if probes.is_empty():
		for i in 2:
			var side:String=["L","R"][i]
			var foot_key:="Foot."+side;var toe_key:="Toe."+side
			if not reimu:foot_key=foot_key.to_lower();toe_key=toe_key.to_lower()
			var shoe:=preload("res://sole_contact.gd").new()
			shoe.setup(rig,driver.joints[foot_key],driver.joints[toe_key],reimu,i)
			probes.append(shoe)
	active_contact=true
	for i in 2:
		var shoe=probes[i]
		supporting[i]=driver.lifted!=i if reimu else driver.stairs.planted[i]
		var gap:float=shoe.measure(rig,surface.height,true)
		if not is_finite(gap):continue
		var correction:=.00145-gap
		if correction<0. and not supporting[i]:continue
		var pose:=rig.get_bone_global_pose(shoe.foot)
		pose.origin+=rig.global_basis.inverse()*Vector3.UP*clampf(correction,-.12,.16)
		if not reimu and absf(correction)>.012:
			driver.plant_falling_foot(rig,".l" if i==0 else ".r",pose)
		rig.set_bone_global_pose(shoe.foot,pose)
