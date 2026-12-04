extends RefCounted
## 도시 정의 데이터. 도시 하나 = 정의(Dictionary) → city_gen.gd 가 배치를 만든다.
## 손으로 쓴 정의(HAND)가 있으면 그걸 쓰고, 없으면 도시 이름으로 시드를 만들어 자동 정의(_auto).
## 실제 지도를 베끼지 않는다. 그 도시의 특징(해협·강·언덕·운하·광장)만 살려 우리 식으로 배치.
##
## 정의 키
##   name, country, seed, size(한 변 m)
##   identity (필수, IDENTITY_KEYS): 도시마다 결과물이 확 달라 보이게 하는 값
##     terrain: strait|river|canal|hills|coast|flat   — 물·언덕 배치의 성격
##     roads: organic|grid|radial — 구역 패턴 기본값 (구역마다 pattern 으로 덮어씀)
##     curve: 큰길이 굽이치는 크기(m). 0 = 곧은 큰길
##     height_mul: 건물 높이 배율 / palette: 외벽 색 / roofs: 지붕 색
##     transit: ferry|tram|metro (빠른 이동 수단과 거리 풍경) / props: 거리 소품 종류
##     sky: {sky, horizon, sun, fog, sun_pitch} / clothing: 행인 옷 색
##   avenues: [{pts: [Vector2..], bridge(물 건너도 됨), straight(안 굽힘), tram, rh}] 큰길 꺾은선.
##            원점을 지나는 x=0, z=0 곧은 길이 꼭 있어야 한다(main.PLACES 가 붙어 있음. 원점 150m 안은 안 굽음)
##   districts: [{id, at(씨앗점), w(거리 가중치: 클수록 좁은 구역), zone, pattern(organic|grid|radial),
##               angle(길 방향, 도), street(작은 길 간격, 0=없음), rh(작은 길 반폭), cars, bend(격자 굽힘 0~), spokes}]
##              경계 = 가장 가까운 씨앗점 + 노이즈 → 네모가 아닌 모양
##   zones: {zone: {덮어쓸 키}}  — 이 도시만의 건물 양식 (층수·폭·지붕 등, palette = 외벽 색)
##   water: [{kind: "ribbon", pts, w, meander} 굽이치는 물길(해협·강·운하) | {kind: "poly", pts} 바다·호수]
##   ferries: [[Vector2, Vector2]] 물 건너 뱃길(대중교통). 좁은 물(26m 이하)은 작은 길도 다리로 건넌다
##   hills: [{pos, r, h}] 언덕 (물가·원점은 자동으로 낮아짐)
##   parks / plazas: [{at, r}] 둥근 공원 / 광장 (radial 구역 씨앗점에 광장을 두면 둘레로 방사형 길)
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

