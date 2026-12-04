extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_life.gd
## 인생 시뮬(life.gd): 한 시즌 잔고·평판·스트레스, 고정 지출·연체, 물가, 평판 취향 반응, 반복 감소, 이벤트 빈도표, 결정성.

const CareerScript := preload("res://scripts/career.gd")
const LifeScript := preload("res://scripts/life.gd")

var failed := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


## 한 시즌: 경기 날엔 경기·기자회견, 평일엔 훈련, 일요일엔 쉬고, 주 1~2번 외식.
## 최대·최소 스트레스, 월 지출 횟수를 기록.
func run_season(c, meal := "bistro") -> Dictionary:
	var start: int = c.season_no
	var guard := 0
	var lo := 100.0
	var hi := 0.0
	while c.season_no == start and guard < 400:
		if c.is_matchday():
			c.play_match("balance")
			if c.press_pending:
				c.press(0)
		elif c.weekday() != 6:
			c.train()
		if c.weekday() == 4 or c.weekday() == 6:
			c.life.eat_out(c, meal)
		c.sleep()
		lo = minf(lo, c.life.stress)
		hi = maxf(hi, c.life.stress)
		guard += 1
	return {"lo": lo, "hi": hi}


func snapshot(c) -> Array:
	var l = c.life
	return [c.money, l.stress, l.rep.duplicate(), l.event_log.size(), l.arrears, c.board]


