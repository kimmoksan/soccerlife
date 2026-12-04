extends RefCounted
## 인생 시뮬 1차 (SPEC 4.3, UI 없는 로직): 집·차·옷·외식, 고정 지출·연체, 평판 4그룹 × 취향 3축,
## 스트레스(원인·푸는 법·반복 감소·4단계·성격 반응), 큰 이벤트 빈도표(쿨타임).
## 돈은 career.money 하나만 쓴다: 돈이 움직이는 함수는 career(c)를 인자로 받는다(서로 참조하면 RefCounted 순환).
## 가격·수치는 전부 임시 추천안(SPEC 4.3 "가격·수치는 임시"). 기준 화폐는 원, 물가 1.0 = 프랑스 중간 도시.

# ---------- 취향 3축 ----------
# 각 축 -1~1: LAVISH(검소 -1 ↔ 화려 +1) · GLOBAL(지역 -1 ↔ 글로벌 +1) · PUBLIC(비공개 -1 ↔ 공개 +1)
enum Axis { LAVISH, GLOBAL, PUBLIC }
const GROUPS := ["fans", "media", "squad", "board"]  # 팬 / 언론 / 선수단 / 이사회·스폰서
const GROUP_NAMES := {"fans": "팬", "media": "언론", "squad": "선수단", "board": "이사회·스폰서"}
const STAGES := ["여유", "보통", "지침", "한계"]
const MONTH_DAYS := 28  # 고정 지출 주기 (게임 달력 4주)

# ---------- 물가 ----------
## 나라 물가(world_db.COUNTRIES 순서) × 큰 도시 보정. shortcut: 임시 추천안, 실제 통계로 바꿀 수 있음
const COUNTRY_PRICE := [1.15, 0.85, 0.95, 0.9, 1.0, 0.45, 0.7, 1.05]
const CITY_PRICE := {
	"런던": 1.5,
	"파리": 1.35,
	"암스테르담": 1.3,
	"뮌헨": 1.25,
	"밀라노": 1.2,
	"이스탄불": 1.25,
	"마드리드": 1.15,
	"바르셀로나": 1.15,
	"리스본": 1.15,
	"로마": 1.1,
	"함부르크": 1.1,
	"프랑크푸르트": 1.1,
	"맨체스터": 1.05,
}

