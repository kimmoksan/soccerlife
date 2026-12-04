extends RefCounted
## 도시 그리기 조각: 랜드마크 모양, 거리 소품, 다리, 물가 난간. city.gd 가 Batch 에 담아 MultiMesh 로 그린다.
## 모양은 정체성(identity.props, landmark kind)에 따라 도시마다 달라진다. shortcut: 임시 도형, Tripo GLB 로 교체

const WALL_H := 0.9


static func landmark(c: Node3D, m: Dictionary, bld, flat, roof, dome) -> void:
	var r: Rect2 = m.r
	var p := r.get_center()
	var y0: float = m.base
	var col: Color = c._c(m.color)
	var h: float = m.h
	var s := r.size
	match m.kind:
		"stadium":  # 잔디 + 네 면 관중석
			flat.box(
				Vector3(p.x, y0 + 0.05, p.y),
				Vector3(s.x - 24, 0.1, s.y - 24),
				c._c(Color("5cb85c"))
			)
			for k in [-1.0, 1.0]:
				bld.box(Vector3(p.x, y0 + h / 2, p.y + k * (s.y / 2 - 6)), Vector3(s.x, h, 12), col)
				bld.box(
					Vector3(p.x + k * (s.x / 2 - 6), y0 + h / 2, p.y),
					Vector3(12, h, s.y - 24),
					col.lightened(0.15)
				)
		"mosque":  # 네모 본당 + 큰 돔 + 작은 돔 넷 + 첨탑 넷
			var bh := h * 0.4
			bld.box(Vector3(p.x, y0 + bh / 2, p.y), Vector3(s.x, bh, s.y), col)
			dome.add(
				Transform3D(
					Basis.from_scale(Vector3(s.x * 0.72, s.x * 0.5, s.y * 0.72)),
					Vector3(p.x, y0 + bh, p.y)
				),
				col.darkened(0.08)
			)
			for dx in [-1.0, 1.0]:
				for dz in [-1.0, 1.0]:
					var q := Vector3(p.x + dx * s.x * 0.32, y0 + bh, p.y + dz * s.y * 0.32)
					dome.add(
						Transform3D(Basis.from_scale(Vector3.ONE * s.x * 0.24), q),
						col.darkened(0.04)
					)
					var mq := Vector3(p.x + dx * (s.x / 2 + 3), y0, p.y + dz * (s.y / 2 + 3))
					bld.box(
						mq + Vector3(0, h * 0.75, 0),
						Vector3(1.6, h * 1.5, 1.6),
						col.lightened(0.05)
					)
					roof.box(
						mq + Vector3(0, h * 1.5 + 2.0, 0),
						Vector3(1.8, 4.0, 1.8),
						c._c(Color("6a7a8a"))
					)
		"bazaar":  # 긴 홀 + 지붕 위 작은 돔 줄
			bld.box(Vector3(p.x, y0 + h / 2, p.y), Vector3(s.x, h, s.y), col)
			var x := r.position.x + 7.0
			while x < r.end.x - 4:
				for z in [r.position.y + s.y * 0.25, r.position.y + s.y * 0.75]:
					dome.add(
						Transform3D(Basis.from_scale(Vector3(9, 6, 9)), Vector3(x, y0 + h, z)),
						c._c(Color("b0b8c0"))
					)
				x += 12.0
		"cathedral":  # 본당 + 종탑 둘 + 지붕
			bld.box(Vector3(p.x, y0 + h * 0.3, p.y), Vector3(s.x, h * 0.6, s.y), col)
			roof.box(
				Vector3(p.x, y0 + h * 0.6 + 3, p.y),
				Vector3(s.x + 1, 6, s.y + 1),
				c._c(Color("8a5a4a"))
			)
			for k in [-1.0, 1.0]:
				bld.box(
					Vector3(p.x + k * s.x * 0.32, y0 + h / 2, r.position.y + 4),
					Vector3(7, h, 7),
					col.darkened(0.05)
				)
		"hall":  # 고딕 시청: 본관 + 높은 시계탑
			bld.box(Vector3(p.x, y0 + h / 2, p.y), Vector3(s.x, h, s.y), col)
			roof.box(
				Vector3(p.x, y0 + h + 2.5, p.y), Vector3(s.x + 1, 5, s.y + 1), c._c(Color("4a4f5a"))
			)
			bld.box(
				Vector3(p.x, y0 + h * 1.1, r.position.y + 6),
				Vector3(9, h * 2.2, 9),
				col.darkened(0.08)
			)
			roof.box(
				Vector3(p.x, y0 + h * 2.2 + 5, r.position.y + 6),
				Vector3(9.5, 10, 9.5),
				c._c(Color("4a4f5a"))
			)
		"tower":
			bld.box(Vector3(p.x, y0 + h / 2, p.y), Vector3(s.x, h, s.y), col)
			roof.box(
				Vector3(p.x, y0 + h + 4, p.y), Vector3(s.x + 1, 8, s.y + 1), c._c(Color("6a7a8a"))
			)
		_:  # 시장 등: 큰 홀 + 박공지붕
			bld.box(Vector3(p.x, y0 + h / 2, p.y), Vector3(s.x, h, s.y), col)
			roof.box(
				Vector3(p.x, y0 + h + 2, p.y), Vector3(s.x + 1, 4, s.y + 1), c._c(Color("a8603a"))
			)