static var HAND := {
	# 기준 도시. 굽이치는 해협이 도시를 동서로 가르고, 서쪽은 만(灣)이 다시 남북으로 가른다.
	# 남서: 일곱 언덕 구시가지(굽은 골목·바자르·큰 사원·방사형 광장) / 북서: 언덕 위 번화가 / 그 북쪽: 고층 업무지구
	# 동쪽 해안: 상가, 북은 언덕 주거지, 남은 방사형 광장 동네. 다리 4개(해협 2·만 2) + 페리 3항로. 구단 4개.
	# 동네마다 길 방향이 다르다(angle).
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
			"palette": ["e9c48a", "d98c5f", "f2e2c4", "c7d3b0", "e6b8a2", "b9cfd9", "f0d9a8", "e2a07a"],
			"roofs": ["b8503a", "c8703a", "a84a32"],
			"transit": ["ferry", "tram", "metro"],
			"props": ["tree", "lamp", "simit", "bench", "cat"],
			"sky": {"sky": "78b4e2", "horizon": "f3dcc0", "sun": "ffe2b8", "fog": 0.0024, "sun_pitch": -42.0},
			"clothing": ["c0392b", "2c3e50", "e67e22", "16a085", "f5f0e6", "7f8c8d", "8e44ad", "d35400"],
		},
		"avenues":
		[
			{"pts": [Vector2(-1450, 0), Vector2(520, 0)], "tram": true},  # 원점 동서 (해협 앞에서 끝)
			{"pts": [Vector2(0, -1450), Vector2(0, -420)]},  # 원점 남북: 북쪽
			{"pts": [Vector2(0, -420), Vector2(0, -70)], "bridge": true},  # 만 다리 (양끝은 땅 위까지)
			{"pts": [Vector2(0, -70), Vector2(0, 1150)]},
			{"pts": [Vector2(-1450, 520), Vector2(-800, 360), Vector2(-350, 190), Vector2(-120, 0)], "tram": true},  # 구시가지 대로
			{"pts": [Vector2(-1450, 950), Vector2(-700, 880), Vector2(-150, 990), Vector2(300, 960)]},
			{"pts": [Vector2(-1450, -620), Vector2(-700, -660), Vector2(0, -700), Vector2(120, -700)]},
			{"pts": [Vector2(120, -700), Vector2(860, -760)], "bridge": true},  # 해협 다리 1
			{"pts": [Vector2(860, -760), Vector2(1450, -650)]},
			{"pts": [Vector2(-1450, -1150), Vector2(120, -1150)]},
			{"pts": [Vector2(120, -1150), Vector2(860, -1150)], "bridge": true},  # 해협 다리 2
			{"pts": [Vector2(860, -1150), Vector2(1450, -1080)]},
			{"pts": [Vector2(-450, -800), Vector2(-450, -420)]},
			{"pts": [Vector2(-450, -420), Vector2(-450, -70)], "bridge": true},  # 만 다리 2
			{"pts": [Vector2(-1100, -1450), Vector2(-1180, -300), Vector2(-1080, 1100)]},
			{"pts": [Vector2(880, -1450), Vector2(820, -700), Vector2(900, 0), Vector2(830, 600), Vector2(880, 1150)]},
			{"pts": [Vector2(640, 300), Vector2(1100, 280), Vector2(1450, 360)]},
		],
		"districts":
		[
			{"id": "bazaar", "at": Vector2(-470, 60), "w": 1.7, "zone": "shop", "pattern": "organic", "angle": 17.0, "street": 22.0, "rh": 2.4, "cars": false},
			{"id": "peninsula", "at": Vector2(-700, 560), "zone": "oldtown", "pattern": "organic", "angle": -12.0, "street": 30.0, "rh": 3.0},
			{"id": "meydan", "at": Vector2(-260, 680), "w": 1.5, "zone": "oldtown", "pattern": "radial", "angle": 9.0, "street": 34.0, "rh": 3.0, "spokes": 10},
			{"id": "harbor", "at": Vector2(60, 140), "w": 1.3, "zone": "shop", "pattern": "grid", "angle": 0.0, "street": 46.0, "rh": 3.4, "bend": 0.12},
			{"id": "walls", "at": Vector2(-1250, 300), "zone": "house", "pattern": "organic", "angle": 4.0, "street": 44.0, "rh": 3.0},
			{"id": "hill_town", "at": Vector2(-450, -520), "zone": "shop", "pattern": "organic", "angle": 28.0, "street": 34.0, "rh": 3.2},
			{"id": "business", "at": Vector2(-450, -1150), "zone": "tower", "pattern": "grid", "angle": -8.0, "street": 110.0},
			{"id": "east_shore", "at": Vector2(950, 250), "zone": "shop", "pattern": "organic", "angle": 38.0, "street": 38.0, "rh": 3.2},
			{"id": "east_meydan", "at": Vector2(820, 900), "w": 1.4, "zone": "shop", "pattern": "radial", "angle": 0.0, "street": 40.0, "rh": 3.2, "spokes": 8},
			{"id": "east_hills", "at": Vector2(1050, -850), "zone": "apartment", "pattern": "grid", "angle": -22.0, "street": 64.0, "bend": 0.2},
		],
		"zones":
		{
			"oldtown": {"floors": [2, 5], "w": [4.0, 6.5]},
			"shop": {"floors": [3, 6]},
			"apartment": {"floors": [5, 10], "palette": ["efe6d6", "e3d2bc", "d8dfe4", "f2e2c4"]},
			"tower": {"palette": ["7fa6c8", "9fb8cc", "c8d4dc", "5f86a8", "b0c4d4"]},
		},
		"water":
		[
			# 해협: S 자로 굽이치며 남북으로
			{"kind": "ribbon", "pts": [Vector2(280, -1800), Vector2(500, -1200), Vector2(300, -560), Vector2(530, 40), Vector2(300, 620), Vector2(500, 1150), Vector2(420, 1800)], "w": 320.0, "meander": 60.0},
			# 만: 서쪽 끝에서 굽이치며 해협으로
			{"kind": "ribbon", "pts": [Vector2(-1000, -300), Vector2(-700, -200), Vector2(-350, -260), Vector2(-50, -230), Vector2(420, -150)], "w": 110.0, "meander": 30.0},
			# 남쪽 바다 (들쭉날쭉 해안)
			{"kind": "poly", "pts": [Vector2(-1800, 1120), Vector2(-1100, 1190), Vector2(-600, 1110), Vector2(-150, 1210), Vector2(300, 1150), Vector2(800, 1240), Vector2(1300, 1160), Vector2(1800, 1210), Vector2(1800, 1900), Vector2(-1800, 1900)]},
		],
		"ferries":
		[
			[Vector2(220, 260), Vector2(640, 420)],
			[Vector2(220, -420), Vector2(640, -460)],
			[Vector2(250, 940), Vector2(700, 1000)]
		],
		"hills":
		[
			{"pos": Vector2(-700, 300), "r": 190.0, "h": 26.0},
			{"pos": Vector2(-420, 520), "r": 170.0, "h": 30.0},
			{"pos": Vector2(-180, 760), "r": 160.0, "h": 22.0},
			{"pos": Vector2(-650, 820), "r": 200.0, "h": 28.0},
			{"pos": Vector2(-950, 520), "r": 180.0, "h": 24.0},
			{"pos": Vector2(-300, -500), "r": 260.0, "h": 42.0},
			{"pos": Vector2(1000, -900), "r": 320.0, "h": 70.0},
			{"pos": Vector2(1100, 250), "r": 220.0, "h": 26.0},
		],
		"parks": [{"at": Vector2(-1000, -950), "r": 150.0}, {"at": Vector2(1000, -1150), "r": 170.0}],
		"plazas": [{"at": Vector2(-260, 680), "r": 36.0}, {"at": Vector2(820, 900), "r": 30.0}],
		"landmarks":
		[
			{"kind": "stadium", "name": "업무지구 경기장", "pos": Vector2(-450, -1000), "size": Vector3(150, 30, 110), "color": "d9a03a"},
			{"kind": "stadium", "name": "언덕 경기장", "pos": Vector2(-780, -470), "size": Vector3(120, 24, 90), "color": "c0392b"},
			{"kind": "stadium", "name": "동쪽 해안 경기장", "pos": Vector2(1050, 560), "size": Vector3(140, 28, 100), "color": "2c6fd1"},
			{"kind": "stadium", "name": "성벽 경기장", "pos": Vector2(-1050, 850), "size": Vector3(110, 20, 80), "color": "2e9e5b"},
			{"kind": "mosque", "name": "큰 사원", "pos": Vector2(-150, 330), "size": Vector3(46, 34, 46), "color": "e8e0d0"},
			{"kind": "mosque", "name": "언덕 사원", "pos": Vector2(-560, 690), "size": Vector3(36, 28, 36), "color": "ece4d4"},
			{"kind": "mosque", "name": "해안 사원", "pos": Vector2(740, -560), "size": Vector3(32, 26, 32), "color": "efe8dc"},
			{"kind": "bazaar", "name": "큰 시장", "pos": Vector2(-470, 60), "size": Vector3(110, 10, 70), "color": "d9b07a"},
			{"kind": "tower", "name": "언덕 망루", "pos": Vector2(-160, -470), "size": Vector3(12, 46, 12), "color": "c9b89a"},
		],
		"speed": {"avenue": 50, "street": 30},
	},
	# 비교용: 평지, 곧은 큰길 격자 + 구역마다 몇 도씩 돌아간 작은 길, 외곽은 살짝 굽음.
	# 붉은 벽돌 공장·연립주택 줄, 운하, 흐린 하늘, 트램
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
			"sky": {"sky": "9aaabb", "horizon": "d2d6da", "sun": "e4e8ee", "fog": 0.0032, "sun_pitch": -32.0},
			"clothing": ["2c3e50", "34495e", "7f8c8d", "6d4c41", "1a237e", "95a5a6", "263238", "b71c1c"],
		},
		"avenues": _grid_avenues([-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0], 1100.0, [3, 9]),
		"districts":
		[
			{"id": "centre", "at": Vector2(0, 0), "w": 1.2, "zone": "downtown", "pattern": "grid", "angle": 0.0, "street": 60.0},
			{"id": "mills", "at": Vector2(700, -600), "zone": "mill", "pattern": "grid", "angle": 4.0, "street": 75.0},
			{"id": "terraces", "at": Vector2(-700, 500), "zone": "terrace", "pattern": "grid", "angle": -6.0, "street": 45.0, "bend": 0.06},
			{"id": "south", "at": Vector2(550, 700), "zone": "terrace", "pattern": "grid", "angle": 7.0, "street": 45.0, "bend": 0.06},
			{"id": "west", "at": Vector2(-800, -650), "zone": "shop", "pattern": "grid", "angle": 11.0, "street": 60.0, "bend": 0.14},
			{"id": "north", "at": Vector2(0, -1000), "zone": "house", "pattern": "grid", "angle": -9.0, "street": 55.0, "bend": 0.16},
		],
		"zones": {"downtown": {"floors": [4, 9], "palette": ["b5523a", "c9b8a0", "8f9aa3", "a8452f", "d6cfc2"]}},
		"water":
		[
			{"kind": "ribbon", "pts": [Vector2(-1300, 450), Vector2(1300, 450)], "w": 12.0, "meander": 14.0},
			{"kind": "ribbon", "pts": [Vector2(750, -1300), Vector2(750, 450)], "w": 12.0, "meander": 14.0},
		],
		"ferries": [],
		"hills": [],
		"parks": [{"at": Vector2(-750, -800), "r": 120.0}, {"at": Vector2(-350, 900), "r": 110.0}],
		"plazas": [{"at": Vector2(120, -110), "r": 30.0}],
		"landmarks":
		[
			{"kind": "stadium", "name": "서쪽 경기장", "pos": Vector2(-750, -450), "size": Vector3(150, 30, 110), "color": "c0392b"},
			{"kind": "stadium", "name": "동쪽 경기장", "pos": Vector2(750, 750), "size": Vector3(140, 28, 100), "color": "4aa3df"},
			{"kind": "hall", "name": "시청", "pos": Vector2(150, -220), "size": Vector3(50, 22, 40), "color": "b9a58a"},
		],
		"speed": {"avenue": 50, "street": 30},
	},
}