# ---------- 소비 항목 (가격은 물가 1.0 기준, 원) ----------
## 집: 월세(month), 매매가(price). 전세 = 매매가 60% 보증금 + 관리비만(유럽엔 전세가 없어 '큰 보증금 임대'로 해석, 임시 결정)
const HOMES := [
	{
		"name": "원룸",
		"month": 1_400_000,
		"price": 280_000_000,
		"pos": [-0.9, -0.5, -0.6],
		"sleep": 0.2
	},
	{
		"name": "아파트",
		"month": 2_600_000,
		"price": 550_000_000,
		"pos": [-0.3, -0.2, -0.3],
		"sleep": 0.35
	},
	{
		"name": "고급 아파트",
		"month": 5_000_000,
		"price": 1_200_000_000,
		"pos": [0.4, 0.2, 0.1],
		"sleep": 0.5
	},
	{
		"name": "단독주택",
		"month": 8_000_000,
		"price": 2_000_000_000,
		"pos": [0.5, -0.3, -0.5],
		"sleep": 0.65
	},
	{
		"name": "펜트하우스",
		"month": 15_000_000,
		"price": 4_000_000_000,
		"pos": [1.0, 0.6, 0.7],
		"sleep": 0.75
	},
]
## 차: local = 그 나라 브랜드 느낌(지역 축), upkeep = 월 보험·연료·정비(품위 유지비에 포함)
const CARS := [
	{"name": "소형차", "price": 25_000_000, "pos": [-0.9, -0.6, -0.5], "upkeep": 200_000},
	{"name": "중형 세단", "price": 45_000_000, "pos": [-0.4, -0.5, -0.3], "upkeep": 300_000},
	{"name": "수입 세단", "price": 90_000_000, "pos": [0.3, 0.5, 0.0], "upkeep": 600_000},
	{"name": "고급 SUV", "price": 130_000_000, "pos": [0.5, 0.4, 0.2], "upkeep": 900_000},
	{"name": "스포츠카", "price": 300_000_000, "pos": [0.9, 0.6, 0.8], "upkeep": 2_000_000},
	{"name": "슈퍼카", "price": 600_000_000, "pos": [1.0, 0.8, 1.0], "upkeep": 4_000_000},
]
## 옷(옷장 등급): 한 번 사면 등급 유지, upkeep = 월 품위 유지비
const CLOTHES := [
	{"name": "캐주얼", "price": 1_000_000, "pos": [-0.8, -0.4, -0.4], "upkeep": 100_000},
	{"name": "단정한 옷", "price": 3_000_000, "pos": [-0.3, -0.2, -0.2], "upkeep": 300_000},
	{"name": "정장", "price": 8_000_000, "pos": [0.1, 0.0, 0.0], "upkeep": 700_000},
	{"name": "브랜드 정장", "price": 20_000_000, "pos": [0.5, 0.5, 0.3], "upkeep": 1_500_000},
	{"name": "명품", "price": 50_000_000, "pos": [1.0, 0.8, 0.6], "upkeep": 3_500_000},
]
## 외식: relief = 스트레스 완화 기본값, seen = 남 눈에 띌 확률(평판 반영)
const MEALS := {
	"gukbap":
	{"name": "동네 국밥집", "price": 15_000, "pos": [-1.0, -0.9, -0.7], "relief": 5.0, "seen": 0.3},
	"bistro":
	{"name": "단골 비스트로", "price": 45_000, "pos": [-0.3, -0.6, -0.4], "relief": 7.0, "seen": 0.3},
	"restaurant":
	{"name": "레스토랑", "price": 120_000, "pos": [0.3, 0.2, 0.0], "relief": 8.0, "seen": 0.4},
	"fine":
	{"name": "파인다이닝", "price": 400_000, "pos": [1.0, 0.6, 0.5], "relief": 11.0, "seen": 0.6},
	"pub": {"name": "술집", "price": 60_000, "pos": [-0.2, -0.4, 0.2], "relief": 9.0, "seen": 0.5},
}
const LEASE_MONTHS := 36
const INSTALL_MONTHS := 36
const INSTALL_RATE := 0.06  # 연 이자
const LEASE_RATE := 0.022  # 차값 대비 월 리스료
const LATE_FEE := 0.05  # 연체 가산
const SELL_RATE := 0.95  # 집 팔 때 (수수료)

# ---------- 큰 이벤트 빈도표 (SPEC 4.3 기본값, 시즌 = 게임 1년) ----------
## min/max = 시즌당 횟수, gap = 같은 이벤트 쿨타임(일). monthly는 4주마다 한 번(명성 높으면 두 번).
const EVENTS := {
	"team_dinner": {"name": "선수단 회식", "min": 2, "max": 3, "gap": 28},
	"gala": {"name": "스폰서·자선 갈라 초대", "monthly": true, "gap": 7},
	"celeb_party": {"name": "셀럽 파티", "min": 1, "max": 3, "gap": 28},
	"awards": {"name": "시상식", "min": 1, "max": 2, "gap": 42},
	"managers_meetup": {"name": "감독 모임·세미나", "min": 2, "max": 3, "gap": 35},
	"secret_meeting": {"name": "다른 구단 관계자 비밀 만남", "window": true, "gap": 7},
	"scandal": {"name": "스캔들급 사건", "min": 0, "max": 1, "gap": 112},
	"housewarming": {"name": "집들이", "on_move": true},
}
## 이벤트 기본 효과 (기본 참석. shortcut: 참석 여부·대화는 오픈월드·대화 시스템이 생기면 고름)
const EVENT_FX := {
	"team_dinner": {"rep": {"squad": 4.0}, "stress": -4.0, "cost": 2_000_000},
	"gala": {"rep": {"board": 2.0, "media": 1.0}, "stress": -2.0, "cost": 0},
	"celeb_party": {"rep": {"media": 2.0}, "stress": -5.0, "cost": 0, "pos": [0.8, 0.7, 1.0]},
	"awards": {"rep": {"media": 2.0, "board": 1.0}, "stress": -2.0, "cost": 0},
	"managers_meetup": {"rep": {}, "stress": -3.0, "cost": 500_000},
	"secret_meeting": {"rep": {}, "stress": 1.0, "cost": 0},
	"scandal": {"rep": {"media": -10.0, "fans": -6.0, "board": -5.0}, "stress": 15.0, "cost": 0},
	"housewarming": {"rep": {"squad": 2.0}, "stress": -3.0, "cost": 1_500_000},
}

