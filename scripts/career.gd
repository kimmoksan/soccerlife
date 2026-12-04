class_name Career
extends RefCounted
## 감독 커리어 로직 (UI 없음): 달력, 내 경기 상세 계산, 연봉, 이사회 신뢰·목표, 명성, 경질, 제의, 시즌 넘김.
## 세계(192팀)와 대회 일정은 season.gd, 데이터는 world_db.gd. 전부 가상 이름.
## 평판(4.3, 팬/언론/선수단/이사회·스폰서)은 아직 없음 — board/media 자리에 나중에 붙인다.

const WorldDB := preload("res://scripts/world_db.gd")
const SeasonScript := preload("res://scripts/season.gd")
const Comp := preload("res://scripts/competition.gd")
const LifeScript := preload("res://scripts/life.gd")

const WEEKDAYS := ["월", "화", "수", "목", "금", "토", "일"]
const SEASON_DAYS := SeasonScript.YEAR_WEEKS * 7  # 1년 = 휴식기 6주 + 경기 22주
const START_BOARD := 60
const SACK_GRACE := 6  # 부임 후 이 경기 수까지는 경질 없음
const CRISIS_LOSSES := 5  # 위기 트리거: 연패 수
const CRISIS_GAP := 4  # 위기 트리거: 목표보다 이만큼 이상 아래
const START_FAME := 10
const TACTICS := {
	"attack": {"name": "공격 앞으로", "for": 1.3, "against": 1.25},
	"balance": {"name": "균형", "for": 1.0, "against": 1.0},
	"defend": {"name": "잠그기", "for": 0.7, "against": 0.65},
}
const PRESS_ANSWERS := [
	{"text": "선수들이 잘해줬습니다. 공은 선수들에게 돌리겠습니다.", "media": 4, "board": 0},
	{"text": "준비한 대로 됐습니다. 다음 경기도 자신 있습니다.", "media": 1, "board": 2},
	{"text": "질문 수준이 좀 아쉽네요.", "media": -8, "board": -2},
]

var rng := RandomNumberGenerator.new()
var world: Dictionary  # {countries, clubs}
var season  # season.gd
var season_no := 1
var season_start := 1  # 이번 시즌 첫날(월요일)의 day
var day := 1
var club := -1  # -1 = 무직
var money := 0
var salary_year := 0
var win_bonus := 0
var fame := START_FAME  # 감독 명성 0~100: 받을 수 있는 제의와 이사회 기대치를 바꾼다
var target := 0  # 이사회 목표: 리그 N위 이내
var form := 0  # 이번 주 훈련 누적 (0~10), 경기 후 초기화
var trained_today := false
var played_today := false
var press_pending := false
var board := 50  # 이사회 신뢰 0~100
var media := 50  # 언론 관계 0~100
var last_result := {}
var pending_offers: Array = []  # [{club, salary, target}] — UI가 보여주고 take_offer/decline_offers
var history: Array = []  # 시즌·경질 기록 (나중에 평판·기사에 쓸 것)
var matches_in_job := 0
var loss_streak := 0
var life  # life.gd: 집·차·소비·평판 4그룹·스트레스·큰 이벤트 (돈은 money 하나)


func _init(seed_value := 0) -> void:
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()
	world = WorldDB.generate(rng)
	life = LifeScript.new(rng.seed)
	# 첫 시즌 시드·대륙대회 진출은 전력 순으로
	var orders := {}
	for c in world.countries.size():
		orders[c] = {1: _by_strength(c, 1), 2: _by_strength(c, 2)}
	_new_season(orders)
	day = 1 + (SeasonScript.OFF_WEEKS - 2) * 7  # shortcut: 첫 시즌은 개막 2주 전부터 시작 (휴식기 전부 보내면 지루함)
	pending_offers = start_offers()
	_plan_life()


# ---------- 달력 ----------


func weekday() -> int:
	return (day - 1) % 7


func weekday_name() -> String:
	return WEEKDAYS[weekday()]


func sd() -> int:
	return day - season_start


func employed() -> bool:
	return club >= 0


