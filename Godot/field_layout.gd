extends RefCounted
# This job only partitions pre-existing placement buffers. No Node, Mesh,
# resource, shared counters or rendering objects are accessed on the worker.
const BASIN:=Vector2(9.96,-37.86)
var sectors:Array=[]
var clipped:Dictionary={}
var source:Dictionary={}
var task:=-1

func begin():
	task=WorkerThreadPool.add_task(read_layout,false,"Flower field placements")

func finish():
	if task!=-1:
		WorkerThreadPool.wait_for_task_completion(task)
		task=-1

func read_layout():
	source=JSON.parse_string(FileAccess.get_file_as_string("res://assets/highlands.json"))
	build(source.chunks)

static func distance_to_path(x:float,z:float)->float:
	var n:=-z
	if n<72. or n>264.:return INF
	return absf(x-(-7.5+5.2*sin((n-69.)*.074)+2.6*sin((n-76.)*.157)+.122*(n-76.)))

static func sun_area(x:float,z:float)->int:
	var a:=x+158.
	var b:=-z-230.
	if absf(a)>32.0 or absf(b)>13.34:return 0
	var u:=(a+.31*b+.86*sin(b*.52))/25.8
	var v:=(b+.76*sin(a*.36))/12.55
	var delta:=absf(b-1.67*sin(a*.163))
	if absf(a)<29.3 and delta<1.43:return 1
	if u*u+v*v>1.:return 0
	if Vector2(a,b-3.75).length()<2.12 or (absf(a)<1.25 and b>0. and b<4.3):return 1
	return 2

static func in_sun_patch(x:float,z:float)->bool:
	return sun_area(x,z)==2

func exclude(x:float,z:float,tag:String)->bool:
	var area:=sun_area(x,z)
	# The little blade clusters fan out from the root. Reserve their full
	# reach on the garden lane and the two chair approaches, not just the root.
	if tag=="tufts" and absf(x+158.)<30.3:
		var a:=x+158.
		var b:=-z-230.
		if absf(b-1.67*sin(a*.163))<2.80 or Vector2(a,b-clampf(b,0.,3.75)).length()<3.05:
			clipped["garden_verge"]=int(clipped.get("garden_verge",0))+1
			return true
	if area>0 and (area==1 or tag!="tufts"):
		clipped["sun_plot"]=int(clipped.get("sun_plot",0))+1
		return true
	var basin:=Vector2(x,z).distance_squared_to(BASIN)<.78*.78
	if !basin and distance_to_path(x,z)>=1.38:return false
	var reason:="basin" if basin else tag
	clipped[reason]=int(clipped.get(reason,0))+1
	return true

func build(chunks:Array):
	var stream:=FileAccess.open("res://assets/flower-batches.bin",FileAccess.READ)
	for chunk:Array in chunks:
		var count:=int(chunk[2]);var buffer:=stream.get_buffer(count*64).to_float32_array()
		for i in count:
			var index:=i*16
			var phase:=fposmod(buffer[index+3]*.672+buffer[index+11]*1.731,TAU)
			var height:float=(1.+.35*sin(phase))*(1.+.092*sin((buffer[index+3]+chunk[0])*.48+(buffer[index+11]+chunk[1])*.36))
			var tilt:=.17*cos(phase*2.37)
			buffer[index+1]=buffer[index+1]*height+tilt*buffer[index+5]
			buffer[index+9]=buffer[index+9]*height+sin(phase*3.45)*.16*buffer[index+5]
			buffer[index+5]*=height
		# Each plant owns exactly one ID. Sparse backbone and infill overlap in distance, never in identity.
		var groups:Array[PackedFloat32Array]=[PackedFloat32Array(),PackedFloat32Array()]
		for i in count:
			if exclude(buffer[i*16+3]+chunk[0],buffer[i*16+11]+chunk[1],"field"):continue
			var group:=0 if i%3==0 else 1
			buffer[i*16+15]=float(group)
			groups[group].append_array(buffer.slice(i*16,i*16+16))
		var fine:=PackedFloat32Array()
		for i in range(0,count,2):
			if not exclude(buffer[i*16+3]+chunk[0],buffer[i*16+11]+chunk[1],"tufts"):fine.append_array(buffer.slice(i*16,i*16+16))
		var gold:=PackedFloat32Array()
		for i in count:
			var b:=i*16
			var x:float=buffer[b+3]+chunk[0]
			var n:float=-buffer[b+11]-chunk[1]
			# Species selection already conditions field_draw; sample the awns independently.
			var ear_seed:=fposmod(sin(x*127.1+n*311.7)*43758.5453123,1.)
			if buffer[b+12]>.5 and ear_seed<.070:
				if exclude(x,-n,"awn"):continue
				gold.append_array(buffer.slice(b,b+16))
		var picked:=PackedFloat32Array()
		for i in count:
			if buffer[i*16+12]>.5 and distance_to_path(buffer[i*16+3]+chunk[0],buffer[i*16+11]+chunk[1])>=1.38 and sun_area(buffer[i*16+3]+chunk[0],buffer[i*16+11]+chunk[1])==0:picked.append_array(buffer.slice(i*16,i*16+16))
		sectors.append([groups,fine,gold,picked])
	stream.close()
