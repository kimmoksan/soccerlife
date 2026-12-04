class_name MatchOppModel
extends RefCounted
## 팀 두뇌의 상대 읽기 (TACTICS §8.5) — 1Hz, 최근 약 45초 창(지수 평균).
## 상대 형태(포메이션 템플릿에 헝가리안 1:1 배정), 라인 높이, 따라옴 비율(대인/존 정도), 변화 의심.
## 구역 수 맵(5레인×4줄)은 팀 두뇌 틱마다 (zone_counts).

const WIN_S := 45.0
const LANES := 5
const ROWS := 4


static func update(s: MatchSim, t: int) -> void:
	var o := 1 - t
	var m: Dictionary = s.opp_model[t]
	var a := 1.0 / WIN_S
	var avg: PackedVector2Array = m.avg
	var prev: PackedVector2Array = m.prev
	var fol := 0.0
	var fn := 0
	for s_ in range(1, 11):
		var k := o * 11 + s_
		# 상대 기준 좌표 (u, v): 상대 골에서 앞으로
		var uv := Vector2(s.to_u(o, s.pos[k]), s.to_v(o, s.pos[k]))
		avg[s_ - 1] = avg[s_ - 1].lerp(uv, a) if m.n > 0 else uv
		# 따라옴 비율: 상대 k의 1초 이동과 가장 가까운 우리 선수 이동의 코사인
		var mv := s.pos[k] - prev[s_ - 1]
		if mv.length_squared() > 1.0:
			var near := s._nearest1(t, s.pos[k])
			var mv2: Vector2 = s.pos[near] - m.prev_ours[near % 11]
			if mv2.length_squared() > 1.0:
				fol += maxf(0.0, mv.normalized().dot(mv2.normalized()))
				fn += 1
		prev[s_ - 1] = s.pos[k]
	var po: PackedVector2Array = m.prev_ours
	for s_ in 11:
		po[s_] = s.pos[t * 11 + s_]
	m.prev_ours = po
	m.prev = prev
	m.avg = avg
	m.n += 1
	if fn > 0:
		m.follow = lerpf(m.follow, fol / fn, a * 3.0)
	# 라인 높이: 상대 최후방 4명 평균 u (상대 기준)
	var us: Array[float] = []
	for v in avg:
		us.append(v.x)
	us.sort()
	m.line_u = (us[0] + us[1] + us[2] + us[3]) / 4.0
	if m.n % 5 != 0:
		return
	# 형태 추정: 템플릿마다 평균 위치를 중심·폭 정규화해 1:1 배정 비용
	var best := ""
	var bc := 1e18
	var pts := _normalize(avg)
	for name in MatchTactics.FORMATIONS:
		var tp := PackedVector2Array()
		var slots: Array = MatchTactics.FORMATIONS[name]
		for k in range(1, 11):
			tp.append(Vector2(slots[k][0], slots[k][1]))
		var c := assign_cost(pts, _normalize(tp))
		if c < bc:
			bc = c
			best = name
	if m.shape != best and m.n > 15:
		s.emit("opp_shape_change", t, -1, {"from": m.shape, "to": best, "cost": snappedf(bc, 0.01)})
	m.shape = best
	m.cost = bc


static func _normalize(p: PackedVector2Array) -> PackedVector2Array:
	var c := Vector2.ZERO
	for q in p:
		c += q
	c /= p.size()
	var sx := 0.0
	var sy := 0.0
	for q in p:
		sx += absf(q.x - c.x)
		sy += absf(q.y - c.y)
	sx = maxf(sx / p.size(), 0.1)
	sy = maxf(sy / p.size(), 0.1)
	var out := PackedVector2Array()
	for q in p:
		out.append(Vector2((q.x - c.x) / sx, (q.y - c.y) / sy))
	return out


## 헝가리안(10×10) 최소 비용 1:1 배정. 비용 = 거리 제곱.
static func assign_cost(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var n := a.size()
	var cost: Array = []
	for i in n:
		var row := PackedFloat32Array()
		for j in n:
			row.append(a[i].distance_squared_to(b[j]))
		cost.append(row)
	var col_of := hungarian(cost)
	var tot := 0.0
	for i in n:
		tot += cost[i][col_of[i]]
	return tot / n


## 정사각 비용 행렬 → 행 i에 배정된 열. O(n³)
static func hungarian(cost: Array) -> PackedInt32Array:
	var n := cost.size()
	var u := PackedFloat32Array()
	var v := PackedFloat32Array()
	var p := PackedInt32Array()
	var way := PackedInt32Array()
	u.resize(n + 1)
	v.resize(n + 1)
	p.resize(n + 1)
	way.resize(n + 1)
	for i in range(1, n + 1):
		p[0] = i
		var j0 := 0
		var minv := PackedFloat32Array()
		minv.resize(n + 1)
		minv.fill(1e30)
		var used := PackedByteArray()
		used.resize(n + 1)
		while true:
			used[j0] = 1
			var i0 := p[j0]
			var delta := 1e30
			var j1 := 0
			for j in range(1, n + 1):
				if used[j] == 0:
					var cur: float = cost[i0 - 1][j - 1] - u[i0] - v[j]
					if cur < minv[j]:
						minv[j] = cur
						way[j] = j0
					if minv[j] < delta:
						delta = minv[j]
						j1 = j
			for j in n + 1:
				if used[j] == 1:
					u[p[j]] += delta
					v[j] -= delta
				else:
					minv[j] -= delta
			j0 = j1
			if p[j0] == 0:
				break
		while true:
			var j1 := way[j0]
			p[j0] = p[j1]
			j0 = j1
			if j0 == 0:
				break
	var out := PackedInt32Array()
	out.resize(n)
	for j in range(1, n + 1):
		out[p[j] - 1] = j - 1
	return out


## 구역 수 맵: 5레인 × 4줄, 팀 t 기준 좌표. 도달 가중 인원(가까울수록 1)
static func zone_counts(s: MatchSim, t: int) -> PackedFloat32Array:
	var z := PackedFloat32Array()
	z.resize(LANES * ROWS * 2)
	for k in s.N:
		var u := s.to_u(t, s.pos[k])
		var v := s.to_v(t, s.pos[k])
		var row := clampi(int(u / (105.0 / ROWS)), 0, ROWS - 1)
		var lane := clampi(int((v + 34.0) / (68.0 / LANES)), 0, LANES - 1)
		var side := 0 if s.team[k] == t else 1
		z[side * LANES * ROWS + row * LANES + lane] += 1.0
	return z


static func new_model() -> Dictionary:
	var avg := PackedVector2Array()
	avg.resize(10)
	var prev := PackedVector2Array()
	prev.resize(10)
	var po := PackedVector2Array()
	po.resize(11)
	return {
		"avg": avg,
		"prev": prev,
		"prev_ours": po,
		"n": 0,
		"follow": 0.0,
		"line_u": 0.0,
		"shape": "",
		"cost": 0.0,
	}
