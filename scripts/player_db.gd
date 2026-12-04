extends RefCounted
## 선수 데이터 약 7,000명 (docs/PLAYERS.md §9). 전부 묶음 배열(Packed*Array) + 인덱스 접근.
## 같은 시드 → 같은 선수. 구단 전력 = 선발 11명 적합도 평균 + 벤치 깊이 (§4.4).
## 이름은 전부 가상(player_names.gd), 국적은 실제 나라.

enum Squad { FIRST, YOUTH, FREE, RETIRED }
enum Pos { GK, CB, FB_L, FB_R, WB_L, WB_R, DM, CM, AM, W_L, W_R, ST }

const Defs := preload("res://scripts/player_roles.gd")
const Names := preload("res://scripts/player_names.gd")

const NA := Defs.ATTR_COUNT  # 54
const NP := 12  # 포지션 칸
const EOK := 100_000_000

## 1군 기본 23명(GK3 CB4 FB4 DM2 CM3 AM1 W4 ST2) + 0~2명 추가
const SQUAD_BASE := [0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 6, 6, 7, 7, 7, 8, 9, 9, 10, 10, 11, 11]
const SQUAD_EXTRA := [1, 7, 8, 11, 9, 10, 6]
## 전력 계산용 4-3-3 선발 슬롯 (뽑는 순서)
const XI := [0, 1, 1, 6, 7, 7, 2, 3, 9, 10, 11]
const FREE_AGENTS := 300
## 부 포지션 (숙련 60~85)
const SECONDARY := [
	[],
	[6, 2, 3],
	[4, 3, 1],
	[5, 2, 1],
	[2, 9],
	[3, 10],
	[7, 1],
	[6, 8],
	[7, 9, 10, 11],
	[10, 8, 4],
	[9, 8, 5],
	[8, 9, 10]
]
## 포지션 슬롯 그룹별 능력치 그룹 치우침 [공격, 세트피스, 수비, 정신, 신체, GK]
const SLOT_BIAS := {
	"GK": [-28, -30, -35, -3, -8, 0],
	"CB": [-12, -15, 4, 0, 0, -55],
	"FB": [-5, -10, 0, -2, 2, -55],
	"WB": [-3, -8, -3, -2, 3, -55],
	"DM": [-4, -10, 1, 1, -1, -55],
	"CM": [0, -6, -5, 1, -1, -55],
	"AM": [3, -3, -14, 0, -2, -55],
	"W": [2, -5, -16, -3, 3, -55],
	"ST": [3, -8, -20, -2, 0, -55],
}
const ROLE_BONUS := [-6.0, 3.0, 6.0, 10.0]  # 역할 가중치 0(안 씀)·1·2·3
## 외모 값 (stride LOOKS): 피부 톤 0~9 · 혈통(Names.HER_KEYS) · 얼굴형 0~15 · 눈색 0~5 · 머리색 0~7 ·
## 헤어스타일 0~23(0 = 삭발/대머리) · 수염 0~7(0 없음 1 짧은 수염 2 콧수염 3 염소 4 짧은 턱수염 5 덥수룩 6 구레나룻 7 긴 수염) ·
## 체격 0~4(마른·호리호리·보통·근육질·다부진). 임시 결정: 칸 수·의미는 Tripo 모델 만들 때 맞춘다.
const LOOKS := 8
enum Look { SKIN, HERITAGE, FACE, EYES, HAIR_COLOR, HAIR_STYLE, FACIAL_HAIR, BUILD }
const BUILD_KG := [-8, -3, 0, 4, 8]
const BUILD_STR := [-5.0, -2.0, 0.0, 4.0, 5.0]  # 근력 치우침
const BUILD_AGI := [3.0, 2.0, 0.0, -1.0, -4.0]  # 민첩 치우침
const BEARD_W := [24, 22, 5, 10, 15, 12, 5, 3]
const HEIGHT_MEAN := [189, 187, 178, 178, 177, 177, 181, 179, 176, 175, 175, 183]
## 전력 = XI 평균 + 깊이(평균 약 0.8). 생성 목표를 그만큼 낮춰 전력 ≈ 원래 strength.
const DEPTH_OFFSET := 0.8

