extends RefCounted
## MultiMesh 버퍼를 한 번에 채운다 (set_instance_* 반복보다 빠름).
## 넣는 좌표는 설계 좌표. 도시가 휘어 있으면(gen.curve > 0) 여기서 월드로 옮긴다:
## 위치는 휜 자리로, 모양은 그 자리 기울기(야코비안)로 기울이고 늘린다 → 이웃 상자끼리 이음매가 맞는다.
## 긴 상자는 휜 길을 따라가게 MAX_PIECE 길이로 잘라 넣는다.

const MAX_PIECE := 24.0

static var gen: RefCounted  # 지금 도시의 city_gen (city.gd 가 build 때 넣음)

var buf := PackedFloat32Array()
var n := 0


static func curved() -> bool:
	return gen != null and gen.curve > 0.0


static func to_world(xf: Transform3D) -> Transform3D:
	## 설계 좌표 변환 → 월드 (기울기 포함)
	if not curved():
		return xf
	var w: Transform3D = gen.warp_xf(Vector2(xf.origin.x, xf.origin.z))
	return Transform3D(w.basis * xf.basis, Vector3(w.origin.x, xf.origin.y, w.origin.z))


func add(xf: Transform3D, c: Color) -> int:
	return add_world(to_world(xf), c)


func add_world(xf: Transform3D, c: Color) -> int:
	var b := xf.basis
	var o := xf.origin
	buf.append_array(
		[
			b.x.x,
			b.y.x,
			b.z.x,
			o.x,
			b.x.y,
			b.y.y,
			b.z.y,
			o.y,
			b.x.z,
			b.y.z,
			b.z.z,
			o.z,
			c.r,
			c.g,
			c.b,
			c.a
		]
	)
	n += 1
	return n - 1


func box(center: Vector3, size: Vector3, c: Color, yaw := 0.0) -> int:
	var rot := Basis(Vector3.UP, yaw)
	var long := maxf(size.x, size.z)
	if curved() and long > MAX_PIECE:  # 긴 상자는 잘라서 휜 모양을 따라가게
		var along_x := size.x >= size.z
		var k := ceili(long / MAX_PIECE)
		var axis: Vector3 = rot.x if along_x else rot.z
		var piece := (
			Vector3(size.x / k, size.y, size.z) if along_x else Vector3(size.x, size.y, size.z / k)
		)
		var first := -1
		for i in k:
			var idx := add(
				Transform3D(
					rot * Basis.from_scale(piece), center + axis * (long * ((i + 0.5) / k - 0.5))
				),
				c
			)
			if first < 0:
				first = idx
		return first
	return add(Transform3D(rot * Basis.from_scale(size), center), c)  # 로컬 크기 (돌린 상자도 모양 그대로)


func span(a: Vector3, b: Vector3, width: float, thick: float, c: Color) -> void:
	## a→b 를 잇는 기울어진 판 (비탈길·휜 길 조각)
	var d := b - a
	var z := d.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	add(Transform3D(Basis(x * width, y * thick, z * d.length()), (a + b) / 2), c)