# ---------- 상태 ----------
var rng := RandomNumberGenerator.new()
var rep := {"fans": 50.0, "media": 50.0, "squad": 50.0, "board": 50.0}  # 0~100, 그룹별 수치는 보여줌
var prefs := {}  # 그룹 → [3축 기준점] (숨김: 반응·기사로 눈치채게)
var stress := 20.0  # 0~100, 화면엔 4단계만
## 감독 성격 5축 -1~1 (SPEC 4.3): 예민(-)↔강성(+) / 엄격(-)↔온화(+) / 원칙(-)↔유연(+) / 내향(-)↔외향(+) / 겸손(-)↔자신만만(+)
var personality := {"tough": 0.0, "gentle": 0.0, "flexible": 0.0, "extro": 0.0, "confident": 0.0}
var taste := [0.0, 0.0, 0.0]  # 감독 본인 취향 3축 (스트레스 푸는 효율)
var charisma := 50.0  # 기본값 (성장은 2차)
var empathy := 50.0

var price_level := 1.0
var city := ""
var country := -1
var home := {}  # {} = 집 없음(호텔/구단 숙소) | {tier, mode: rent|jeonse|own, deposit, paid}
var car := {}  # {} | {tier, mode: cash|install|lease, months_left, monthly, debt}
var clothes := 0
var arrears := 0  # 밀린 돈 (원)
var overdue_months := 0  # 연속 연체 달 수
var day_count := 0  # 인생 시뮬이 지난 날 수 (월 지출·이벤트 기준)
var work_streak := 0  # 쉬는 날 없이 일한 날
var last_match_day := -99
var recent := {}  # 활동 → [최근 사용한 날들] (반복 감소)
var schedule := []  # 이번 시즌 큰 이벤트 [{day, kind}] (시즌 시작 기준 sd)
var event_log := []  # [{season, sd, kind}]
var season_no := 0
var ledger := {"income": 0, "fixed": 0, "spend": 0, "fines": 0}  # 시즌 누적 (확인용)


func _init(seed_value := 0) -> void:
	rng.seed = hash([seed_value, "life"])
	taste = [rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)]


# ---------- 구단·도시 ----------


## 부임: 그 구단 기준점으로 평판 그룹을 다시 세팅, 다른 도시면 집 정리 후 원룸 월세로 시작
func on_hire(c, club_id: int) -> Array:
	var cl: Dictionary = c.world.clubs[club_id]
	var msgs := []
	_set_prefs(cl)
	for g in ["fans", "squad", "board"]:
		rep[g] = lerpf(rep[g], 50.0, 0.75)  # 새 구단은 거의 새로 시작 (언론은 이어짐)
	if cl.city != city:
		if not home.is_empty():
			msgs.append(_leave_home(c))
		city = cl.city
		country = cl.country
		price_level = COUNTRY_PRICE[country] * CITY_PRICE.get(city, 1.0)
		msgs.append(move_home(c, 0, "rent"))  # shortcut: 첫 집은 자동으로 원룸 월세, 집 고르기 UI가 생기면 바꿈
	return msgs


## 구단 성격 → 그룹 기준점. 화려함(glam) = 등급, 팬 형편(wealth) = 구단·도시마다 시드로 (노동자 도시 ↔ 부자 동네)
func _set_prefs(cl: Dictionary) -> void:
	var glam: float = {"명문": 1.0, "강팀": 0.6, "중위": 0.3, "약팀": 0.0}.get(cl.tier, 0.3)
	var r := RandomNumberGenerator.new()
	r.seed = hash([rng.seed, cl.id])
	var wealth := r.randf_range(-1.0, 1.0)
	var j := func(): return r.randf_range(-0.2, 0.2)  # 구단마다 조금씩 다름
	prefs = {
		"fans":
		[
			-0.6 + glam * 0.6 + wealth * 0.4 + j.call(),
			-0.7 + glam * 0.4 + j.call(),
			-0.1 + glam * 0.3 + j.call()
		],
		"media": [0.2 + j.call(), 0.2 + j.call(), 0.8 + j.call()],
		"squad": [0.1 + glam * 0.3 + j.call(), 0.3 + j.call(), -0.3 + j.call()],
		"board":
		[-0.4 + glam * 1.0 + j.call(), -0.2 + glam * 0.7 + j.call(), -0.2 + glam * 0.3 + j.call()],
	}
	for g in prefs:
		for k in 3:
			prefs[g][k] = clampf(prefs[g][k], -1.0, 1.0)


