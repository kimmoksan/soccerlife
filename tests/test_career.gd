extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_career.gd

const CareerScript := preload("res://scripts/career.gd")
const Comp := preload("res://scripts/competition.gd")
const SeasonScript := preload("res://scripts/season.gd")
var failed := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


## 시즌 끝까지 하루씩. 내 경기 날엔 경기 + 기자회견, 평일엔 훈련.
func run_season(c, tactic := "balance") -> void:
	var start: int = c.season_no
	var guard := 0
	while c.season_no == start and guard < 400:
		if c.is_matchday():
			var r: Dictionary = c.play_match(tactic)
			check(r.gf >= 0 and r.ga >= 0, "goals non-negative")
			if c.press_pending:
				c.press(0)
		else:
			c.train()
		c.sleep()
		guard += 1


func _init() -> void:
	check(CareerScript.won(1200000) == "₩1,200,000", "won format")
	check(CareerScript.won(0) == "₩0", "won zero")

	# 라운드로빈: 12팀 더블 = 22라운드, 맞대결 정확히 2번, 홈/원정 한 번씩
	var rr: Array = Comp.round_robin(range(12), true)
	check(rr.size() == 22, "22 rounds")
	var pairs := {}
	for games in rr:
		var seen := {}
		for g in games:
			seen[g[0]] = true
			seen[g[1]] = true
			pairs["%d-%d" % g] = pairs.get("%d-%d" % g, 0) + 1
		check(seen.size() == 12, "each club once per round")
	check(pairs.size() == 132, "every ordered pairing once (home & away)")

	var c = CareerScript.new(42)
	# 세계: 8개국 × 1·2부 × 12팀, 이름 중복 없음
	check(c.world.clubs.size() == 192, "192 clubs")
	var names := {}
	var per := {}
	for cl in c.world.clubs:
		names[cl.name] = true
		var k := "%d_%d" % [cl.country, cl.div]
		per[k] = per.get(k, 0) + 1
	check(names.size() == 192, "unique club names")
	check(per.size() == 16, "16 leagues")
	for k in per:
		check(per[k] == 12, "12 per league %s" % k)
	check(c.season.comps.size() == 16 + 8 + 2, "16 leagues + 8 cups + 2 continental")
	check(c.season.comps.CL.teams.size() == 16 and c.season.comps.EL.teams.size() == 16, "16 per continental")
	check(c.season.comps.CL.rounds.slice(0, 6).all(func(r): return r.size() == 8), "LP: 8 games per round")

	# 시작: 제의 3개 중 고르기 전엔 무직
	check(not c.employed() and c.pending_offers.size() == 3, "3 start offers, unemployed")
	check(c.world.clubs[c.pending_offers[0].club].country == 0, "one domestic offer")
	var msg: String = c.take_offer(0)
	check(c.employed() and c.money > 0 and msg.contains("부임"), "took job")
	check(c.target >= 1 and c.target <= 12, "board target set")

	# 이사회 목표: 명성이 높으면 위로 당기되 현실±1 범위 밖으로는 안 나간다
	var weakest: int = c.season.comps[c.league_key()].teams.reduce(func(a, b): return a if c.strength(a) < c.strength(b) else b)
	var real: int = c.realistic_rank(weakest)
	c.fame = 0
	var t_low: int = c.board_target(weakest)
	c.fame = 100
	var t_high: int = c.board_target(weakest)
	check(t_high <= t_low, "fame pulls target up")
	check(t_high >= mini(real - 1, 10), "target capped by club reality (div1 max: 10th = survival)")
	c.fame = CareerScript.START_FAME

	# 한 시즌 전체 + 시간
	var t0 := Time.get_ticks_msec()
	var my_div: int = c.world.clubs[c.club].div
	var my_country: int = c.world.clubs[c.club].country
	var old: Dictionary = c.season.comps
	run_season(c)
	var ms := Time.get_ticks_msec() - t0
	print("one season (192 clubs, all comps): %d ms" % ms)
	check(ms < 3000, "season sim fast enough")
	check(c.season_no == 2, "rolled to season 2")
	check(c.sd() == 0 and c.weekday() == 0, "new season starts on a Monday")

	# 지난 시즌: 모든 리그 팀 22경기, 컵·대륙대회 우승팀 있음
	for key in old:
		var comp: Dictionary = old[key]
		if comp.kind == "league":
			for id in comp.table:
				check(comp.table[id].p == 22, "%s: 22 games" % key)
		else:
			check(comp.champion >= 0, "%s has champion" % key)
		if comp.kind == "cont":
			for id in comp.table:
				check(comp.table[id].p == 6, "%s: 6 league-phase games" % key)
			check(comp.rounds[6].size() == 4 and comp.rounds[8].size() == 2 and comp.rounds[10].size() == 1, "%s KO bracket 8-4-2" % key)
			# 8강은 리그 페이즈 상위 8팀
			var top8: Array = Comp.standings(comp.table).slice(0, 8)
			for g in comp.rounds[6]:
				check(g[0] in top8 and g[1] in top8, "%s QF from top 8" % key)
		if comp.kind == "cup":
			check(comp.rounds[0].size() == 8 and comp.rounds[1].size() == 8 and comp.rounds[4].size() == 1, "%s cup 16→8→1" % key)

	# 승강 + 대륙대회 진출 규칙 (나라 0으로 확인)
	var d1: Array = Comp.standings(old[SeasonScript.league_key(0, 1)].table)
	var d2: Array = Comp.standings(old[SeasonScript.league_key(0, 2)].table)
	for id in d1.slice(10):
		check(c.world.clubs[id].div == 2, "relegated")
	for id in d2.slice(0, 2):
		check(c.world.clubs[id].div == 1, "promoted")
	check(c.season.comps[SeasonScript.league_key(0, 1)].teams.has(d2[0]), "promoted team in new div1")
	for id in d1.slice(0, 2):
		check(id in c.season.comps.CL.teams, "top 2 → CL")
	for id in d1.slice(2, 4):
		check(id in c.season.comps.EL.teams, "3-4 → EL")
	check(not (d1[4] in c.season.comps.CL.teams or d1[4] in c.season.comps.EL.teams), "5th: no continental")
	var cup: Dictionary = c.season.comps.C0
	check(cup.byes.size() == 8 and d2[0] in cup.teams, "cup: promoted team plays round 1")

	# 내 기록이 남음 (경질 안 됐으면 목표 판정 기록)
	check(c.history.size() >= 1, "season history recorded")
	var _unused = [my_div, my_country]

	# 경질: 이사회 신뢰 바닥 → 무직, 주급 끊김, 실직 중 제의는 언젠가 옴
	var c2 = CareerScript.new(7)
	c2.take_offer(0)
	c2.board = CareerScript.SACK_AT + 1
	c2.press(2)  # 이사회 -2 → 경질선
	check(not c2.employed(), "sacked when board hits floor")
	var money_before: int = c2.money
	for i in 7 * 20:
		c2.sleep()
		if not c2.pending_offers.is_empty():
			break
	check(c2.money == money_before, "no salary while unemployed")
	check(not c2.pending_offers.is_empty(), "offer arrives while unemployed")

	# 경기 날 잠만 자면 코치가 대신 지휘 + 이사회 감점
	var c3 = CareerScript.new(1)
	c3.take_offer(0)
	while not c3.is_matchday():
		c3.sleep()
	var before: int = c3.board
	var sd: int = c3.sd()
	var msgs: Array = c3.sleep()
	check(c3.season.simmed.has(sd), "auto-played match")
	check(msgs.size() >= 2, "skip messages")
	check(c3.board <= before + 7 - 5, "board penalty applied")

	# 여러 시즌 연속 (승강 반복해도 리그 12팀 유지)
	var c4 = CareerScript.new(99)
	c4.take_offer(1)
	for s in 3:
		run_season(c4, "attack")
	for key in c4.season.comps:
		if key.begins_with("L"):
			check(c4.season.comps[key].teams.size() == 12, "%s still 12 after 3 seasons" % key)
	check(c4.season_no == 4, "3 seasons rolled")

	print("career tests: %s" % ("OK" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)