var count := 0  # 배열 길이 (은퇴한 빈 칸 포함)
var rng := RandomNumberGenerator.new()
# 선수별 (stride가 있는 건 i * stride + k)
var attrs := PackedByteArray()  # × 54 (0~100)
var pos_skill := PackedByteArray()  # × 12
var personality := PackedByteArray()  # × 6: 프로의식·야망·충성·멘탈 안정·자존심·리더십
var hidden := PackedByteArray()  # × 4: 부상 내성·기복(높을수록 꾸준)·큰 경기·성숙 시기(0 조숙 1 보통 2 만숙)
var looks := PackedByteArray()  # × LOOKS (외모 시드 값, 3D 모델은 나중에 이 값으로)
var potential := PackedByteArray()
var age := PackedByteArray()
var main_pos := PackedByteArray()
var foot := PackedByteArray()  # 0 왼발 1 오른발 2 양발
var height := PackedByteArray()  # cm
var weight := PackedByteArray()  # kg
var nation := PackedByteArray()  # Names.NATIONS 인덱스
var nation2 := PackedByteArray()  # 이중 국적, 255 = 없음
var ovr := PackedByteArray()  # 캐시: 주 포지션 최고 역할 적합도
var best_role := PackedByteArray()  # 캐시: Defs.ROLES 인덱스
var contract_years := PackedByteArray()  # 남은 시즌 수, 0 = 자유 계약
var squad := PackedByteArray()  # Squad
var club := PackedInt32Array()  # -1 = 소속 없음
var name_code := PackedInt32Array()
var wage := PackedInt64Array()  # 연봉(원)
var value := PackedInt64Array()  # 시장 가치(원)
# 구단별
var club_country := PackedByteArray()
var club_budget := PackedInt64Array()
var club_anchor := PackedFloat32Array()  # 재정 기준 전력(생성 때 strength). 시즌 말 영입 수준
var club_strength := PackedFloat32Array()  # 캐시: team_strength (생성·시즌 넘김 때 갱신)
var first_team: Array[PackedInt32Array] = []
var youth: Array[PackedInt32Array] = []
var _free_slots := PackedInt32Array()

# 역할 캐시
var _role_idx: Array[PackedInt32Array] = []
var _role_w: Array[PackedFloat32Array] = []
var _role_wsum := PackedFloat32Array()
var _role_bonus: Array[PackedFloat32Array] = []  # 역할별 54개 능력치 보너스
var _pos_roles: Array[PackedInt32Array] = []
var _world_cum := PackedFloat32Array()  # 리그 밖 나라 누적 비중


func _init() -> void:
	var by_slot := {}
	for r in Defs.ROLES.size():
		var role: Array = Defs.ROLES[r]
		var idx := PackedInt32Array()
		var w := PackedFloat32Array()
		var bonus := PackedFloat32Array()
		bonus.resize(NA)
		bonus.fill(ROLE_BONUS[0])
		var ws := 0.0
		for id in role[3]:
			var a := Defs.attr_index(id)
			idx.append(a)
			w.append(role[3][id])
			bonus[a] = ROLE_BONUS[role[3][id]]
			ws += role[3][id]
		_role_idx.append(idx)
		_role_w.append(w)
		_role_wsum.append(ws)
		_role_bonus.append(bonus)
		if not by_slot.has(role[1]):
			by_slot[role[1]] = []
		by_slot[role[1]].append(r)
	for p in NP:
		_pos_roles.append(PackedInt32Array(by_slot[Defs.POS_SLOT[p]]))
	var acc := 0.0
	for n in Names.NATIONS.size():
		acc += Names.NATIONS[n].w if n >= 8 else 0.0
		_world_cum.append(acc)


# ---------- 생성 ----------