func price(base: int) -> int:
	return int(base * price_level)


# ---------- 평판 ----------


## 기준점에 가까우면 +, 멀면 −. 1.0 = 같은 자리, −1.0 = 아주 멂 (3축 거리 최대 2√3)
func closeness(a: Array, b: Array) -> float:
	var d := 0.0
	for k in 3:
		d += (a[k] - b[k]) * (a[k] - b[k])
	return clampf(1.0 - sqrt(d) / 1.4, -1.0, 1.0)


func _react(pos: Array, impact: float) -> void:
	for g in GROUPS:
		add_rep(g, impact * closeness(pos, prefs.get(g, [0.0, 0.0, 0.0])))


func add_rep(group: String, d: float) -> void:
	rep[group] = clampf(rep[group] + d, 0.0, 100.0)


## 지금 생활 모습 = 가진 것(집·차·옷)의 가중 평균. 매달 각 그룹이 조금씩 반응
func lifestyle() -> Array:
	var items := []
	if not home.is_empty():
		items.append([HOMES[home.tier].pos, 2.0])
	if not car.is_empty():
		items.append([CARS[car.tier].pos, 1.5])
	items.append([CLOTHES[clothes].pos, 1.0])
	var s := [0.0, 0.0, 0.0]
	var w := 0.0
	for it in items:
		for k in 3:
			s[k] += it[0][k] * it[1]
		w += it[1]
	return s.map(func(v): return v / w)


# ---------- 스트레스 ----------


## 원인별로 쌓임. 성격: 예민할수록 더 쌓임(×1.25), 강성일수록 덜(×0.8)
func add_stress(d: float) -> void:
	if d > 0:
		d *= 1.0 - personality.tough * 0.22
	stress = clampf(stress + d, 0.0, 100.0)


func stage() -> int:
	return 0 if stress < 30 else (1 if stress < 60 else (2 if stress < 85 else 3))


func stage_name() -> String:
	return STAGES[stage()]


## 푸는 활동: 같은 활동을 최근 14일 안에 했으면 0.65배씩 줄어듦, 감독 취향과 맞을수록 잘 풀림
func _relieve(activity: String, base: float, pos: Array) -> float:
	var days: Array = recent.get(activity, []).filter(func(dd): return day_count - dd < 14)
	var amount := base * pow(0.65, days.size()) * (0.7 + 0.3 * closeness(pos, taste))
	days.append(day_count)
	recent[activity] = days
	add_stress(-amount)
	return amount


## 스트레스가 높을 때 감독 능력치 (SPEC 4.3): 예민형은 카리스마 하락, 강성형은 카리스마↑ 공감↓
func effective_charisma() -> float:
	var over := maxf(0.0, stress - 60.0) / 40.0  # 지침부터
	if personality.tough < 0:
		return charisma - over * 15.0 * -personality.tough
	return charisma + over * 8.0 * personality.tough


func effective_empathy() -> float:
	var over := maxf(0.0, stress - 60.0) / 40.0
	return empathy - over * 15.0 * maxf(0.0, personality.tough)


# ---------- 커리어 훅 ----------


## 경기 결과. 패배·연패는 스트레스, 주중 경기 3일 안 연속이면 빡빡한 일정 스트레스
func on_match(outcome: String, loss_streak: int, sd: int) -> void:
	match outcome:
		"win":
			add_stress(-3.0)
			add_rep("fans", 1.5)
			add_rep("squad", 0.5)
		"draw":
			add_stress(1.0)
		"loss":
			add_stress(5.0 + mini(loss_streak - 1, 4) * 2.0)
			add_rep("fans", -1.5)
	if sd - last_match_day <= 3:
		add_stress(2.0)
	last_match_day = sd
	work_streak += 1


## 기자회견 답변 → 언론 평판, 선수 탓/칭찬 → 선수단
func on_press(media_delta: int, praised_players: bool) -> void:
	add_rep("media", media_delta * 0.25)
	if praised_players:
		add_rep("squad", 0.4)
	if media_delta < 0:
		add_stress(2.0)


