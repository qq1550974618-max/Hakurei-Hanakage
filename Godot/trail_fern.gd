extends RefCounted

# Local coordinates are metres. Each blade has a crest and two curved sides.
static func blade(st:SurfaceTool, a:Vector3, b:Vector3, c:Vector3, width:float, tint:float) -> void:
	var side:=(c-a).cross(Vector3.UP).normalized()*width
	var shoulder:=a.lerp(b,.68)
	var crown:=b.lerp(c,.32)
	var v:=[a,shoulder+side*.83,shoulder+Vector3.UP*width*.4,shoulder-side*.83,
		crown+side*.60,crown+Vector3.UP*width*.33,crown-side*.60,c]
	var uv:=[Vector2(.5,0),Vector2(.03,.36),Vector2(.5,.36),Vector2(.97,.36),
		Vector2(.05,.7),Vector2(.5,.7),Vector2(.95,.7),Vector2(.5,1.)]
	for tri in [[0,1,2],[0,2,3],[1,4,5],[1,5,2],[2,5,6],[2,6,3],[4,7,5],[5,7,6]]:
		var normal:Vector3=(v[tri[1]]-v[tri[0]]).cross(v[tri[2]]-v[tri[0]]).normalized()
		# Godot front faces wind clockwise. Keep the visible face and its normal above the leaf.
		if normal.y>=0.:tri.reverse()
		else:normal=-normal
		for id:int in tri:
			st.set_normal(normal);st.set_uv(uv[id]);st.set_color(Color(.5,tint,.45,1.));st.add_vertex(v[id])

static func branch(dir:Vector3, side:Vector3, length:float, height:float, turn:float, t:float) -> Vector3:
	return dir*(length*t)+side*(turn*length*t*t)+Vector3.UP*(.014+height*(1.90*t-1.40*t*t))

static func build(variant:int) -> ArrayMesh:
	var st:=SurfaceTool.new()
	var material:=ShaderMaterial.new()
	material.shader=preload("res://trail_fern.gdshader")
	st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material)
	var rng:=RandomNumberGenerator.new()
	rng.seed=43389+variant*173
	for frond in 8:
		var angle:=TAU*(frond+rng.randf_range(-.19,.19))/8.
		var dir:=Vector3(cos(angle),0.,sin(angle))
		var side:=dir.cross(Vector3.UP)
		var length:=rng.randf_range(.30,.55)
		var height:=rng.randf_range(.20,.46)
		var turn:=rng.randf_range(-.24,.24)
		var hue:=rng.randf_range(.43,.94)
		for joint in 9:
			var t:=joint/9.
			var centre:=branch(dir,side,length,height,turn,t)
			var next:=branch(dir,side,length,height,turn,(joint+1.)/9.)
			blade(st,centre,centre.lerp(next,.50),next,.0042*(1.-t*.6),hue)
			if joint==0:continue
			var reach:=length*(.065+.157*sin(PI*pow(t,.74)))*(1.-t*.43)
			for sign_value in [-1.,1.]:
				var root:=centre.lerp(next,.14 if sign_value>0 else .41)
				var fin:=root+side*float(sign_value)*reach+dir*(reach*(.28+t*.48))+Vector3.UP*(.004-.021*t)
				var mid:=root.lerp(fin,.53)+Vector3.UP*.009+dir*.004
				blade(st,root,mid,fin,reach*.175,hue)
	st.index()
	return st.commit()
