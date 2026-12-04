extends RefCounted
## 도시 정의 데이터. 도시 하나 = 정의(Dictionary) → city_gen.gd 가 배치를 만든다.
## 손으로 쓴 정의(HAND)가 있으면 그걸 쓰고, 없으면 도시 이름으로 시드를 만들어 자동 정의(_auto).
## 실제 지도를 베끼지 않는다. 그 도시의 특징(해협·강·언덕·운하·광장)만 살려 우리 식으로 배치.
##
## 정의 키
##   name, country, seed, size(한 변 m)
##   identity (필수, IDENTITY_KEYS): 도시마다 결과물이 확 달라 보이게 하는 값
##     terrain: strait|river|canal|hills|coast|flat   — 물·언덕 배치의 성격
##     roads: organic(구불구불 골목: 불규칙 간격·막다른 골목·계단길) | grid(반듯한 격자, 길이 도시를 관통)
##            shortcut: radial(방사형)은 아직 없음 (curve 로 굽은 길만)
##     curve: 길·건물이 같이 휘는 크기(m). 0 = 반듯한 격자, 20~40 = 굽이진 길
##     height_mul: 건물 높이 배율 / palette: 외벽 색 / roofs: 지붕 색
##     transit: ferry|tram|metro (빠른 이동 수단과 거리 풍경) / props: 거리 소품 종류
##     sky: {sky, horizon, sun, fog, sun_pitch} / clothing: 행인 옷 색
##   avenues_x / avenues_z: 큰길 좌표. 0 은 꼭 포함(main.PLACES 가 x=0, z=0 큰길에 붙어 있다)
##   districts: [{id, rect, zone, street(작은 길 간격, 0=없음), rh(작은 길 반폭), cars, roads(구역별 덮어쓰기)}]
##              앞에서부터 처음 맞는 것. 마지막은 rect 없이 기본값
##   zones: {zone: {덮어쓸 키}}  — 이 도시만의 건물 양식 (층수·폭·지붕 등, palette = 외벽 색)
##   water: [Rect2] 이 안에 중심이 있는 큰 블록은 물 / canals: [{v, c, a, b, w}] 좁은 물길(운하·작은 강)
##   bridges: {"x": [..], "z": [..]} 물을 건너는 큰길 / ferries: [[Vector2, Vector2]] 물 건너 뱃길(대중교통)
##   hills: [{pos, r, h}] 언덕 (물가·원점은 자동으로 낮아짐) / trams: [{v, c, a, b}] 트램이 다니는 길
##   parks: [Rect2] 중심이 안에 있는 큰 블록은 통째로 공원 / plazas: [Rect2] 중심이 안에 있는 블록이 광장
##   landmarks: [{kind, name, pos, size, color}]
##              kind: stadium(구단 경기장)·mosque·bazaar·tower·cathedral·hall·market
##   speed: {avenue, street} km/h

const IDENTITY_KEYS := [
	"terrain",
	"roads",
	"curve",
	"height_mul",
	"palette",
	"roofs",
	"transit",
	"props",
	"sky",
	"clothing"
]