func on_sacked() -> void:
	add_stress(25.0)
	add_rep("board", -10.0)


## 하루 끝(career.sleep). 쉬는 날·연속 근무·경질 위기·언론 공격·잔고 부족, 집에서 자는 회복, 월 지출, 큰 이벤트
func on_day(c, rested: bool) -> Array:
	var msgs := []
	day_count += 1
	if rested:
		work_streak = 0
		add_stress(-2.0)
	elif c.employed():
		work_streak += 1
		if work_streak > 6:
			add_stress(1.0)
	if c.employed() and not c.off_season():
		add_stress(0.5)  # 시즌 중 일상 압박
	if c.employed() and c.board < c.sack_line() + 12:
		add_stress(1.5)  # 경질 위기
	if rep.media < 30:
		add_stress(0.5)
	if c.money < 0 or arrears > 0:
		add_stress(2.5)  # 잔고 부족·연체
	add_stress(-(HOMES[home.tier].sleep if not home.is_empty() else 0.1))
	if day_count % MONTH_DAYS == 0:
		msgs.append_array(_month(c))
	msgs.append_array(_fire_events(c))
	return msgs


## 도시 사건 (city.gd incident): 벌금은 잔고에서, 사고는 평판, 보행자 사고는 스캔들급
func on_incident(c, kind: String, fine: int) -> Array:
	c.money -= fine
	ledger.fines += fine
	var msgs := ["벌금 %s 납부." % c.won(fine)]
	match kind:
		"speeding", "red_light":
			if rng.randf() < 0.3:
				add_rep("media", -1.0)
				msgs.append("교통 위반이 짧은 기사로 났다.")
		"accident":
			add_rep("media", -3.0)
			add_rep("fans", -1.0)
			add_stress(4.0)
			msgs.append("접촉 사고 기사가 났다.")
		"pedestrian":
			msgs.append_array(_trigger(c, "scandal", "보행자 사고"))
	return msgs


# ---------- 소비 ----------


## 집 옮기기: mode = rent(보증금 2달치 + 월세) / jeonse(매매가 60% 보증금, 관리비만) / own(매매)
func move_home(c, tier: int, mode: String) -> String:
	var h: Dictionary = HOMES[tier]
	var first := home.is_empty()
	if not first:
		_leave_home_money(c)
	var need := 0
	match mode:
		"rent":
			need = price(h.month) * 2
		"jeonse":
			need = int(price(h.price) * 0.6)
		"own":
			need = price(h.price)
	if c.money < need and not first:
		return "돈이 모자라 %s %s 계약을 못 했다." % [h.name, mode]
	c.money -= need  # 첫 집(원룸 월세)은 모자라도 들어감 → 잔고가 마이너스면 스트레스
	ledger.spend += need
	home = {"tier": tier, "mode": mode, "deposit": need if mode != "own" else 0, "value": need}
	_react(h.pos, 4.0)
	var msg := "%s(%s)로 이사했다." % [h.name, {"rent": "월세", "jeonse": "전세", "own": "매매"}[mode]]
	if not first:
		msg += " " + "\n".join(_trigger(c, "housewarming", ""))
	return msg


func _leave_home(c) -> String:
	var name: String = HOMES[home.tier].name
	var got := _leave_home_money(c)
	home = {}
	return "%s를 정리했다 (%s 돌려받음)." % [name, c.won(got)]


func _leave_home_money(c) -> int:
	var got := 0
	if home.mode == "own":
		got = int(home.value * SELL_RATE)
	else:
		got = home.deposit
	c.money += got
	return got


