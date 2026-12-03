extends RefCounted
## 가상 세계 데이터: 유럽풍 가상 8개국 × 1·2부 12팀 = 192팀. 같은 rng 시드면 같은 세계.
## 실존 나라·구단·리그 이름은 쓰지 않는다. 도시 이름은 음절 조합(a×b)으로 만든다.

const TEAMS_PER_DIV := 12
const EOK := 100_000_000  # 1억 원

## level: 나라 전체 전력 보정. 앞 5개 = 빅 리그, 뒤 3개 = 중소 리그.
## 리그명: 나라마다 공통 이름 + 골드(1부)/실버(2부). 실제 리그 이름 구조는 따르지 않는다.
const COUNTRIES := [
	{"name": "브레타냐", "league": "로열 오크 골드", "league2": "로열 오크 실버", "level": 13,
		"a": ["애시", "브룩", "킹스", "올드", "레드", "노스"], "b": ["필드", "턴", "포드", "햄", "브리지", "몬트"],
		"suffix": ["유나이티드", "시티", "로버스", "애슬레틱", "타운", "원더러스"]},
	{"name": "이스파렌", "league": "그란 솔 골드", "league2": "그란 솔 실버", "level": 12,
		"a": ["산타", "리오", "발", "카사", "알타", "모라"], "b": ["베라", "도사", "마르", "니야", "로사", "메다"],
		"suffix": ["CF", "CD", "데포르티보", "유니온", "SC", "아틀레틱"]},
	{"name": "카르덴", "league": "아이젠크로네 골드", "league2": "아이젠크로네 실버", "level": 11,
		"a": ["아일", "브루", "하이", "로트", "발트", "노이"], "b": ["부르크", "하펜", "슈타트", "도르프", "베르크", "탈"],
		"suffix": ["SV", "FC", "SC", "TSV", "슈타르크", "포르투나"]},
	{"name": "오스탈리", "league": "아우레아 골드", "league2": "아우레아 실버", "level": 10,
		"a": ["포르", "산", "카스", "몬테", "베로", "루치"], "b": ["타노", "제노", "렐라", "비아", "치오", "나토"],
		"suffix": ["칼초", "AC", "US", "스포르팅", "FC", "아트레티카"]},
	{"name": "갈레시아", "league": "플뢰르 골드", "league2": "플뢰르 실버", "level": 9,
		"a": ["생", "몽", "르", "보", "샤", "라"], "b": ["베르", "몽드", "로즈", "빌레", "니에르", "텔"],
		"suffix": ["FC", "올랭피크", "AS", "스타드", "RC", "에투알"]},
	{"name": "루시타니아", "league": "아틀란티카 골드", "league2": "아틀란티카 실버", "level": 6,
		"a": ["비아", "알부", "코스", "산투", "파르", "미라"], "b": ["펠라", "레이루", "벤투", "고사", "마르", "델루"],
		"suffix": ["SC", "FC", "스포르팅", "아카데미카", "CD", "우니앙"]},
	{"name": "노르비카", "league": "노르드스타 골드", "league2": "노르드스타 실버", "level": 4,
		"a": ["스카", "브레", "올", "프옐", "하르", "뢰"], "b": ["빅", "단", "스타드", "헤임", "포르스", "룬"],
		"suffix": ["FK", "IL", "유나이티드", "BK", "시티", "로버스"]},
	{"name": "로세니아", "league": "크루나 골드", "league2": "크루나 실버", "level": 3,
		"a": ["벨", "카르", "오스", "미르", "즐라", "보르"], "b": ["그라드", "노보", "리차", "슬라브", "예보", "다르"],
		"suffix": ["스파르타", "FC", "로코모티브", "즈베즈다", "라보트니크", "유니온"]},
]

## 등급별 기본 인내심 = 이사회 신뢰가 이 아래로 떨어지면 경질. 구단마다 ±5 성향.
const TIERS := [
	{"name": "명문", "budget": 300, "patience": 35},
	{"name": "강팀", "budget": 120, "patience": 25},
	{"name": "중위", "budget": 45, "patience": 15},
	{"name": "약팀", "budget": 0, "patience": 10},
]


## {"countries": COUNTRIES, "clubs": [{id, name, city, country, div, strength, budget, tier, patience}, ...]}
static func generate(rng: RandomNumberGenerator) -> Dictionary:
	var clubs := []
	for c in COUNTRIES.size():
		var info: Dictionary = COUNTRIES[c]
		var cities := []
		for x in info.a:
			for y in info.b:
				cities.append(x + y)
		_shuffle(cities, rng)
		var lv: float = info.level
		for k in TEAMS_PER_DIV * 2:
			var div := 1 if k < TEAMS_PER_DIV else 2
			var r := k % TEAMS_PER_DIV
			var s := 70.0 + lv - r * 1.8 if div == 1 else 57.0 + lv * 0.6 - r * 1.2
			s += rng.randf_range(-2.5, 2.5)
			var suffix: String = info.suffix[rng.randi() % info.suffix.size()]
			var budget := int(20.0 * exp((s - 50.0) / 9.0) * rng.randf_range(0.8, 1.25)) * EOK
			var tier := tier_of(budget)
			clubs.append({
				"id": clubs.size(), "name": "%s %s" % [cities[k], suffix], "city": cities[k], "country": c,
				"div": div, "strength": roundi(s), "budget": budget, "tier": tier.name,
				"patience": tier.patience + rng.randi_range(-5, 5),
			})
	return {"countries": COUNTRIES, "clubs": clubs}


## 구단 등급: 연간 예산 기준. shortcut: 명문은 원래 역사·우승 기록도 봐야 함, 기록 시스템 생기면 추가.
static func tier_of(budget: int) -> Dictionary:
	for t in TIERS:
		if budget >= t.budget * EOK:
			return t
	return TIERS[-1]


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