static func _grid_avenues(lines: Array, reach: float, trams := []) -> Array:
	## 곧은 큰길 격자 (x 줄 다음 z 줄). trams: 트램이 다니는 큰길 번호
	var out := []
	for v in lines:
		out.append({"pts": [Vector2(v, -reach), Vector2(v, reach)], "straight": true, "bridge": false})
	for v in lines:
		out.append({"pts": [Vector2(-reach, v), Vector2(reach, v)], "straight": true, "bridge": false})
	for i in trams:
		out[i].tram = true
	return out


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
	var grid := roads == "grid"
	var lines: Array = [0.0]  # 큰길 위치 (x, z 같이 씀)
	var spacing := rng.randf_range(220, 340)
	for s in [-1.0, 1.0]:
		var p := 0.0
		while true:
			p += spacing if grid else rng.randf_range(180, 360)
			if p > half - 120:
				break
			lines.append(p * s)
	lines.sort()
	var avenues := _grid_avenues(lines, half - 40, [0] if rng.randf() < 0.5 else [])
	for i in avenues.size():
		avenues[i].straight = grid
		avenues[i].bridge = terrain == "river" and i < lines.size() and i % 2 == 0  # 강을 건너는 남북 큰길 일부
	if not grid:  # 대각선 큰길 하나
		var a := rng.randf() * TAU
		avenues.append({"pts": [Vector2.from_angle(a) * half * 0.9, Vector2.ZERO.lerp(Vector2.from_angle(a) * half, 0.15)]})
	var zones := ["downtown", "shop", "oldtown", "apartment", "house", "villa", "industrial", "terrace", "mill", "tower"]
	var base_angle := rng.randf_range(-15, 15)
	var districts := [
		{
			"id": "center",
			"at": Vector2.ZERO,
			"w": 1.3,
			"zone": "oldtown" if not grid else "downtown",
			"pattern": "organic" if not grid else "grid",
			"angle": 0.0,
			"street": 34.0 if not grid else 60.0,
			"rh": 2.8 if not grid else 4.0,
		}
	]
	for i in 6:
		var z: String = zones[1 + rng.randi() % (zones.size() - 1)]
		var at := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)) * 0.85
		var d := {"id": "d%d" % i, "at": at, "zone": z, "angle": base_angle + rng.randf_range(-12, 12) * (0.6 if grid else 2.5)}
		d.pattern = "grid" if grid or z in ["industrial", "tower", "apartment"] else "organic"
		if grid:
			d.bend = rng.randf_range(0.0, 0.15)
		d.street = {"oldtown": 34.0, "industrial": 0.0, "villa": 90.0, "tower": 110.0, "terrace": 45.0}.get(z, rng.randf_range(55, 85))
		if z == "oldtown":
			d.rh = 2.8
		districts.append(d)
	var plazas := []
	if rng.randf() < 0.5:  # 방사형 광장 동네
		var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(350, half * 0.6)
		var r := rng.randf_range(24, 40)
		districts.append({"id": "plaza", "at": at, "w": 1.5, "zone": "shop", "pattern": "radial", "angle": rng.randf() * 30, "street": rng.randf_range(32, 46), "rh": 3.2, "spokes": [6, 8, 10, 12][rng.randi() % 4]})
		plazas.append({"at": at, "r": r})
	var water: Array = []
	var hills: Array = []
	match terrain:
		"river":  # 도시를 가로지르는 굽은 강 (남북 큰길 일부가 다리)
			var z0: float = lines[lines.size() - 2] + 130.0 if lines.size() > 3 else half * 0.5
			water.append({"kind": "ribbon", "pts": [Vector2(-half - 200, z0), Vector2(0, z0 + rng.randf_range(-60, 60)), Vector2(half + 200, z0)], "w": rng.randf_range(110, 170), "meander": rng.randf_range(30, 70)})
		"coast":
			var zc: float = lines[lines.size() - 1] + 80.0
			water.append({"kind": "poly", "pts": [Vector2(-half - 300, zc), Vector2(-half * 0.3, zc + rng.randf_range(-60, 60)), Vector2(half * 0.4, zc + rng.randf_range(-60, 60)), Vector2(half + 300, zc), Vector2(half + 300, half + 900), Vector2(-half - 300, half + 900)]})
		"canal":
			var zk: float = lines[1] + 140.0 if lines.size() > 2 else 300.0
			water.append({"kind": "ribbon", "pts": [Vector2(-half - 100, zk), Vector2(half + 100, zk)], "w": 12.0, "meander": 14.0})
	if terrain == "hills" or rng.randf() < 0.4:
		for i in 4:
			hills.append({"pos": Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)), "r": rng.randf_range(150, 300), "h": rng.randf_range(15, 45)})
	var stadiums := []
	for i in 3:
		var col := "%02x%02x%02x" % [rng.randi_range(40, 220), rng.randi_range(40, 220), rng.randi_range(40, 220)]
		stadiums.append({"kind": "stadium", "name": "경기장 %d" % (i + 1), "pos": Vector2(rng.randf_range(-half + 200, half - 200), rng.randf_range(-half + 200, -200)), "size": Vector3(130, 24, 95), "color": col})
	var marks: Array = co.get("marks", ["cathedral", "hall"])
	var others := []
	var mark_size := {"cathedral": Vector3(24, 28, 40), "hall": Vector3(44, 20, 36), "tower": Vector3(12, 44, 12), "mosque": Vector3(36, 28, 36), "bazaar": Vector3(90, 10, 60), "market": Vector3(40, 10, 30)}
	var mark_name := {"cathedral": "성당", "hall": "시청", "tower": "탑", "mosque": "사원", "bazaar": "시장", "market": "시장"}
	for k in 2:  # 도심 랜드마크 둘 (나라 경향에서 고름)
		var kind: String = marks[rng.randi() % marks.size()]
		others.append({"kind": kind, "name": "%s %d" % [mark_name[kind], k + 1], "pos": Vector2(150, -130) if k == 0 else Vector2(-170, 150), "size": mark_size[kind], "color": "efe4cc"})
	# 정체성: 같은 나라 도시끼리도 갈리게 이름 해시로 흔든다
	var sky: Dictionary = SKIES[co.sky].duplicate()
	sky.sun_pitch = sky.sun_pitch + rng.randf_range(-8, 8)
	sky.fog = sky.fog * rng.randf_range(0.7, 1.4)
	var shift := rng.randf_range(-0.05, 0.05)
	var vshift := rng.randf_range(-0.12, 0.08)
	var palette := []
	for w in co.walls:
		var wc := Color(w)
		palette.append(Color.from_hsv(fposmod(wc.h + shift, 1.0), wc.s, clampf(wc.v + vshift, 0.2, 1.0)).to_html(false))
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
		districts.append({"id": "towers", "at": Vector2(-half * 0.55, -half * 0.55), "zone": "tower", "pattern": "grid", "angle": base_angle, "street": 110.0})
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
			"curve": rng.randf_range(18, 40) if not grid else 0.0,
			"height_mul": skyline * rng.randf_range(0.9, 1.1),
			"palette": palette,
			"roofs": co.roofs,
			"transit": transit,
			"props": props,
			"sky": sky,
			"clothing": tones[rng.randi() % tones.size()],
		},
		"avenues": avenues,
		"districts": districts,
		"zones": {},
		"water": water,
		"ferries": [],
		"hills": hills,
		"parks": [{"at": Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)) * 0.7, "r": rng.randf_range(90, 150)}],
		"plazas": plazas,
		"landmarks": stadiums + others,
		"speed": {"avenue": 50, "street": 30},
	}