## 차 사기: cash(일시불) / install(할부 36개월, 선수금 20%, 연 6%) / lease(월 차값 2.2%, 36개월 뒤 반납)
func buy_car(c, tier: int, plan: String) -> String:
	var cd: Dictionary = CARS[tier]
	var p := price(cd.price)
	var up := 0
	var monthly := 0
	match plan:
		"cash":
			up = p
		"install":
			up = int(p * 0.2)
			var r := INSTALL_RATE / 12.0
			monthly = int((p - up) * r / (1.0 - pow(1.0 + r, -INSTALL_MONTHS)))
		"lease":
			up = int(p * LEASE_RATE)  # 첫 달
			monthly = int(p * LEASE_RATE)
	if c.money < up:
		return "돈이 모자라 %s를 못 샀다." % cd.name
	if not car.is_empty() and car.mode == "cash":
		c.money += int(price(CARS[car.tier].price) * 0.5)  # shortcut: 타던 차는 반값에 처분
	c.money -= up
	ledger.spend += up
	var months := 0 if plan == "cash" else (INSTALL_MONTHS if plan == "install" else LEASE_MONTHS)
	car = {"tier": tier, "mode": plan, "months_left": months, "monthly": monthly}
	_react(cd.pos, 3.0)
	return "%s를 %s로 샀다." % [cd.name, {"cash": "일시불", "install": "할부", "lease": "리스"}[plan]]


func buy_clothes(c, tier: int) -> String:
	var cd: Dictionary = CLOTHES[tier]
	var p := price(cd.price)
	if c.money < p:
		return "돈이 모자라 %s을(를) 못 샀다." % cd.name
	c.money -= p
	ledger.spend += p
	clothes = tier
	_react(cd.pos, 2.0)
	return "%s 한 벌을 장만했다." % cd.name


## 외식: 돈·스트레스 완화(반복 감소, 취향), 눈에 띄면 평판 반응
func eat_out(c, kind: String) -> String:
	var m: Dictionary = MEALS[kind]
	var p := price(m.price)
	if c.money < p:
		return "돈이 없어 외식을 못 했다."
	c.money -= p
	ledger.spend += p
	var r := _relieve("meal_" + kind, m.relief, m.pos)
	var msg := "%s에서 먹었다. (스트레스 −%d)" % [m.name, roundi(r)]
	if rng.randf() < m.seen:
		_react(m.pos, 1.0)
		msg += " 누가 알아봤다."
	return msg


## 이번 달 고정 지출 = 월세·관리비·차 할부/리스·품위 유지비(옷·차 등급)
func monthly_cost() -> Dictionary:
	var out := {"rent": 0, "upkeep_home": 0, "car": 0, "dignity": 0}
	if not home.is_empty():
		var h: Dictionary = HOMES[home.tier]
		out.rent = price(h.month) if home.mode == "rent" else 0
		out.upkeep_home = int(price(h.price) * 0.0008)  # 관리비 (전세·매매도 냄)
	if not car.is_empty():
		out.car = car.monthly if car.months_left > 0 else 0
		out.dignity += price(CARS[car.tier].upkeep)
	out.dignity += price(CLOTHES[clothes].upkeep)
	return out


func _month(c) -> Array:
	var msgs := []
	var cost := monthly_cost()
	var total: int = cost.rent + cost.upkeep_home + cost.car + cost.dignity + arrears
	if c.money >= total:
		c.money -= total
		ledger.fixed += total
		arrears = 0
		overdue_months = 0
	else:
		var paid := maxi(c.money, 0)
		c.money -= paid
		ledger.fixed += paid
		arrears = int((total - paid) * (1.0 + LATE_FEE))
		overdue_months += 1
		add_stress(8.0)
		add_rep("board", -1.0)
		msgs.append("고정 지출 %s 중 %s 연체." % [c.won(total), c.won(total - paid)])
		if overdue_months >= 3:
			msgs.append_array(_default(c))
	if not car.is_empty() and car.months_left > 0:
		car.months_left -= 1
		if car.months_left == 0 and car.mode == "lease":
			msgs.append("리스 기간이 끝나 %s를 반납했다." % CARS[car.tier].name)
			car = {}
		elif car.months_left == 0:
			car.monthly = 0
			msgs.append("%s 할부를 다 갚았다." % CARS[car.tier].name)
	# 평판은 시간이 지나면 조금씩 잊힘(50 쪽으로 8%), 생활 모습에 대한 그룹 반응 (작게, 매달)
	for g in GROUPS:
		rep[g] = lerpf(rep[g], 50.0, 0.08)
	_react(lifestyle(), 0.6)
	return msgs


## 3달 연속 연체: 차 회수 → 그래도 안 되면 원룸 월세로 강제 이사. shortcut: 파산·대출은 2차
func _default(c) -> Array:
	var msgs := []
	if not car.is_empty() and car.mode != "cash":
		msgs.append("연체로 %s가 회수됐다." % CARS[car.tier].name)
		car = {}
	elif not home.is_empty() and home.tier > 0:
		msgs.append(_leave_home(c))
		msgs.append(move_home(c, 0, "rent"))
	add_rep("media", -3.0)
	add_stress(10.0)
	overdue_months = 0
	return msgs