## clubs: world_db 구단 배열({id, country, strength, budget}). 결정적: 같은 seed → 같은 결과.
func generate(clubs: Array, seed_value: int) -> void:
	rng.seed = seed_value
	var n_clubs := clubs.size()
	club_country.resize(n_clubs)
	club_budget.resize(n_clubs)
	club_anchor.resize(n_clubs)
	_resize(n_clubs * 37 + FREE_AGENTS)  # 넉넉히 잡고 끝에서 줄임
	count = 0
	for c in clubs:
		var id: int = c.id
		club_country[id] = c.country
		club_budget[id] = c.budget
		club_anchor[id] = c.strength
		var s: float = c.strength
		var target := s - DEPTH_OFFSET
		var home_share := clampf(0.54 - (s - 60.0) * 0.01, 0.3, 0.75)
		var positions: Array = SQUAD_BASE.duplicate()
		for _k in rng.randi_range(0, 2):
			positions.append(SQUAD_EXTRA[rng.randi() % SQUAD_EXTRA.size()])
		var need := {}  # XI에 필요한 포지션별 수
		for p in XI:
			need[p] = need.get(p, 0) + 1
		for p in positions:
			var starter: bool = need.get(p, 0) > 0
			if starter:
				need[p] -= 1
			var t := target + _tri() * 3.0 if starter else target - rng.randf_range(3.0, 8.0)
			var a := 26 + roundi(_tri() * 6.0) if starter else 25 + roundi(_tri() * 8.0)
			_make(count, id, Squad.FIRST, p, t, a, _pick_nation(c.country, home_share))
			count += 1
		for _k in rng.randi_range(8, 12):
			var a := rng.randi_range(15, 18)
			var t := s - 24.0 + (a - 15) * 3.0 + _tri() * 5.0
			_make(count, id, Squad.YOUTH, _random_pos(), t, a, _pick_nation(c.country, 0.8))
			count += 1
	for _k in FREE_AGENTS:
		var home := rng.randi() % 8
		var t := rng.randf_range(40.0, 66.0)
		_make(
			count,
			-1,
			Squad.FREE,
			_random_pos(),
			t,
			rng.randi_range(19, 34),
			_pick_nation(home, 0.5)
		)
		count += 1
	_resize(count)
	_index_clubs()
	refresh_money()
	refresh_strength()