## 이적시장: 여름 휴식기 전체 + 겨울 창. (선수 단위 도입 후 실제 이적이 붙는다)
func transfer_window() -> bool:
	var week := sd() / 7 + 1
	var off: int = SeasonScript.OFF_WEEKS
	return week <= off or (week - off) in SeasonScript.WINTER_WINDOW


func off_season() -> bool:
	return sd() < SeasonScript.OFF_WEEKS * 7


func weekly_pay() -> int:
	return salary_year / 52


func todays_match() -> Dictionary:
	return season.fixture_for(sd(), club) if employed() else {}


func is_matchday() -> bool:
	return not played_today and not todays_match().is_empty()


## 다음 내 경기 (+ days: 며칠 뒤). 시즌에 남은 경기가 없으면 {}.
func next_match() -> Dictionary:
	if not employed():
		return {}
	var m: Dictionary = season.next_fixture(sd() + (1 if played_today else 0), club)
	if not m.is_empty():
		m.days = m.sd - sd()
		m.label = season.label(m.key, m.ri)
	return m


## 하루를 넘긴다. 일어난 일을 문장 목록으로 돌려준다.
func sleep() -> Array:
	var msgs := []
	var rested := not trained_today and not played_today and not is_matchday()
	if is_matchday():
		var r := play_match("balance")
		board = clampi(board - 5, 0, 100)
		msgs.append("감독이 경기장에 안 나타나 코치가 지휘했다. %s (이사회 -5)" % r.summary)
		msgs.append_array(r.sacked)
		msgs.append_array(_check_sack())
	season.sim_day(sd())
	if press_pending:
		press_pending = false
		media = clampi(media - 5, 0, 100)
		msgs.append("기자회견에 불참해서 언론 반응이 차가워졌다. (언론 -5)")
	day += 1
	trained_today = false
	played_today = false
	if sd() >= SEASON_DAYS:
		msgs.append_array(_end_season())
	if weekday() == 0:
		if employed():
			money += weekly_pay()
			life.ledger.income += weekly_pay()
			msgs.append("주급 %s 입금." % won(weekly_pay()))
		elif pending_offers.is_empty() and rng.randf() < 0.35:
			# shortcut: 실직 중 제의는 매주 35% 확률, 대기 기간·조건은 사용자 결정 필요
			pending_offers = _offers(false)
			if not pending_offers.is_empty():
				msgs.append("구단에서 감독 제의가 왔다!")
	msgs.append_array(life.on_day(self, rested))
	return msgs


# ---------- 훈련 / 경기 ----------


func train() -> bool:
	if trained_today or not employed():
		return false
	trained_today = true
	form = mini(form + 2, 10)
	return true


func strength(id: int) -> int:
	return world.clubs[id].strength


func club_name(id := -2) -> String:
	id = club if id == -2 else id
	return world.clubs[id].name if id >= 0 else "무직"


func our_strength(home: bool, neutral := false) -> int:
	return strength(club) + form + (0 if neutral else (4 if home else -2))


func play_match(tactic: String) -> Dictionary:
	var m := todays_match()
	var t: Dictionary = TACTICS[tactic]
	var ours := our_strength(m.home, m.neutral)
	var theirs := strength(m.opp)
	var gf := Comp.goals(rng, ours, theirs, t["for"])
	var ga := Comp.goals(rng, theirs, ours, t.against)
	season.sim_day(
		sd(), {"key": m.key, "ri": m.ri, "idx": m.idx, "score": [gf, ga] if m.home else [ga, gf]}
	)
	var winner: int = season.comps[m.key].results[m.ri][m.idx][2]

	var outcome := "draw"
	var actual := 0.5
	matches_in_job += 1
	loss_streak = loss_streak + 1 if gf < ga else 0
	if gf > ga:
		outcome = "win"
		actual = 1.0
		money += win_bonus
	elif gf < ga:
		outcome = "loss"
		actual = 0.0
	# 기대 대비 결과: 강팀에 진 건 덜, 약팀에 진 건 더 깎인다
	var expect := 1.0 / (1.0 + exp(-(ours - theirs) / 10.0))
	var board_delta := roundi((actual - expect) * 14.0)
	board = clampi(board + board_delta, 0, 100)
	played_today = true
	press_pending = true
	form = 0
	var label: String = {"win": "승리", "draw": "무승부", "loss": "패배"}[outcome]
	var ko := ""
	if winner >= 0:
		var final: bool = m.ri == season.comps[m.key].weeks.size() - 1
		ko = ("우승!" if final else "다음 라운드 진출!") if winner == club else "탈락."
	last_result = {
		"gf": gf,
		"ga": ga,
		"outcome": outcome,
		"opp": club_name(m.opp),
		"home": m.home,
		"board_delta": board_delta,
		"label": season.label(m.key, m.ri),
		"ko": ko,
		"others": season.round_lines(m.key, m.ri, club),
		"summary": "%s %d : %d %s (%s)" % [club_name(), gf, ga, club_name(m.opp), label],
	}
	life.on_match(outcome, loss_streak, sd())
	last_result.sacked = _check_sack()
	return last_result