static func prop(
	c: Node3D,
	kind: String,
	p: Vector3,
	yaw: float,
	b: Dictionary,
	body: StaticBody3D,
	crng: RandomNumberGenerator
) -> void:
	## 거리 소품. b = {obox, trunk, crown, pole} Batch 묶음
	match kind:
		"tree":
			c.tree(p, 0.9, b.trunk, b.crown, body, crng)
		"lamp":
			b.pole.add(Transform3D(Basis(), p + Vector3(0, 2.2, 0)), c._c(Color("4b5260")))
			b.obox.box(p + Vector3(0, 4.45, 0), Vector3(0.5, 0.22, 0.5), c._c(Color("fff0b3")))
			c.shape(body, p + Vector3(0, 1.5, 0), Vector3(0.3, 3, 0.3))
		"bench":
			var back := Vector3(sin(yaw), 0, cos(yaw))
			b.obox.box(p + Vector3(0, 0.45, 0), Vector3(1.6, 0.12, 0.5), c._c(Color("b07a4a")), yaw)
			b.obox.box(
				p + back * 0.22 + Vector3(0, 0.78, 0),
				Vector3(1.6, 0.4, 0.1),
				c._c(Color("b07a4a")),
				yaw
			)
		"simit":  # 빨간 빵 수레
			b.obox.box(p + Vector3(0, 0.6, 0), Vector3(1.4, 0.9, 0.8), c._c(Color("d63a2f")), yaw)
			b.obox.box(p + Vector3(0, 1.25, 0), Vector3(1.3, 0.4, 0.7), c._c(Color("f5e6c8")), yaw)
			b.obox.box(p + Vector3(0, 2.0, 0), Vector3(1.6, 0.08, 1.0), c._c(Color("f2c14e")), yaw)
		"cat":  # 길고양이
			b.obox.box(
				p + Vector3(0, 0.15, 0),
				Vector3(0.22, 0.22, 0.5),
				c._c(Color(["e9a15a", "3a3a3a", "f2efe6"][crng.randi() % 3])),
				yaw
			)
		"bollard":
			for k in [-1.0, 1.0]:
				b.pole.add(
					Transform3D(
						Basis.from_scale(Vector3(1.6, 0.2, 1.6)),
						p + Vector3(k * 0.7, 0.45, 0).rotated(Vector3.UP, yaw)
					),
					c._c(Color("2a2d34"))
				)
		"phonebox":  # 빨간 공중전화 부스
			b.obox.box(p + Vector3(0, 1.25, 0), Vector3(0.9, 2.5, 0.9), c._c(Color("c62828")), yaw)
			b.obox.box(p + Vector3(0, 2.6, 0), Vector3(1.0, 0.2, 1.0), c._c(Color("b71c1c")), yaw)
			c.shape(body, p + Vector3(0, 1.25, 0), Vector3(0.9, 2.5, 0.9))
		"bin":
			b.obox.box(p + Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0.5), c._c(Color("2e5d3a")), yaw)


