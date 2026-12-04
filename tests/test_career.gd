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
	var saved: String = CareerScript.currency
	CareerScript.currency = "KRW"
	check(CareerScript.won(1200000) == "₩1,200,000", "won format")
	check(CareerScript.won(0) == "₩0", "won zero")
	CareerScript.currency = "EUR"
	check(CareerScript.won(1450000000) == "€1,000,000", "eur format")
	CareerScript.currency = "GBP"
	check(CareerScript.won(-1700000) == "-£1,000", "gbp negative")
	CareerScript.currency = saved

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
	check(
		c.season.comps.CL.teams.size() == 16 and c.season.comps.EL.teams.size() == 16,
		"16 per continental"
	)
	check(
		c.season.comps.CL.rounds.slice(0, 6).all(func(r): return r.size() == 8),
		"LP: 8 games per round"
	)
	# 리그 페이즈 포트 추첨: 6경기(홈 3), 다른 포트에서 2팀씩, 같은 나라·재대결 없음
	for key in ["CL", "EL"]:
		var lp: Dictionary = c.season.comps[key]
		var seeded: Array = lp.teams.duplicate()
		seeded.sort_custom(func(a, b): return c.strength(a) > c.strength(b))
		var pot := {}
		for i in 16:
			pot[seeded[i]] = i / 4
		var opps := {}
		var homes := {}
		for r in lp.rounds.slice(0, 6):
			var seen := {}
			for g in r:
				seen[g[0]] = true
				seen[g[1]] = true
				homes[g[0]] = homes.get(g[0], 0) + 1
				for side in [[g[0], g[1]], [g[1], g[0]]]:
					if not opps.has(side[0]):
						opps[side[0]] = []
					opps[side[0]].append(side[1])
				check(
					c.world.clubs[g[0]].country != c.world.clubs[g[1]].country,
					"%s LP: no same-country" % key
				)
			check(seen.size() == 16, "%s LP: all 16 each round" % key)
		for id in opps:
			var o: Array = opps[id]
			check(o.size() == 6 and homes.get(id, 0) == 3, "%s LP: 6 games, 3 home" % key)
			var per_pot := [0, 0, 0, 0]
			var uniq := {}
			for x in o:
				per_pot[pot[x]] += 1
				uniq[x] = true
			check(uniq.size() == 6, "%s LP: no rematch" % key)
			check(
				per_pot[pot[id]] == 0 and per_pot.count(2) == 3,
				"%s LP: 2 from each other pot" % key
			)

	# 달력: 개막 2주 전(휴식기)에 시작, 첫 경기는 휴식기 뒤, 휴식기엔 이적시장 열림
	check(c.off_season() and c.transfer_window(), "starts in off-season with window open")
	check(c.season.day_index.keys().min() >= SeasonScript.OFF_WEEKS * 7, "no matches in off-season")

	# 시작: 제의 3개 중 고르기 전엔 무직
	check(not c.employed() and c.pending_offers.size() == 3, "3 start offers, unemployed")
	var off_c := {}
	for o in c.pending_offers:
		off_c[c.world.clubs[o.club].country] = true
	check(off_c.size() == 3, "start offers from 3 countries")
	var msg: String = c.take_offer(0)
	check(c.employed() and c.money > 0 and msg.contains("부임"), "took job")
	check(c.target >= 1 and c.target <= 12, "board target set")

	# 이사회 목표: 명성이 높으면 위로 당기되 현실±1 범위 밖으로는 안 나간다
	var weakest: int = c.season.comps[c.league_key()].teams.reduce(
		func(a, b): return a if c.strength(a) < c.strength(b) else b
	)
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
	check(c.off_season() and c.transfer_window(), "new season opens with summer break + window")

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
			check(
				(
					comp.rounds[6].size() == 4
					and comp.rounds[8].size() == 2
					and comp.rounds[10].size() == 1
				),
				"%s KO bracket 8-4-2" % key
			)
			# 8강은 리그 페이즈 상위 8팀
			var top8: Array = Comp.standings(comp.table).slice(0, 8)
			for g in comp.rounds[6]:
				check(g[0] in top8 and g[1] in top8, "%s QF from top 8" % key)
		if comp.kind == "cup":
			check(
				(
					comp.rounds[0].size() == 8
					and comp.rounds[1].size() == 8
					and comp.rounds[4].size() == 1
				),
				"%s cup 16→8→1" % key
			)

	# 승강 + 대륙대회 진출 규칙 (나라 0으로 확인)
	var d1: Array = Comp.standings(old[SeasonScript.league_key(0, 1)].table)
	var d2: Array = Comp.standings(old[SeasonScript.league_key(0, 2)].table)
	for id in d1.slice(10):
		check(c.world.clubs[id].div == 2, "relegated")
	for id in d2.slice(0, 2):
		check(c.world.clubs[id].div == 1, "promoted")
	check(
		c.season.comps[SeasonScript.league_key(0, 1)].teams.has(d2[0]), "promoted team in new div1"
	)
	for id in d1.slice(0, 2):
		check(id in c.season.comps.CL.teams, "top 2 → CL")
	for id in d1.slice(2, 4):
		check(id in c.season.comps.EL.teams, "3-4 → EL")
	check(
		not (d1[4] in c.season.comps.CL.teams or d1[4] in c.season.comps.EL.teams),
		"5th: no continental"
	)
	var cup: Dictionary = c.season.comps.C0
	check(cup.byes.size() == 8 and d2[0] in cup.teams, "cup: promoted team plays round 1")

	# 내 기록이 남음 (경질 안 됐으면 목표 판정 기록)
	check(c.history.size() >= 1, "season history recorded")
	var _unused = [my_div, my_country]

	# 경질: 인내심은 등급별(명문 > 약팀), 부임 유예, 신뢰 < 경질선이면 무직, 위기 트리거
	var lines := {}
	for cl in c.world.clubs:
		lines[cl.tier] = lines.get(cl.tier, 0.0) + cl.patience
	var tiers := {}
	for cl in c.world.clubs:
		tiers[cl.tier] = tiers.get(cl.tier, 0) + 1
	check(
		lines["명문"] / tiers["명문"] > lines["약팀"] / tiers["약팀"], "big clubs less patient than small"
	)
	var c2 = CareerScript.new(7)
	c2.take_offer(0)
	c2.board = 0
	c2.press(1)
	check(c2.employed(), "grace period: no sack in first matches")
	c2.matches_in_job = CareerScript.SACK_GRACE
	c2.board = c2.sack_line() + 1
	c2.press(2)  # 이사회 -2 → 경질선 아래
	check(not c2.employed(), "sacked when board below club's line")
	var c5 = CareerScript.new(5)
	c5.take_offer(0)
	c5.matches_in_job = CareerScript.SACK_GRACE
	c5.loss_streak = CareerScript.CRISIS_LOSSES
	c5.target = 1
	c5.board = 90
	var pos_ok: bool = c5.our_position() >= c5.target + CareerScript.CRISIS_GAP
	c5.press(1)
	check(c5.employed() != pos_ok, "crisis trigger sacks even with high board")
	var money_before: int = c2.money
	var spent_before: int = c2.life.ledger.fixed + c2.life.ledger.spend
	for i in 7 * 20:
		c2.sleep()
		if not c2.pending_offers.is_empty():
			break
	var spent: int = c2.life.ledger.fixed + c2.life.ledger.spend - spent_before
	check(c2.money == money_before - spent, "no salary while unemployed (only fixed costs go out)")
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