func _init() -> void:
	# 1) 검소한 생활로 한 시즌: 잔고가 남고, 평판·스트레스가 범위 안이고, 월 지출이 7번 나감
	var c = CareerScript.new(42)
	c.take_offer(0)
	check(not c.life.home.is_empty() and c.life.home.mode == "rent", "first home: rented")
	check(c.life.price_level > 0.3 and c.life.price_level < 2.5, "price level sane")
	var m0: int = c.money
	var month_cost: Dictionary = c.life.monthly_cost()
	var r := run_season(c)
	var l = c.life
	print(
		(
			"season 1: money %s → %s, income %s, fixed %s, spend %s, stress %.0f (%.0f~%.0f) %s, rep %s"
			% [
				c.won(m0),
				c.won(c.money),
				c.won(l.ledger.income),
				c.won(l.ledger.fixed),
				c.won(l.ledger.spend),
				l.stress,
				r.lo,
				r.hi,
				l.stage_name(),
				l.rep
			]
		)
	)
	check(c.season_no == 2, "season rolled")
	if c.employed():
		check(c.money > m0, "modest life on salary: money grows")
		check(l.arrears == 0, "modest life: no arrears")
	var months: int = l.day_count / LifeScript.MONTH_DAYS
	check(months >= 6, "monthly fixed costs 6+ times in first season (%d)" % months)
	check(l.ledger.fixed >= month_cost.rent * 6, "rent was charged")
	for g in l.rep:
		check(l.rep[g] >= 0 and l.rep[g] <= 100, "rep %s in range" % g)
	check(r.hi <= 100 and r.lo >= 0 and r.hi - r.lo > 3, "stress moves within 0..100")
	check(r.lo < 85, "stress not pinned at the limit with rest days")

	# 2) 결정성: 같은 시드·같은 행동 → 같은 결과
	var a = CareerScript.new(7)
	var b = CareerScript.new(7)
	a.take_offer(1)
	b.take_offer(1)
	run_season(a, "restaurant")
	run_season(b, "restaurant")
	check(snapshot(a) == snapshot(b), "deterministic life")
	check(a.life.schedule == b.life.schedule, "deterministic event schedule")

	# 3) 분수에 안 맞는 생활: 펜트하우스 월세 + 슈퍼카 리스 → 연체·스트레스·회수/강제 이사
	var x = CareerScript.new(11)
	x.take_offer(0)
	x.salary_year = 60_000_000  # 저연봉 감독
	x.win_bonus = 0
	x.money += 60_000_000  # 보증금·첫 리스료만 겨우
	x.life.move_home(x, 4, "rent")
	x.life.buy_car(x, 5, "lease")
	check(x.life.home.tier == 4 and x.life.car.tier == 5, "lavish contracts signed")
	var big: int = (
		x.life.monthly_cost().rent + x.life.monthly_cost().car + x.life.monthly_cost().dignity
	)
	check(big > x.weekly_pay() * 4, "lavish fixed costs exceed salary")
	var hi_stress := 0.0
	var defaulted := false
	for i in 7 * 20:
		if x.is_matchday():
			x.play_match("balance")
			x.press(0)
		elif x.weekday() != 6:
			x.train()
		for msg in x.sleep():
			defaulted = defaulted or msg.contains("회수") or msg.contains("정리")
		hi_stress = maxf(hi_stress, x.life.stress)
	print(
		(
			"lavish: money %s, arrears %s, stress max %.0f"
			% [x.won(x.money), x.won(x.life.arrears), hi_stress]
		)
	)
	check(hi_stress >= 60, "overspending → stress (지침+)")
	check(defaulted, "3 months overdue → car repossessed or forced move")

	# 4) 물가: 같은 집도 런던이 이스탄불 지방보다 비쌈
	var lon = LifeScript.new(1)
	lon.price_level = LifeScript.COUNTRY_PRICE[0] * LifeScript.CITY_PRICE["런던"]
	var tr = LifeScript.new(1)
	tr.price_level = LifeScript.COUNTRY_PRICE[5]
	check(
		lon.price(LifeScript.HOMES[1].month) > tr.price(LifeScript.HOMES[1].month) * 2,
		"London rent >> Turkey"
	)

	# 5) 평판 취향: 같은 사치가 서민 약팀 팬에겐 −, 명문 이사회에겐 +
	var poor := {"id": 1, "tier": "약팀", "city": "x", "country": 0}
	var rich := {"id": 2, "tier": "명문", "city": "x", "country": 0}
	var lp = LifeScript.new(3)
	lp._set_prefs(poor)
	var lr = LifeScript.new(3)
	lr._set_prefs(rich)
	var lux: Array = LifeScript.CARS[5].pos
	var fans_poor: float = lp.closeness(lux, lp.prefs.fans)
	var board_rich: float = lr.closeness(lux, lr.prefs.board)
	check(fans_poor < 0, "supercar: small-club fans dislike (%.2f)" % fans_poor)
	check(board_rich > fans_poor + 0.3, "big-club board likes it more (%.2f)" % board_rich)
	var cheap: Array = LifeScript.MEALS.gukbap.pos
	check(lp.closeness(cheap, lp.prefs.fans) > fans_poor, "gukbap fits working-class fans better")

	# 6) 반복 감소: 같은 외식을 연달아 하면 덜 풀림, 다른 걸 하면 다시 잘 풀림
	var ld = LifeScript.new(5)
	ld.stress = 90.0
	var r1: float = ld._relieve("meal_bistro", 7.0, [0, 0, 0])
	var r2: float = ld._relieve("meal_bistro", 7.0, [0, 0, 0])
	var r3: float = ld._relieve("meal_bistro", 7.0, [0, 0, 0])
	var r4: float = ld._relieve("meal_pub", 7.0, [0, 0, 0])
	check(r1 > r2 and r2 > r3, "repetition reduces relief")
	check(r4 > r3 * 1.5, "variety restores relief")
	# 성격: 예민형은 스트레스가 더 쌓이고 한계에서 카리스마↓, 강성형은 카리스마↑ 공감↓
	var soft = LifeScript.new(5)
	soft.personality.tough = -1.0
	var hard = LifeScript.new(5)
	hard.personality.tough = 1.0
	soft.stress = 20.0
	hard.stress = 20.0
	soft.add_stress(10.0)
	hard.add_stress(10.0)
	check(soft.stress > hard.stress, "sensitive gains more stress")
	soft.stress = 95.0
	hard.stress = 95.0
	check(soft.effective_charisma() < soft.charisma, "sensitive: charisma drops at limit")
	check(
		hard.effective_charisma() > hard.charisma and hard.effective_empathy() < hard.empathy,
		"tough: charisma up, empathy down"
	)
	check(soft.stage() == 3 and LifeScript.new(1).stage() == 0, "4 stages")
	# 패배·연패 → 스트레스
	var lm = LifeScript.new(9)
	var s0: float = lm.stress
	for k in 4:
		lm.on_match("loss", k + 1, k * 7)
	check(lm.stress > s0 + 20, "loss streak → stress")

	# 7) 이벤트 빈도표: 30시즌 일정 → 시즌당 횟수가 표 범위, 쿨타임 지킴
	var le = LifeScript.new(21)
	var counts := {}
	var gap_bad := 0
	var windows := [[0, 42], [112, 126]]
	for sno in 30:
		le.plan_season(40 if sno < 15 else 70, 196, windows, sno)
		var per := {}
		var last := {}
		for ev in le.schedule:
			per[ev.kind] = per.get(ev.kind, 0) + 1
			var gap: int = LifeScript.EVENTS[ev.kind].get("gap", 0)
			if last.has(ev.kind) and ev.day - last[ev.kind] < gap:
				gap_bad += 1
			last[ev.kind] = ev.day
			if ev.kind == "secret_meeting":
				check(
					windows.any(func(w): return ev.day >= w[0] and ev.day < w[1]),
					"secret meeting only in windows"
				)
		for kind in LifeScript.EVENTS:
			if not counts.has(kind):
				counts[kind] = []
			counts[kind].append(per.get(kind, 0))
	check(gap_bad == 0, "cooldowns respected")
	for kind in ["celeb_party", "awards", "managers_meetup", "scandal"]:
		var e: Dictionary = LifeScript.EVENTS[kind]
		check(
			counts[kind].min() >= e.min and counts[kind].max() <= e.max,
			(
				"%s per season in %d..%d (got %d..%d)"
				% [kind, e.min, e.max, counts[kind].min(), counts[kind].max()]
			)
		)
	check(counts.team_dinner.min() >= 2 and counts.team_dinner.max() <= 3, "team dinner 2~3")
	check(
		counts.gala.slice(0, 15).min() >= 6 and counts.gala.slice(15).min() >= 12,
		"gala monthly (2 at fame 60+)"
	)
	var sc: int = counts.scandal.reduce(func(s, v): return s + v, 0)
	check(sc > 3 and sc < 20, "scandal rare (%d in 30 seasons)" % sc)
	# 실제 시즌에서 발생: 큰 이벤트가 기록되고 갈라는 매달
	check(c.life.events_in_season(1, "gala") >= 5, "gala happened monthly in the played season")

	# 8) 도시 사건: 벌금은 잔고에서, 보행자 사고는 스캔들
	var ci = CareerScript.new(13)
	ci.take_offer(0)
	var before: int = ci.money
	var media0: float = ci.life.rep.media
	ci.life.on_incident(ci, "speeding", 120_000)
	check(ci.money == before - 120_000, "fine paid from balance")
	ci.life.on_incident(ci, "pedestrian", 1_000_000)
	check(ci.life.rep.media < media0 - 8, "pedestrian accident → scandal")

	print("life tests: %s" % ("OK" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)
