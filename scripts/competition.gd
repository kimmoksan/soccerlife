extends RefCounted
## 대회 공용 도구 (상태 없음): 라운드로빈 일정, 순위표, 가벼운 경기 결과 계산.

const HOME_EDGE := 4


## 원형 방식 라운드로빈. ids는 짝수 개. double이면 홈/원정 바꿔 한 번 더.
static func round_robin(ids: Array, double := false) -> Array:
	var n := ids.size()
	var order := ids.duplicate()
	var rounds := []
	for r in n - 1:
		var games := []
		for i in n / 2:
			var a = order[i]
			var b = order[n - 1 - i]
			games.append([a, b] if (r + i) % 2 == 0 else [b, a])
		rounds.append(games)
		order.insert(1, order.pop_back())
	if double:
		for r in n - 1:
			var rev := []
			for g in rounds[r]:
				rev.append([g[1], g[0]])
			rounds.append(rev)
	return rounds


static func new_table(ids: Array) -> Dictionary:
	var t := {}
	for id in ids:
		t[id] = {"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0}
	return t


static func record(table: Dictionary, h: int, a: int, hg: int, ag: int) -> void:
	var H: Dictionary = table[h]
	var A: Dictionary = table[a]
	H.p += 1
	A.p += 1
	H.gf += hg
	H.ga += ag
	A.gf += ag
	A.ga += hg
	if hg > ag:
		H.w += 1
		H.pts += 3
		A.l += 1
	elif hg < ag:
		A.w += 1
		A.pts += 3
		H.l += 1
	else:
		H.d += 1
		A.d += 1
		H.pts += 1
		A.pts += 1


## 승점 → 득실차 → 다득점 → id 순.
static func standings(table: Dictionary) -> Array:
	var ids := table.keys()
	ids.sort_custom(func(a, b): return _key(table[a], a) > _key(table[b], b))
	return ids


static func _key(t: Dictionary, id: int) -> int:
	return t.pts * 1_000_000_000 + (t.gf - t.ga + 500) * 1_000_000 + t.gf * 1000 - id


## 기대 득점 → 포아송. 전력 차 22당 득점 기대 e배.
static func goals(rng: RandomNumberGenerator, ours: float, theirs: float, mult := 1.0) -> int:
	var lam := 1.35 * exp((ours - theirs) / 22.0) * mult
	var limit := exp(-lam)
	var k := -1
	var p := 1.0
	while p > limit:
		p *= rng.randf()
		k += 1
	return k


## 가벼운 경기 결과 [홈 득점, 원정 득점]. neutral이면 홈 이점 없음.
static func score(rng: RandomNumberGenerator, sh: int, sa: int, neutral := false) -> Array:
	var edge := 0 if neutral else HOME_EDGE
	return [goals(rng, sh + edge, sa), goals(rng, sa, sh + edge)]


## 승부차기: 전력 차가 약간만 반영된 동전 던지기.
static func pens(rng: RandomNumberGenerator, a: int, b: int, sa: int, sb: int) -> int:
	return a if rng.randf() < clampf(0.5 + (sa - sb) * 0.01, 0.3, 0.7) else b