## 선수 한 명을 인덱스 i에 만든다. t = 목표 OVR.
func _make(i: int, c: int, sq: int, p: int, t: float, a: int, nat: int) -> void:
	club[i] = c
	squad[i] = sq
	main_pos[i] = p
	age[i] = a
	nation[i] = nat
	var her := Names.pick_heritage(rng, nat)
	nation2[i] = _second_nation(nat, her)
	name_code[i] = Names.random_code(rng, nat, her)
	# 포지션 숙련
	var base := i * NP
	for q in NP:
		var v := rng.randi_range(20, 40)
		if p == Pos.GK or q == Pos.GK:
			v = rng.randi_range(5, 15)
		pos_skill[base + q] = v
	for q in SECONDARY[p]:
		pos_skill[base + q] = (
			rng.randi_range(60, 85) if rng.randf() < 0.7 else rng.randi_range(40, 60)
		)
	pos_skill[base + p] = rng.randi_range(90, 100)
	# 신상·외모
	var f := 1
	var r := rng.randf()
	var left_side := p in [Pos.FB_L, Pos.WB_L]
	if r < (0.55 if left_side else 0.22):
		f = 0
	elif r > 0.92:
		f = 2
	foot[i] = f
	var hd: Dictionary = Names.HERITAGES[Names.HER_KEYS[her]]
	var build := _pick(
		(
			[8, 17, 30, 28, 17]
			if p in [Pos.GK, Pos.CB, Pos.ST]
			else (
				[22, 32, 28, 13, 5]
				if p in [Pos.W_L, Pos.W_R, Pos.AM, Pos.FB_L, Pos.FB_R]
				else [15, 25, 30, 20, 10]
			)
		)
	)
	var h: int = (
		HEIGHT_MEAN[p] + hd.h + roundi((rng.randf() + rng.randf() + rng.randf() - 1.5) * 12.0)
	)
	h = clampi(h, 160, 205)
	var wt := clampi(h - 105 + BUILD_KG[build] + roundi(_tri() * 3.0), 55, 110)
	height[i] = h
	weight[i] = wt
	var lb := i * LOOKS
	looks[lb + Look.SKIN] = rng.randi_range(hd.skin[0], hd.skin[1])
	looks[lb + Look.HERITAGE] = her
	looks[lb + Look.FACE] = rng.randi_range(0, 15)
	looks[lb + Look.EYES] = _pick(hd.eyes)
	var hc := _pick(hd.hair)
	if a >= 33 and rng.randf() < 0.3:
		hc = 6  # 회색
	elif rng.randf() < 0.03:
		hc = 7  # 염색
	looks[lb + Look.HAIR_COLOR] = hc
	var style := rng.randi_range(1, 23)
	if rng.randf() < (0.06 + maxf(0, a - 28) * 0.03):
		style = 0
	looks[lb + Look.HAIR_STYLE] = style
	var beard := _pick(BEARD_W)
	if a < 19:
		beard = 0 if rng.randf() < 0.7 else 1
	elif her == Names.HER_KEYS.find("east_asia") and rng.randf() < 0.5:
		beard = 0
	looks[lb + Look.FACIAL_HAIR] = beard
	looks[lb + Look.BUILD] = build
	# 능력치: 포지션 치우침 + 주 역할 보너스 + 나이 + 노이즈 → 목표 OVR로 이동
	var bias: Array = SLOT_BIAS[Defs.POS_SLOT[p]]
	var roles: PackedInt32Array = _pos_roles[p]
	var bonus: PackedFloat32Array = _role_bonus[roles[rng.randi() % roles.size()]]
	var ab := i * NA
	for k in NA:
		var g := Defs.group_of(k)
		var v: float = t + bias[g] + _tri() * 10.0
		if g != Defs.Group.GK or p == Pos.GK:
			v += bonus[k]
		if g == Defs.Group.MENTAL:
			v += clampf(a - 24, -6, 8) * 1.2
		elif k >= 36 and k <= 38:  # 가속·최고 속도·민첩: 28세부터 하락
			v -= maxf(0, a - 28) * 1.8
		attrs[ab + k] = clampi(roundi(v), 1, 99)
	attrs[ab + 40] = clampi(attrs[ab + 40] + roundi(BUILD_STR[build]), 1, 99)  # 근력
	attrs[ab + 38] = clampi(attrs[ab + 38] + roundi(BUILD_AGI[build]), 1, 99)  # 민첩
	attrs[ab + 11] = clampi(roundi(t - 18 + _tri() * 20.0 + (25 if f == 2 else 0)), 1, 99)
	attrs[ab + Defs.PHYSIQUE] = clampi(roundi(50 + (h - 181) * 1.8 + (wt - 76) * 1.2), 1, 99)
	for _pass in 3:
		var d := t - _update_ovr(i)
		if absf(d) < 0.5:
			break
		_shift(i, d * 1.03)
	_update_ovr(i)
	# 잠재력: 어릴수록 여유 (17세 +5~+30, 27세 +0~+3)
	var room := maxi(0, 27 - a)
	potential[i] = clampi(
		ovr[i] + roundi(rng.randf_range(room * 0.5, room * 3.0)) + rng.randi_range(0, 3), ovr[i], 99
	)
	var hb := i * 4
	hidden[hb] = clampi(roundi(50 + _tri() * 40.0), 0, 100)
	hidden[hb + 1] = clampi(roundi(50 + _tri() * 40.0), 0, 100)
	hidden[hb + 2] = clampi(roundi(50 + _tri() * 40.0), 0, 100)
	hidden[hb + 3] = [0, 1, 1, 2][rng.randi() % 4] if sq == Squad.YOUTH else 1
	var pb := i * 6
	for k in 6:
		personality[pb + k] = clampi(roundi(50 + _tri() * 45.0), 1, 99)
	personality[pb] = (personality[pb] + attrs[ab + 33]) >> 1  # 프로의식 ~ 규율
	contract_years[i] = (
		0
		if sq == Squad.FREE
		else (rng.randi_range(1, 3) if sq == Squad.YOUTH else rng.randi_range(1, 5))
	)


