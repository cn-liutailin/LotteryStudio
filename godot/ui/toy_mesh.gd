@tool
extends RefCounted
## Rounded solids generated from profiles. Shared meshes keep both preview and stage light.
static var cache := {}
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var indices := PackedInt32Array()

func _point(p: Vector3,n: Vector3):
	vertices.append(p)
	normals.append(n)

func _tri(a:int,b:int,c:int):
	# Godot front faces wind clockwise.
	var cross := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
	if cross.length_squared()<0.0000000000001:
		return
	indices.append(a)
	if cross.dot(normals[a]+normals[b]+normals[c])<0.0:
		indices.append(b)
		indices.append(c)
	else:
		indices.append(c)
		indices.append(b)

func _stitch(start:int, count:int):
	for i in count:
		var a := start+i
		var b := start+(i+1)%count
		_tri(a,b,b+count)
		_tri(a,b+count,a+count)

func _finish(key:String) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cache[key] = m
	return m

func lathe(key:String, path:Array, segments:=48) -> ArrayMesh:
	if cache.has(key):
		return cache[key]
	# The four components are radius, elevation, radial normal, vertical normal.
	for j in path.size():
		var p:Vector4=path[j]
		for i in segments:
			var ray:=Vector3(cos(TAU*i/segments),0,sin(TAU*i/segments))
			_point(ray*p.x+Vector3.UP*p.y,(ray*p.z+Vector3.UP*p.w).normalized())
		if j>0:
			_stitch((j-1)*segments,segments)
	return _finish(key)

func shell(radius:float, first:float, last:float, slices:=12, segments:=32) -> ArrayMesh:
	var key:="sphere%s"%str([radius,first,last,slices,segments])
	if cache.has(key):
		return cache[key]
	var profile:=[]
	for j in slices+1:
		var t:=lerpf(first,last,j/float(slices))
		profile.append(Vector4(radius*cos(t),radius*sin(t),cos(t),sin(t)))
	return lathe(key,profile,segments)

func drum(bottom:float,top:float,height:float,edge:float) -> ArrayMesh:
	var key:="rim"+str([bottom,top,height,edge])
	if cache.has(key):
		return cache[key]
	var path:=[Vector4(0,-height/2,0,-1)]
	for side in [-1,1]:
		for j in 5:
			var a:float=(j*0.25+(-1 if side<0 else 0))*PI/2
			var radius:float=(bottom if side<0 else top)-edge+edge*cos(a)
			path.append(Vector4(radius,side*(height/2-edge)+edge*sin(a),cos(a),sin(a)))
	path.append(Vector4(0,height/2,0,1))
	return lathe(key,path,96)

func block(dim:Vector3,r:float,edge:float) -> ArrayMesh:
	var key:="body"+str([dim,r,edge])
	if cache.has(key):
		return cache[key]
	var half:=dim*0.5
	var count:=64
	var ring:=0
	for side in [-1,1]:
		for j in 5:
			var b:float=(j*0.25+(-1 if side<0 else 0))*PI/2
			var z:float=side*(half.z-edge)+sin(b)*edge
			for k in 4:
				var corner:=Vector3((half.x-r)*(1 if k in [0,3] else -1),(half.y-r)*(1 if k<2 else -1),z)
				for i in 16:
					var a:float=PI*0.5*(k+i/15.0)
					var ray:=Vector3(cos(a),sin(a),0)
					_point(corner+ray*(r-edge+edge*cos(b)),ray*cos(b)+Vector3.BACK*sin(b))
			if ring>0:
				_stitch((ring-1)*count,count)
			if (j==0 and side==-1) or (j==4 and side==1):
				for i in range(1,count-1):
					_tri(ring*count,ring*count+i,ring*count+i+1)
			ring+=1
	return _finish(key)

# One rounded profile for the extruded model and the full-resolution ticket print.
static func star_profile(radius:float) -> PackedVector2Array:
	var raw:=[]
	for i in 10:
		raw.append(Vector2.from_angle(PI/2+TAU*i/10)*radius*(1.0 if i%2==0 else 0.57))
	var rim:=PackedVector2Array()
	for i in 10:
		var a:Vector2=raw[i].lerp(raw[(i+9)%10],0.24)
		var b:Vector2=raw[i].lerp(raw[(i+1)%10],0.24)
		# Convex tips turn more sharply than the valleys. Keep the same
		# quadratic profile and sample it more densely for the projected sticker.
		var steps:=12 if i%2==0 else 8
		for j in steps+1:
			var f:=j/float(steps)
			rim.append(a.lerp(raw[i],f).lerp(raw[i].lerp(b,f),f))
	return rim

func star(radius:float, depth:float) -> ArrayMesh:
	var key:="star"+str([radius,depth])
	if cache.has(key):
		return cache[key]
	var rim:=star_profile(radius)
	var n:int=rim.size()
	var bands:=[Vector3(0.9,-0.5,-1),Vector3(1,-0.27,0),Vector3(1,0.27,0),Vector3(0.9,0.5,1)]
	for j in bands.size():
		var band:Vector3=bands[j]
		for i in n:
			var p:Vector2=rim[i]*band.x
			var tangent:Vector2=rim[(i+1)%n]-rim[(i+n-1)%n]
			var norm:=Vector3(tangent.y,-tangent.x,0).normalized()
			_point(Vector3(p.x,p.y,band.y*depth),norm if band.z==0 else Vector3.BACK*band.z)
		if j>0:
			_stitch((j-1)*n,n)
	for idx in [0,3]:
		var center:=vertices.size()
		_point(Vector3.BACK*depth*bands[idx].y,Vector3.BACK*bands[idx].z)
		for i in n:
			_tri(center,idx*n+i,idx*n+(i+1)%n)
	return _finish(key)
