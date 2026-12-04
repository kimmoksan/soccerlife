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
	## 물 위 다리: 상판 + 난간 + 교각, 길면 주탑과 케이블 (실루엣)
	var length: float = r.b - r.a
	var mid: float = (r.a + r.b) / 2.0
	var w: float = r.rh + r.sw
	var grey: Color = c._c(Color("c8c4bc"))
	bld.box(c.pt(r, mid, 0, deck_y - 0.6), c.sz(r, length, w * 2, 1.2), grey.darkened(0.2))
	for k in [-1.0, 1.0]:
		bld.box(c.pt(r, mid, k * (w - 0.2), deck_y + 0.55), c.sz(r, length, 0.3, 1.1), grey)
	c.shape(body, c.pt(r, mid, 0, deck_y - 0.6), c.sz(r, length, w * 2, 1.2))
	for k in [-1.0, 1.0]:
		c.shape(body, c.pt(r, mid, k * (w - 0.2), deck_y + 0.8), c.sz(r, length, 0.3, 1.6))
	var t: float = r.a + 30.0
	while t < r.b - 20:
		bld.box(c.pt(r, t, 0, -3.0), c.sz(r, 4, w * 1.4, 6.0), grey.darkened(0.3))
		t += 60.0
	if length > 250:
		var red: Color = c._c(Color("c0392b"))
		for tt in [r.a + length * 0.25, r.a + length * 0.75]:
			for k in [-1.0, 1.0]:
				bld.box(c.pt(r, tt, k * (w + 0.6), deck_y + 30), c.sz(r, 2.5, 1.6, 60), red)
			bld.box(c.pt(r, tt, 0, deck_y + 58), c.sz(r, 2.5, w * 2 + 3, 2.5), red)


static func walls(c: Node3D, area: Rect2, cuts: Array, y: float, bld, body: StaticBody3D) -> void:
	## 물가 난간: 사각형 네 변 중 바깥이 땅인 변을 따라, 길(cuts)이 지나는 곳은 비움
	var col: Color = c._c(Color("bdb6a8"))
	for side in 4:
		var horiz := side < 2
		var fixed := (
			area.position.y
			if side == 0
			else (area.end.y if side == 1 else (area.position.x if side == 2 else area.end.x))
		)
		var a := area.position.x if horiz else area.position.y
		var bnd := area.end.x if horiz else area.end.y
		var probe_out := (
			Vector2((a + bnd) / 2, fixed + (-2.0 if side == 0 else 2.0))
			if horiz
			else Vector2(fixed + (-2.0 if side == 2 else 2.0), (a + bnd) / 2)
		)
		if c.gen.height(probe_out) <= c.gen.SEABED:
			continue  # 바깥도 물
		var gaps := []
		for cut in cuts:
			var cr: Rect2 = cut
			var hit := (
				Rect2(a, fixed - 0.5, bnd - a, 1.0)
				if horiz
				else Rect2(fixed - 0.5, a, 1.0, bnd - a)
			)
			if cr.intersects(hit):
				gaps.append(
					[cr.position.x if horiz else cr.position.y, cr.end.x if horiz else cr.end.y]
				)
		gaps.sort_custom(func(g1, g2): return g1[0] < g2[0])
		var t := a
		for g in gaps + [[bnd, bnd]]:
			if g[0] - t > 0.5:
				var mid: float = (t + g[0]) / 2.0
				var pos := (
					Vector3(mid, y + WALL_H / 2, fixed)
					if horiz
					else Vector3(fixed, y + WALL_H / 2, mid)
				)
				var size := (
					Vector3(g[0] - t, WALL_H, 0.4) if horiz else Vector3(0.4, WALL_H, g[0] - t)
				)
				bld.box(pos, size, col)
				c.shape(body, pos + Vector3(0, 0.4, 0), size + Vector3(0, 0.8, 0))
			t = maxf(t, g[1])