## 체격 빼고 전 능력치를 d만큼 (적합도는 가중 평균이라 거의 d만큼 움직임)
func _shift(i: int, d: float) -> void:
	var ab := i * NA
	for k in NA:
		if k != Defs.PHYSIQUE:
			attrs[ab + k] = clampi(roundi(attrs[ab + k] + d), 1, 99)


func _tri() -> float:
	return rng.randf() + rng.randf() - 1.0  # -1~1, 가운데가 많음


func _random_pos() -> int:
	return SQUAD_BASE[rng.randi() % SQUAD_BASE.size()]


## 소속국 home_share, 다른 리그 나라 나머지의 40%, 세계 60% (§9.2)
func _pick_nation(home: int, home_share: float) -> int:
	var r := rng.randf()
	if r < home_share:
		return home
	if r < home_share + (1.0 - home_share) * 0.4:
		return (home + rng.randi_range(1, 7)) % 8
	return _world_nation()


func _world_nation() -> int:
	var x := rng.randf() * _world_cum[-1]
	return mini(_world_cum.bsearch(x, false), _world_cum.size() - 1)


## 이중 국적: 이민 배경은 40%가 혈통 나라(그 혈통이 50% 이상인 나라), 혼혈 25%, 주류 혈통 4%
func _second_nation(nat: int, her: int) -> int:
	var native := Names.is_native(nat, her)
	var p := 0.04 if native else (0.25 if Names.HER_KEYS[her] == "mixed" else 0.4)
	if rng.randf() >= p:
		return 255
	var n := _world_nation()
	if not native:
		var origin := []
		for k in Names.NATIONS.size():
			if k != nat and Names.NATIONS[k].her.get(Names.HER_KEYS[her], 0) >= 50:
				origin.append(k)
		if not origin.is_empty():
			n = origin[rng.randi() % origin.size()]
	return 255 if n == nat else n


## 비중 배열에서 인덱스 하나
func _pick(w: Array) -> int:
	var total := 0.0
	for x in w:
		total += x
	var r := rng.randf() * total
	for k in w.size():
		r -= w[k]
		if r < 0.0:
			return k
	return w.size() - 1


func _resize(n: int) -> void:
	attrs.resize(n * NA)
	pos_skill.resize(n * NP)
	personality.resize(n * 6)
	hidden.resize(n * 4)
	looks.resize(n * LOOKS)
	# 묶음 배열은 값 타입이라 배열에 담아 돌리면 사본만 바뀐다 → 하나씩
	potential.resize(n)
	age.resize(n)
	main_pos.resize(n)
	foot.resize(n)
	height.resize(n)
	weight.resize(n)
	nation.resize(n)
	nation2.resize(n)
	ovr.resize(n)
	best_role.resize(n)
	contract_years.resize(n)
	squad.resize(n)
	club.resize(n)
	name_code.resize(n)
	wage.resize(n)
	value.resize(n)


func _index_clubs() -> void:
	var ft := []
	var yt := []
	for _c in club_country.size():
		ft.append([])
		yt.append([])
	for i in count:
		if club[i] >= 0:
			(ft if squad[i] == Squad.FIRST else yt)[club[i]].append(i)
	first_team.clear()
	youth.clear()
	for c in ft.size():
		first_team.append(PackedInt32Array(ft[c]))
		youth.append(PackedInt32Array(yt[c]))


# ---------- 적합도·전력 ----------


## §4.2 적합도 = 가중 평균 × 포지션 숙련 × 역할 숙련. shortcut: 역할 숙련 = 그 포지션 숙련(처음엔 같다), 훈련으로 갈라지면 따로 저장
func role_fit(i: int, r: int, p: int) -> float:
	var idx: PackedInt32Array = _role_idx[r]
	var w: PackedFloat32Array = _role_w[r]
	var ab := i * NA
	var s := 0.0
	for k in idx.size():
		s += attrs[ab + idx[k]] * w[k]
	var ps := pos_skill[i * NP + p]
	return s / _role_wsum[r] * (0.6 + 0.004 * ps) * (0.85 + 0.0015 * ps)