# ---------- 기자회견 ----------


func press_question() -> String:
	match last_result.get("outcome", ""):
		"win":
			return "오늘 승리의 비결은 무엇이었나요?"
		"loss":
			return "오늘 패배, 책임은 누구에게 있다고 보십니까?"
	return "무승부, 만족하십니까?"


func press(answer: int) -> String:
	var a: Dictionary = PRESS_ANSWERS[answer]
	press_pending = false
	media = clampi(media + a.media, 0, 100)
	board = clampi(board + a.board, 0, 100)
	life.on_press(a.media, answer == 0)
	var msg := "언론 %+d · 이사회 %+d" % [a.media, a.board]
	var sacked := _check_sack()
	return msg if sacked.is_empty() else msg + "\n" + "\n".join(sacked)


# ---------- 순위 ----------


func league_key(id := -2) -> String:
	id = club if id == -2 else id
	return SeasonScript.league_key(world.clubs[id].country, world.clubs[id].div)


func standings_text() -> String:
	return season.table_text(league_key(), club) if employed() else ""


func position_of(id: int) -> int:
	return Comp.standings(season.comps[league_key(id)].table).find(id) + 1


func our_position() -> int:
	return position_of(club) if employed() else 0


func target_text(id := -2, t := -1) -> String:
	id = club if id == -2 else id
	t = target if t < 0 else t
	var div: int = world.clubs[id].div
	if div == 2 and t <= 2:
		return "%d위 이내 (승격)" % t
	if div == 1 and t >= 10:
		return "%d위 이내 (잔류)" % t
	return "%d위 이내" % t


# ---------- 이사회 기대치 · 제의 ----------


## 구단 현실: 리그 안에서 전력 순위와 예산 순위의 평균.
func realistic_rank(id: int) -> int:
	var mates: Array = season.comps[league_key(id)].teams
	var s_rank := 1
	var b_rank := 1
	for o in mates:
		if strength(o) > strength(id):
			s_rank += 1
		if world.clubs[o].budget > world.clubs[id].budget:
			b_rank += 1
	return roundi((s_rank + b_rank) / 2.0)


## 이사회 목표 순위. 범위는 구단 현실(realistic±1)이 정하고, 명성은 그 안에서 위로 당길 뿐.
func board_target(id: int) -> int:
	var r := realistic_rank(id)
	var t := clampi(r + 1 - fame / 25, maxi(1, r - 1), 12)
	return mini(t, 10) if world.clubs[id].div == 1 else t


## 이 명성 이상이어야 제의가 온다.
func required_fame(id: int) -> int:
	return clampi(int((strength(id) - 54) * 3.0), 0, 100)


func salary_for(id: int) -> int:
	# 예산의 5%, 명성이 높으면 조금 더. 100만 단위.
	var s: float = world.clubs[id].budget * 0.05 * (1.0 + fame / 200.0)
	return int(s / 1_000_000) * 1_000_000


func _offer(id: int) -> Dictionary:
	return {"club": id, "salary": salary_for(id), "target": board_target(id)}


## 게임 시작 제의 3개: 명성이 낮아도 받아주는 구단, 서로 다른 나라에서 (1부 하나는 꼭).
func start_offers() -> Array:
	var pool := []
	for c in world.clubs:
		if required_fame(c.id) <= START_FAME + 12:
			pool.append(c.id)
	WorldDB._shuffle(pool, rng)
	pool.sort_custom(func(a, b): return world.clubs[a].div < world.clubs[b].div)
	var picked := [pool[0]]
	WorldDB._shuffle(pool, rng)
	for id in pool:
		if (
			picked.size() < 3
			and picked.all(func(p): return world.clubs[p].country != world.clubs[id].country)
		):
			picked.append(id)
	return picked.map(func(id): return _offer(id))


