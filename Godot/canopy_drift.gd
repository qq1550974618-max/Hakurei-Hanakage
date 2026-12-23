extends RefCounted

const RESERVE:=322
var dry_credit:=0.
var last_cherry:=-1
var bamboo_distance:=100.
var previous:=Vector3.INF
var cherry_count:=0
var bamboo_count:=0
var dry_count:=0
var cherry_bursts:=0
var bamboo_bursts:=0
var was_bamboo:=false

func scatter(magic,kind:int,number:int,pos:Vector3,velocity:Vector3,height:float) -> int:
	var births:=mini(number,RESERVE-int(magic.petals.canopy_count))
	if births<=0:return 0
	var axis:=velocity.normalized()
	var side:=axis.cross(Vector3.UP).normalized()
	if side.length_squared()<.1:side=Vector3.RIGHT
	var up:=side.cross(axis).normalized()
	var rng:RandomNumberGenerator=magic.rng
	for i in births:
		var hand:=1. if i%2 else -1.
		var petal:=kind==1 or (kind==0 and rng.randf()<.43)
		var bamboo:=kind==2
		var colour:=Color("#f3bdc9").lerp(Color("#fff0df"),rng.randf()) if petal else Color("#7d5431").lerp(Color("#cfaa69"),rng.randf())
		if bamboo:colour=Color("#427b42").lerp(Color("#bed261"),pow(rng.randf(),1.7))
		var low:float=rng.randf_range(.27,1.76) if kind>0 else -.74*clampf(height,.13,2.1)
		var r:float=rng.randf_range(.67,2.15) if kind else rng.randf_range(.40,1.14)
		var lag:=rng.randf_range(-.33,.67)
		var place:=pos+side*hand*r+up*low-axis*lag
		var lift:=rng.randf_range(.08,.18) if bamboo else rng.randf_range(.30,.48)
		var size:=rng.randf_range(.058,.078) if bamboo else rng.randf_range(.062,.084)
		var v:=velocity*rng.randf_range(.24,.46) if bamboo else velocity*rng.randf_range(.78,.98)
		v+=side*hand*rng.randf_range(.58,2.3)+Vector3.UP*rng.randf_range(.68,2.2)
		magic.petals.emit(place,v,colour.srgb_to_linear(),size,.22 if bamboo else (.77 if petal else .44),lift,lift+rng.randf_range(1.2,2.0),rng.randf()*TAU,kind+1)
	return births

func advance(dt:float,magic,pos:Vector3,velocity:Vector3,clearance:float,garden,over_water:bool,game) -> void:
	var speed:=velocity.length()
	var dry:bool=game.lighting.wetness<.25 and game.lighting.coating<.25
	var roof:bool=absf(pos.x)<53. and absf(pos.z)<83. and game.weather_fx.roof_height(pos)>pos.y-clearance+.27
	var snow:bool=game.air.mounted and not over_water and not roof and clearance<3.4 and speed>=5.5 and game.lighting.coating>.25
	var court:=pos.z>=-15. and pos.z<=43. and absf(pos.x)<(17. if pos.z<20. else 6.8)
	var leaves:bool=game.air.mounted and dry and not roof and not over_water and court and clearance<3. and speed>=6.
	magic.powder.update(pos,velocity,clearance,snow,leaves)
	if leaves:
		dry_credit+=dt*(11.+19.*smoothstep(6.,27.,speed))
		if dry_credit>=1.:
			dry_count+=scatter(magic,0,int(dry_credit),pos,velocity,clearance);dry_credit=fmod(dry_credit,1.)
	else:dry_credit=0.
	var near:=-1
	var best:=5.8*5.8
	if game.air.mounted and speed>=8.:
		for i in garden.blast_centers.size():
			var d:=pos.distance_squared_to(garden.blast_centers[i])
			if d<best:near=i;best=d
	if near>=0 and near!=last_cherry:
		var actual:=scatter(magic,1,roundi(lerpf(66.,128.,smoothstep(8.,31.,speed))),pos,velocity,clearance)
		if actual>0:cherry_count=actual;cherry_bursts+=1
	last_cherry=near
	var bamboo:bool=game.air.mounted and speed>=9. and pos.z>=41.5 and pos.z<=76.3 and clearance>=.8 and clearance<=13. and absf(pos.x-game.road_x(-pos.z))<12.
	if previous.is_finite():bamboo_distance+=minf(previous.distance_to(pos),8.)
	if bamboo and (not was_bamboo or bamboo_distance>20.):
		var actual:=scatter(magic,2,roundi(lerpf(14.,26.,smoothstep(9.,31.,speed))),pos,velocity,clearance)
		if actual>0:bamboo_count=actual;bamboo_bursts+=1
		bamboo_distance=0.
	was_bamboo=bamboo;previous=pos