## 그 포지션에서 가장 잘 맞는 역할의 적합도
func pos_fit(i: int, p: int) -> float:
	var best := 0.0
	for r in _pos_roles[p]:
		best = maxf(best, role_fit(i, r, p))
	return best


func _update_ovr(i: int) -> float:
	var p := main_pos[i]
	var best := -1.0
	for r in _pos_roles[p]:
		var f := role_fit(i, r, p)
		if f > best:
			best = f
			best_role[i] = r
	ovr[i] = clampi(roundi(best), 0, 100)
	return best


## 4-3-3 선발 11명(슬롯 순서 XI). 슬롯마다 남은 선수 중 그 포지션 적합도가 가장 높은 선수 (§4.5 단순판)
func best_xi(c: int) -> PackedInt32Array:
	var pool: PackedInt32Array = first_team[c]
	var used := {}
	var xi := PackedInt32Array()
	for p in XI:
		var best := -1
		var best_f := -1.0
		for pass_i in 2:  # 1차: 숙련 60 이상만, 없으면 전원
			for i in pool:
				if used.has(i) or (pass_i == 0 and pos_skill[i * NP + p] < 60):
					continue
				var f := pos_fit(i, p)
				if f > best_f:
					best_f = f
					best = i
			if best >= 0:
				break
		if best >= 0:
			used[best] = true
			xi.append(best)
	return xi


## §4.4 팀 전력 = 선발 11명 적합도 평균 + 벤치 깊이(0~2). shortcut: 컨디션·사기 보정은 피로 시스템 생기면 곱함
func team_strength(c: int) -> float:
	var xi := best_xi(c)
	if xi.is_empty():
		return 40.0
	var s := 0.0
	var in_xi := {}
	for k in xi.size():
		s += pos_fit(xi[k], XI[k])
		in_xi[xi[k]] = true
	var xi_avg := s / xi.size()
	var bench := []
	for i in first_team[c]:
		if not in_xi.has(i):
			bench.append(ovr[i])
	bench.sort()
	bench.reverse()
	bench = bench.slice(0, 7)
	var depth := 0.0
	if not bench.is_empty():
		var b := 0.0
		for v in bench:
			b += v
		depth = clampf((b / bench.size() - xi_avg + 10.0) / 5.0, 0.0, 2.0)
	return xi_avg + depth


# ---------- 돈 ----------


## 연봉: 1군 연봉 총액 = 예산 × 50%를 OVR 비중으로 나눔. 유스는 소액, 자유 계약은 요구액. 가치는 §7.5.
func refresh_money() -> void:
	for c in first_team.size():
		var raw := 0.0
		for i in first_team[c]:
			raw += exp((ovr[i] - 50.0) / 9.0)
		var bill := club_budget[c] * 0.5
		for i in first_team[c]:
			wage[i] = int(bill * exp((ovr[i] - 50.0) / 9.0) / maxf(raw, 1.0))
		for i in youth[c]:
			wage[i] = int(EOK * 0.1 * (1.0 + ovr[i] / 100.0))
	for i in count:
		if squad[i] == Squad.FREE:
			wage[i] = int(EOK * 0.5 * exp((ovr[i] - 50.0) / 9.0))
		value[i] = market_value(i) if squad[i] != Squad.RETIRED else 0


func market_value(i: int) -> int:
	var o := ovr[i]
	var a := age[i]
	var am := 1.0
	if a <= 21:
		am = 1.0 + (potential[i] - o) * 0.03
	elif a >= 28:
		am = [0.85, 0.72, 0.6, 0.47][a - 28] if a < 32 else 0.35
	var cy := contract_years[i]
	var cm: float = 1.0 if cy >= 3 else [0.3, 0.6, 0.85][cy]
	var lm := 1.0 if club[i] < 0 or club_country[club[i]] < 5 else 0.6
	var pm: float = [0.7, 0.9, 0.9, 0.9, 0.9, 0.9, 1.0, 1.0, 1.1, 1.1, 1.1, 1.1][main_pos[i]]
	return int(EOK * exp((o - 50.0) / 7.0) * am * cm * lm * pm)


# ---------- 시즌 넘김 ----------