# ---------- 큰 이벤트 ----------


## 시즌 시작(여름 휴식기 첫날)에 이번 시즌 큰 이벤트 날짜를 미리 정함. 쿨타임(gap)만큼 띄움.
## fame 0~100, 명성·외향·공개 취향이 횟수를 조금 바꿈 (SPEC: 구단 규모·명성·성격에 따라 조금씩)
func plan_season(fame: int, season_days: int, windows: Array, sno: int) -> void:
	season_no = sno
	schedule = []
	var social := clampf(
		fame / 100.0 * 0.6 + personality.extro * 0.25 + taste[Axis.PUBLIC] * 0.15, 0.0, 1.0
	)
	for kind in EVENTS:
		var e: Dictionary = EVENTS[kind]
		var days := []
		if e.get("monthly", false):
			var per := 2 if fame >= 60 else 1
			days = _spread(season_days / MONTH_DAYS * per, season_days, e.gap)
		elif e.get("window", false):
			for w in windows:  # 창마다 1~2번
				for _k in rng.randi_range(1, 2):
					days.append(rng.randi_range(w[0], w[1] - 1))
		elif kind == "team_dinner":
			# 시즌 시작·겨울·끝 중 2~3번
			var anchors: Array = [windows[0][1] - 7, windows[-1][0] + 3, season_days - 5]
			if rng.randf() < 0.5:
				anchors.remove_at(rng.randi() % 3)
			days = anchors
		elif e.has("min"):
			var n: int = (
				e.min
				+ int(round((e.max - e.min) * (social if kind == "celeb_party" else rng.randf())))
			)
			if kind == "scandal":
				n = 1 if rng.randf() < 0.35 else 0  # 내가 자초하지 않으면 0~1번
			days = _spread(n, season_days, e.gap)
		else:
			continue
		days.sort()
		var kept := []
		for d in days:
			if kept.is_empty() or d - kept[-1] >= e.get("gap", 0):
				kept.append(d)
		for d in kept:
			schedule.append({"day": d, "kind": kind})
	schedule.sort_custom(func(a, b): return a.day < b.day)


## n번을 시즌에 고르게: 구간마다 하나, 구간 안에서 무작위(이웃과 최소 gap일 떨어지게)
func _spread(n: int, season_days: int, gap: int) -> Array:
	var out := []
	if n <= 0:
		return out
	var seg := season_days / n
	for k in n:
		out.append(k * seg + rng.randi_range(0, maxi(0, seg - gap)))
	return out


func _fire_events(c) -> Array:
	var msgs := []
	var sd: int = c.sd()
	while not schedule.is_empty() and schedule[0].day <= sd:
		var ev: Dictionary = schedule.pop_front()
		if ev.day < sd:
			continue  # 지나간 날(시즌 중간에 시작) 건너뜀
		if ev.kind in ["team_dinner", "secret_meeting"] and not c.employed():
			continue
		msgs.append_array(_trigger(c, ev.kind, ""))
	return msgs


## 이벤트 발생 + 기본 효과. 같은 이벤트는 쿨타임 안에 다시 안 터짐(스캔들처럼 자초한 것도)
func _trigger(c, kind: String, why: String) -> Array:
	var gap: int = EVENTS[kind].get("gap", 0)
	for e in event_log:
		if e.kind == kind and e.day_count > day_count - gap and gap > 0:
			return []
	event_log.append({"season": season_no, "sd": c.sd(), "kind": kind, "day_count": day_count})
	var fx: Dictionary = EVENT_FX[kind]
	for g in fx.rep:
		add_rep(g, fx.rep[g])
	if fx.has("pos"):
		_react(fx.pos, 1.5)
	add_stress(fx.stress)
	var cost := price(fx.cost)
	c.money -= cost
	ledger.spend += cost
	var name: String = EVENTS[kind].name
	return ["[%s]%s" % [name, "" if why == "" else " " + why]]


func events_in_season(sno: int, kind: String) -> int:
	return event_log.filter(func(e): return e.season == sno and e.kind == kind).size()
