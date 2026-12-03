extends RefCounted
## 한 시즌(1년 = 여름 휴식기 6주 + 경기 22주)의 모든 대회와 달력: 리그 16개, 국내 컵 8개, 대륙대회 2개.
## 감독과 무관하게 세계가 돈다. 내 경기만 career.gd가 상세 계산해서 override로 넣는다.

const Comp := preload("res://scripts/competition.gd")
const WorldDB := preload("res://scripts/world_db.gd")

const OFF_WEEKS := 6  # 여름 휴식기: 이적시장·휴가·프리시즌, 경기 없음
const SEASON_WEEKS := 22  # 경기 주
const YEAR_WEEKS := OFF_WEEKS + SEASON_WEEKS
const WINTER_WINDOW := [11, 12]  # 겨울 이적시장 (경기 주 기준)
const SAT := 5
const WED := 2
# 주(경기 주 기준). 강팀일수록 주중 경기가 많아 일정이 빡빡해진다(피로는 선수 단위 도입 후).
# shortcut: 정확한 주 배치는 임시안(사용자 결정 필요). 대륙대회와 컵이 같은 주에 안 겹치게만 배치.
const CONT_WEEKS := [2, 4, 6, 8, 10, 12, 14, 15, 17, 18, 20]  # 리그 페이즈 6 · 8강 2 · 4강 2 · 결승
const CUP_WEEKS := [3, 7, 11, 16, 21]  # 1라운드 · 16강 · 8강 · 4강 · 결승
const CONT := {"CL": "오로라 컵", "EL": "메리디안 컵"}  # 상위·하위 대륙대회 (가상)
const PERMS4 := [
	[0, 1, 2, 3],
	[0, 1, 3, 2],
	[0, 2, 1, 3],
	[0, 2, 3, 1],
	[0, 3, 1, 2],
	[0, 3, 2, 1],
	[1, 0, 2, 3],
	[1, 0, 3, 2],
	[1, 2, 0, 3],
	[1, 2, 3, 0],
	[1, 3, 0, 2],
	[1, 3, 2, 0],
	[2, 0, 1, 3],
	[2, 0, 3, 1],
	[2, 1, 0, 3],
	[2, 1, 3, 0],
	[2, 3, 0, 1],
	[2, 3, 1, 0],
	[3, 0, 1, 2],
	[3, 0, 2, 1],
	[3, 1, 0, 2],
	[3, 1, 2, 0],
	[3, 2, 0, 1],
	[3, 2, 1, 0]
]
const LP_ROUNDS := 6
const CUP_ROUND_NAMES := ["1라운드", "16강", "8강", "4강", "결승"]
const CONT_KO_NAMES := ["8강 1차전", "8강 2차전", "4강 1차전", "4강 2차전", "결승"]

var world: Dictionary
var rng: RandomNumberGenerator
var comps := {}  # key -> 대회 Dictionary
var day_index := {}  # 시즌 내 날짜(0부터) -> [[key, 라운드], ...]
var simmed := {}  # 이미 계산한 날짜


## orders: 나라 -> {1: [1부 시드 순], 2: [2부 시드 순]}. cl/el: 대륙대회 16팀씩.
func _init(
	w: Dictionary, r: RandomNumberGenerator, orders: Dictionary, cl: Array, el: Array
) -> void:
	world = w
	rng = r
	var weeks := range(1, SEASON_WEEKS + 1)
	for c in orders:
		var cname: String = world.countries[c].name
		for div in [1, 2]:
			var teams: Array = orders[c][div].duplicate()
			WorldDB._shuffle(teams, rng)
			var league_name: String = (
				world.countries[c].league if div == 1 else world.countries[c].league2
			)
			_add(
				league_key(c, div),
				league_name,
				"league",
				teams,
				Comp.round_robin(teams, true),
				weeks,
				SAT
			)
		# 국내 컵 (명세서 제안안): 1부 하위 4팀 + 2부 12팀이 1라운드, 이긴 8팀이 1부 상위 8팀과 16강
		var d1: Array = orders[c][1]
		var first: Array = d1.slice(8) + orders[c][2]
		var cup := _add("C%d" % c, cname + " 컵", "cup", first, [_draw(first)], CUP_WEEKS, WED)
		cup.byes = d1.slice(0, 8)
	for key in ["CL", "EL"]:
		var teams: Array = (cl if key == "CL" else el).duplicate()
		WorldDB._shuffle(teams, rng)
		_add(key, CONT[key], "cont", teams, _league_phase(teams), CONT_WEEKS, WED)


