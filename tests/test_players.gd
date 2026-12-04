extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_players.gd
## 선수 데이터(player_db): 결정성, 인원 수, 값 범위, 구단 전력 분포, 이름·국적, 시즌 넘김, 생성 시간·메모리 상한.

const WorldDB := preload("res://scripts/world_db.gd")
const PlayerDB := preload("res://scripts/player_db.gd")
const Defs := preload("res://scripts/player_roles.gd")
const Names := preload("res://scripts/player_names.gd")
const CareerScript := preload("res://scripts/career.gd")

var failed := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


## 선수 배열 전부가 범위 안인지 (생성 직후·시즌 넘김 뒤 둘 다)
func check_ranges(db, label: String) -> void:
	var lo := 255
	var hi := 0
	for v in db.attrs.slice(0, db.count * PlayerDB.NA):
		lo = mini(lo, v)
		hi = maxi(hi, v)
	check(lo >= 1 and hi <= 99, "%s: attrs in 1..99 (got %d..%d)" % [label, lo, hi])
	var bad := 0
	for i in db.count:
		if db.squad[i] == PlayerDB.Squad.RETIRED:
			continue
		var ok: bool = (
			db.age[i] >= 15
			and db.age[i] <= 42
			and db.potential[i] >= db.ovr[i]
			and db.height[i] >= 160
			and db.height[i] <= 205
			and db.pos_skill[i * PlayerDB.NP + db.main_pos[i]] >= 90
			and db.nation[i] < Names.NATIONS.size()
			and (db.nation2[i] == 255 or db.nation2[i] != db.nation[i])
			and db.looks[i * PlayerDB.LOOKS] <= 9
			and db.looks[i * PlayerDB.LOOKS + PlayerDB.Look.BUILD] <= 4
			and db.foot[i] <= 2
			and db.best_role[i] < Defs.ROLES.size()
			and (db.club[i] >= 0) == (db.squad[i] != PlayerDB.Squad.FREE)
			and (db.contract_years[i] == 0) == (db.squad[i] == PlayerDB.Squad.FREE)
			and db.wage[i] > 0
			and db.value[i] > 0
		)
		if not ok:
			bad += 1
	check(bad == 0, "%s: %d players with out-of-range values" % [label, bad])


func check_squads(db, label: String) -> void:
	var bad := 0
	for c in db.first_team.size():
		var n: int = db.first_team[c].size()
		var gk := 0
		for i in db.first_team[c]:
			gk += 1 if db.main_pos[i] == PlayerDB.Pos.GK else 0
		if n < 23 or n > 25 or gk < 1 or db.best_xi(c).size() != 11:
			bad += 1
	check(bad == 0, "%s: %d clubs with bad first team (23~25, GK, XI 11)" % [label, bad])


