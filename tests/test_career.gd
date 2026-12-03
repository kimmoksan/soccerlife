extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_career.gd

const CareerScript := preload("res://scripts/career.gd")
var failed := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


func _init() -> void:
	var c = CareerScript.new(42)
	# 일정: 14라운드, 라운드마다 8팀 전부 한 번씩, 모든 맞대결 정확히 2번
	check(c.fixtures.size() == 14, "14 rounds")
	var pairs := {}
	for games in c.fixtures:
		var seen := {}
		for g in games:
			seen[g[0]] = true
			seen[g[1]] = true
			var k := "%d-%d" % [mini(g[0], g[1]), maxi(g[0], g[1])]
			pairs[k] = pairs.get(k, 0) + 1
		check(seen.size() == 8, "each club once per round")
	check(pairs.size() == 28, "28 pairings")
	for k in pairs:
		check(pairs[k] == 2, "pair %s twice" % k)

	check(CareerScript.won(1200000) == "₩1,200,000", "won format")
	check(CareerScript.won(0) == "₩0", "won zero")
	check(c.weekday_name() == "월", "day1 monday")

	# 한 시즌 끝까지: 평일 훈련, 토요일 경기 + 기자회견
	var start_money: int = c.money
	var guard := 0
	while not c.season_over() and guard < 200:
		if c.is_matchday():
			var r: Dictionary = c.play_match("balance")
			check(r.gf >= 0 and r.ga >= 0, "goals non-negative")
			check(c.press_pending, "press pending after match")
			c.press(0)
		else:
			c.train()
		c.sleep()
		guard += 1
	check(c.season_over(), "season finished")
	var pts := 0
	var games := 0
	for t in c.table:
		check(t.p == 14, "every club played 14")
		check(t.w + t.d + t.l == 14, "w+d+l == 14")
		pts += t.pts
		games += t.p
	check(games == 112, "112 club-games")
	check(pts >= 56 * 2 and pts <= 56 * 3, "points total in range")
	check(c.money > start_money, "salary paid")
	check(c.our_position() >= 1 and c.our_position() <= 8, "position valid")

	# 경기 날 잠만 자면 코치가 대신 지휘 + 이사회 감점
	var c2 = CareerScript.new(1)
	c2.day = 6
	var before: int = c2.board
	var msgs: Array = c2.sleep()
	check(c2.round_idx == 1, "auto-played match")
	check(msgs.size() >= 2, "skip messages")
	check(c2.board <= before + 6 - 5, "board penalty applied")

	print("career tests: %s" % ("OK" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)