## 시즌 말(up=true: 지금보다 비슷하거나 강한 구단) 또는 실직 중 제의.
func _offers(up: bool) -> Array:
	var pool := []
	for c in world.clubs:
		if (
			c.id != club
			and required_fame(c.id) <= fame
			and (not up or c.strength >= strength(club) - 2)
		):
			pool.append(c.id)
	pool.sort_custom(func(a, b): return strength(a) > strength(b))
	pool = pool.slice(0, 6)
	WorldDB._shuffle(pool, rng)
	return pool.slice(0, 2).map(func(id): return _offer(id))


func offer_text(o: Dictionary) -> String:
	var c: Dictionary = world.clubs[o.club]
	return (
		"%s — %s %d부 · %s · 연봉 %s · 목표 %s"
		% [
			c.name,
			world.countries[c.country].name,
			c.div,
			c.tier,
			won(o.salary),
			target_text(o.club, o.target)
		]
	)


func take_offer(i: int) -> String:
	var o: Dictionary = pending_offers[i]
	club = o.club
	salary_year = o.salary
	win_bonus = salary_year / 60
	var signing := salary_year / 15
	money += signing
	target = board_target(club)
	board = START_BOARD
	matches_in_job = 0
	loss_streak = 0
	form = 0
	press_pending = false
	pending_offers = []
	var life_msgs: Array = life.on_hire(self, club)
	return (
		(
			"%s 감독 부임! 연봉 %s, 계약금 %s 입금. 이사회 목표: 리그 %s"
			% [club_name(), won(salary_year), won(signing), target_text()]
		)
		+ "".join(life_msgs.map(func(m): return "\n" + m))
	)


func decline_offers() -> void:
	pending_offers = []


## 경질선 = 구단 인내심 (등급별 기본값 ±5 성향: 명문 35 · 강팀 25 · 중위 15 · 약팀 10).
func sack_line(id := -2) -> int:
	id = club if id == -2 else id
	return world.clubs[id].patience


## 부임 후 SACK_GRACE경기 유예. 그 뒤엔 신뢰 < 경질선, 또는 위기(연패 + 목표보다 한참 아래)면 경질.
func _check_sack() -> Array:
	if not employed() or matches_in_job < SACK_GRACE:
		return []
	var crisis := loss_streak >= CRISIS_LOSSES and our_position() >= target + CRISIS_GAP
	if board >= sack_line() and not crisis:
		return []
	var why := "%d연패에 리그 %d위" % [loss_streak, our_position()] if crisis else "신뢰 바닥"
	var msg := "이사회가 %s 감독 경질을 통보했다 (%s). (명성 -8)" % [club_name(), why]
	history.append({"season": season_no, "club": club, "sacked": true, "day": day})
	club = -1
	salary_year = 0
	win_bonus = 0
	press_pending = false
	fame = maxi(fame - 8, 0)
	life.on_sacked()
	return [msg]


# ---------- 시즌 넘김 ----------