static func bridge(c: Node3D, r: Dictionary, deck_y: float, bld, body: StaticBody3D) -> void:
	## 물 위 다리 한 칸(간선): 상판 + 난간 + 교각
	var w: float = r.rh + r.sw
	var grey: Color = c._c(Color("c8c4bc"))
	var size: Vector3 = c.sz(r.len + 0.4, w * 2, 1.2)
	bld.box(c.pt(r, r.len / 2, 0, deck_y - 0.6), size, grey.darkened(0.2), r.yaw)
	c.shape(body, c.pt(r, r.len / 2, 0, deck_y - 0.6), size, r.yaw)
	for k in [-1.0, 1.0]:
		bld.box(c.pt(r, r.len / 2, k * (w - 0.2), deck_y + 0.55), c.sz(r.len + 0.4, 0.3, 1.1), grey, r.yaw)
		c.shape(body, c.pt(r, r.len / 2, k * (w - 0.2), deck_y + 0.8), c.sz(r.len + 0.4, 0.3, 1.6), r.yaw)
	var t := 30.0
	while t < r.len - 20:
		bld.box(c.pt(r, t, 0, -3.0), c.sz(4, w * 1.4, 6.0), grey.darkened(0.3), r.yaw)
		t += 60.0


static func pylons(c: Node3D, br: Dictionary, bld) -> void:
	## 긴 다리(이어진 다리 간선 전체)에 주탑과 가로보 (실루엣)
	var a: Vector2 = br.a
	var b: Vector2 = br.b
	var length := a.distance_to(b)
	if length < 250:
		return
	var red: Color = c._c(Color("c0392b"))
	var dir := (b - a) / length
	var nrm := Vector2(dir.y, -dir.x)
	var yaw := atan2(dir.x, dir.y)
	var w: float = br.rh + br.sw
	for f in [0.25, 0.75]:
		var p: Vector2 = a + dir * length * f
		for k in [-1.0, 1.0]:
			var q: Vector2 = p + nrm * k * (w + 0.6)
			bld.box(Vector3(q.x, c.BRIDGE_Y + 30, q.y), Vector3(1.6, 60, 2.5), red, yaw)
		bld.box(Vector3(p.x, c.BRIDGE_Y + 58, p.y), Vector3(w * 2 + 3, 2.5, 2.5), red, yaw)


static func walls(c: Node3D, poly: PackedVector2Array, y: float, bld: Dictionary, body: StaticBody3D) -> void:
	## 물가 난간: 물 다각형 변을 따라 12m 조각마다, 한쪽은 물·한쪽은 땅인 곳만. 길·다리가 지나는 곳은 비움
	var gen = c.gen
	var col: Color = c._c(Color("bdb6a8"))
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var n := maxi(1, ceili(a.distance_to(b) / 12.0))
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var mid := (p0 + p1) / 2
			if absf(mid.x) > gen.half or absf(mid.y) > gen.half:
				continue
			var d := (p1 - p0).normalized()
			var side := Vector2(d.y, -d.x) * 3.0
			if gen.is_water(mid + side) == gen.is_water(mid - side):
				continue  # 양쪽 다 물(다른 물과 겹침)이거나 다 땅
			var crossed := false
			for e in gen.road_near(mid, 12.0):
				var r: Dictionary = gen.roads[e]
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(mid, r.p0, r.p1)
				if q.distance_to(mid) < r.rh + r.sw + 1.0:
					crossed = true
					break
			if crossed:
				continue
			var pos := Vector3(mid.x, y + WALL_H / 2, mid.y)
			var size := Vector3(0.4, WALL_H, p0.distance_to(p1) + 0.3)
			var yaw := atan2(d.x, d.y)
			var key := Vector2i(floori(mid.x / 256.0), floori(mid.y / 256.0))
			if not bld.has(key):
				bld[key] = load("res://scripts/city_batch.gd").new()
			bld[key].box(pos, size, col, yaw)
			c.shape(body, pos + Vector3(0, 0.4, 0), size + Vector3(0, 0.8, 0), yaw)
