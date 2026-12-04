extends RefCounted
## 세계 데이터: 유럽 8개국(실제 나라·도시) × 1·2부 12팀 = 192팀. 같은 rng 시드면 같은 세계.
## 리그명·구단명은 가상. 구단명 = 실제 도시 + 가상 별칭이고, 실제 구단에 흔한 접미사
## (유나이티드·시티·레알·아틀레티코·스포르팅·인테르·FC·AC 등)는 쓰지 않는다. 큰 도시는 여러 구단(더비).
## 구단 전력(strength)은 선수(player_db.gd)에서 계산: 아래 공식 값은 선수 생성 목표이고, 생성 뒤 선수 기준으로 덮어쓴다.

const PlayerDB := preload("res://scripts/player_db.gd")

const TEAMS_PER_DIV := 12
const EOK := 100_000_000  # 1억 원

## level: 나라 전체 전력 보정. 앞 5개 = 빅 리그, 뒤 3개 = 중소 리그.
## 리그명: 나라마다 공통 이름 + 골드(1부)/실버(2부). 실제 리그 이름 구조는 따르지 않는다.
const COUNTRIES := [
	{
		"name": "잉글랜드",
		"league": "로열 오크 골드",
		"league2": "로열 오크 실버",
		"level": 13,
		"cities":
		[
			"런던",
			"런던",
			"런던",
			"맨체스터",
			"맨체스터",
			"리버풀",
			"리버풀",
			"버밍엄",
			"버밍엄",
			"셰필드",
			"셰필드",
			"리즈",
			"뉴캐슬",
			"브리스틀",
			"노팅엄",
			"레스터",
			"사우샘프턴",
			"포츠머스",
			"코번트리",
			"브라이턴",
			"플리머스",
			"스토크",
			"노리치",
			"입스위치"
		],
		"suffix": ["랜턴스", "하운즈", "크로우스", "스태그스", "파이크스", "아처스", "비컨스", "앤빌스"]
	},
	{
		"name": "스페인",
		"league": "그란 솔 골드",
		"league2": "그란 솔 실버",
		"level": 12,
		"cities":
		[
			"마드리드",
			"마드리드",
			"마드리드",
			"바르셀로나",
			"바르셀로나",
			"세비야",
			"세비야",
			"발렌시아",
			"발렌시아",
			"빌바오",
			"사라고사",
			"말라가",
			"그라나다",
			"코르도바",
			"알리칸테",
			"비고",
			"산탄데르",
			"오비에도",
			"히혼",
			"팜플로나",
			"카디스",
			"무르시아",
			"바야돌리드",
			"부르고스"
		],
		"suffix": ["레요스", "토로스", "알바", "센티넬라", "코메타스", "가비오타스", "펠리카노스", "파로스"]
	},
	{
		"name": "독일",
		"league": "아이젠크로네 골드",
		"league2": "아이젠크로네 실버",
		"level": 11,
		"cities":
		[
			"베를린",
			"베를린",
			"베를린",
			"뮌헨",
			"뮌헨",
			"함부르크",
			"함부르크",
			"쾰른",
			"쾰른",
			"프랑크푸르트",
			"슈투트가르트",
			"도르트문트",
			"뒤셀도르프",
			"라이프치히",
			"브레멘",
			"하노버",
			"뉘른베르크",
			"드레스덴",
			"보훔",
			"아우크스부르크",
			"킬",
			"로스토크",
			"마인츠",
			"카를스루에"
		],
		"suffix": ["블리츠", "아이헨", "슈테른", "팔켄", "클링에", "브뤼케", "펠젠", "루흐스"]
	},
	{
		"name": "이탈리아",
		"league": "아우레아 골드",
		"league2": "아우레아 실버",
		"level": 11,
		"cities":
		[
			"로마",
			"로마",
			"밀라노",
			"밀라노",
			"토리노",
			"토리노",
			"나폴리",
			"나폴리",
			"제노바",
			"제노바",
			"피렌체",
			"볼로냐",
			"베로나",
			"팔레르모",
			"바리",
			"카타니아",
			"파르마",
			"칼리아리",
			"레체",
			"우디네",
			"베네치아",
			"브레시아",
			"페루자",
			"모데나"
		],
		"suffix": ["스텔레", "프레체", "레오니", "코르비", "오르시", "갈레오니", "판테레", "차날레"]
	},
	{
		"name": "프랑스",
		"league": "플뢰르 골드",
		"league2": "플뢰르 실버",
		"level": 9,
		"cities":
		[
			"파리",
			"파리",
			"파리",
			"마르세유",
			"마르세유",
			"리옹",
			"리옹",
			"보르도",
			"릴",
			"니스",
			"낭트",
			"툴루즈",
			"스트라스부르",
			"렌",
			"몽펠리에",
			"생테티엔",
			"랭스",
			"메스",
			"낭시",
			"르아브르",
			"앙제",
			"브레스트",
			"캉",
			"디종"
		],
		"suffix": ["랑테른", "퀴라시에", "아르무아", "솔레유", "무에트", "셰브뢰유", "비종", "페콩"]
	},
	{
		"name": "터키",
		"league": "크루나 골드",
		"league2": "크루나 실버",
		"level": 5,
		"cities":
		[
			"이스탄불",
			"이스탄불",
			"이스탄불",
			"이스탄불",
			"앙카라",
			"앙카라",
			"이즈미르",
			"이즈미르",
			"부르사",
			"안탈리아",
			"트라브존",
			"콘야",
			"아다나",
			"가지안테프",
			"카이세리",
			"삼순",
			"에스키셰히르",
			"시바스",
			"리제",
			"디야르바크르",
			"말라티아",
			"데니즐리",
			"메르신",
			"에르주룸"
		],
		"suffix": ["위으트", "퇴르", "일드즈", "도안", "보으차", "디렌", "체릭", "쉼셱"]
	},
	{
		"name": "포르투갈",
		"league": "아틀란티카 골드",
		"league2": "아틀란티카 실버",
		"level": 7,
		"cities":
		[
			"리스본",
			"리스본",
			"리스본",
			"포르투",
			"포르투",
			"브라가",
			"브라가",
			"기마랑이스",
			"코임브라",
			"파루",
			"아베이루",
			"세투발",
			"비제우",
			"레이리아",
			"푼샬",
			"에스토릴",
			"포르티망",
			"빌라헤알",
			"브라간사",
			"에보라",
			"아로카",
			"샤베스",
			"카스텔루브랑쿠",
			"베자"
		],
		"suffix": ["가이보타스", "파롤", "안코라스", "카라벨라스", "마레스", "소브레이로스", "아술", "레메스"]
	},
	{
		"name": "네덜란드",
		"league": "노르드스타 골드",
		"league2": "노르드스타 실버",
		"level": 6,
		"cities":
		[
			"암스테르담",
			"암스테르담",
			"로테르담",
			"로테르담",
			"헤이그",
			"헤이그",
			"위트레흐트",
			"에인트호번",
			"흐로닝언",
			"틸뷔르흐",
			"알크마르",
			"브레다",
			"아른험",
			"네이메헌",
			"즈볼러",
			"레이우아르던",
			"마스트리흐트",
			"엔스헤데",
			"헤이렌베인",
			"아펠도른",
			"하를럼",
			"델프트",
			"레이던",
			"데벤터르"
		],
		"suffix": ["몰렌", "폴더르", "레이거스", "토렌", "클롬펜", "스테렌", "하벤", "데이크"]
	},
]