func _add(
	key: String, cname: String, kind: String, teams: Array, rounds: Array, weeks: Array, wd: int
) -> Dictionary:
	while rounds.size() < weeks.size():
		rounds.append([])  # 토너먼트 다음 라운드는 앞 라운드가 끝나면 추첨
	var c := {
		"key": key,
		"name": cname,
		"kind": kind,
		"teams": teams,
		"rounds": rounds,
		"results": [],
		"weeks": weeks,
		"table": Comp.new_table(teams) if kind != "cup" else {},
		"byes": [],
		"champion": -1,
	}
	c.results.resize(weeks.size())
	comps[key] = c
	for ri in weeks.size():
		var sd: int = (OFF_WEEKS + weeks[ri] - 1) * 7 + wd
		if not day_index.has(sd):
			day_index[sd] = []
		day_index[sd].append([key, ri])
	return c


## 대륙대회 리그 페이즈: 전력 순 1~4포트(4팀씩). 각 팀은 다른 세 포트에서 2팀씩(홈 1·원정 1) = 6경기.
## 리그 페이즈에서만 같은 나라끼리 안 붙는다(토너먼트부터는 붙음).
## 라운드: 포트 짝 {12,34} {13,24} {14,23}을 두 번씩 → 라운드마다 16팀 전부 한 경기.
## shortcut: 포트 기준은 전력. 구단 계수(최근 대륙대회 성적)가 생기면 교체.
func _league_phase(teams: Array) -> Array:
	var seeded := teams.duplicate()
	seeded.sort_custom(func(a, b): return strength(a) > strength(b))
	var pots := [seeded.slice(0, 4), seeded.slice(4, 8), seeded.slice(8, 12), seeded.slice(12, 16)]
	var rounds := []
	for part in [[[0, 1], [2, 3]], [[0, 2], [1, 3]], [[0, 3], [1, 2]]]:
		var r1 := []
		var r2 := []
		for pp in part:
			var x: Array = pots[pp[0]]
			var y: Array = pots[pp[1]]
			var m := _two_matchings(x, y)
			for i in 4:
				r1.append([x[i], y[m[0][i]]])  # 앞 포트 홈
				r2.append([y[m[1][i]], x[i]])  # 뒤 포트 홈
		rounds.append(r1)
		rounds.append(r2)
	WorldDB._shuffle(rounds, rng)
	return rounds


## x[i]의 상대 인덱스 두 벌(p, q): 겹치지 않고 같은 나라도 피함. 불가능하면 나라 조건을 푼다.
func _two_matchings(x: Array, y: Array) -> Array:
	for strict in [true, false]:
		var ok := []
		for p in PERMS4:
			if (
				not strict
				or range(4).all(
					func(i): return world.clubs[x[i]].country != world.clubs[y[p[i]]].country
				)
			):
				ok.append(p)
		WorldDB._shuffle(ok, rng)
		for p in ok:
			for q in ok:
				if range(4).all(func(i): return p[i] != q[i]):
					return [p, q]
	return [PERMS4[0], PERMS4[9]]  # 도달 안 함 (0123 vs 1230은 항상 서로 다름)


static func league_key(country: int, div: int) -> String:
	return "L%d_%d" % [country, div]


func strength(id: int) -> int:
	return world.clubs[id].strength


# ---------- 하루 계산 ----------


## sd날의 모든 경기를 계산. override = {key, ri, idx, score:[홈,원정]} 이면 그 경기는 주어진 점수로.
func sim_day(sd: int, override := {}) -> void:
	if simmed.has(sd):
		return
	simmed[sd] = true
	for e in day_index.get(sd, []):
		_sim_round(comps[e[0]], e[1], override)


func _sim_round(c: Dictionary, ri: int, ov: Dictionary) -> void:
	var neutral: bool = c.kind != "league" and ri == c.weeks.size() - 1  # 컵·대륙대회 결승은 중립
	var to_table: bool = c.kind == "league" or (c.kind == "cont" and ri < LP_ROUNDS)
	var res := []
	for i in c.rounds[ri].size():
		var g: Array = c.rounds[ri][i]
		var s: Array
		if ov.get("key") == c.key and ov.ri == ri and ov.idx == i:
			s = ov.score
		else:
			s = Comp.score(rng, strength(g[0]), strength(g[1]), neutral)
		res.append([s[0], s[1], -1])  # [홈 득점, 원정 득점, 토너먼트 승자]
		if to_table:
			Comp.record(c.table, g[0], g[1], s[0], s[1])
	c.results[ri] = res
	_after_round(c, ri)