const ZONES := {
	"downtown":
	{
		# w: 앞면 폭, d: 깊이, gap: 건물 사이, floors, fh: 층 높이, roof: flat|gable, store: 1층 가게 확률
		"w": [9.0, 14.0],
		"d": [10.0, 16.0],
		"gap": [0.0, 0.6],
		"floors": [5, 10],
		"fh": 3.2,
		"roof": "flat",
		"store": 0.9
	},
	"tower":
	{
		"w": [18.0, 28.0],
		"d": [18.0, 26.0],
		"gap": [8.0, 16.0],
		"floors": [14, 40],
		"fh": 3.6,
		"roof": "flat",
		"store": 0.3
	},
	"shop":
	{
		"w": [7.0, 11.0],
		"d": [8.0, 12.0],
		"gap": [0.0, 0.8],
		"floors": [2, 4],
		"fh": 3.2,
		"roof": "flat",
		"store": 0.85
	},
	"oldtown":
	{
		"w": [4.5, 7.0],
		"d": [7.0, 10.0],
		"gap": [0.0, 0.0],
		"floors": [3, 5],
		"fh": 3.0,
		"roof": "gable",
		"store": 0.35
	},
	"apartment":
	{
		"w": [14.0, 22.0],
		"d": [12.0, 16.0],
		"gap": [3.0, 6.0],
		"floors": [6, 12],
		"fh": 3.0,
		"roof": "flat",
		"store": 0.3
	},
	"terrace":
	{
		"w": [4.6, 5.6],
		"d": [8.0, 9.0],
		"gap": [0.0, 0.0],
		"floors": [2, 2],
		"fh": 2.8,
		"roof": "gable",
		"store": 0.05
	},
	"house":
	{
		"w": [6.0, 8.5],
		"d": [6.0, 8.0],
		"gap": [1.5, 3.5],
		"floors": [1, 2],
		"fh": 2.8,
		"roof": "gable",
		"store": 0.0
	},
	"villa":
	{
		"w": [10.0, 14.0],
		"d": [9.0, 12.0],
		"gap": [6.0, 10.0],
		"floors": [2, 3],
		"fh": 3.0,
		"roof": "gable",
		"store": 0.0
	},
	"industrial":
	{
		"w": [18.0, 30.0],
		"d": [14.0, 22.0],
		"gap": [2.0, 5.0],
		"floors": [1, 2],
		"fh": 4.5,
		"roof": "flat",
		"store": 0.0
	},
	"mill":
	{
		"w": [30.0, 55.0],
		"d": [16.0, 22.0],
		"gap": [2.0, 6.0],
		"floors": [4, 7],
		"fh": 3.8,
		"roof": "flat",
		"store": 0.0
	},
}

## 나라별: 좌측통행, 벌금 배율, 지붕·외벽 경향, 하늘 (자동 정의에 씀)
const COUNTRY := {
	"잉글랜드":
	{
		"drive_left": true,
		"fine": 1.2,
		"roofs": ["4a4f5a", "5a5f6a", "7a4b3a"],
		"walls": ["a8452f", "b5523a", "c9b8a0", "94402c", "e3dccd"],
		"sky": "grey",
		"marks": ["hall", "cathedral"],
		"shops": ["펍", "피시앤칩스", "카페", "약국", "신문가게", "빵집", "정육점", "서점", "마트", "이발소", "중고가게", "옷가게"]
	},
	"스페인":
	{
		"drive_left": false,
		"fine": 1.0,
		"roofs": ["c0603a", "b5543a", "d07a4a"],
		"walls": ["f2e6cf", "efd9b4", "f5f0e6", "e8c99a", "dfe6ea"],
		"sky": "warm",
		"marks": ["cathedral", "market"],
		"shops": ["타파스", "카페", "빵집", "약국", "과일가게", "정육점", "와인가게", "옷가게", "신발가게", "아이스크림"]
	},
	"독일":
	{
		"drive_left": false,
		"fine": 1.1,
		"roofs": ["9a3b2a", "5a5f6a", "8a4b3a"],
		"walls": ["e8e2d6", "d5dce4", "f2e6cf", "c8b8a0", "b9c4cc"],
		"sky": "mild",
		"marks": ["hall", "cathedral"],
		"shops": ["빵집", "정육점", "맥주집", "카페", "약국", "서점", "마트", "케밥", "자전거가게", "꽃집"]
	},
	"이탈리아":
	{
		"drive_left": false,
		"fine": 1.0,
		"roofs": ["c0603a", "c87048", "a8503a"],
		"walls": ["e9b87a", "d9905f", "f0d9a8", "e6c6a2", "c97f5a"],
		"sky": "warm",
		"marks": ["cathedral", "tower"],
		"shops": ["피자", "젤라토", "카페", "빵집", "약국", "치즈가게", "파스타", "옷가게", "신발가게", "와인가게"]
	},
	"프랑스":
	{
		"drive_left": false,
		"fine": 1.0,
		"roofs": ["5a6478", "4f5a6b", "a8603a"],
		"walls": ["efe6d2", "e6dcc4", "f4efe4", "d9cdb4"],
		"sky": "mild",
		"marks": ["cathedral", "hall"],
		"shops": ["빵집", "카페", "치즈가게", "약국", "정육점", "꽃집", "서점", "와인가게", "옷가게", "과자점"]
	},
	"포르투갈":
	{
		"drive_left": false,
		"fine": 0.9,
		"roofs": ["c8603a", "d27a4a", "b8503a"],
		"walls": ["f2d16b", "e88a6a", "f5ecd7", "8cc2d6", "e9b4c4"],
		"sky": "warm",
		"marks": ["cathedral", "tower"],
		"shops": ["카페", "빵집", "타르트", "생선가게", "약국", "와인가게", "타일가게", "옷가게", "과일가게", "식당"]
	},
	"네덜란드":
	{
		"drive_left": false,
		"fine": 1.1,
		"roofs": ["8a3b2a", "4a4f5a", "9a5a3a"],
		"walls": ["8a3b2a", "a4553a", "6b3a2a", "e8e2d6", "c2a68a"],
		"sky": "grey",
		"marks": ["hall", "market"],
		"shops": ["치즈가게", "자전거가게", "카페", "빵집", "꽃집", "약국", "감자튀김", "서점", "마트", "옷가게"]
	},
	"터키":
	{
		"drive_left": false,
		"fine": 0.8,
		"roofs": ["b8503a", "c8703a", "8a4b3a"],
		"walls": ["e9c48a", "d98c5f", "f2e2c4", "c7d3b0", "e6b8a2"],
		"sky": "warm",
		"marks": ["mosque", "bazaar"],
		"shops": ["케밥", "찻집", "시미트", "바클라바", "향신료", "양탄자", "카페", "약국", "이발소", "과일가게", "보석가게", "로쿰"]
	},
}
const SKIES := {
	"warm":
	{"sky": "6fb2e6", "horizon": "f1dcbc", "sun": "ffe6c4", "fog": 0.0022, "sun_pitch": -50.0},
	"mild":
	{"sky": "7ab4e0", "horizon": "dcebf2", "sun": "fff2e0", "fog": 0.0025, "sun_pitch": -45.0},
	"grey":
	{"sky": "9fb0c2", "horizon": "d4d9de", "sun": "e6ebf0", "fog": 0.003, "sun_pitch": -35.0},
}
## 가게 종류 (나라 목록이 없을 때). 나라별은 COUNTRY.shops
const SHOPS := [
	"카페", "빵집", "약국", "꽃집", "서점", "안경점", "미용실", "세탁소", "마트", "피자", "옷가게", "신발가게", "정육점", "과일가게"
]
const FINES := {
	"speeding": 100_000, "red_light": 150_000, "accident": 300_000, "pedestrian": 1_000_000
}