func _init() -> void:
	# 정의 데이터: 능력치 54개, 역할 69개, weights 키는 능력치 id·값 1~3
	check(Defs.ATTRS.size() == 54, "54 attributes")
	check(Defs.ROLES.size() == 69, "69 roles")
	var bad_keys := 0
	for r in Defs.ROLES:
		for id in r[3]:
			if not (id in Defs.ATTRS) or not (r[3][id] in [1, 2, 3]):
				bad_keys += 1
	check(bad_keys == 0, "role weights use attribute ids, 1..3")

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var world: Dictionary = WorldDB.generate(rng)
	var clubs: Array = world.clubs

	# 생성 시간·메모리 (선수 배열 바이트는 정확히 계산, 프로세스 정적 메모리 증가는 상한만)
	var mem0 := OS.get_static_memory_usage()
	var t0 := Time.get_ticks_usec()
	var db = PlayerDB.new()
	db.generate(clubs, 7)
	var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var mem_mb := (OS.get_static_memory_usage() - mem0) / 1048576.0
	var n: int = db.count
	var bytes: int = (
		db.attrs.size()
		+ db.pos_skill.size()
		+ db.personality.size()
		+ db.hidden.size()
		+ db.looks.size()
		+ n * 12
		+ (db.club.size() + db.name_code.size()) * 4
		+ (db.wage.size() + db.value.size()) * 8
	)
	print(
		(
			"players: %d, generate %.0f ms, arrays %.2f MB, static mem +%.2f MB"
			% [db.alive_count(), gen_ms, bytes / 1048576.0, mem_mb]
		)
	)
	check(gen_ms < 2000, "generate under 2 s (got %.0f ms)" % gen_ms)
	check(bytes < 2 * 1048576, "player arrays under 2 MB")
	check(mem_mb < 16, "static memory growth under 16 MB")

	# 경기 연결: 구단 1군에서 전술 슬롯별 선발 11명 (GK 칸엔 골키퍼, 11명 서로 다름)
	var tac := MatchTactics.build("wingback_352")
	var sq := MatchSquad.from_db(db, 0, tac)
	var gk_i := MatchSquad.idx("reflexes")
	var uniq := {}
	for a in sq:
		uniq[a] = true
	check(sq.size() == 11 and sq[0].size() == PlayerDB.NA, "from_db: 11 x 54")
	check(uniq.size() == 11, "from_db: 11 different players")
	check(sq[0][gk_i] > sq[5][gk_i] + 20, "from_db: GK slot gets a keeper")

	# 결정성: 같은 시드 → 같은 선수, 다른 시드 → 다름
	var db2 = PlayerDB.new()
	db2.generate(clubs, 7)
	check(
		(
			db2.attrs == db.attrs
			and db2.name_code == db.name_code
			and db2.looks == db.looks
			and db2.wage == db.wage
			and db2.club_strength == db.club_strength
		),
		"same seed → same players"
	)
	var db3 = PlayerDB.new()
	db3.generate(clubs, 8)
	check(
		db3.attrs != db.attrs and db3.name_code != db.name_code,
		"different seed → different players"
	)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 42
	var world2: Dictionary = WorldDB.generate(rng2)
	check(world2.players.attrs == world.players.attrs, "same world seed → same players")

	# 인원: 1군 23~25 + 유스 8~12 + 자유 계약 300 ≈ 7,000
	var free := 0
	var youth_bad := 0
	for i in n:
		free += 1 if db.squad[i] == PlayerDB.Squad.FREE else 0
	for c in clubs.size():
		var y: int = db.youth[c].size()
		youth_bad += 0 if y >= 8 and y <= 12 else 1
	check(n >= 6500 and n <= 7500, "about 7,000 players (got %d)" % n)
	check(free == PlayerDB.FREE_AGENTS, "300 free agents")
	check(youth_bad == 0, "youth 8~12 per club")
	check_squads(db, "gen")
	check_ranges(db, "gen")

	# 구단 전력 = 선수에서 계산, 원래 목표(strength)와 거의 같음 → 기존 밸런스 유지
	var sum_d := 0.0
	var max_d := 0.0
	var div_sum := {1: 0.0, 2: 0.0}
	var lv_sum := {0: 0.0, 5: 0.0}  # 잉글랜드 vs 터키 1부
	for c in clubs:
		var d: float = db.club_strength[c.id] - db.club_anchor[c.id]
		sum_d += absf(d)
		max_d = maxf(max_d, absf(d))
		div_sum[c.div] += db.club_strength[c.id]
		if c.div == 1 and lv_sum.has(c.country):
			lv_sum[c.country] += db.club_strength[c.id]
	print("strength vs target: mean |d| %.2f, max %.2f" % [sum_d / clubs.size(), max_d])
	check(sum_d / clubs.size() < 0.8 and max_d < 2.0, "team strength ≈ target strength")
	check(div_sum[1] / 96 > div_sum[2] / 96 + 6, "div 1 clearly stronger than div 2")
	check(lv_sum[0] > lv_sum[5], "England div 1 stronger than Turkey div 1")
	check(
		clubs[5].strength == roundi(world.players.club_strength[5]), "world strength from players"
	)
	var top := 0
	for i in n:
		top = maxi(top, db.ovr[i])
	check(top >= 80, "world-class players exist (best OVR %d)" % top)

	# 이름·국적: 차단 목록 없음, 거의 안 겹침, 나라 섞임, 소속국 비율, 이중 국적 약 10%
	var names := {}
	var blocked := 0
	var nations := {}
	var dual := 0
	var home := 0
	var first_n := 0
	for i in n:
		var nm: String = db.full_name(i)
		names[nm] = true
		blocked += 1 if Names.BLOCKLIST.has(nm) else 0
		nations[db.nation[i]] = true
		dual += 1 if db.nation2[i] != 255 else 0
		if db.squad[i] == PlayerDB.Squad.FIRST:
			first_n += 1
			home += 1 if db.nation[i] == db.club_country[db.club[i]] else 0
	print(
		(
			"names unique %d/%d, nations %d, dual %.1f%%, home %.1f%%"
			% [names.size(), n, nations.size(), dual * 100.0 / n, home * 100.0 / first_n]
		)
	)
	check(blocked == 0, "no blocklisted names")
	check(names.size() > n * 0.9, "names mostly unique")
	check(nations.size() >= 35, "nationalities mixed (35+)")
	check(dual > n * 0.05 and dual < n * 0.15, "dual nationality ~10%")
	check(home > first_n * 0.4 and home < first_n * 0.65, "home nationals ~50% of first team")

	# 외모 분포: 어느 한 값으로 쏠리지 않음 (피부·혈통·얼굴·눈·머리색·헤어·수염·체격, 키 폭)
	var look_max := [9, Names.HER_KEYS.size() - 1, 15, 5, 7, 23, 7, 4]
	var look_min_share := [0.02, 0.005, 0.03, 0.01, 0.001, 0.02, 0.01, 0.04]
	var look_max_share := [0.3, 0.6, 0.1, 0.5, 0.45, 0.15, 0.42, 0.4]
	for k in PlayerDB.LOOKS:
		var hist := []
		hist.resize(look_max[k] + 1)
		hist.fill(0)
		for i in n:
			hist[db.looks[i * PlayerDB.LOOKS + k]] += 1
		var lo_s: float = hist.min() / float(n)
		var hi_s: float = hist.max() / float(n)
		check(
			lo_s >= look_min_share[k] and hi_s <= look_max_share[k],
			"look %d spread (min %.3f, max %.3f)" % [k, lo_s, hi_s]
		)
	var hsum := 0.0
	var hsq := 0.0
	for i in n:
		hsum += db.height[i]
		hsq += db.height[i] * db.height[i]
	var hsd := sqrt(hsq / n - pow(hsum / n, 2))
	print("height mean %.1f sd %.1f" % [hsum / n, hsd])
	check(hsd >= 5.0, "heights vary (sd %.1f)" % hsd)
	# 국적과 외모·이름이 한 틀이 아님: 프랑스 국적 안에 혈통 3개 이상(각 5%+), 이름 언어가 나라 언어와 다른 선수 5%+
	var fr_her := {}
	var fr_n := 0
	var mixed_name := 0
	for i in n:
		var code: int = db.name_code[i]
		var lf: String = Names.LANG_KEYS[code >> 23 & 31]
		var ll: String = Names.LANG_KEYS[code >> 18 & 31]
		var nl: Array = Names.NATIONS[db.nation[i]].lang
		if not (lf in nl and ll in nl):
			mixed_name += 1
		if db.nation[i] == 4:
			fr_n += 1
			var hk: int = db.looks[i * PlayerDB.LOOKS + PlayerDB.Look.HERITAGE]
			fr_her[hk] = fr_her.get(hk, 0) + 1
	var fr_big := 0
	for hk in fr_her:
		fr_big += 1 if fr_her[hk] > fr_n * 0.05 else 0
	print(
		"immigrant-background names %.1f%%, France heritages %d" % [mixed_name * 100.0 / n, fr_big]
	)
	check(fr_big >= 3, "France: 3+ heritages")
	check(mixed_name > n * 0.05, "names mix languages (immigrant backgrounds)")

	# 시즌 넘김 5번: 시간, 인원 유지, 스쿼드 규칙, 전력이 세계 전체로 오르내리지 않음
	var max_ms := 0.0
	for s in 5:
		t0 = Time.get_ticks_usec()
		db.advance_season()
		max_ms = maxf(max_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	var drift := 0.0
	var mad := 0.0
	for c in clubs:
		var d: float = db.club_strength[c.id] - db.club_anchor[c.id]
		drift += d
		mad += absf(d)
	drift /= clubs.size()
	mad /= clubs.size()
	print("advance_season max %.0f ms, after 5: drift %.2f, mean |d| %.2f" % [max_ms, drift, mad])
	check(max_ms < 1500, "advance_season under 1.5 s")
	check(absf(drift) < 0.3 and mad < 2.5, "strength stable over seasons")
	check(db.alive_count() >= 6500 and db.alive_count() <= 7500, "population stable")
	check_squads(db, "season 5")
	check_ranges(db, "season 5")

	# 커리어 연결: 커리어 세계의 구단 전력 = 선수 계산값
	var car = CareerScript.new(3)
	check(
		car.strength(0) == roundi(car.world.players.club_strength[0]),
		"career strength from players"
	)

	print("players tests: %s" % ("OK" if failed == 0 else "%d FAILED" % failed))
	quit(1 if failed else 0)