## 나이 +1, 성장·노화, 은퇴, 유스 승격·입단, 영입·방출, 계약 갱신.
## shortcut: 시즌 단위 일괄 성장(§6 주간 성장 대신)과 가상 영입(구단 재정 수준의 새 선수)으로 이적 시장을 흉내 냄.
## 주간 성장·AI 이적(§6.1·§7.10)이 생기면 교체.
func advance_season() -> void:
	for i in count:
		if squad[i] == Squad.RETIRED:
			continue
		age[i] += 1
		_grow(i)
		var a := age[i]
		var p_retire := 0.0
		if a >= 33:
			p_retire = (a - 32) * 0.18 + (0.15 if ovr[i] < 50 else 0.0)
		if squad[i] == Squad.FREE and a >= 30:
			p_retire += 0.3
		if rng.randf() < p_retire:
			_retire(i)
			continue
		if squad[i] == Squad.FIRST:
			contract_years[i] -= 1
			if contract_years[i] == 0:
				contract_years[i] = rng.randi_range(1, 4)  # shortcut: 자동 재계약, 재계약 협상(§7) 생기면 교체
		elif squad[i] == Squad.YOUTH and a >= 19:
			squad[i] = Squad.FIRST  # 아래에서 자리가 없으면 방출
			contract_years[i] = rng.randi_range(1, 3)
	_index_clubs()
	for c in first_team.size():
		_club_window(c)
	_trim_free_agents()
	_index_clubs()
	_normalize()
	refresh_money()


## 능력치 척도는 세계 평균 기준: 구단 전력 평균이 재정 기준(생성 때 평균)에서 벗어난 만큼 전원을 되돌린다.
## 성장·영입 수치가 완벽히 균형이 아니어도 세계 전체가 해마다 강해지거나 약해지지 않게 (이사회 기대·명성 기준이 절대값이라).
func _normalize() -> void:
	refresh_strength()
	var drift := 0.0
	for c in club_strength.size():
		drift += club_strength[c] - club_anchor[c]
	drift /= maxi(club_strength.size(), 1)
	if absf(drift) < 0.05:
		return
	for i in count:
		if squad[i] == Squad.RETIRED:
			continue
		var ab := i * NA
		for k in NA:
			if k != Defs.PHYSIQUE:  # 확률 반올림: 작은 이동도 평균적으로 정확히
				attrs[ab + k] = clampi(
					roundi(attrs[ab + k] - drift + rng.randf_range(-0.5, 0.5)), 1, 99
				)
		_update_ovr(i)
		potential[i] = maxi(ovr[i], potential[i] - roundi(drift))
	refresh_strength()


func refresh_strength() -> void:
	club_strength.resize(first_team.size())
	for c in first_team.size():
		club_strength[c] = team_strength(c)


func _grow(i: int) -> void:
	var a := age[i]
	var o := float(ovr[i])
	var d := 0.0
	if a <= 27:
		var rate := 0.3 if a <= 23 else 0.15
		var mat := hidden[i * 4 + 3]
		if mat == 0:
			rate *= 1.4 if a <= 18 else 0.6
		elif mat == 2:
			rate *= 0.6 if a <= 19 else 1.4
		d = (potential[i] - o) * rate * rng.randf_range(0.6, 1.4)
	elif a <= 29:
		d = rng.randf_range(-1.5, 0.3)
	else:
		d = -[1.5, 2.2, 3.0, 3.5, 4.0][mini(a - 30, 4)] * rng.randf_range(0.6, 1.4)
	var ab := i * NA
	for k in NA:
		if k == Defs.PHYSIQUE:
			continue
		var m := 1.0
		var g := Defs.group_of(k)
		if d < 0:
			m = 1.8 if (k >= 36 and k <= 38) else (0.3 if g == Defs.Group.MENTAL else 1.0)
		attrs[ab + k] = clampi(roundi(attrs[ab + k] + d * m + rng.randf_range(-0.7, 0.7)), 1, 99)
	_update_ovr(i)
	if ovr[i] > potential[i]:
		potential[i] = ovr[i]


func _retire(i: int) -> void:
	squad[i] = Squad.RETIRED
	club[i] = -1
	contract_years[i] = 0
	_free_slots.append(i)