func _after_round(c: Dictionary, ri: int) -> void:
	var last: int = c.weeks.size() - 1
	if c.kind == "cup":
		var w := _single_winners(c, ri)
		if ri == 0:
			w += c.byes
		if ri == last:
			c.champion = w[0]
		else:
			c.rounds[ri + 1] = _draw(w)
	elif c.kind == "cont":
		if ri == LP_ROUNDS - 1:  # 상위 8팀: 1-8, 2-7, 3-6, 4-5, 1차전은 하위 시드 홈
			var s := Comp.standings(c.table)
			c.rounds[ri + 1] = [[s[7], s[0]], [s[6], s[1]], [s[5], s[2]], [s[4], s[3]]]
			c.rounds[ri + 2] = _reversed(c.rounds[ri + 1])
		elif ri == LP_ROUNDS + 1:
			var w := _aggregate_winners(c, ri)
			c.rounds[ri + 1] = [[w[3], w[0]], [w[2], w[1]]]
			c.rounds[ri + 2] = _reversed(c.rounds[ri + 1])
		elif ri == LP_ROUNDS + 3:
			c.rounds[ri + 1] = [_aggregate_winners(c, ri)]
		elif ri == last:
			c.champion = _single_winners(c, ri)[0]


func _single_winners(c: Dictionary, ri: int) -> Array:
	var w := []
	for i in c.rounds[ri].size():
		var g: Array = c.rounds[ri][i]
		var r: Array = c.results[ri][i]
		r[2] = (
			g[0]
			if r[0] > r[1]
			else (
				g[1] if r[1] > r[0] else Comp.pens(rng, g[0], g[1], strength(g[0]), strength(g[1]))
			)
		)
		w.append(r[2])
	return w


## 2차전(ri)의 합산 승자. 1차전 홈팀 = g1[0].
func _aggregate_winners(c: Dictionary, ri: int) -> Array:
	var w := []
	for i in c.rounds[ri].size():
		var g1: Array = c.rounds[ri - 1][i]
		var r1: Array = c.results[ri - 1][i]
		var r2: Array = c.results[ri][i]
		var a: int = r1[0] + r2[1]
		var b: int = r1[1] + r2[0]
		r2[2] = (
			g1[0]
			if a > b
			else (
				g1[1] if b > a else Comp.pens(rng, g1[0], g1[1], strength(g1[0]), strength(g1[1]))
			)
		)
		w.append(r2[2])
	return w


func _draw(ids: Array) -> Array:
	var a := ids.duplicate()
	WorldDB._shuffle(a, rng)
	var games := []
	for i in range(0, a.size(), 2):
		games.append([a[i], a[i + 1]])
	return games


static func _reversed(games: Array) -> Array:
	return games.map(func(g): return [g[1], g[0]])


# ---------- 조회 ----------


## sd날 club의 경기 {key, ri, idx, opp, home, neutral} 또는 {}.
func fixture_for(sd: int, club: int) -> Dictionary:
	for e in day_index.get(sd, []):
		var c: Dictionary = comps[e[0]]
		var games: Array = c.rounds[e[1]]
		for i in games.size():
			var g: Array = games[i]
			if club == g[0] or club == g[1]:
				return {
					"key": c.key,
					"ri": e[1],
					"idx": i,
					"sd": sd,
					"home": club == g[0],
					"opp": g[1] if club == g[0] else g[0],
					"neutral": c.kind != "league" and e[1] == c.weeks.size() - 1
				}
	return {}


## from_sd부터 시즌 끝까지 club의 다음 경기(이미 추첨된 것만).
func next_fixture(from_sd: int, club: int) -> Dictionary:
	for sd in range(from_sd, YEAR_WEEKS * 7):
		var f := fixture_for(sd, club)
		if not f.is_empty():
			return f
	return {}


func label(key: String, ri: int) -> String:
	var c: Dictionary = comps[key]
	match c.kind:
		"league":
			return "%s %d라운드" % [c.name, ri + 1]
		"cup":
			return "%s %s" % [c.name, CUP_ROUND_NAMES[ri]]
	if ri < LP_ROUNDS:
		return "%s 리그 페이즈 %d차전" % [c.name, ri + 1]
	return "%s %s" % [c.name, CONT_KO_NAMES[ri - LP_ROUNDS]]


func club_name(id: int) -> String:
	return world.clubs[id].name


## 그 라운드의 다른 경기 결과 문장들.
func round_lines(key: String, ri: int, skip: int) -> Array:
	var c: Dictionary = comps[key]
	var out := []
	for i in c.rounds[ri].size():
		var g: Array = c.rounds[ri][i]
		if skip in g or c.results[ri] == null:
			continue
		var r: Array = c.results[ri][i]
		out.append("%s %d : %d %s" % [club_name(g[0]), r[0], r[1], club_name(g[1])])
	return out


func table_text(key: String, mark: int) -> String:
	var c: Dictionary = comps[key]
	var lines := []
	var pos := 1
	for id in Comp.standings(c.table):
		var t: Dictionary = c.table[id]
		lines.append(
			(
				"%s%d. %s   %d점  (%d승 %d무 %d패, 득실 %+d)"
				% [
					"▶ " if id == mark else "    ",
					pos,
					club_name(id),
					t.pts,
					t.w,
					t.d,
					t.l,
					t.gf - t.ga
				]
			)
		)
		pos += 1
	return "\n".join(lines)