const HAND := {
	# 기준 도시. 해협이 도시를 동서로 가르고, 서쪽은 만(灣)이 다시 남북으로 가른다.
	# 남서: 일곱 언덕 구시가지(골목·바자르·큰 사원) / 북서: 언덕 위 번화가 / 그 북쪽: 고층 업무지구
	# 동쪽 해안: 남은 상가, 북은 언덕 주거지. 다리 4개(해협 2·만 2) + 페리 3항로. 구단 4개.
	"이스탄불":
	{
		"name": "이스탄불",
		"country": "터키",
		"seed": 4153,
		"size": 3000.0,
		"identity":
		{
			"terrain": "strait",
			"roads": "organic",
			"curve": 34.0,
			"height_mul": 1.0,
			"palette":
			["e9c48a", "d98c5f", "f2e2c4", "c7d3b0", "e6b8a2", "b9cfd9", "f0d9a8", "e2a07a"],
			"roofs": ["b8503a", "c8703a", "a84a32"],
			"transit": ["ferry", "tram", "metro"],
			"props": ["tree", "lamp", "simit", "bench", "cat"],
			"sky":
			{
				"sky": "78b4e2",
				"horizon": "f3dcc0",
				"sun": "ffe2b8",
				"fog": 0.0024,
				"sun_pitch": -42.0
			},
			"clothing":
			["c0392b", "2c3e50", "e67e22", "16a085", "f5f0e6", "7f8c8d", "8e44ad", "d35400"],
		},
		"avenues_x": [-1200.0, -900.0, -600.0, -300.0, 0.0, 200.0, 600.0, 850.0, 1100.0],
		"avenues_z":
		[
			-1300.0,
			-1150.0,
			-900.0,
			-700.0,
			-450.0,
			-200.0,
			-80.0,
			180.0,
			450.0,
			700.0,
			950.0,
			1150.0
		],
		"districts":
		[
			{
				"id": "bazaar",
				"rect": Rect2(-600, -80, 300, 260),
				"zone": "shop",
				"street": 24.0,
				"rh": 2.4,
				"cars": false
			},
			{
				"id": "peninsula",
				"rect": Rect2(-1200, -80, 1400, 1230),
				"zone": "oldtown",
				"street": 32.0,
				"rh": 3.0
			},
			{
				"id": "hill_town",
				"rect": Rect2(-1200, -700, 1400, 500),
				"zone": "shop",
				"street": 34.0,
				"rh": 3.2
			},
			{
				"id": "business",
				"rect": Rect2(-1200, -1500, 1400, 800),
				"zone": "tower",
				"street": 110.0,
				"roads": "grid"
			},
			{
				"id": "east_shore",
				"rect": Rect2(600, -200, 900, 1350),
				"zone": "shop",
				"street": 38.0,
				"rh": 3.2
			},
			{
				"id": "east_hills",
				"rect": Rect2(600, -1500, 900, 1300),
				"zone": "apartment",
				"street": 60.0
			},
			{"id": "default", "zone": "house", "street": 50.0},
		],
		"zones":
		{
			"oldtown": {"floors": [2, 5], "w": [4.0, 6.5]},
			"shop": {"floors": [3, 6]},
			"apartment": {"floors": [5, 10], "palette": ["efe6d6", "e3d2bc", "d8dfe4", "f2e2c4"]},
			"tower": {"palette": ["7fa6c8", "9fb8cc", "c8d4dc", "5f86a8", "b0c4d4"]},
		},
		# 해협(남북으로 길게) + 만(서쪽에서 해협으로) + 남쪽 바다
		"water":
		[Rect2(200, -1600, 400, 3200), Rect2(-900, -200, 1100, 120), Rect2(-1600, 1150, 3200, 600)],
		"canals": [],
		"bridges": {"x": [-300.0, 0.0], "z": [-700.0, -1150.0]},
		"ferries":
		[
			[Vector2(190, 120), Vector2(610, 330)],
			[Vector2(190, -240), Vector2(610, -480)],
			[Vector2(190, -880), Vector2(610, -880)]
		],
		"hills":
		[
			{"pos": Vector2(-700, 300), "r": 190.0, "h": 26.0},
			{"pos": Vector2(-420, 520), "r": 170.0, "h": 30.0},
			{"pos": Vector2(-180, 760), "r": 160.0, "h": 22.0},
			{"pos": Vector2(-650, 820), "r": 200.0, "h": 28.0},
			{"pos": Vector2(-950, 520), "r": 180.0, "h": 24.0},
			{"pos": Vector2(-300, -470), "r": 260.0, "h": 42.0},
			{"pos": Vector2(950, -900), "r": 320.0, "h": 70.0},
			{"pos": Vector2(1050, 250), "r": 220.0, "h": 26.0},
		],
		"trams":
		[
			{"v": false, "c": 180.0, "a": -1200.0, "b": 200.0},
			{"v": true, "c": -300.0, "a": -80.0, "b": 1150.0}
		],
		"parks": [Rect2(-1200, -1150, 300, 250), Rect2(850, -1300, 250, 400)],
		"plazas": [Rect2(-330, 300, 80, 80)],
		"landmarks":
		[
			{
				"kind": "stadium",
				"name": "업무지구 경기장",
				"pos": Vector2(-450, -1020),
				"size": Vector3(150, 30, 110),
				"color": "d9a03a"
			},
			{
				"kind": "stadium",
				"name": "언덕 경기장",
				"pos": Vector2(-760, -560),
				"size": Vector3(120, 24, 90),
				"color": "c0392b"
			},
			{
				"kind": "stadium",
				"name": "동쪽 해안 경기장",
				"pos": Vector2(980, 560),
				"size": Vector3(140, 28, 100),
				"color": "2c6fd1"
			},
			{
				"kind": "stadium",
				"name": "성벽 경기장",
				"pos": Vector2(-1050, 880),
				"size": Vector3(110, 20, 80),
				"color": "2e9e5b"
			},
			{
				"kind": "mosque",
				"name": "큰 사원",
				"pos": Vector2(-150, 330),
				"size": Vector3(46, 34, 46),
				"color": "e8e0d0"
			},
			{
				"kind": "mosque",
				"name": "언덕 사원",
				"pos": Vector2(-560, 690),
				"size": Vector3(36, 28, 36),
				"color": "ece4d4"
			},
			{
				"kind": "mosque",
				"name": "해안 사원",
				"pos": Vector2(720, -560),
				"size": Vector3(32, 26, 32),
				"color": "efe8dc"
			},
			{
				"kind": "bazaar",
				"name": "큰 시장",
				"pos": Vector2(-450, 40),
				"size": Vector3(110, 10, 70),
				"color": "d9b07a"
			},
			{
				"kind": "tower",
				"name": "언덕 망루",
				"pos": Vector2(-120, -320),
				"size": Vector3(12, 46, 12),
				"color": "c9b89a"
			},
		],
		"speed": {"avenue": 50, "street": 30},
	},
	# 비교용: 평지 반듯한 격자, 붉은 벽돌 공장·연립주택 줄, 운하, 흐린 하늘, 트램
	"맨체스터":
	{
		"name": "맨체스터",
		"country": "잉글랜드",
		"seed": 9021,
		"size": 2400.0,
		"identity":
		{
			"terrain": "canal",
			"roads": "grid",
			"curve": 0.0,
			"height_mul": 1.0,
			"palette": ["a8452f", "b5523a", "94402c", "c06a4a", "8a3b2a", "7a3426"],
			"roofs": ["4a4f5a", "5a5f6a", "3e434c"],
			"transit": ["tram"],
			"props": ["lamp", "bollard", "phonebox", "bin", "tree"],
			"sky":
			{
				"sky": "9aaabb",
				"horizon": "d2d6da",
				"sun": "e4e8ee",
				"fog": 0.0032,
				"sun_pitch": -32.0
			},
			"clothing":
			["2c3e50", "34495e", "7f8c8d", "6d4c41", "1a237e", "95a5a6", "263238", "b71c1c"],
		},
		"avenues_x": [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0],
		"avenues_z": [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0],
		"districts":
		[
			{
				"id": "centre",
				"rect": Rect2(-300, -300, 600, 600),
				"zone": "downtown",
				"street": 60.0
			},
			{"id": "mills", "rect": Rect2(300, -900, 900, 900), "zone": "mill", "street": 75.0},
			{
				"id": "terraces",
				"rect": Rect2(-1200, 0, 900, 1200),
				"zone": "terrace",
				"street": 45.0
			},
			{"id": "south", "rect": Rect2(-300, 300, 1500, 900), "zone": "terrace", "street": 45.0},
			{"id": "default", "zone": "shop", "street": 60.0},
		],
		"zones":
		{
			"downtown":
			{"floors": [4, 9], "palette": ["b5523a", "c9b8a0", "8f9aa3", "a8452f", "d6cfc2"]}
		},
		"water": [],
		"canals":
		[
			{"v": false, "c": 330.0, "a": -1200.0, "b": 1200.0, "w": 12.0},
			{"v": true, "c": 660.0, "a": -1200.0, "b": 300.0, "w": 12.0}
		],
		"bridges": {"x": [], "z": []},
		"ferries": [],
		"hills": [],
		"trams":
		[
			{"v": true, "c": 0.0, "a": -900.0, "b": 900.0},
			{"v": false, "c": -300.0, "a": -900.0, "b": 900.0}
		],
		"parks": [Rect2(-900, -900, 300, 300), Rect2(600, 600, 300, 300)],
		"plazas": [Rect2(80, -130, 70, 70)],
		"landmarks":
		[
			{
				"kind": "stadium",
				"name": "서쪽 경기장",
				"pos": Vector2(-750, -450),
				"size": Vector3(150, 30, 110),
				"color": "c0392b"
			},
			{
				"kind": "stadium",
				"name": "동쪽 경기장",
				"pos": Vector2(750, 750),
				"size": Vector3(140, 28, 100),
				"color": "4aa3df"
			},
			{
				"kind": "hall",
				"name": "시청",
				"pos": Vector2(150, -220),
				"size": Vector3(50, 22, 40),
				"color": "b9a58a"
			},
		],
		"speed": {"avenue": 50, "street": 30},
	},
}


