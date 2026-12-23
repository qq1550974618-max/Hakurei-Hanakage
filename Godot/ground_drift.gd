extends Node3D

const MAX_STONES:=24
var puffs:=GPUParticles3D.new()
var pebbles:=MultiMesh.new()
var grains:Array[Dictionary]=[]
var emit_time:=0.
var dust_frames:=0
var bounces:=0
var actor
var rng:=RandomNumberGenerator.new()

func install(body) -> void:
	actor=body;rng.seed=14732
	var cobbles:=preload("res://assets/v21e3/creek-cobbles-hq.glb").instantiate()
	var rock:Mesh=(cobbles.find_child("Rill2",true,false) as MeshInstance3D).mesh.duplicate()
	cobbles.free()
	var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.roughness=.91
	rock.surface_set_material(0,mat);pebbles.transform_format=MultiMesh.TRANSFORM_3D;pebbles.use_colors=true
	pebbles.mesh=rock;pebbles.instance_count=MAX_STONES;pebbles.visible_instance_count=0
	var batch:=MultiMeshInstance3D.new();batch.multimesh=pebbles;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(batch)
	var particle:=ParticleProcessMaterial.new();particle.direction=Vector3.UP;particle.spread=57.;particle.gravity=Vector3(0,-.49,0)
	particle.initial_velocity_min=.6;particle.initial_velocity_max=2.15;particle.scale_min=.30;particle.scale_max=1.0
	particle.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX;particle.emission_box_extents=Vector3(.56,.03,.40)
	var gradient:=Gradient.new();gradient.offsets=PackedFloat32Array([0.,.18,1.]);gradient.colors=PackedColorArray([Color(.55,.44,.30,0),Color(.66,.56,.40,.32),Color(.56,.51,.41,0)])
	var ramp:=GradientTexture1D.new();ramp.gradient=gradient;particle.color_ramp=ramp
	var fade:=Gradient.new();fade.set_color(0,Color.WHITE);fade.set_color(1,Color(1,1,1,0))
	var halo:=GradientTexture2D.new();halo.gradient=fade;halo.fill=GradientTexture2D.FILL_RADIAL;halo.fill_from=Vector2(.5,.5);halo.fill_to=Vector2(1.,.5)
	var soft:=StandardMaterial3D.new();soft.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;soft.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;soft.vertex_color_use_as_albedo=true;soft.albedo_texture=halo
	var bill:=QuadMesh.new();bill.size=Vector2(.47,.33);bill.material=soft
	puffs.draw_pass_1=bill;puffs.process_material=particle;puffs.amount=58;puffs.lifetime=.74;puffs.emitting=false;puffs.local_coords=false
	puffs.visibility_aabb=AABB(Vector3(-16,-4,-16),Vector3(32,13,32));add_child(puffs)

func update_contact(dt:float,at:Vector3,velocity:Vector3,source:int,force:float,room:float) -> void:
	var game=actor.get_parent()
	var active:=source>=0 and force>.31 and room<5.3 and velocity.length_squared()>36.
	puffs.emitting=active
	if active:
		var floor_y:float=game.air.floor_at(at,.45)
		if not is_finite(floor_y) or at.y-floor_y>5.5:puffs.emitting=false
		else:
			var foot:=Vector3(at.x,floor_y+.075,at.z)-velocity.normalized()*.73
			puffs.global_position=foot;puffs.amount_ratio=force*(.24 if source==0 else .88)*(1.-game.lighting.wetness*.94)
			dust_frames+=1;emit_time+=dt*force
			if source==2 and emit_time>.048 and grains.size()<MAX_STONES:
				emit_time=0.
				var flank:=velocity.cross(Vector3.UP).normalized()*rng.randf_range(-1.9,1.9)
				grains.append({"p":foot+flank*.29,"v":flank-velocity*.07+Vector3.UP*rng.randf_range(1.1,2.7),"age":0.,"scale":rng.randf_range(.023,.074),"hit":false})
	else:emit_time=0.
	for i in range(grains.size()-1,-1,-1):
		var k:=grains[i];k.age+=dt
		if k.age>.95:grains.remove_at(i);continue
		k.v+=Vector3.DOWN*9.8*dt
		var next:Vector3=k.p+k.v*dt
		if k.v.y<0.:
			var floor_y:float=game.air.floor_at(next+Vector3.UP*.19,.38)
			if is_finite(floor_y) and next.y<floor_y+.016:
				next.y=floor_y+.016
				if not k.hit:bounces+=1;k.hit=true
				k.v=Vector3(k.v.x*.55,-k.v.y*.31,k.v.z*.55)
		k.p=next
	var box:=AABB(at,Vector3.ZERO)
	for i in grains.size():
		var k:=grains[i];var radius:float=k.scale*(1.-smoothstep(.69,.95,k.age))
		pebbles.set_instance_transform(i,Transform3D(Basis(Vector3.RIGHT,k.age*8.).scaled_local(Vector3(radius*.9,radius*.58,radius*.73)),k.p))
		pebbles.set_instance_color(i,Color(.31,.27,.22));box=box.expand(k.p)
	pebbles.custom_aabb=box.grow(.25);pebbles.visible_instance_count=grains.size()

