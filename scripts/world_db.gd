extends RefCounted
## 가상 세계 데이터: 8개국 × 1·2부 12팀 = 192팀. 같은 rng 시드면 같은 세계.
## 실존 구단·리그 이름은 쓰지 않는다. 도시 이름은 음절 조합으로 만든다(국내만 실제 도시명 + 가상 구단명).

const TEAMS_PER_DIV := 12
const EOK := 100_000_000  # 1억 원

## level: 나라 전체 전력 보정. a×b 음절 조합에서 도시 24개를 뽑는다.
const COUNTRIES := [
	{"name": "한국", "league": "한빛 리그", "level": 3, "cities": [
		"한강", "부산", "인천", "울산", "대구", "광주", "대전", "제주", "수원", "성남", "전주", "포항",
		"창원", "청주", "천안", "안양", "김포", "목포", "여수", "강릉", "춘천", "원주", "진주", "경주"],
		"suffix": ["유나이티드", "마린즈", "포트시티", "웨일스", "블레이즈", "썬더", "코메츠", "오렌지스",
			"레인저스", "팰컨스", "타이탄즈", "스톰", "로버스", "호크스", "미티어", "바이킹스",
			"파이어니어스", "세일러스", "돌핀스", "웨이브스", "레이크스", "마운티니어스", "펄스", "킹스"]},
	{"name": "노르비카", "league": "노르 엘리트", "level": 9,
		"a": ["스카", "브레", "올", "프옐", "하르", "뢰"], "b": ["빅", "단", "스타드", "헤임", "포르스", "룬"],
		"suffix": ["FK", "IL", "유나이티드", "BK", "시티", "로버스"]},
	{"name": "이스파렌", "league": "프리메라 이스파", "level": 12,
		"a": ["산타", "리오", "발", "카사", "알타", "모라"], "b": ["베라", "도사", "마르", "니야", "로사", "메다"],
		"suffix": ["CF", "CD", "데포르티보", "유니온", "SC", "아틀레틱"]},
	{"name": "로세니아", "league": "로세니아 수프레마", "level": 6,
		"a": ["벨", "카르", "오스", "미르", "즐라", "보르"], "b": ["그라드", "노보", "리차", "슬라브", "예보", "다르"],
		"suffix": ["스파르타", "FC", "로코모티브", "즈베즈다", "라보트니크", "유니온"]},
	{"name": "카르덴", "league": "카르덴 마이스터리가", "level": 11,
		"a": ["아일", "브루", "하이", "로트", "발트", "노이"], "b": ["부르크", "하펜", "슈타트", "도르프", "베르크", "탈"],
		"suffix": ["SV", "FC", "SC", "TSV", "슈타르크", "포르투나"]},
	{"name": "오스탈리", "league": "세리에 오스탈", "level": 10,
		"a": ["포르", "산", "카스", "몬테", "베로", "루치"], "b": ["타노", "제노", "렐라", "비아", "치오", "나토"],
		"suffix": ["칼초", "AC", "US", "스포르팅", "FC", "아트레티카"]},
	{"name": "브레타냐", "league": "브레타냐 프리미어", "level": 13,
		"a": ["애시", "브룩", "킹스", "올드", "레드", "노스"], "b": ["필드", "턴", "포드", "햄", "브리지", "몬트"],
		"suffix": ["유나이티드", "시티", "로버스", "애슬레틱", "타운", "원더러스"]},
	{"name": "갈레시아", "league": "리그 갈레", "level": 8,
		"a": ["생", "몽", "르", "보", "샤", "라"], "b": ["베르", "몽드", "로즈", "빌레", "니에르", "텔"],
		"suffix": ["FC", "올랭피크", "AS", "스타드", "RC", "에투알"]},
]


## {"countries": COUNTRIES, "clubs": [{id, name, city, country, div, strength, budget, tier}, ...]}
static func generate(rng: RandomNumberGenerator) -> Dictionary:
	var clubs := []
	for c in COUNTRIES.size():
		var info: Dictionary = COUNTRIES[c]
		var cities: Array = info.get("cities", [])
		if cities.is_empty():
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
			var suffix: String = info.suffix[k] if info.has("cities") else info.suffix[rng.randi() % info.suffix.size()]
			var budget := int(20.0 * exp((s - 50.0) / 9.0) * rng.randf_range(0.8, 1.25)) * EOK
			clubs.append({
				"id": clubs.size(), "name": "%s %s" % [cities[k], suffix], "city": cities[k], "country": c,
				"div": div, "strength": roundi(s), "budget": budget, "tier": tier_of(budget),
			})
	return {"countries": COUNTRIES, "clubs": clubs}


## 구단 등급: 예산(연간) 기준. shortcut: 경계값은 임시, 등급표(4.2) 확정되면 맞출 것.
static func tier_of(budget: int) -> String:
	if budget >= 150 * EOK:
		return "빅클럽"
	if budget >= 50 * EOK:
		return "중위권"
	return "중소"


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