func _end_season() -> Array:
	var msgs := ["── 시즌 %d 종료 ──" % season_no]
	var cs: Dictionary = season.comps
	# 1) 내 평가 (승강 전에)
	if employed():
		var pos := our_position()
		var div: int = world.clubs[club].div
		var df := 0
		var db := 0
		if pos <= target:
			df += 5 + (target - pos) * 2
			db += 10
			msgs.append("리그 %d위, 목표(%s) 달성!" % [pos, target_text()])
		else:
			df -= (pos - target) * 2
			db -= (pos - target) * 6
			msgs.append("리그 %d위, 목표(%s) 미달." % [pos, target_text()])
		if pos == 1:
			df += 12 if div == 1 else 5
			msgs.append("리그 우승!")
		if div == 2 and pos <= 2:
			df += 6
		if div == 1 and pos >= 11:
			df -= 6
		for key in cs:
			if cs[key].kind != "league" and cs[key].champion == club:
				df += {"CL": 18, "EL": 10}.get(key, 6)
				msgs.append("%s 우승!" % cs[key].name)
		fame = clampi(fame + df, 0, 100)
		board = clampi(board + db, 0, 100)
		msgs.append("명성 %+d · 이사회 %+d" % [df, db])
		history.append({"season": season_no, "club": club, "pos": pos, "target": target})
		msgs.append_array(_check_sack())

	# 2) 승강: 1부 11·12위 ↔ 2부 1·2위. 다음 시즌 시드·대륙대회 진출 결정
	var orders := {}
	var cl := []
	var el := []
	for c in world.countries.size():
		var d1: Array = Comp.standings(cs[SeasonScript.league_key(c, 1)].table)
		var d2: Array = Comp.standings(cs[SeasonScript.league_key(c, 2)].table)
		cl += d1.slice(0, 2)
		el += d1.slice(2, 4)
		for id in d1.slice(10):
			world.clubs[id].div = 2
		for id in d2.slice(0, 2):
			world.clubs[id].div = 1
		orders[c] = {1: d1.slice(0, 10) + d2.slice(0, 2), 2: d1.slice(10) + d2.slice(2)}
		if employed() and world.clubs[club].country == c:
			if club in d1.slice(10):
				msgs.append("2부로 강등됐다.")
			elif club in d2.slice(0, 2):
				msgs.append("1부로 승격했다!")
	# 3) 전력 변화: 선수 나이·성장·은퇴·영입(player_db) → 선수에서 전력 다시 계산
	world.players.advance_season()
	for c in world.clubs:
		c.strength = roundi(world.players.club_strength[c.id])

	season_no += 1
	season_start = day
	_new_season(orders, cl, el)
	_plan_life()
	msgs.append("여름 휴식기 %d주 시작 — 이적시장이 열렸다." % SeasonScript.OFF_WEEKS)
	if employed():
		target = board_target(club)
		msgs.append("시즌 %d 이사회 목표: 리그 %s" % [season_no, target_text()])
		pending_offers = _offers(true)
		if not pending_offers.is_empty():
			msgs.append("다른 구단에서 감독 제의가 왔다!")
	return msgs


func _new_season(orders: Dictionary, cl := [], el := []) -> void:
	if cl.is_empty():
		for c in orders:
			cl += orders[c][1].slice(0, 2)
			el += orders[c][1].slice(2, 4)
	season = SeasonScript.new(world, rng, orders, cl, el)


## 인생 시뮬 큰 이벤트 일정 (이적 창: 여름 휴식기 + 겨울 경기 11~12주)
func _plan_life() -> void:
	var off: int = SeasonScript.OFF_WEEKS
	var w: Array = SeasonScript.WINTER_WINDOW
	var windows := [[0, off * 7], [(off + w[0] - 1) * 7, (off + w[-1]) * 7]]
	life.plan_season(fame, SEASON_DAYS, windows, season_no)


func _by_strength(country: int, div: int) -> Array:
	var ids := []
	for c in world.clubs:
		if c.country == country and c.div == div:
			ids.append(c.id)
	ids.sort_custom(func(a, b): return strength(a) > strength(b))
	return ids


# 화폐 표시 (SPEC 0: 내부 값은 원 하나, 표시만 € / 원 / £)
# shortcut: 고정 환율, 실시간·연도별 환율이 필요해지면 교체
const CURRENCIES := {"KRW": ["₩", 1], "EUR": ["€", 1450], "GBP": ["£", 1700]}
const SETTINGS_PATH := "user://settings.cfg"
static var currency := ""


static func set_currency(code: String) -> void:
	if not CURRENCIES.has(code):
		return
	currency = code
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("display", "currency", code)
	cfg.save(SETTINGS_PATH)


static func won(v: int) -> String:
	if currency == "":
		var cfg := ConfigFile.new()
		currency = "KRW"
		if cfg.load(SETTINGS_PATH) == OK:
			currency = str(cfg.get_value("display", "currency", "KRW"))
		if not CURRENCIES.has(currency):
			currency = "KRW"
	var sym: String = CURRENCIES[currency][0]
	var s := str(absi(v) / int(CURRENCIES[currency][1]))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0 else "") + sym + s + out