static func get_def(city: String, country := "") -> Dictionary:
	if HAND.has(city):
		return HAND[city]
	return _auto(city, country)


static func country_of(def: Dictionary) -> Dictionary:
	return COUNTRY.get(def.get("country", ""), COUNTRY["터키"])


static func zone(def: Dictionary, z: String) -> Dictionary:
	## 기본 구역 양식 + 이 도시 덮어쓰기 + 정체성 색
	var out: Dictionary = ZONES[z].duplicate()
	out.walls = def.identity.palette
	var over: Dictionary = def.get("zones", {}).get(z, {})
	for k in over:
		out["walls" if k == "palette" else k] = over[k]
	return out


static func missing(def: Dictionary) -> Array:
	## 정체성 필수 항목 중 빠진 것 (테스트가 모든 도시에 대해 확인)
	var out := []
	for k in IDENTITY_KEYS:
		if not def.get("identity", {}).has(k):
			out.append(k)
	return out


static func _auto(city: String, country: String) -> Dictionary:
	## 손 정의가 없는 도시: 이름 해시로 지형·길 형태·양식을 고른다. 같은 이름 → 같은 도시.
	## shortcut: 그 도시 고유 특징은 모름(나라 경향 + 랜덤). 도시별 손 정의로 하나씩 교체할 것
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(city)
	var co: Dictionary = COUNTRY.get(country, COUNTRY["터키"])
	var size := 2000.0 + 200.0 * rng.randi_range(0, 4)
	var half := size / 2
	var terrain: String = ["river", "coast", "hills", "flat", "canal"][rng.randi() % 5]
	var roads: String = "grid" if rng.randf() < 0.45 else "organic"
	var ax: Array = [0.0]
	var az: Array = [0.0]
	var spacing := rng.randf_range(220, 340)
	for arr in [ax, az]:
		for s in [-1.0, 1.0]:
			var p := 0.0
			while true:
				p += spacing if roads == "grid" else rng.randf_range(180, 360)
				if p > half - 120:
					break
				arr.append(p * s)
		arr.sort()
	var zones := [
		"downtown",
		"shop",
		"oldtown",
		"apartment",
		"house",
		"villa",
		"industrial",
		"terrace",
		"mill",
		"tower"
	]
	var center_zone := "oldtown" if roads == "organic" else "downtown"
	var districts := [
		{
			"id": "center",
			"rect": Rect2(-280, -260, 560, 520),
			"zone": center_zone,
			"street": 34.0 if roads == "organic" else 60.0
		}
	]
	for i in 5:
		var z: String = zones[1 + rng.randi() % (zones.size() - 1)]
		var c := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		var w := rng.randf_range(400, 900)
		var d := {"id": "d%d" % i, "rect": Rect2(c.x - w / 2, c.y - w / 2, w, w), "zone": z}
		d.street = (
			{"oldtown": 34.0, "industrial": 0.0, "villa": 90.0, "tower": 110.0, "terrace": 45.0}
			. get(z, rng.randf_range(55, 85))
		)
		if z == "oldtown":
			d.rh = 2.8
		districts.append(d)
	districts.append(
		{"id": "default", "zone": "shop" if rng.randf() < 0.5 else "house", "street": 60.0}
	)
	var water: Array = []
	var canals: Array = []
	var bridges := {"x": [], "z": []}
	var hills: Array = []
	match terrain:
		"river":  # 도시를 가로지르는 강 (남북 큰길 일부가 다리)
			var k := az.size() - 2 if az.size() > 3 else az.size() - 1
			water.append(Rect2(-half - 200, az[k] + 1, size + 400, 150))
			bridges.x = ax.filter(func(v): return int(v / 10) % 2 == 0)
		"coast":
			water.append(Rect2(-half - 200, az[az.size() - 1] + 1, size + 400, 800))
		"canal":
			canals.append(
				{
					"v": false,
					"c": az[1] + 30.0 if az.size() > 2 else 300.0,
					"a": -half,
					"b": half,
					"w": 12.0
				}
			)
	if terrain == "hills" or rng.randf() < 0.4:
		for i in 4:
			var hp := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
			hills.append({"pos": hp, "r": rng.randf_range(150, 300), "h": rng.randf_range(15, 45)})
	var stadiums := []
	for i in 3:
		var sp := Vector2(
			rng.randf_range(-half + 200, half - 200), rng.randf_range(-half + 200, -200)
		)
		var col := (
			"%02x%02x%02x"
			% [rng.randi_range(40, 220), rng.randi_range(40, 220), rng.randi_range(40, 220)]
		)
		stadiums.append(
			{
				"kind": "stadium",
				"name": "경기장 %d" % (i + 1),
				"pos": sp,
				"size": Vector3(130, 24, 95),
				"color": col
			}
		)
	var marks: Array = co.get("marks", ["cathedral", "hall"])
	var others := []
	var mark_size := {
		"cathedral": Vector3(24, 28, 40),
		"hall": Vector3(44, 20, 36),
		"tower": Vector3(12, 44, 12),
		"mosque": Vector3(36, 28, 36),
		"bazaar": Vector3(90, 10, 60),
		"market": Vector3(40, 10, 30)
	}
	var mark_name := {
		"cathedral": "성당",
		"hall": "시청",
		"tower": "탑",
		"mosque": "사원",
		"bazaar": "시장",
		"market": "시장"
	}
	for k in 2:  # 도심 랜드마크 둘 (나라 경향에서 고름)
		var kind: String = marks[rng.randi() % marks.size()]
		var pos := Vector2(150, -130) if k == 0 else Vector2(-170, 150)
		others.append(
			{
				"kind": kind,
				"name": "%s %d" % [mark_name[kind], k + 1],
				"pos": pos,
				"size": mark_size[kind],
				"color": "efe4cc"
			}
		)
	# 정체성: 같은 나라 도시끼리도 갈리게 이름 해시로 흔든다
	var sky: Dictionary = SKIES[co.sky].duplicate()
	sky.sun_pitch = sky.sun_pitch + rng.randf_range(-8, 8)
	sky.fog = sky.fog * rng.randf_range(0.7, 1.4)
	var shift := rng.randf_range(-0.05, 0.05)
	var vshift := rng.randf_range(-0.12, 0.08)
	var palette := []
	for w in co.walls:
		var wc := Color(w)
		palette.append(
			(
				Color
				. from_hsv(fposmod(wc.h + shift, 1.0), wc.s, clampf(wc.v + vshift, 0.2, 1.0))
				. to_html(false)
			)
		)
	var tones := [
		["c0392b", "e67e22", "f1c40f", "f5f0e6", "16a085", "8e44ad"],
		["2c3e50", "34495e", "7f8c8d", "263238", "6d4c41", "95a5a6"],
		["e86a5c", "4aa3df", "f2c14e", "7bc47f", "b58bd6", "f5f5f0"],
		["1a1a1a", "f5f5f0", "b71c1c", "37474f", "d7ccc8", "5d4037"],
	]
	var pool := ["tree", "bench", "bollard", "phonebox", "bin", "cat", "simit"]
	var props := ["lamp"]
	while props.size() < 4:
		var pr: String = pool[rng.randi() % pool.size()]
		if not pr in props:
			props.append(pr)
	var skyline: float = [0.6, 1.0, 1.0, 1.6][rng.randi() % 4]  # 낮은 도시 · 보통 · 고층
	if skyline > 1.2:
		districts.insert(
			0,
			{"id": "towers", "rect": Rect2(-1000, -900, 700, 500), "zone": "tower", "street": 110.0}
		)
	var transit: Array = [["tram"], ["metro"], ["tram", "metro"], []][rng.randi() % 4]
	return {
		"name": city,
		"country": country,
		"seed": hash(city) & 0xffff,
		"size": size,
		"identity":
		{
			"terrain": terrain,
			"roads": roads,
			"curve": rng.randf_range(18, 40) if roads == "organic" else 0.0,
			"height_mul": skyline * rng.randf_range(0.9, 1.1),
			"palette": palette,
			"roofs": co.roofs,
			"transit": transit,
			"props": props,
			"sky": sky,
			"clothing": tones[rng.randi() % tones.size()],
		},
		"avenues_x": ax,
		"avenues_z": az,
		"districts": districts,
		"zones": {},
		"water": water,
		"canals": canals,
		"bridges": bridges,
		"ferries": [],
		"hills": hills,
		"trams": [],
		"parks":
		[Rect2(rng.randf_range(-half, half - 300), rng.randf_range(-half, half - 300), 300, 240)],
		"plazas": [],
		"landmarks": stadiums + others,
		"speed": {"avenue": 50, "street": 30},
	}