## 구단 한 곳의 여름: 가상 영입 2명(재정 수준) → 1군 25명 넘으면 약한 순 방출, 23명 미만이면 유스 승격·영입, 유스 2~3명 입단
func _club_window(c: int) -> void:
	var anchor := club_anchor[c]
	var home := club_country[c]
	var home_share := clampf(0.54 - (anchor - 60.0) * 0.01, 0.3, 0.75)
	var ft: Array = Array(first_team[c])
	# 재정 수준보다 약해진 구단은 더 좋은 선수를, 강해진 구단은 덜 좋은 선수를 산다
	var lift := clampf(anchor - club_strength[c], -5.0, 5.0)
	for _k in 2:
		var p := _weakest_pos(ft)
		var i := _alloc()
		var t := anchor - DEPTH_OFFSET - 3.0 + lift + _tri() * 4.0
		_make(i, c, Squad.FIRST, p, t, rng.randi_range(21, 29), _pick_nation(home, home_share))
		ft.append(i)
	ft.sort_custom(func(x, y): return ovr[x] > ovr[y])
	while ft.size() > 25:
		var out: int = ft.pop_back()
		squad[out] = Squad.FREE
		club[out] = -1
		contract_years[out] = 0
	var yt: Array = Array(youth[c])
	yt.sort_custom(func(x, y): return ovr[x] > ovr[y])
	while ft.size() < 23:
		var i: int
		if not yt.is_empty() and age[yt[0]] >= 17:
			i = yt.pop_front()
			squad[i] = Squad.FIRST
		else:
			i = _alloc()
			_make(
				i,
				c,
				Squad.FIRST,
				_weakest_pos(ft),
				anchor - 6.0,
				rng.randi_range(20, 28),
				_pick_nation(home, home_share)
			)
		ft.append(i)
	for _k in rng.randi_range(2, 3):
		var i := _alloc()
		var a := rng.randi_range(15, 16)
		_make(
			i,
			c,
			Squad.YOUTH,
			_random_pos(),
			anchor - 24.0 + (a - 15) * 3.0 + _tri() * 5.0,
			a,
			_pick_nation(home, 0.8)
		)


## 1군에서 SQUAD_BASE 대비 가장 모자란 포지션
func _weakest_pos(ft: Array) -> int:
	var have := {}
	for i in ft:
		have[main_pos[i]] = have.get(main_pos[i], 0) + 1
	var want := {}
	for p in SQUAD_BASE:
		want[p] = want.get(p, 0) + 1
	var best := Pos.CM
	var gap := -99
	for p in want:
		var g: int = want[p] - have.get(p, 0)
		if g > gap:
			gap = g
			best = p
	return best


## 자유 계약 풀을 300명으로 유지 (약하고 나이 많은 순으로 은퇴)
func _trim_free_agents() -> void:
	var fa := []
	for i in count:
		if squad[i] == Squad.FREE:
			fa.append(i)
	if fa.size() <= FREE_AGENTS:
		return
	fa.sort_custom(func(x, y): return ovr[x] - age[x] > ovr[y] - age[y])
	for i in fa.slice(FREE_AGENTS):
		_retire(i)


func _alloc() -> int:
	if not _free_slots.is_empty():
		var i := _free_slots[-1]
		_free_slots.resize(_free_slots.size() - 1)
		return i
	count += 1
	if club.size() < count:
		_resize(count + 63)
	return count - 1


# ---------- 조회 ----------


func alive_count() -> int:
	return count - _free_slots.size()


func attr(i: int, id: String) -> int:
	return attrs[i * NA + Defs.attr_index(id)]


func full_name(i: int) -> String:
	return Names.build(name_code[i])


func nation_name(i: int) -> String:
	return Names.NATIONS[nation[i]].name


## 카드 한 줄 (§10.1 1층 간단판)
func card(i: int) -> String:
	return (
		"%s · %d세 · %s · %s · OVR %d"
		% [full_name(i), age[i], Defs.POSITIONS[main_pos[i]], nation_name(i), ovr[i]]
	)