## 등급별 기본 인내심 = 이사회 신뢰가 이 아래로 떨어지면 경질. 구단마다 ±5 성향.
const TIERS := [
	{"name": "명문", "budget": 300, "patience": 35},
	{"name": "강팀", "budget": 120, "patience": 25},
	{"name": "중위", "budget": 45, "patience": 15},
	{"name": "약팀", "budget": 0, "patience": 10},
]


## {"countries": COUNTRIES, "clubs": [{id, name, city, country, div, strength, budget, tier, patience}, ...], "players": PlayerDB}
static func generate(rng: RandomNumberGenerator) -> Dictionary:
	var clubs := []
	for c in COUNTRIES.size():
		var info: Dictionary = COUNTRIES[c]
		var cities: Array = info.cities.duplicate()
		_shuffle(cities, rng)
		var used := {}  # 도시별로 쓴 별칭 (같은 도시 구단끼리 안 겹치게)
		var lv: float = info.level
		for k in TEAMS_PER_DIV * 2:
			var div := 1 if k < TEAMS_PER_DIV else 2
			var r := k % TEAMS_PER_DIV
			var s := 70.0 + lv - r * 1.8 if div == 1 else 57.0 + lv * 0.6 - r * 1.2
			s += rng.randf_range(-2.5, 2.5)
			var free: Array = info.suffix.filter(func(x): return not used.has(cities[k] + x))
			var suffix: String = free[rng.randi() % free.size()]
			used[cities[k] + suffix] = true
			var budget := int(20.0 * exp((s - 50.0) / 9.0) * rng.randf_range(0.8, 1.25)) * EOK
			var tier := tier_of(budget)
			(
				clubs
				. append(
					{
						"id": clubs.size(),
						"name": "%s %s" % [cities[k], suffix],
						"city": cities[k],
						"country": c,
						"div": div,
						"strength": roundi(s),
						"budget": budget,
						"tier": tier.name,
						"patience": tier.patience + rng.randi_range(-5, 5),
					}
				)
			)
	# 선수는 따로 시드(같은 세계 시드 → 같은 선수). rng 순서를 안 건드려야 기존 세계·일정이 그대로다
	var players := PlayerDB.new()
	players.generate(clubs, hash([rng.seed, "players"]))
	for c in clubs:
		c.strength = roundi(players.club_strength[c.id])
	return {"countries": COUNTRIES, "clubs": clubs, "players": players}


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
