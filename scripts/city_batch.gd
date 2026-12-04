extends RefCounted
## MultiMesh 버퍼를 한 번에 채운다 (set_instance_* 반복보다 빠름). 좌표는 월드 그대로.

var buf := PackedFloat32Array()
var n := 0


func add(xf: Transform3D, c: Color) -> int:
	var b := xf.basis
	var o := xf.origin
	buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, c.a])
	n += 1
	return n - 1


func box(center: Vector3, size: Vector3, c: Color, yaw := 0.0) -> int:
	return add(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), center), c)  # 로컬 크기 (돌린 상자도 모양 그대로)


func span(a: Vector3, b: Vector3, width: float, thick: float, c: Color) -> void:
	## a→b 를 잇는 기울어진 판 (비탈길 조각)
	var d := b - a
	var z := d.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	add(Transform3D(Basis(x * width, y * thick, z * d.length()), (a + b) / 2), c)
