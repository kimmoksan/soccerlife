class_name Career
extends RefCounted
## 감독 커리어 로직 (UI 없음): 리그 일정, 경기 시뮬, 연봉, 이사회 신뢰, 언론 관계.
## 리그·구단은 전부 가상.

const WEEKDAYS := ["월", "화", "수", "목", "금", "토", "일"]
const MATCH_WEEKDAY := 5  # 토요일
const US := 0
const CLUBS := [
	{"name": "한강 유나이티드", "strength": 60},  # 우리 팀 (중소 구단)
	{"name": "부산 마린즈", "strength": 74},
	{"name": "인천 포트시티", "strength": 70},
	{"name": "울산 웨일스", "strength": 68},
	{"name": "대구 블레이즈", "strength": 65},
	{"name": "광주 썬더", "strength": 62},
	{"name": "대전 코메츠", "strength": 57},
	{"name": "제주 오렌지스", "strength": 54},
]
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
var day := 1
var money := 20_000_000        # 계약금
var salary_year := 300_000_000
var win_bonus := 5_000_000
var form := 0                  # 이번 주 훈련 누적 (0~10), 경기 후 초기화
var trained_today := false
var played_today := false
var press_pending := false
var board := 50                # 이사회 신뢰 0~100
var media := 50                # 언론 관계 0~100
var round_idx := 0
var fixtures: Array = []       # 라운드별 [[home, away], ...]
var table: Array = []          # 클럽별 {p, w, d, l, gf, ga, pts}
var last_result := {}


func _init(seed_value := 0) -> void:
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()
	for i in CLUBS.size():
		table.append({"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0})
	_make_fixtures()


# ---------- 달력 ----------

func weekday() -> int:
	return (day - 1) % 7


func weekday_name() -> String:
	return WEEKDAYS[weekday()]


func season_over() -> bool:
	return round_idx >= fixtures.size()


func is_matchday() -> bool:
	return weekday() == MATCH_WEEKDAY and not played_today and not season_over()


func days_to_match() -> int:
	return (MATCH_WEEKDAY - weekday() + 7) % 7


func weekly_pay() -> int:
	return salary_year / 52


## 하루를 넘긴다. 일어난 일을 문장 목록으로 돌려준다.
func sleep() -> Array:
	var msgs := []
	if is_matchday():
		var r := play_match("balance")
		board = clampi(board - 5, 0, 100)
		msgs.append("감독이 경기장에 안 나타나 코치가 지휘했다. %s (이사회 -5)" % r.summary)
	if press_pending:
		press_pending = false
		media = clampi(media - 5, 0, 100)
		msgs.append("기자회견에 불참해서 언론 반응이 차가워졌다. (언론 -5)")
	day += 1
	trained_today = false
	played_today = false
	if weekday() == 0:
		money += weekly_pay()
		msgs.append("주급 %s 입금." % won(weekly_pay()))
	return msgs


# ---------- 훈련 / 경기 ----------

func train() -> bool:
	if trained_today:
		return false
	trained_today = true
	form = mini(form + 2, 10)
	return true


func next_fixture() -> Dictionary:
	if season_over():
		return {}
	for g in fixtures[round_idx]:
		if g[0] == US:
			return {"opp": g[1], "home": true}
		if g[1] == US:
			return {"opp": g[0], "home": false}
	return {}


func our_strength(home: bool) -> int:
	return CLUBS[US].strength + form + (4 if home else -2)


func play_match(tactic: String) -> Dictionary:
	var fx := next_fixture()
	var t: Dictionary = TACTICS[tactic]
	var ours := our_strength(fx.home)
	var theirs: int = CLUBS[fx.opp].strength
	var gf := _poisson(1.35 * exp((ours - theirs) / 22.0) * t["for"])
	var ga := _poisson(1.35 * exp((theirs - ours) / 22.0) * t.against)
	if fx.home:
		_record(US, fx.opp, gf, ga)
	else:
		_record(fx.opp, US, ga, gf)
	var others := []
	for g in fixtures[round_idx]:
		if US in g:
			continue
		var hg := _poisson(1.35 * exp((CLUBS[g[0]].strength + 4 - CLUBS[g[1]].strength) / 22.0))
		var ag := _poisson(1.35 * exp((CLUBS[g[1]].strength - CLUBS[g[0]].strength - 4) / 22.0))
		_record(g[0], g[1], hg, ag)
		others.append("%s %d : %d %s" % [CLUBS[g[0]].name, hg, ag, CLUBS[g[1]].name])

	var outcome := "draw"
	var board_delta := 1
	if gf > ga:
		outcome = "win"
		board_delta = 6
		money += win_bonus
	elif gf < ga:
		outcome = "loss"
		board_delta = -7
	board = clampi(board + board_delta, 0, 100)
	round_idx += 1
	played_today = true
	press_pending = true
	form = 0
	var label: String = {"win": "승리", "draw": "무승부", "loss": "패배"}[outcome]
	last_result = {
		"gf": gf, "ga": ga, "outcome": outcome, "opp": CLUBS[fx.opp].name, "home": fx.home,
		"board_delta": board_delta, "others": others,
		"summary": "%s %d : %d %s (%s)" % [CLUBS[US].name, gf, ga, CLUBS[fx.opp].name, label],
	}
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
	return "언론 %+d · 이사회 %+d" % [a.media, a.board]


# ---------- 순위 ----------

func standings() -> Array:
	var idx := range(CLUBS.size())
	idx.sort_custom(func(a, b): return _rank_key(a) > _rank_key(b))
	return idx


func standings_text() -> String:
	var lines := []
	var pos := 1
	for i in standings():
		var t: Dictionary = table[i]
		var mark := "▶ " if i == US else "    "
		lines.append("%s%d. %s   %d점  (%d승 %d무 %d패, 득실 %+d)" % [mark, pos, CLUBS[i].name, t.pts, t.w, t.d, t.l, t.gf - t.ga])
		pos += 1
	return "\n".join(lines)


func our_position() -> int:
	return standings().find(US) + 1


# ---------- 내부 ----------

func _rank_key(i: int) -> int:
	var t: Dictionary = table[i]
	return t.pts * 1_000_000 + (t.gf - t.ga + 500) * 1000 + t.gf


func _record(h: int, a: int, hg: int, ag: int) -> void:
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


func _poisson(lam: float) -> int:
	var limit := exp(-lam)
	var k := -1
	var p := 1.0
	while p > limit:
		p *= rng.randf()
		k += 1
	return k


## 원형 방식 더블 라운드로빈: 8팀이면 14라운드.
func _make_fixtures() -> void:
	var n := CLUBS.size()
	var ids := range(n)
	var first_half := []
	for r in n - 1:
		var games := []
		for i in n / 2:
			var a: int = ids[i]
			var b: int = ids[n - 1 - i]
			games.append([a, b] if (r + i) % 2 == 0 else [b, a])
		first_half.append(games)
		ids.insert(1, ids.pop_back())
	fixtures = first_half.duplicate(true)
	for games in first_half:
		var rev := []
		for g in games:
			rev.append([g[1], g[0]])
		fixtures.append(rev)


static func won(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-₩" if v < 0 else "₩") + s + out
