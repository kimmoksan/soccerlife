# soccerlife 전술 설계안 v0.5

> 2026-12-03. 전술 리서치·설계 담당 작성. v0.2: `SPEC.md` 4.6 '세부 결정 ✅'(커밋 6d63907, b049883) 반영. ✅ = 사용자 확정, 나머지는 설계 제안.
> v0.3: 선수 능력치를 `docs/PLAYERS.md` v1.0(54개)으로 통일, RoleDef에 `weights` 추가.
> v0.4 (2026-12-04) ✅: 감독 철학 12개 리서치(§1.11), 역할 69개(★ 24개 추가, 미끼 CB는 볼 플레잉 CB에 통합), 철학 4축, 쉬운 프리셋 8개(기본 제공 + 수정 가능).
> v0.5 (2026-12-04): **반응 움직임 · 전술 대 전술** 층(질문 1~11 ✅ 사용자 확정, §10) — 인지(시야·스캔), 수비/공격 자동 반응, 팀 두뇌의 상대 읽기, 상대 반응 트리거 17개, 비용 추정, "왜" 라벨 (§1.12, §8). 시나리오 매트릭스·대량 시뮬 검증(§9). 결정은 §10.
> **남은 미정 없음** — 소리치기 입력은 휠+숫자키 둘 다 ✅. 기본값 슬로우 0.3배·퇴장 후 하프타임 수정도 문자로는 진행 OK ✅. (§7)
> **UX 원칙 ✅**: 만드는 우리는 힘들어도 유저는 보기 편해야 한다. 깊이는 끝까지, 화면은 쉽게 — 기본값·추천 프리셋으로 바로 시작, 깊은 설정은 펼쳐 보기, 역할·트리거·지시는 피치 위 화살표·미리보기로, 용어마다 한 줄 설명.
> 기준: `SPEC.md` 4.6 (포메이션+팀 지시, 포지션별 역할, 공수 움직임, 연계 트리거, 3D 실시간 관전, 벤치 소리치기, 하프타임 수정, 분석력 = 정보량, 전술 실력 = 유저 실력).
> 원칙: 상업 게임(FM 등)은 "역할+지시를 계층으로 나눈다"는 개념만 참고. 역할 이름·문구·UI는 실제 축구 용어와 우리 말로 새로 짓는다.

---

## 1. 리서치 요약

### 1.1 공간 언어 — 존·레인·하프스페이스
- 경기장을 **세로 5레인**(양 측면 1·5, 중앙 3, 하프스페이스 2·4)으로 나누는 게 포지셔널 플레이의 기본 언어. 하프스페이스는 측면보다 골문 각이 좋고 중앙보다 압박이 덜해서 위험이 가장 많이 나오는 곳으로 본다.
- 포지셔널 플레이(juego de posición)는 시스템이 아니라 원칙: **프리맨 찾기/만들기**, 수적·위치적·질적 우위, 같은 레인·같은 줄에 두 명 겹치지 않기, 선수가 돌아가며(로테이션) 같은 구역을 채워도 됨.
- 가로로는 3구역(수비/중앙/공격 1/3) + 페널티박스 앞 "14번 구역" 등. → 5×6 = **30존 그리드**가 실무에서 흔한 분할.
- 출처: [FourFourTwo 하프스페이스](https://www.fourfourtwo.com/features/half-space-football-tactics-explained), [Coaches' Voice 포지셔널 플레이](https://learning.coachesvoice.com/cv/positional-play-football-tactics-explained-guardiola-cruyff-manchester-city/), [Breaking the Lines – Juego de Posición](https://breakingthelines.com/tactical-analysis/what-is-juego-de-posicion/), [FIGC 논문: 공간 점유와 위치 유동성](https://www.figc.it/media/256232/thesis-occupying-spaces-and-positional-fluidity-ridotta.pdf), [The Football Analyst 하프스페이스](https://the-footballanalyst.com/?p=6752)

### 1.2 빌드업 구조 — "수비 시 포메이션 ≠ 공격 시 형태"
- 현대 팀은 **두 개의 형태**를 가진다: 수비 블록(예: 4-4-2)과 빌드업 형태(예: 3-2-5, 3-2-2-3 박스, 2-3-5).
- 3-2 바닥은 3-4-3에서 그대로, 또는 4-2-3-1에서 **풀백 한 명이 안으로 들어와**(인버티드) 만든다 → 비대칭. 한쪽 풀백은 올라가 폭을 주고, 반대쪽은 안으로 들어와 피벗이 된다.
- 박스 미드(2 피벗 + 2 10번)는 줄 사이 삼각형을 많이 만들지만, 롱볼과 상대의 4-4-2 전환에 약점.
- 이 "비대칭"이 우리 게임의 깊이 원천: 같은 포메이션이라도 **역할 조합이 공격 형태를 결정**한다.
- 출처: [Breaking the Lines – 3-2 빌드업](https://breakingthelines.com/tactical-analysis/the-utility-of-the-3-2-build-up-structure/), [PL – 박스 미드](https://www.premierleague.com/en/news/4244274), [FourFourTwo – 박스 미드](https://www.fourfourtwo.com/features/football-tactics-box-midfield), [Medium – What's in the box](https://medium.com/positionalplay/whats-in-the-box-1157236ef359), [Spielverlagerung – 레버쿠젠 박스 비대칭](https://spielverlagerung.com/2019/05/26/leverkusens-positional-play-approach-midfield-box-concept/), [Coaches' Voice – 3-2-4-1](https://learning.coachesvoice.com/cv/3-2-4-1-formation-tactics-explained/)

### 1.3 압박 — 방식과 트리거
- 압박 기준(무엇을 보고 움직이나): **존**(구역), **맨**(사람), **패스길**(커버 섀도), **공**(공 쪽으로 몰기), 그리고 이를 섞은 **하이브리드**.
- **압박 트리거**(전원이 동시에 튀어나가는 신호): 나쁜 첫 터치, 등지고 받음, 받는 선수가 공을 내려다봄, 사이드라인 쪽으로 가는 패스(사이드라인이 수비수 한 명 몫), 백패스, 느린 횡패스, 공중볼 처리, 약발 쪽 터치.
- **게겐프레싱(역압박)**: 공 뺏긴 직후 몇 초 안에 근처 선수들이 바로 달려들어 되찾기. 실패하면 블록으로 복귀.
- 출처: [PL – 역압박](https://www.premierleague.com/en/news/4244321), [Coaches' Voice – 역압박](https://learning.coachesvoice.com/cv/counter-pressing-gegenpressing-football-tactics-explained-klopp-guardiola-bielsa-hasenhuttl/), [Goal – 압박 방식(랑닉·투헬·비엘사)](https://www.goal.com/en/news/what-is-pressing-methods-rangnick-tuchel-bielsa-explained/bltd26ccf3966439ca6), [Spielverlagerung – 역압박 변형](https://spielverlagerung.com/?p=202), [Medium – 하이브리드 압박](https://medium.com/@jonmackenzie/what-is-hybrid-pressing-and-why-is-everyone-using-it-94d23a15cf94), [UEFA – 압박 설정](https://www.uefa.com/uefachampionsleague/news/028a-1a1bf5c2d303-4a5106d81f09-1000--champions-league-performance-insights-setting-the-press), [FIGC 압박 논문(Gagliardi)](https://figc.it/media/184085/gagliardi_tesi_eng.pdf)

### 1.4 블록 높이·수비 라인·레스트 디펜스
- **로우 블록**(수비 1/3), **미드 블록**(중앙 1/3, 마지막 줄이 박스 앞 약 18m), **하이 프레스**(공격 1/3). 한 경기 안에서 상황별로 바뀐다(골킥엔 하이, 정착하면 미드, 리드 중 막판엔 로우).
- 트레이드오프: 낮을수록 뒷공간은 없지만 뺏은 뒤 골까지 멀다. 미드 블록은 뒷공간 롱볼에 노출.
- **레스트 디펜스**: 우리가 공격하는 동안 뒤에 남겨두는 선수 배치(예: 2+1, 3+2). 역압박과 짝이다(앞은 몰아치고 뒤는 지킨다). 무리뉴의 "뒤에 5명" 같은 극단도 있음.
- 출처: [The FA – 미드 블록](https://www.thefa.com/learning/coaching/what-is-defending-in-a-mid-block), [FourFourTwo – 로우 블록](https://www.fourfourtwo.com/features/the-low-block-football-tactics-explained), [Coaches' Voice – 미드 블록](https://learning.coachesvoice.com/cv/mid-block-football-tactics-explained/), [Spielverlagerung – 레스트 디펜스의 형태](https://spielverlagerung.com/2021/07/05/tactical-theory-the-various-forms-of-rest-defence/), [PMC 논문 – 레스트 디펜스 정의](https://pmc.ncbi.nlm.nih.gov/articles/PMC10690503/), [PFSA – 로우 블록 깨기](https://thepfsa.co.uk/low-block-football-what-it-is-why-it-works-and-how-to-break-it/)

### 1.5 전환
- 전환 순간은 보통 **5~8초**, 경기에서 가장 결정적인 구간 중 하나.
- 수비→공격: 즉시 전진(역습) vs 일단 소유(안정). 역습은 수적 우위·속도·정확한 첫 패스.
- 공격→수비: 역압박 vs 즉시 복귀. 이미 역습이 시작됐으면 **지연**(바깥으로 몰고 늦추기)으로 동료 복귀 시간 벌기, 필요하면 전술적 파울.
- 출처: [FourFourTwo – 전환](https://www.fourfourtwo.com/features/attacking-and-defensive-transitions-football-tactics-explained), [Coaches' Voice – 수비 전환](https://learning.coachesvoice.com/cv/defensive-transitions-football-tactics-explained-chelsea-barcelona/), [Coaches' Voice – 공격 전환](https://learning.coachesvoice.com/cv/attacking-transitions-football-tactics-explained-klopp-liverpool-mourinho/), [The FA – 잉글랜드식 전환 수비](https://www.thefa.com/bootroom/resources/coaching/how-to-defend-like-england-transition), [The FA – 역습](https://www.thefa.com/bootroom/resources/coaching/spotlight-on-counter-attacks), [FIFA Training Centre – 높은 곳에서 탈취](https://www.fifatrainingcentre.com/en/game/game-analysis/transition-to-defending/regaining-possession-high-up-the-pitch.php)

### 1.6 오프더볼 움직임 (= 트리거의 재료)
| 움직임 | 정의 | 누가 트리거 |
|---|---|---|
| 오버랩 | 공 가진 동료의 **바깥**으로 뒤에서 추월 | 윙어가 안으로 좁히며 드리블 |
| 언더랩 | 공 가진 동료의 **안쪽**(하프스페이스)으로 추월 | 윙어가 터치라인에 붙어 공 받음 |
| 서드맨 런 | A→B 패스 동안 C가 빈 공간으로 뛰어 B의 원터치를 받음 | 상대가 B에게 끌려 나옴 |
| 블라인드사이드 런 | 수비수 시야 뒤(공 반대편 등 뒤)로 침투 | 수비수가 공을 봄 |
| 더미 런(미끼) | 수비수를 끌고 나가 동료 공간 만들기 | 동료가 그 공간을 노림 |
| 핀닝(고정) | 상대 수비를 제자리에 묶어두는 위치 잡기(폭·깊이) | 항상 — 수비 라인을 넓히고 깊게 |
| 내려오기/펼치기 | 9번이 내려와 CB 끌어냄 ↔ 2선이 침투 | 폴스9 패턴 |
| 제3·제4의 선수 | 서드맨 뒤 블라인드로 하나 더 | 고급 패턴 |
- 출처: [FourFourTwo – 오버랩](https://www.fourfourtwo.com/features/football-tactics-overlap), [FourFourTwo – 블라인드사이드](https://www.fourfourtwo.com/features/blindside-football-tactics-explained), [Spielverlagerung – 블라인드사이드 이론](https://spielverlagerung.com/2016/09/05/tactical-theory-the-offensive-and-defensive-potential-of-the-blind-side/), [The Football Analyst – 서드맨 런](https://the-footballanalyst.com/?p=6750), [Blayze – 오버/언더랩](https://blayze.io/blog/soccer/overlapping-and-underlapping-passes), [Medium – 서드맨 지도](https://medium.com/@chris.summersell/coaching-encouraging-third-player-movement-in-combination-play-1ded764f6310)

### 1.7 역할 카탈로그 (실제 축구 용어 기반)
- GK: 전통 골키퍼 / **스위퍼키퍼**(라인 뒤 넓게 커버, 빌드업 참여)
- CB: 스토퍼(튀어나가 끊기) / 커버(뒤에 남기) / 볼 플레잉 CB / 사이드 CB(3백의 측면, 하프스페이스로 운반·오버랩)
- FB: 전통 풀백 / 공격형 풀백·윙백(폭 담당) / **인버티드 풀백**(안으로 들어와 피벗) / 스리백 풀백(남아서 3백 구성)
- DM: 앵커(자리 지키기) / **레지스타**(깊은 플레이메이커) / 내려앉는 6번(CB 사이로 들어가 3백, "살리다 라볼피아나")
- CM: 박스투박스 / **메짤라**(하프스페이스로 넓게 침투) / 깊은 8번 / 지원 8번
- AM: 10번(줄 사이) / 트레콰르티스타(자유) / 섀도 스트라이커(박스 침투)
- W: 전통 윙어(터치라인·크로스) / 인버티드 윙어(안으로, 반대발 슈팅) / 인사이드 포워드 / 와이드 플레이메이커
- ST: 타깃맨(등지고 버티기·공중볼) / 포처(박스 안 마무리) / **폴스9**(내려와 끌어내기) / 침투형(뒷공간) / 압박형 공격수
- 역할 이름은 "주 업무의 줄임말"이지 고정 범주가 아니다 → 우리 게임에선 **역할 = 기본값 묶음**, 세부 행동은 덮어쓸 수 있게.
- 출처: [FourFourTwo – 인버티드 풀백](https://www.fourfourtwo.com/us/features/the-inverted-full-back-football-tactics-explained), [Spielverlagerung – 인버티드 풀백](https://spielverlagerung.com/?p=4830), [UEFA – 가짜 풀백](https://www.uefa.com/uefachampionsleague/news/026d-135a2341dcad-6529391e42e4-1000--false-full-backs), [FourFourTwo – 레지스타](https://www.fourfourtwo.com/features/the-regista-football-tactics-explained), [FourFourTwo – 트레콰르티스타](https://fourfourtwo.com/features/the-trequartista-football-tactics-explained), [Wikipedia – Mezzala](https://en.wikipedia.org/wiki/Mezzala), [Wikipedia – 포지션](https://en.wikipedia.org/wiki/Association_football_positions)

### 1.8 세트피스
- 코너 수비: **맨마킹 / 지역(존) / 혼합**(맨마킹 바탕 + 니어포스트 등에 2~3명 존). 2025 클럽월드컵에선 존이 가장 많이 쓰였고, 맨마킹 셋업이 2차 공격으로 이어진 비율이 가장 낮았다는 분석도 있음.
- 숏코너 대응에 존 수비수를 끌어내면 박스에 구멍 → 숏코너 담당을 미리 지정.
- 공격: 니어포스트 공략, 숏코너, 스크린(블록), 2차볼 위치, 역습 대비 잔류 인원.
- 출처: [FIFA Training Centre – 코너 존 vs 맨](https://www.fifatrainingcentre.com/en/game/game-analysis/set-plays/defending-corners-zonal-or-player-to-player.php), [FIFA Training Centre – 니어포스트](https://www.fifatrainingcentre.com/en/game/game-analysis/set-plays/corners/targeting-the-front-post.php), [FIFA – 2025 클럽월드컵 코너 수비](https://www.fifatrainingcentre.com/en/game/tournaments/fcwc/2025/team-analyses/set-plays-defending-corner-strategies.php), [Whitecaps – 세트피스 수비](https://whitecapsfc.com/news/analysts-corner-art-defending-set-pieces), [Sportplan – 존 vs 맨](https://www.sportplan.net/drills/Football/trends/set-piece-defending-zonal-man-marking-2025-04.jsp)

### 1.9 시뮬레이션 기술 참고
- **피치 컨트롤**(Spearman 2018): 각 지점에 누가 먼저 도착하나(위치+속도 기반 도달 시간)로 "공간 소유" 확률을 계산. 보로노이보다 정확(속도 반영). → 우리 게임의 **영향 맵**과 패스 선택·위치 잡기 점수에 그대로 쓸 수 있는 개념. 오픈 구현(MIT 아님 확인 필요, 개념만 사용).
- **조향 행동**(Reynolds 1999): seek/arrive/pursuit/separation 등을 우선순위 그룹 또는 가중합으로 섞음. 22명 키네마틱 이동에 충분하고 가볍다.
- **Google Research Football**: 규칙 기반 봇 + C++ 엔진. 공개된 대표 사례지만 학습용이라 우리 구조 참고 정도.
- 출처: [SFU – Pitch control 논문](https://www.sfu.ca/~tswartz/papers/pitch_control.pdf), [Laurie Shaw – Metrica PitchControl 구현](https://www.github.com/Friends-of-Tracking-Data-FoTD/LaurieOnTracking/blob/master/Metrica_PitchControl.py), [arXiv – Pressing Intensity](https://arxiv.org/html/2501.04712v2), [Reynolds 1999 – Steering Behaviors](https://www.red3d.com/cwr/steer/gdc99/), [arXiv – Google Research Football](https://arxiv.org/abs/1907.11180)

### 1.10 테크니컬 에어리어 규칙
- 심판은 팀 임원(감독 포함)에게 테크니컬 에어리어에서의 비행에 **경고·퇴장 카드**를 줄 수 있다. 위반자를 특정 못 하면 그 자리의 최선임 코치가 받는다. 퇴장되면 에어리어를 떠나야 한다(관중석).
- 출처: [IFAB 경기규칙 – 심판(Law 5)](https://theifab.com/laws/latest/the-referee), [IFAB 2026/27 경기규칙](https://downloads.theifab.com/downloads/laws-of-the-game-202627-double-pages?l=en), [The FA – Law 12](https://www.thefa.com/football-rules-governance/lawsandrules/laws/football-11-11/law-12---fouls-and-misconduct)

### 1.11 감독 철학별 역할 리서치 ✅
실제 감독 이름은 **리서치용**으로만 쓴다. 게임 안 역할·프리셋·상대 AI 철학 이름은 일반 축구 용어로 짓는다(가상 원칙).

| 철학 (게임 안 이름) | 참고 | 형태 | 핵심 아이디어 | 여기서 나온 역할 ★ |
|---|---|---|---|---|
| **포지셔널 플레이** | 과르디올라 | 4-3-3 → 공격 시 3-2-2-3 / 3-2-5(박스 미드) | 선마다 수적·위치 우위, 줄 뒤에서 받기. 자유로운 움직임도 미리 짜인 것 | 미드필드 CB, 프리 8, 피보테, 폭 고정 윙어 |
| **게겐프레싱** | 클롭 | 4-3-3, 좁은 윙어 + 폭은 풀백 | 잃는 순간 역압박("최고의 플레이메이커"). 풀백이 주 창조자, 8번은 측면 커버, 윙어는 공격수처럼 | 플레이메이킹 풀백, 역압박 6번, 측면 커버 8번, 압박형 폴스9 |
| **존 압박 4-4-2** | 사키 | 4-4-2 플랫 | 대인 대신 지역 수비, 수비~공격 라인 간격 약 25~30m, 높은 라인 + 오프사이드 트랩, 압박 강도 단계(부분·전면·가짜) | 라인 리더 CB, 측면 미드필더, 세컨드 스트라이커 |
| **토털 3-4-3 다이아몬드** | 크루이프 | 3-4-3 다이아몬드 | 미드필드가 무게중심, 포지션보다 기능. 반대쪽 선수가 폭을 지켜 최대 너비 | 피보테, 폭 고정 윙어 (+ 기존 리베로·폴스9) |
| **실리 저블록** | 무리뉴 | 4-2-3-1 → 수비 시 4-5-1 | 압박을 흡수하고 역습. 윙어도 상대 풀백을 따라 내려옴, 10번이 첫 전진 패스 | 박스 수비 CB, 전환 플레이메이커 (+ 기존 수비형 윙어·앵커) |
| **역습** | 2015/16 우승 4-4-2 사례 | 컴팩트 4-4-2 | 박스를 지키고 뺏으면 바로 뒷공간 공격수에게. 첫 패스는 거의 전부 앞으로, 측면 미드는 전환에 체력을 씀 | 역습 윙어, 세컨드 스트라이커 (+ 기존 침투형 공격수) |
| **대인 압박** | 비엘사, 가스페리니 | 3-4-2-1 / 3-3-1-3 | 존 대신 사람을 맡아 어디든 따라감, CB 한 명만 남는 사람. 압박 조직이 쉬워지지만 높은 곳에서 1대1이 뚫리면 남는 CB까지 커버가 없음 | 대인 수비 CB, 대인 추적 미드 |
| **수직 압박·전환** | 랑닉 계열 | 4-2-2-2 | 잃으면 8초 안에 되찾고, 뺏으면 10초 안에 슈팅. 옆 패스는 시간 낭비, 앞으로만 | 수직 런너 8번, 하프스페이스 10번 |
| **3-5-2 윙백** | 콘테 | 3-5-2 → 수비 시 5-3-2 | 폭은 윙백이 전부. 즉흥 대신 미리 연습한 패턴, 압박 피할 땐 윙백에게 롱볼. 투톱 하나는 6번 차단·하나는 CB 압박 | (새 역할 없음 — 기존 윙백·사이드 CB·메짤라·연계형 공격수 조합) |
| **미끼 빌드업** | 데 제르비 | 4-2-3-1 / 3-2-5 | 뒤에서 공을 멈춰 상대 압박을 끌어낸 뒤 그 뒤 공간으로. 상대가 압박을 안 오면 약해짐 | 미끼 6번 (+ 기존 볼 플레잉 CB·빌드업 골키퍼) |
| **관계주의** | 디니즈 | 4-2-3-1 (형태 느슨) | 위치가 관계를 정하는 게 아니라 관계가 위치를 정함. 공 근처로 몰려 짧은 연결·수적 우위(풋살 영향). 포지셔널 플레이와 스펙트럼의 양 끝 | 접근형 윙어, 자유형 풀백 |
| **다이렉트·롱볼** | 전통 잉글랜드식 | 4-4-2 | 9번에게 길게 차고 주변에 몰려 세컨드볼. 중원 숫자로 세컨드볼을 반반 도박이 아닌 공격 발판으로 | 세컨드볼 미드 (+ 기존 타깃맨) |

- 일부러 뺀 것(기존 철학과 겹침): 카테나치오(= 실리 저블록 + 대인 압박), 토털 풋볼(= 토털 3-4-3), 시메오네식 4-4-2(= 실리 저블록 + 존 압박), 유연형(철학이 아니라 AI 성격 '유연').
- 쓰임: ① 역할 목록 보강(§3.3 ★ 24개) ② 전술 화면 **철학 프리셋** 12개(아래 4축 값 + 포메이션 + 역할) ③ 상대 AI 감독 철학(§5.4)의 바탕.

#### 철학 4축 ✅
철학을 계속 늘리지 않고 **축 4개(각 0~100)** 로 표현한다. 프리셋은 4축 값의 묶음이고, 축 값은 세부 전술 설정으로 펼쳐진다. 상대 AI는 프리셋을 그대로 쓰거나 축 값을 섞어 변형한다(시뮬 손잡이는 늘지 않음).

| 축 | 0 | 100 | 펼쳐지는 세부 설정 |
|---|---|---|---|
| 소유 | 직접 | 점유 | 템포, 패스 위험 허용, 롱볼 비율, 빌드업 인내 |
| 압박 높이 | 낮음 | 높음 | 블록 높이, 수비 라인, 압박 트리거 수, 역압박 강도 |
| 수비 방식 | 존 | 대인 | 마킹 엄격도, 따라가는 거리, 남는 수비수 수 |
| 공격 구조 | 포지셔널 | 관계주의 | 폭·레인 고정 정도, 공 쪽 몰림, 역할 자유도 |

| 프리셋 | 소유 | 압박 | 수비 | 구조 | 기본 포메이션 |
|---|---|---|---|---|---|
| 포지셔널 플레이 | 90 | 80 | 20 | 10 | 4-3-3 → 3-2-5 |
| 게겐프레싱 | 55 | 95 | 30 | 35 | 4-3-3 |
| 존 압박 4-4-2 | 50 | 75 | 5 | 20 | 4-4-2 |
| 토털 3-4-3 | 85 | 80 | 20 | 50 | 3-4-3 다이아몬드 |
| 실리 저블록 | 35 | 20 | 35 | 25 | 4-2-3-1 → 4-5-1 |
| 역습 | 20 | 30 | 15 | 30 | 4-4-2 |
| 대인 압박 | 50 | 90 | 90 | 40 | 3-4-2-1 |
| 수직 압박·전환 | 25 | 90 | 25 | 30 | 4-2-2-2 |
| 3-5-2 윙백 | 55 | 55 | 40 | 20 | 3-5-2 |
| 미끼 빌드업 | 80 | 60 | 55 | 25 | 4-2-3-1 / 3-2-5 |
| 관계주의 | 75 | 65 | 40 | 95 | 4-2-3-1 |
| 다이렉트·롱볼 | 10 | 50 | 15 | 20 | 4-4-2 |

#### 쉬운 프리셋 8개 ✅
전술이 어려운 사람용. 고르면 포메이션 + 11명 역할 + 4축(소유/압박/수비/구조)이 한 번에 들어간다.
- **기본 제공** ✅: 새 커리어 시작 때 8개 전부 들어 있고, 처음 기본값은 ③ 밸런스 4-4-2.
- **수정 가능** ✅: 프리셋을 고른 뒤 역할·위치·4축·개인 지시를 바꿀 수 있다. 바꾼 건 "내 전술"로 따로 저장되고 원본 프리셋은 그대로 남는다(언제든 되돌리기).
- 철학 12개(고급)도 같은 방식으로 프리셋 목록 뒤쪽에 있다.

검사 규칙(모든 프리셋이 통과): ① 공격 때 좌·우 폭 담당이 각 1명 이상 ② 레스트 디펜스 3명 이상 ③ 박스 안 마무리 1명 이상 ④ 빌드업 기점 1명 이상 ⑤ 압박 60 이상이면 압박 시작 역할 1명 이상 ⑥ 같은 하프스페이스·레인에 같은 일을 하는 역할 2명 금지

**① 점유 4-3-3** — 철학: 포지셔널 플레이 · 4축 90 / 80 / 20 / 10 · 4-3-3 → 공격 시 3-2-5

- 언제: 볼을 다룰 줄 아는 강팀, 상대가 내려앉을 때
- 필요한 선수: 발밑 좋은 CB·6번, 1대1 되는 윙어 둘
- 약점: 역습 한 방(뒷공간)에 약함, 선수 질이 낮으면 점유가 공회전
- 역할 분담: 폭: 양 윙어 / 하프스페이스: 프리 8 둘 / 9번: 완성형 / 레스트 디펜스: 3백(LB+CB 둘)+2(피보테·인버티드 RB) / 압박 시작: ST, 8번이 상대 6번

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 빌드업 골키퍼 | CB 둘 사이에서 첫 패스, 압박 오면 반대편 전환 |
| RB | 인버티드 풀백 | 공격 때 안으로 들어와 피보테 옆 두 번째 6번 → 3-2 받침 |
| RCB | 볼 플레잉 CB | 줄 넘기는 전진 패스, 앞이 비면 직접 운반 |
| LCB | 커버 CB | 높은 라인 뒷공간 정리, 역습 첫 저지 |
| LB | 스리백 풀백 | 올라가지 않고 CB 둘과 3백 → 레스트 디펜스 |
| DM | 피보테 | 3백 앞에서 템포 조절, 압박 속에서 몸 돌려 전진 |
| RCM | 프리 8 | 오른쪽 하프스페이스 줄 사이에서 받아 마지막 패스·박스 도착 |
| LCM | 프리 8 | 왼쪽 하프스페이스, 반대편 8과 번갈아 박스 침투 |
| RW | 폭 고정 윙어 | 터치라인에 붙어 상대 풀백을 벌리고 1대1 |
| LW | 폭 고정 윙어 | 왼쪽 폭 고정, 반대편 전환의 받는 쪽 |
| ST | 완성형 공격수 | CB 둘을 붙잡고 박스 안 마무리, 내려와 연계도 |

**② 압박 4-3-3** — 철학: 게겐프레싱 · 4축 55 / 95 / 30 / 35 · 4-3-3 → 공격 시 2-3-5 (풀백 높게)

- 언제: 체력 좋은 선수단, 빌드업 약한 상대
- 필요한 선수: 지구력·활동량 높은 미드, 크로스·롱패스 되는 풀백, 빠른 CB
- 약점: 체력 소모 최대(주 2경기면 로테이션 필수), 첫 압박이 뚫리면 넓은 뒷공간
- 역할 분담: 폭: 양 풀백 / 하프스페이스: 인사이드 포워드 둘 / 9번 자리: 폴스9가 비우면 윙어가 들어감 / 레스트 디펜스: CB 둘+역압박 6+커버 8 / 압박 시작: 폴스9 → 윙어가 CB, 8번이 풀백

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 스위퍼키퍼 | 높은 라인 뒤 넓게 커버 |
| RB | 플레이메이킹 풀백 | 깊은 오른쪽에서 대각 롱패스·얼리 크로스, 주 창조자 |
| RCB | 볼 플레잉 CB | 빌드업 기점, 반대편 풀백에게 대각 전환 |
| LCB | 라인 리더 CB | 라인 높이·오프사이드 트랩 지휘, 뒷공간 스프린트 |
| LB | 공격형 풀백 | 왼쪽 폭 전부 책임, 오버랩 크로스 |
| DM | 역압박 6번 | 잃는 순간 끊을 자리, CB 둘과 레스트 디펜스 |
| RCM | 측면 커버 8번 | 올라간 오른쪽 풀백 자리 메우기, 압박 합류 |
| LCM | 박스투박스 | 공격수 뒤 박스 도착, 역압박 2차 물결 |
| RW | 인사이드 포워드 | 좁게 서서 박스 침투, 사실상 두 번째 공격수 |
| LW | 인사이드 포워드 | 좁게 서서 침투, 왼쪽 폭은 풀백에게 |
| ST | 압박형 폴스9 | 내려와 연결 + 상대 6번·CB 압박 시작 신호 |

**③ 밸런스 4-4-2** — 철학: 존 압박 4-4-2 · 4축 50 / 75 / 5 / 20 · 4-4-2 플랫 (수비·공격 형태 거의 같음)

- 언제: 처음 하는 사람 기본값, 어느 팀이든 무난
- 필요한 선수: 라인 맞출 줄 아는 CB, 성실한 측면 미드
- 약점: 중원 숫자 3명인 팀에게 밀릴 수 있음, 창의성은 낮음
- 역할 분담: 폭: 오른쪽 윙어 + 왼쪽 풀백(비대칭) / 9번: 완성형 / 레스트 디펜스: CB 둘+RB+깊은 8 / 압박 시작: 투톱이 CB, 세컨드가 6번 차단

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 전통 골키퍼 | 골문 지키기, 길게 걷어내기 |
| RB | 수비형 풀백 | 오른쪽 잔류, 레스트 디펜스 |
| RCB | 스토퍼 | 공 받는 공격수에게 튀어나가 끊기 |
| LCB | 라인 리더 CB | 4백 라인 맞추기, 25~30m 간격 유지 지휘 |
| LB | 공격형 풀백 | 왼쪽 오버랩 → 왼쪽 미드가 안으로 좁힘 |
| RCM | 박스투박스 | 공격 땐 박스 도착, 수비 땐 1차 압박 |
| LCM | 깊은 8번 | CB 앞 받침, 좌우 전환 패스 |
| RM | 전통 윙어 | 오른쪽 폭·크로스 (뒤 풀백이 잔류하니까) |
| LM | 측면 미드필더 | 풀백 오버랩 때 안으로 좁혀 중원 숫자, 수비 땐 라인 |
| ST | 세컨드 스트라이커 | 상대 6번 막기, 침투 공격수 주변에서 받기 |
| ST | 완성형 공격수 | 박스 안 마무리, CB 압박 |

**④ 지키기 4-2-3-1** — 철학: 실리 저블록 · 4축 35 / 20 / 35 / 25 · 수비 시 4-5-1, 공격 시 4-2-3-1 역습

- 언제: 강팀 원정, 이기고 있을 때 잠그기
- 필요한 선수: 공중볼 강한 CB, 성실한 윙어, 연계 되는 9번
- 약점: 선제골 내주면 뒤집기 어려움, 오래 쓰면 이사회·팬 불만(재미없다)
- 역할 분담: 폭: 수비 땐 윙어 둘이 라인, 역습 땐 오른쪽 역습 윙어가 운반하고 왼쪽 수비형 윙어는 폭 유지 / 9번: 연계형 / 레스트 디펜스: 거의 전원 / 압박 시작: 하프라인 뒤에서만 (앵커·볼 위닝)

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 전통 골키퍼 | 박스 장악, 공 잡으면 바로 전환 플레이메이커에게 |
| RB | 수비형 풀백 | 상대 윙어 전담 |
| RCB | 박스 수비 CB | 박스 안 헤더·블로킹 |
| LCB | 커버 CB | 박스 수비 CB 뒤 커버, 크로스 두 번째 공 |
| LB | 수비형 풀백 | 상대 윙어 전담 |
| RDM | 앵커 | 수비진 앞 공간 지우기 |
| LDM | 볼 위닝 미드 | 공 가진 미드에게 붙어 뺏기 |
| AM | 전환 플레이메이커 | 뺏은 직후 첫 전진 패스로 역습 시작 |
| RW | 역습 윙어 | 수비 땐 라인, 뺏으면 긴 거리 운반 |
| LW | 수비형 윙어 | 상대 풀백 따라 내려와 5백처럼 |
| ST | 연계형 공격수 | 혼자 버티며 공 지키고 2선에 내주기 |

**⑤ 역습 4-4-2** — 철학: 역습 · 4축 20 / 30 / 15 / 30 · 컴팩트 4-4-2 미드블록, 뺏으면 수직 역습

- 언제: 약팀으로 강팀 잡기, 상대가 높이 올라올 때
- 필요한 선수: 빠른 공격수, 운반 되는 윙어, 쉬지 않는 미드
- 약점: 상대가 내려앉으면 공격 방법이 없음, 점유율 30%대 각오
- 역할 분담: 폭: 수비 땐 4-4 두 줄, 역습 땐 RM 운반 + LM 반대편 / 9번: 침투형 / 레스트 디펜스: 4백 + 깊은 8 / 압박 시작: 하프라인 근처 (트리거: 상대 백패스·나쁜 첫 터치)

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 전통 골키퍼 | 잡으면 바로 앞으로 길게 |
| RB | 수비형 풀백 | 잔류 |
| RCB | 스토퍼 | 앞으로 나가 끊고 바로 전진 패스 |
| LCB | 박스 수비 CB | 박스 지키기 |
| LB | 수비형 풀백 | 잔류 |
| RCM | 박스투박스 | 공 뺏는 엔진, 역습 때 따라 올라감 |
| LCM | 깊은 8번 | 뺏은 공을 공격수 뒷공간으로 한 번에 |
| RM | 역습 윙어 | 안쪽으로 몰고 들어가 CB 끌어내기 |
| LM | 측면 미드필더 | 수비 땐 라인, 역습 땐 반대편 크로스 |
| ST | 침투형 공격수 | 라인 뒷공간 계속 노리기 (역습의 목적지) |
| ST | 세컨드 스트라이커 | 상대 6번 막기, 역습 때 두 번째 침투 |

**⑥ 윙백 3-5-2** — 철학: 3-5-2 윙백 · 4축 55 / 55 / 40 / 20 · 공격 시 3-5-2 (윙백 높게), 수비 시 5-3-2

- 언제: 중원 숫자로 밀고 싶을 때, 투톱이 좋을 때
- 필요한 선수: 지구력 좋은 윙백 둘, 발밑 좋은 가운데 CB, 투톱 콤비
- 약점: 윙백 뒷공간, 상대 윙어가 좋으면 3백 측면이 1대1
- 역할 분담: 폭: 윙백 둘 / 하프스페이스: 메짤라·박스투박스 / 9번: 투톱 / 레스트 디펜스: 3백 + 레지스타 / 압박 시작: 투톱 하나가 6번 차단, 하나가 CB

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 스위퍼키퍼 | 3백 뒤 커버 |
| RCB | 스토퍼 | 오른쪽 공격수에게 튀어나가기 |
| CB | 볼 플레잉 CB | 3백 가운데 빌드업 기점, 윙백에게 롱볼 |
| LCB | 사이드 CB (3백) | 왼쪽 하프스페이스로 운반·오버랩 |
| RWB | 공격형 윙백 | 오른쪽 폭 전부, 공격 때 윙어 높이 |
| LWB | 플레이메이킹 윙백 | 왼쪽 폭, 깊은 곳에서 얼리 크로스 |
| DM | 레지스타 | 3백 앞 조율, 긴 패스로 윙백·투톱 |
| RCM | 박스투박스 | 오른쪽 하프스페이스, 박스 도착 |
| LCM | 메짤라 | 왼쪽 하프스페이스 침투, 사이드 CB 오버랩과 교대 |
| ST | 연계형 공격수 | 등지고 받아 파트너·8번에게 연결 |
| ST | 침투형 공격수 | 연계형이 끌어낸 뒷공간 침투 |

**⑦ 대인 압박 3-4-2-1** — 철학: 대인 압박 · 4축 50 / 90 / 90 / 40 · 공격 시 3-2-5, 수비 시 전원 1대1

- 언제: 빌드업 패턴이 뚜렷한 상대, 체력·1대1 강한 선수단
- 필요한 선수: 1대1 강한 CB, 미친 체력의 미드·윙백
- 약점: 한 명만 뚫려도 남는 CB까지 커버 없음, 드리블러에 취약
- 역할 분담: 폭: 윙백 둘 / 하프스페이스: 10번 둘 / 9번: 연계형 / 레스트 디펜스: 3백(남는 CB 1) + 대인 추적 미드 / 압박 시작: 상대 골킥부터 전원 사람 맡기

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 스위퍼키퍼 | 남는 CB 뒤 마지막 커버 |
| RCB | 대인 수비 CB | 상대 왼쪽 공격수를 어디든 따라감 |
| CB | 커버 CB | 유일하게 맡은 사람 없음 = 남는 수비수 |
| LCB | 사이드 CB (3백) | 상대 오른쪽 공격수 마크, 공격 땐 하프스페이스 운반 |
| RWB | 공격형 윙백 | 상대 풀백 전담, 공격 땐 윙어 |
| LWB | 윙백 | 상대 풀백 전담, 왼쪽 폭 |
| DM | 대인 추적 미드 | 상대 10번을 전 구역에서 |
| CM | 박스투박스 | 상대 8번 마크, 공격 땐 운반·박스 도착 |
| RAM | 압박형 10번 | 상대 6번 전담, 압박 선봉 |
| LAM | 섀도 스트라이커 | 상대 CB 하나 압박, 공격 땐 박스 침투 |
| ST | 연계형 공격수 | 상대 가운데 CB 압박, 공격 땐 등지고 연결 |

**⑧ 다이렉트 4-4-2** — 철학: 다이렉트·롱볼 · 4축 10 / 50 / 15 / 20 · 4-4-2, 빌드업 생략 → 9번에게 길게 + 세컨드볼

- 언제: 기술 부족한 약팀, 비·바람 많은 경기, 이기고 있을 때 시간 끌기
- 필요한 선수: 공중볼 최강 9번, 세컨드볼 싸움 되는 미드, 롱킥 GK
- 약점: 공을 오래 못 가짐, 상대 CB가 공중볼 강하면 막힘
- 역할 분담: 폭: LM 공중볼 목표 + RM / 9번: 타깃맨 / 레스트 디펜스: 4백 + 세컨드볼 미드 / 압박 시작: 세컨드볼 떨어지는 구역에서만

| 위치 | 역할 | 맡은 일 |
|---|---|---|
| GK | 전통 골키퍼 | 골킥·펀트를 타깃맨 머리로 |
| RB | 수비형 풀백 | 잔류, 길게 걷어내기 |
| RCB | 스토퍼 | 공중볼 경합, 앞으로 나가 끊기 |
| LCB | 박스 수비 CB | 박스 지키기 |
| LB | 수비형 풀백 | 잔류 |
| RCM | 세컨드볼 미드 | 롱볼 낙하 지점 주변 흘러나온 공 따내기 |
| LCM | 박스투박스 | 세컨드볼 다음 박스 도착 |
| RM | 측면 미드필더 | 성실한 측면, 세컨드볼 오른쪽 커버 |
| LM | 와이드 타깃 | 대각 롱볼 받는 두 번째 공중볼 목표 |
| ST | 타깃맨 | 롱볼 받아 떨궈주기 |
| ST | 세컨드 스트라이커 | 타깃맨이 떨군 공 받아 침투 |

- 주의: 출처 대부분이 전술 해설·코칭 자료라 역할 설명은 해석이다. "25m" 같은 수치도 원칙상 목표치로만 쓴다.
- 출처: [inkl/FourFourTwo – 폴스9·인버티드 풀백·프리 8](https://www.inkl.com/news/false-nines-inverted-full-backs-free-eights-how-pep-guardiola-changed-the-game), [The Analyst – CB·미드 하이브리드](https://theanalyst.com/2023/05/john-stones-centre-midfield-centre-back-hybrid-role/), [Spielverlagerung – 포지셔널 플레이](https://spielverlagerung.com/2014/12/25/juego-de-posicion-under-pep-guardiola/), [FIGC 코칭 논문 – 공간 점유와 유동성](https://www.figc.it/media/256232/thesis-occupying-spaces-and-positional-fluidity-ridotta.pdf), [Coaches' Voice – 클롭 전술](https://learning.coachesvoice.com/cv/jurgen-klopp-tactics-liverpool/), [FourFourTwo – 게겐프레싱](https://www.fourfourtwo.com/us/features/football-tactics-gegenpressing), [SI – 클롭 리버풀](https://www.si.com/soccer/2015/12/24/liverpool-jurgen-klopp-tactics), [The FA – 사키 철학](https://www.thefa.com/bootroom/resources/coaching/the-philosophy-of-arrigo-sacchi), [Bleacher Report – 사키 밀란](https://bleacherreport.com/articles/1425160), [Coaches' Voice – 크루이프 바르셀로나](https://learning.coachesvoice.com/johan-cruyff-barcelona-coach-tactics-pep-guardiola/), [Sky Sports – 인테르 vs 첼시 2010](https://www.skysports.com/football/news/11668/10623772/how-jose-mourinhos-inter-milan-beat-carlo-ancelottis-chelsea), [Bleacher Report – 무리뉴 전술 변화](https://bleacherreport.com/articles/1441406-jose-mourinhos-tactical-evolution-from-porto-to-chelsea-to-inter-to-real-madrid), [Premier League – 레스터 우승 전술](https://www.premierleague.com/news/2748139), [Spielverlagerung – 레스터](https://spielverlagerung.com/?p=3393), [Coaches' Voice – 비엘사 대인 수비](https://learning.coachesvoice.com/coach-watch-marcelo-bielsa-leeds-guardiola/), [FourFourTwo – 비엘사 남는 사람 약점](https://www.fourfourtwo.com/features/how-to-beat-bielsa-why-leeds-uniteds-weakness-lies-in-their-spare-man-system), [UEFA – 아탈란타 대인 압박](https://uefa.com/uefaeuropaleague/news/028c-1aa8b95a0bda-bbbf978b7f3f-1000--analysis-atalanta-s-anfield-masterclass), [ESPN – 랑닉 인터뷰](https://global.espn.com/football/story/_/id/37608193/ralf-rangnick-rb-leipzig-success-being-godfather-gegenpressing), [StatsBomb – 라이프치히 스타일](https://blogarchive.statsbomb.com/articles/soccer/examining-rb-leipzigs-style/), [Premier League – 3-5-2 해설](https://www.premierleague.com/news/4244123), [Coaches' Voice – 콘테](https://learning.coachesvoice.com/cv/antonio-conte-tottenham-nuno-espirito-santo/), [Jobs in Football – 데 제르비 전술](https://jobsinfootball.com/blog/roberto-de-zerbi-tactics-explained/), [Sky Sports – 디니즈 관계주의](https://www.skysports.com/football/news/11096/12997384/the-opposite-of-pep-inside-the-world-of-footballs-most-innovative-coach), [Training Ground Guru – 포지셔니즘 vs 관계주의](https://trainingground.guru/podcast/jamie-hamilton-time-to-break-free-of-positionism/), [Breaking The Lines – 번리 다이렉트](https://breakingthelines.com/tactical-analysis/tactical-analysis-burnley), [Coaches' Voice – 다이렉트 플레이](https://learning.coachesvoice.com/cv/in-focus-direct-play/), [Premier League – 세컨드볼과 장신 9번](https://premierleague.com/news/3046108)

### 1.12 반응 움직임 리서치 (v0.5)
**수비 조직**
- **라인 컨트롤**: 보통 공을 마주 보는 CB가 라인을 이끌며 신호를 준다. 신호 재료는 공 가진 선수의 몸 방향, 패서에 대한 압박, 공격수 위치. **공에 압박이 없으면 드롭, 압박이 있어 전진 패스가 안 나오면 스텝업**(공격수는 오프사이드로 남김). 스텝업 계기: 나쁜 터치, 백패스, 공 소유자에 대한 강한 압박, 킥하려고 **고개 숙인 순간**(침투자를 못 봄). 압박 없는 높은 라인은 위험하고, 들쭉날쭉한 라인은 공격수가 제일 좋아한다.
- **존 인계(패싱 온)**: 주자가 다음 구역 근처에 오면 "넘김(Yours!) → 받음(Got it!)" 확인 후 원래 수비수는 자기 구역으로 돌아간다. 구역을 건너 원래 상대를 계속 따라가지 않는다. 확인 없이 서로 짐작하면 실점. 약점: 움직이며 들어오는 주자 vs 서 있는 존 수비수. 유연한 대인은 시작 위치를 크게 벗어나면 인계하는 하이브리드.
- **압박·커버·밸런스(1-2-3 수비수)**: 1번 = 공에 가장 가까운 수비수(압박·지연), 2번 = 1번이 뚫릴 때 대비한 커버, 3번 = 공 반대편 밸런스(사이드 체인지 때 1번이 될 수 있을 만큼 가깝게). 라인은 하나로 함께 슬라이드하고, 라인 사이를 좁혀 줄 사이 공간을 지운다.
- **커버 섀도**: 공 가진 선수와 다른 상대 사이에 서서 패스길을 지우며 압박. **곡선 접근**(바깥→안)으로 풀백을 등 뒤 그림자에 가두지만, 곡선이라 직선 압박보다 느리다. 팀 전체가 같이 해야 하고, 함정(일부러 한 길을 열어 둠)으로도 쓴다.
- **오버로드 대응**: 상대가 한쪽에 몰리면(오버로드 투 아이솔레이트) 수비도 따라 몰리고 반대편이 비는 게 노림수. 대응: 윙어 복귀로 1v2를 2v2로, 블록 안에서 공격적 대인, 반대편 측면 선수가 라인 아래로 들어와 구조 보강.
- **몸 방향**: 수비수는 공과 사람을 같이 보려고 **반쯤 열린 자세**를 유지하려 하지만, 측면으로 끌려가면 결국 등을 돌린다. 블라인드사이드에 선 공격수는 수비수에게 "공을 볼래, 사람을 볼래"를 강요한다. 스캐닝 = 고개를 돌려 주변을 확인하는 동작.

**공격 조직**
- **대인 압박 깨기**: 피벗 주변에서 계속 움직이면 여러 마커가 한 곳으로 끌려온다. 한 명이 내려와 수적 열세 구역을 만들면 대인이 유지되지 않아 누군가 자유인이 된다. 측면 위치 교환으로 마커를 끌고 나가 패스길을 연다. 빌드업에 끼는 GK는 +1. 대인 압박은 뒤를 1:1로 남기는 계산된 위험.
- **로테이션**: 한 선수가 자리를 비우면 그 구멍에 다른 선수가 들어가 자유인이 된다. 위치를 바꿔도 **구역은 채워져 있어야** 한다. 더블 피벗은 한 명 내려오면 한 명 남음(엇갈림). 엇갈린 배치(다른 줄·다른 레인)가 삼각형·다이아몬드와 줄 사이 패스길을 만든다. 대인 수비 상대로 특히 효과적.
- **블라인드사이드**: 수비수 등 뒤·공 반대편으로 들어가면 수비수가 공과 사람 중 하나만 볼 수 있다. 블라인드사이드로 보내는 패스는 수비수를 돌아서게 만든다.

**전술 대 전술 (형태 읽기)**
- 트래킹 데이터의 포메이션 자동 인식은 **역할 배정 문제**로 푼다: 매 순간 선수를 가장 그럴듯한 서로 다른 역할(평균 위치)에 1:1로 배정하고, 배정된 평균 위치로 포메이션을 판정. 이후 연구는 포메이션·역할이 **바뀐 순간**(change-point)을 감지한다.

출처: [The Football Analyst – 오프사이드 라인](https://the-footballanalyst.com/?p=9568), [Eat Healthy 365 – 오프사이드 코칭(스텝업 계기·고개 숙임)](https://eathealthy365.com/a-guide-to-coaching-offsides-in-soccer/), [Scribd – Defending themes(압박 유무와 드롭·스텝업)](https://www.scribd.com/document/506756373/DEFENDING-themes), [Coaches' Voice – 존 마킹](https://learning.coachesvoice.com/cv/zonal-marking-football-tactics-explained-mourinho-conte-simeone/), [The PE Dept – 패싱 온 의사소통](https://thepedept.com/activities/defensive-passing-on-communication-practice), [Dick's – 존 수비 기본(구역 넘으면 인계)](https://www.dickssportinggoods.com/protips/sports-and-activities/soccer/soccer-tips-fundamentals-of-zonal-defending), [Wikipedia – Marking](https://en.wikipedia.org/wiki/Marking_(association_football)), [The FA – 수비 원칙](https://community.thefa.com/coaching/b/insights-analysis-blogs/posts/the-out-of-possession-principles-of-play), [Sport Session Planner – 압박·커버·밸런스](https://www.sportsessionplanner.com/s/NZphb/Pressure-Cover-Balance-(Pre-Season-2-Advanced).html), [FIFA Training Centre – 존 수비](https://www.fifatrainingcentre.com/en/practice/talent-coach-programme/zonal-defending/from-principles-to-practice-using-a-progressive-methodology.php), [FourFourTwo – 커버 섀도](https://www.fourfourtwo.com/features/cover-shadow-football-tactics-explained), [Hudl – 커버 섀도로 오프볼 수비 정량화](https://static.hudl.com/craft/performance-insights-research-stage/2025/Quantifying-Off-Ball-Defensive-Impact-through-Cover-Shadows-Lorenzo-Casciolio-Allen-Wang.pdf), [Spielverlagerung – 디스마킹 방법](https://spielverlagerung.com/2017/08/04/tactical-theory-the-various-methods-of-dismarking/), [Coaches' Voice – 오버로드 만들기](https://learning.coachesvoice.com/cv/in-focus-creating-overloads/), [The FA – 잉글랜드식 오버로드 수비](https://www.thefa.com/bootroom/resources/coaching/how-to-defend-like-england-overloads), [FourFourTwo – 오버로드](https://www.fourfourtwo.com/features/football-tactics-overload), [Coaches' Voice – 몸 방향](https://learning.coachesvoice.com/cv/body-shape-orientation-football-tactics-explained-pedri-van-dijk/), [Spielverlagerung – 블라인드사이드 이론](https://spielverlagerung.com/2016/09/05/tactical-theory-the-offensive-and-defensive-potential-of-the-blind-side/), [arXiv – 몸 방향 추정(바르셀로나·UPF)](https://arxiv.org/pdf/2003.00943.pdf), [Between the Posts – 대인 압박은 효과를 잃었나](https://betweentheposts.net/has-man-marking-lost-its-effect), [Spielverlagerung – 대인 수비](https://spielverlagerung.com/2014/07/29/man-coverage-man-to-man-marking), [UEFA – 압박 설정(뒤 1:1 위험)](https://www.uefa.com/uefachampionsleague/news/028a-1a1bf5c2d303-4a5106d81f09-1000--champions-league-performance-insights-setting-the-press), [Medium – 하이브리드 압박](https://medium.com/@jonmackenzie/what-is-hybrid-pressing-and-why-is-everyone-using-it-94d23a15cf94), [Total Football Analysis – 로테이션으로 우위 만들기](https://totalfootballanalysis.com/article/theory-using-rotations-create-superiorities-build-up-tactics-analysis), [Coaches' Voice – 로테이션](https://learning.coachesvoice.com/cv/rotations-football-tactics-explained-klopp-liverpool-bielsa-leeds/), [arXiv – 포메이션·역할 통계 분석](https://arxiv.org/pdf/2502.03342), [arXiv – SoccerCPD(포메이션 변화 감지)](https://arxiv.org/pdf/2206.10926), [arXiv 1910.00412 – 역할 배정 기반 포메이션](https://arxiv.org/pdf/1910.00412)

---

## 2. 설계 원칙 (제안)

1. **계층은 위에서 아래로, 덮어쓰기는 아래에서 위로.** 팀 철학 → 국면 설정 → 포메이션 슬롯 → 역할 → 개인 지시 → 트리거. 더 구체적인 쪽이 이긴다(단, 예외는 §3.6).
2. **수비 포메이션과 공격 형태를 분리 ✅.** 유저는 포메이션 하나를 고르고, 역할 조합으로 공격 형태(3-2-5 등)가 "나온다". 결과 형태를 미리보기로 보여준다.
3. **모든 행동은 "위치 목표 + 행동 성향"으로 환원.** 시뮬은 결국 "어디에 서 있을까"와 "공을 받으면 무엇을 할까" 두 질문만 푼다. 역할·지시·트리거는 이 두 답의 가중치를 바꾸는 값.
4. **눈에 보이는 이유.** 실점·득점 장면에서 "왜 그렇게 됐는지"가 화면에 보여야 유저 실력이 자란다(전술 실력 = 유저 실력). 리플레이에 "트리거 발동: 9번 내려옴 → 10번 침투" 같은 라벨.
5. **결과와 연출은 같은 시뮬.** 연출용 가짜 애니메이션과 별도 결과 계산을 두지 않는다(§4.4).

---

## 3. 데이터 모델

### 3.1 전체 구조
```
Tactic
├─ philosophy        팀 전체 성향 (점유↔직선, 템포, 위험 감수)
├─ phases{}          국면별 팀 설정 (아래 6국면)
├─ formation         슬롯 11개 (수비 시 기준 위치)
│   └─ Slot[i]
│       ├─ base_pos       (x,z) 정규화 좌표, 수비 블록 기준
│       ├─ role           RoleDef 참조
│       ├─ overrides{}    개인 지시 (역할 기본값 덮어쓰기)
│       └─ player_id      배치된 선수
├─ triggers[]        연계 반응 규칙 (§3.5)
├─ set_pieces{}      세트피스 배치·루틴
└─ opponent_rules[]  상대별 개인 지시 (예: "상대 10번 맨마킹")
```
저장은 JSON(`SPEC 오픈소스 노트`: .tres 로딩은 코드 실행 위험).

**포메이션 ✅**: 4백·3백·5백 계열 주요 포메이션 전부 프리셋 + **슬롯 자유 배치**.
- 프리셋(제안 목록): 4-4-2, 4-4-2 다이아, 4-3-3, 4-2-3-1, 4-1-4-1, 4-3-1-2, 4-2-2-2, 4-5-1, 3-5-2, 3-4-3, 3-4-2-1, 3-1-4-2, 5-3-2, 5-4-1, 5-2-3.
- 자유 배치: 슬롯을 피치 위에서 끌어 옮김. 슬롯 타입(GK/CB/FB/WB/DM/CM/AM/W/ST)은 `base_pos`에서 자동 판정(구역 표) → 그 타입에 맞는 역할 목록이 열린다. 금지: GK 1명 고정, 슬롯끼리 최소 간격(예: 정규화 0.06), 오프사이드 위치 시작 불가.
- 자유 배치한 포메이션도 이름 붙여 저장(프리셋처럼 재사용).

### 3.2 국면 6개
| 국면 | 언제 | 팀 단위 값(예) |
|---|---|---|
| 1. 빌드업 | 우리 수비 1/3에서 소유 | 짧게↔길게, GK 참여, 빌드업 바닥(4/3/2명), 상대 압박 시 탈출 방식 |
| 2. 진행 | 중앙 1/3 소유 | 폭, 줄 사이 공략, 전환 패스(사이드 체인지) 빈도, 템포 |
| 3. 마무리 | 공격 1/3 소유 | 크로스 성향(낮게/높게/컷백), 박스 인원, 슈팅 거리, 인내심 |
| 4. 수비 블록 | 상대 소유, 정착 상태 | 블록 높이, 라인 높이, 간격(컴팩트), 측면 유도 vs 중앙 유도, 오프사이드 트랩 |
| 5. 압박 | 블록 안에서 트리거 발동 시 | 압박 기준(존/맨/패스길/하이브리드), 압박 강도, 트리거 목록 |
| 6. 전환 (2방향) | 공 소유가 바뀐 직후 약 5~8초 | 잃었을 때: 역압박/지연/즉시 복귀/전술 파울 · 얻었을 때: 역습/소유 안정 · 레스트 디펜스 인원 |
- 국면 판정은 매 의사결정 틱에 공 위치·소유팀·소유 바뀐 뒤 경과시간으로 결정.
- 세트피스(코너·프리킥·스로인·킥오프·골킥·페널티)는 별도 "정지 국면".

### 3.3 역할 (RoleDef)
역할 = **국면별 기본 행동값의 묶음**. 같은 역할 정의를 여러 슬롯에 재사용.
```
RoleDef "inverted_fullback"
  slot_types: [FB_L, FB_R, WB_L, WB_R]
  phases:
    buildup:   anchor_offset=(+0.18 안쪽, +0.05 앞), lane_pref=하프스페이스, width=0.2
    progress:  anchor_offset=(+0.15, +0.10), receive_between_lines=0.4
    final:     stay_back=0.7 (레스트 디펜스 후보)
    block:     (FB 기본과 동일)
    press:     press_jump=0.5
    transition_loss: recover_to=base_pos, counterpress=0.6
  on_ball:     pass_risk=0.3, dribble=0.2, cross=0.1, shoot=0.05
  tags: [rest_defender, pivot_helper]
  weights:     # PLAYERS §4.1 ✅ — 능력치 id → 1(보조) / 2(중요) / 3(핵심), 0은 적지 않음
    short_pass: 3, decisions: 3, def_positioning: 3,
    vision: 2, first_touch: 2, composure: 2, teamwork: 2,
    acceleration: 1, standing_tackle: 1, interception: 1
```
- `anchor_offset`: 슬롯 기본 위치에서 국면별로 어디로 이동하나(공 위치에 따라 블렌딩).
- 행동 성향 0~1 값들(침투, 내려오기, 폭, 받으러 오기, 마킹 엄격도, 압박 점프, 드리블/패스/슈팅/크로스 성향 등) — 약 15~25개 공통 파라미터.
- `tags`: 트리거와 자동 보정이 참조(누가 레스트 디펜스, 누가 폭 담당 등).
- `weights` ✅ (형식은 `docs/PLAYERS.md` §4.1이 기준): JSON은 `"weights": {"short_pass": 3, ...}`. 키는 PLAYERS §3의 능력치 `id`(54개)만 허용 — **로드 때 검사, 모르는 키는 에러**. 값은 1|2|3만. 권장: 핵심 3~4 / 중요 3~5 / 보조 2~5개.
  - 쓰임: 선수의 역할 **적합도**(PLAYERS §4.2) → 종합(OVR)·팀 전력·선수 상세 "이 역할 기준" 보기. 시뮬 행동 자체는 weights가 아니라 각 능력치의 시뮬 연결(§3.7)로 움직인다 — weights는 "이 역할에 누가 맞나"의 평가용.
  - 역할 전체(아래 표 약 45개)의 weights 값은 PLAYERS §4.3 예시 12개에서 시작해 구현 때 채운다.

#### 전체 역할 목록 ✅(처음부터 전부) — 이름은 실제 축구 용어 + 한 줄 설명
목록 자체는 제안(추가·통합 가능). 슬롯 타입별로 열린다. 69개 = 기존 45 + ★ v0.4 추가 24개 ✅(§1.11 감독 철학 리서치에서 나옴).

| 슬롯 | 역할 | 한 줄 설명 |
|---|---|---|
| GK | 전통 골키퍼 | 골문을 지키고 길게 걷어낸다 |
| GK | 스위퍼키퍼 | 라인 뒤 넓은 공간을 커버하고 빌드업에 끼어든다 |
| GK | 빌드업 골키퍼 | 짧은 패스로 첫 패스를 시작한다, 3백의 한 명처럼 |
| CB | 스토퍼 | 공 받는 공격수에게 튀어나가 끊는다 |
| CB | 커버 CB | 뒤에 남아 뒷공간을 지킨다 |
| CB | 볼 플레잉 CB | 줄을 넘기는 전진 패스를 노린다. 공을 멈춰 상대 압박을 끌어낸 뒤 넘기는 미끼 빌드업도 이 역할 |
| CB | 운반형 CB | 빈 공간이 있으면 공을 몰고 중원까지 올라간다 |
| CB | 사이드 CB (3백) | 3백의 측면, 하프스페이스로 운반하거나 오버랩한다 |
| CB | 리베로 | 수비 라인 뒤·앞을 자유롭게 오가며 빌드업에 합류 |
| CB | 미드필드 CB ★ | 수비 땐 CB, 공격 땐 6번 옆으로 올라가 박스 미드를 만든다 |
| CB | 라인 리더 CB ★ | 수비 라인 높이와 오프사이드 트랩을 지휘한다, 미리 튀어나가 끊는다 |
| CB | 박스 수비 CB ★ | 낮은 블록에서 박스를 지킨다, 헤더·블로킹·몸 던지기 |
| CB | 대인 수비 CB ★ | 맡은 공격수를 어디든 따라간다, 1대1 수비 |
| FB | 수비형 풀백 | 측면을 지키고 거의 올라가지 않는다 |
| FB | 공격형 풀백 | 측면을 오르내리며 폭과 크로스를 준다 |
| FB | 인버티드 풀백 | 공격 시 안으로 들어와 미드필더 옆 피벗이 된다 |
| FB | 스리백 풀백 | 공격 시 남아 CB 둘과 3백을 만든다 |
| FB | 언더랩 풀백 | 윙어 안쪽 하프스페이스로 침투한다 |
| FB | 플레이메이킹 풀백 ★ | 깊은 측면에서 대각 롱패스·얼리 크로스로 기회를 만든다 |
| FB | 자유형 풀백 ★ | 측면을 떠나 공 근처 무리에 합류해 짧게 연결한다 |
| WB | 윙백 | 측면 전체를 혼자 책임진다, 공격 시 윙어 높이 |
| WB | 인버티드 윙백 | 공격 시 안으로 좁혀 중원 숫자를 더한다 |
| WB | 수비형 윙백 | 5백의 측면, 잔류 우선 |
| WB | 공격형 윙백 ★ | 공격 때 사실상 윙어, 터치라인 돌파·박스 쪽 침투 |
| WB | 플레이메이킹 윙백 ★ | 깊은 측면에서 얼리 크로스·대각 패스로 공격을 만든다 |
| DM | 앵커 | 자리를 지켜 수비진 앞을 막는다 |
| DM | 레지스타 | 깊은 곳에서 경기를 조율하는 플레이메이커 |
| DM | 내려앉는 6번 | 빌드업 때 CB 사이로 내려가 3백을 만든다 |
| DM | 볼 위닝 미드 | 상대 공 소유자에게 적극적으로 붙어 뺏는다 |
| DM | 하프백 | 상대 공격 시 CB 사이로 들어가 5백처럼 지킨다 |
| DM | 피보테 ★ | 원터치·투터치로 템포를 잡고 압박 속에서 몸을 돌린다 |
| DM | 역압박 6번 ★ | 공 뺏기면 바로 끊을 자리에 서 있다, 레스트 디펜스의 중심 |
| DM | 대인 추적 미드 ★ | 상대 10번·8번을 전 구역에서 따라붙는다 |
| DM | 미끼 6번 ★ | 압박 속에서 등지고 받아 버티고 원터치로 내준다 |
| CM | 박스투박스 | 양쪽 박스를 오가는 활동량형 |
| CM | 메짤라 | 하프스페이스로 넓게 벌려 침투한다 |
| CM | 깊은 8번 | 6번 옆에서 빌드업을 돕는다 |
| CM | 지원 8번 | 공 근처로 다가와 패스각을 만든다 |
| CM | 침투형 8번 | 박스로 늦게 들어가 마무리한다 |
| CM | 로밍 플레이메이커 | 공 있는 곳으로 자유롭게 움직이며 연결 |
| CM | 프리 8 ★ | 하프스페이스 줄 사이에서 받아 마지막 패스·박스 도착 |
| CM | 측면 커버 8번 ★ | 풀백이 올라간 뒤 측면 빈자리를 메우고 압박에 합류 |
| CM | 수직 런너 8번 ★ | 뺏는 순간 앞으로 달려 들어가 10초 안에 슈팅까지 |
| CM | 세컨드볼 미드 ★ | 롱볼 떨어지는 곳에 먼저 가서 흘러나온 공을 따낸다 |
| AM | 10번 | 줄 사이에서 공을 받아 마지막 패스 |
| AM | 트레콰르티스타 | 수비 부담 없이 자유롭게 공간을 찾는 창조자 |
| AM | 섀도 스트라이커 | 공격수 뒤에서 박스로 침투해 득점 |
| AM | 압박형 10번 | 상대 6번을 막고 압박의 선봉 |
| AM | 전환 플레이메이커 ★ | 공을 뺏은 직후 첫 전진 패스로 역습을 연다 |
| AM | 하프스페이스 10번 ★ | 4-2-2-2의 좁은 10번, 압박 선봉이자 뺏으면 바로 침투 |
| W | 전통 윙어 | 터치라인에 붙어 돌파·크로스 |
| W | 인버티드 윙어 | 반대발로 안으로 파고들어 슈팅·패스 |
| W | 인사이드 포워드 | 측면에서 시작해 박스 안으로 침투해 득점 |
| W | 와이드 플레이메이커 | 측면에서 안으로 들어와 경기를 만든다 |
| W | 와이드 타깃 | 측면에서 공중볼·등지고 버티기 |
| W | 수비형 윙어 | 수비 복귀 우선, 상대 풀백 마크 |
| W | 폭 고정 윙어 ★ | 터치라인에 붙어 폭을 고정하고 1대1로 제친다 |
| W | 측면 미드필더 ★ | 4-4-2 측면, 수비 땐 라인을 맞추고 공격 땐 전진 |
| W | 역습 윙어 ★ | 뺏는 순간 긴 거리를 몰고 달려 역습을 끝낸다 |
| W | 접근형 윙어 ★ | 측면을 비우고 공 쪽으로 몰려가 수적 우위를 만든다 |
| ST | 타깃맨 | 등지고 버티며 공중볼을 따낸다 |
| ST | 포처 | 박스 안에서만 움직이며 마무리 |
| ST | 폴스9 | 내려와 수비수를 끌어내고 공간을 만든다 |
| ST | 침투형 공격수 | 수비 라인 뒷공간을 계속 노린다 |
| ST | 압박형 공격수 | 상대 CB·GK를 압박해 빌드업을 방해 |
| ST | 완성형 공격수 | 연계·침투·마무리를 다 한다 |
| ST | 연계형 공격수 | 내려와 공을 받아 2선에게 연결 |
| ST | 압박형 폴스9 ★ | 내려와 연결하면서 상대 6번·CB 압박을 시작한다 |
| ST | 세컨드 스트라이커 ★ | 투톱의 한 명, 상대 6번을 막고 침투 공격수 주변에서 받는다 |

### 3.4 개인 지시 (overrides)
역할 기본값 중 일부를 슬롯 단위로 덮어씀. UI에서는 슬라이더/토글 몇 개로 노출 ("더 자주 침투", "측면에 머물기", "공 잡으면 바로 앞으로", "상대 X 맨마킹").

### 3.5 트리거 — "동료 X가 Y하면 나는 Z"
게임성의 핵심. 형식:
```
Trigger
  who:        Slot 또는 tag (예: slot=RW, tag=wide_player)
  when:
    actor:    Slot/tag/상대/공
    event:    EventType (아래 표)
    where:    존 조건 (선택: 레인, 1/3, 박스 근처)
    phase:    국면 조건 (선택)
  then:
    action:   ActionType (아래 표)
    params:   목표 존, 지속 시간, 강도
  priority:   0~100
  cooldown:   초
  cancel_if:  조건 (예: 공 소유 잃음, 내가 최후방)
```
**이벤트(Y) 후보**
| 분류 | 이벤트 |
|---|---|
| 동료 움직임 | 내려옴(drop), 침투 시작(run_behind), 안으로 좁힘(tuck_in), 터치라인으로 벌림(go_wide), 전진 운반(carry), 오버랩 시작 |
| 동료 공 | 공 받음(등짐/전진 방향), 드리블 돌파 성공, 크로스 준비, 백패스 |
| 상대 | 수비수가 따라 나옴(stepped_out), 라인 내려감, 맨마커가 나를 놓침, 상대 공 받음(등짐/나쁜 터치/사이드라인 쪽) |
| 공 | 특정 존 진입, 사이드 체인지, 공중볼 |
| 상황 | 소유 잃음/얻음, 실점·득점 직후, 남은 시간·스코어 |
| (v0.5) | 상대 반응·구조·상대 모델 이벤트 확장 → §8.6 |

**행동(Z) 후보**
| 행동 | 설명 |
|---|---|
| 빈자리 채우기(cover) | 동료가 비운 위치로 이동 |
| 오버랩 / 언더랩 | 공 가진 동료 바깥/안쪽 추월 |
| 침투(run_behind) | 지정 존 뒷공간으로 |
| 서드맨 위치 | 다음 패스 받을 각 만들기 |
| 미끼 런 | 수비수 끌고 반대로 |
| 받으러 오기(show) | 짧게 다가와 패스각 |
| 핀닝 유지 | 폭·깊이 유지하고 안 움직임 |
| 압박 점프 / 커버 섀도 | 공 가진 상대에게 / 패스길 막고 |
| 지연·바깥 유도 | 역습 늦추기 |
| 잔류(stay) | 레스트 디펜스로 남기 |
| (v0.5) | 라인·마킹·수비 이동·공격 이동 행동 확장 → §8.6 |

**기본 트리거 세트 예시** (역할에 딸려 옴, 유저가 켜고 끌 수 있음)
1. 9번(폴스9)이 내려오면 → 10번·인사이드 윙어가 그 뒷공간으로 침투 (CB가 따라 나왔을 때만: `cancel_if 상대 CB 안 나옴`)
2. 윙어가 터치라인에서 공 받으면 → 같은 쪽 메짤라가 언더랩 / 윙어가 안으로 좁히면 → 풀백이 오버랩
3. 풀백이 오버랩하면 → DM 또는 반대 CB가 그 쪽 커버(빈자리 채우기)
4. 인버티드 풀백이 안으로 들어오면 → 같은 쪽 8번이 앞으로 한 줄 올라감
5. CB가 공 몰고 전진하면 → DM이 CB 자리로 내려옴
6. 상대가 사이드라인 쪽으로 등지고 받으면 → 가까운 3명 압박 점프, 나머지 한 칸씩 이동 (압박 트리거)
7. 공 잃으면 → 반경 15m 안 2~3명 역압박 5초, 레스트 디펜스 태그는 잔류
8. 반대편 윙어: 공이 반대 측면에 있으면 → 블라인드사이드 박스 침투 (컷백·파 포스트 대비)

**트리거 편집기 ✅ (처음부터)** — 유저가 누가·언제·무엇을 직접 조합. UX 원칙에 따라:
- 기본은 역할에 딸린 트리거가 이미 켜져 있음(아무것도 안 만져도 돌아감). 편집기는 펼쳐 보는 층.
- 문장형 조립: "[오른쪽 윙어]가 [터치라인에서 공 받으면] → [오른쪽 8번]이 [언더랩]" — 빈칸을 드롭다운으로 채움. 고급 조건(존·국면·cancel_if·우선순위)은 "자세히"에 접어 둠.
- 피치 미리보기: 트리거를 고르면 화살표 애니메이션으로 재생(누가 어디로).
- 충돌 경고: 같은 선수에게 같은 이벤트로 반대 행동(예: 침투 vs 잔류)이 걸리면 표시, 레스트 디펜스 최소 인원을 깨면 경고.
- 트리거 세트 저장·불러오기(파일 공유는 확장).

**"변태적 조합"의 깊이**는 트리거 체인에서 나온다: 트리거의 결과 행동 자체가 이벤트가 되어 다음 트리거를 발동(예: 1 → 침투 시작 이벤트 → 3번 유형 커버 → ...). 무한 루프 방지: 같은 틱 체인 깊이 ≤ 3, 쿨다운.

### 3.6 우선순위 (충돌 해결)
높은 순:
1. **규칙·안전**: 오프사이드 회피, 세트피스 배치, 최후방 1명 보장(설정 시)
2. **즉시 상황**: 내가 공 가장 가까움(볼 경합), 내가 맡은 상대가 슈팅 위치
3. **벤치 소리치기** (일시적, 수십 초 지속 — §5)
4. **트리거** (priority 값 순)
5. **개인 지시 / 상대별 지시**
6. **역할 국면 기본값**
7. **팀 국면 설정 / 철학**
- 단, **팀 형태 보존 보정**이 위 결과 위에 얹힌다: 같은 레인·줄에 너무 겹치면(포지셔널 원칙) 낮은 우선순위 쪽이 밀려남. 레스트 디펜스 최소 인원 미달이면 태그 가진 선수부터 강제 잔류.
- v0.5 제안: 2와 3 사이에 **조직 의무**(라인 리더 신호, 인계 받기, 1번 압박/지연) 층 신설 → §8.6.
- 결과는 "목표 위치 1개 + 행동 1개"로 합쳐짐. 위치는 상위 몇 개 후보를 점수 가중합(§4.2)으로 고름.

### 3.7 선수 능력치가 개입하는 곳
전술은 "하고 싶은 것", 능력치는 "할 수 있는 것". **능력치 목록·스케일·뜻은 `docs/PLAYERS.md` §3이 기준 ✅** (54개, 내부 0~100 정수, 배열 순서 0~53 고정). 여기서는 전술 시뮬이 어느 층에서 읽는지만 정리한다(층: §4.1 팀 두뇌 / 선수 두뇌 / 몸 / 판정).

| 층 | 능력치 id | 전술 쪽에서 하는 일 |
|---|---|---|
| 선수 두뇌 — 트리거 | `anticipation`(인지 지연 0.1~0.6초·인지 실패), `teamwork`(동료 발동 트리거에 반응할 확률), `work_rate`(압박 점프·복귀·역압박 실제 수행), `discipline`(개인 지시·소리치기 준수 vs 즉흥) | §3.5 트리거가 "발동돼도 실제로 하느냐"를 정함 |
| 선수 두뇌 — 위치 | `off_ball`(공격 국면 목표 칸 오차·침투 타이밍), `def_positioning`(수비 국면 칸 오차·라인 맞추기), `marking`(맨마킹 이탈 확률), `press_technique`(압박 각도·커버 섀도), `concentration`(시간·체력에 따른 실수 증가 완화) | §4.2 영향 맵 점수에 노이즈·오차로 들어감 |
| 선수 두뇌 — 공 소유 | `vision`(패스 후보 반경·후보 수 3~8), `decisions`(행동 선택 softmax 온도), `creativity`(고위험 후보 폭), `bravery`(경합·블로킹·슬라이딩 시도), `sweeping`·`aerial_command`(GK 나올지) | BT 공 소유 판단(§4.6) |
| 팀 | `leading`(명령 중계로 전달 지연 감소, 라인 정렬 보정, 주변 침착·집중 보정) | §5.1 명령 전달 모델 |
| 몸 | `acceleration`, `top_speed`, `agility`, `jumping`, `dribbling`(소유 중 감속) | 조향 최대 가속·속도·회전, 공중볼 높이 |
| 판정 | 패스 `short_pass`·`long_pass`·`through_pass`·`crossing`, 터치·기술 `first_touch`·`technique`·`weak_foot`·`shielding`, 슈팅 `finishing`·`long_shot`·`heading`, 세트피스 `free_kick`·`corner`·`penalty`, 수비 `interception`·`standing_tackle`·`sliding_tackle`·`blocking`·`aggression`, 신체 `balance`·`strength`·`physique`, 정신 `composure`·`determination`, GK `reflexes`·`handling`·`one_on_one`·`gk_positioning`·`penalty_saving`·`distribution`·`long_kick` | 성공 확률·오차·xG 보정 |
| 경기 밖 | `stamina`(경기 중 체력 소모율), `recovery`(데드볼·경기 후 회복) | 후반 반응 지연 증가 → 하프타임 수정의 이유 |

- 전술 연결 포인트: 나쁜 `first_touch`, 낮은 `shielding`, `weak_foot` 쪽 터치는 상대 **압박 트리거**(§1.3·§3.5)를 일으키는 원인이 된다.
- **역할 숙련·포지션 숙련**(PLAYERS §3.10): `decisions`·`anticipation`·`off_ball`·`def_positioning`·`teamwork`에만 곱한다 → 낯선 역할이면 트리거 반응·위치 잡기가 흐려진다(속도는 그대로).
- 숨은 값(기복·큰 경기)은 판정 보정에, 화면 표시는 PLAYERS §10(세 층 펼치기·레이더 6축)을 따른다.

---

## 4. 시뮬레이션 구조

### 4.1 3층 구조
| 층 | 주기 | 내용 |
|---|---|---|
| **팀 두뇌** | 2~4Hz | 국면 판정, 공 위치 기준 팀 형태 계산(슬롯별 목표 위치), 압박 트리거 판정, 트리거 이벤트 수집·발동. v0.5: 라인 상태기계·마킹 책임표·1-2-3 배정·구역 수 맵, 1Hz 상대 모델(§8.3~8.5) |
| **선수 두뇌** | 4~10Hz (선수마다 틱 엇갈림) | 우선순위 해결 → 목표 위치·행동 선택. 공 가진 선수는 행동 평가(패스/드리블/슈팅) |
| **몸(이동)** | 매 물리 프레임(60Hz) | 키네마틱 조향: arrive + separation + 상대 회피 + 공 추적. 애니메이션 블렌딩 |
- 22명 × 10Hz = 초당 220회 결정. GDScript로도 충분한 규모(결정당 수백 μs 이내 목표). 무거우면 팀 두뇌 일부를 C++ GDExtension으로.
- 공은 별도 단순 물리(포물선 + 구름 감속 + 바운드). Jolt 강체는 쓰지 않음(결정성·비용).

### 4.2 위치 잡기 = 영향 맵 점수
- 경기장을 **거친 그리드**(예: 2m 칸 → 52×34 ≈ 1,800칸)로 두고 팀 두뇌 틱마다:
  - **피치 컨트롤 근사**: 각 칸에 우리/상대 중 누가 먼저 도착하나 (위치+속도 → 도달 시간, Spearman 개념 단순화)
  - **위험/가치 맵**: 골문 거리·각도 기반 고정 테이블 (미리 계산)
- 선수 목표 위치 = 역할 앵커 근처 반경 안 후보 칸 중 점수 최대:
  `점수 = 앵커 가까움×w1 + 우리 소유 공간×w2 + 패스각 열림×w3 + 위험도×w4 − 동료와 겹침×w5 − 오프사이드×w6`
  가중치 w는 역할·국면·지시·트리거가 바꾼다. **전술 = 가중치 조작**이 구현의 핵심.
  v0.5: 라인·마킹·커버 섀도·슬라이드·1-2-3(수비), 자유도·지원각·구조 칸·블라인드·끌기·뒷공간(공격) 항 추가 → §8.6. 모든 항은 그 선수가 **인지한** 위치로 계산(§8.2).
- 패스 선택도 같은 맵: 받는 지점의 우리 소유 확률 × 가치 − 실패 위험.

### 4.3 LOD
- 시뮬 LOD: 공에서 먼 선수는 선수 두뇌 틱을 낮춤(4Hz), 가까운 6~8명만 10Hz.
- 렌더 LOD: 카메라 거리별 메시·애니 업데이트 빈도(Godot 기본 LOD/visibility range).
- 빨리감기(SPEC: 주요 장면만 느리게): 시뮬은 같은 고정 dt로 여러 스텝 돌리고 렌더만 건너뜀. 렌더 안 하는 구간도 같은 시뮬이라 결과는 동일.
- 다른 경기(192팀)는 지금처럼 결과만(리그 세션의 포아송). 내 경기만 이 시뮬.

- **시청 기본 ✅ (v0.5)**: 전·후반 **4분 + 4분**(총 8분). 중요한 순간은 슬로우, 주요 장면은 리플레이, 경기 끝나면 하이라이트. 옵션(하이라이트만 / 풀경기)은 유지. 내부 시뮬은 **90분 전부(5,400초)** 돌고, 압축은 화면(시청)에서만 한다 ✅ (실측: 1단계 엔진 프레임당 약 0.023ms, 90분 약 7.5초).
- **시간 압축 ✅**: 선수 움직임은 실제 속도로 보이고, 덜 중요한 시간(공 돌리기 등)은 렌더 없이 시뮬만 돌려 건너뛴다. "중요도" 판정 = 공이 공격 1/3 진입, 슈팅 xG 기대치 상승, 세트피스, 전환 직후 → 이때만 렌더 재생.

### 4.4 결과와 연출 일치 — A안 + xG 보정 ✅
- **A안 (확정): 시뮬이 곧 결과.** 3D 시뮬을 고정 dt·시드 난수로 결정적으로 돌리고, 그 결과가 경기 결과. 연출은 카메라·슬로모·리플레이만. 장점: 전술이 정말로 결과를 바꾸고, 리플레이에서 "왜"가 보임. 단점: 밸런스(득점 수·현실성) 튜닝이 어려움 → 보정 노브 필요(아래).
- ~~B안: 결과 먼저, 연출이 맞춰감~~ (채택 안 함). 매 구간 확률로 이벤트(슈팅·골)를 뽑고 3D가 그 이벤트로 수렴하게 조향. 장점: 득점 분포 통제 쉬움. 단점: 전술 디테일이 화면과 따로 놀기 쉬움 → "변태적 전술"과 상충.
- **보정 ✅**: A안 + "현실성 보정": 슈팅 성공은 xG 모델(거리·각도·압박·발/머리)로 확률 판정, 패스·태클 성공도 확률 판정. 이 확률표가 밸런스 노브. 장기적으로 시뮬 1,000경기 자동 돌려 득점 분포(경기당 2.5~2.8골 근처) 맞추는 헤드리스 테스트.
- 하이라이트 모드: 같은 시뮬을 렌더 없이 빠르게 돌리고 xG 높은 장면 앞뒤만 렌더(시드 고정이라 재현 가능 — 장면 시작 시점 스냅샷 저장).

### 4.5 VAR·심판
- 심판 판정은 시뮬 이벤트(파울 접촉 강도, 오프사이드 위치)를 확률적으로 "놓치거나 잡음". VAR은 놓친 명백한 사건을 일정 확률로 되돌림 → 같은 스냅샷에서 리플레이 연출.

### 4.6 오픈소스 활용 (OPENSOURCE.md 연계)
- **LimboAI ✅ (처음부터, MIT, BT+HSM, C++)** — 역할 분담 제안:
  - HSM: 팀 두뇌의 국면 상태기계(빌드업↔진행↔마무리↔수비 블록↔압박↔전환, 세트피스 정지 국면), 선수 상위 상태(공 소유/지원/수비/세트피스/전환).
  - BT: 공 가진 선수 행동 선택(패스/드리블/슈팅/크로스/지키기), 오프볼 행동 실행(트리거 행동 = BT 서브트리: 오버랩, 언더랩, 침투, 커버…). 트리거 편집기에서 만든 규칙은 Blackboard 값 + 정해진 행동 서브트리 호출로 변환(유저가 BT를 직접 만지진 않음).
  - Blackboard: 영향 맵 조회 결과, 목표 위치, 현재 트리거, 소리치기 덮어쓰기.
  - 직접 구현: 위치 잡기 점수·영향 맵(수백 줄), 조향(Reynolds), 공 물리, xG. 무거워지면 이 부분만 GDExtension.
  - 성능 주의: BT 틱은 §4.1의 선수 두뇌 주기(4~10Hz)로만 돌리고 매 프레임 돌리지 않는다.
- 디버그: godot_debug_draw_3d로 영향 맵·트리거 화살표 시각화 — 개발에 필수.
- 카메라: Phantom Camera(중계 카메라·리플레이).

---

## 5. 개입 — 무엇이 어느 값을 바꾸나

### 5.1 벤치 소리치기 (실시간)
- 짧은 명령 목록(약 8~12개), 일정 시간(예: 경기 시간 5~10분 = 실시간 수십 초) 동안 우선순위 3층으로 얹힘:
| 명령(예) | 바뀌는 값 |
|---|---|
| "올라가!" / "내려와!" | 블록 높이·라인 높이 ±1단계 |
| "압박해!" / "진정해!" | 압박 강도, 트리거 민감도 |
| "넓게!" / "좁혀!" | 진행·마무리 폭 |
| "빨리!" / "돌려!" | 템포, 패스 위험 감수 |
| "OO 잡아!" | 특정 상대 맨마킹 임시 지시 |
| "OO 측면 공략!" | 진행 국면 공격 레인 가중치 |
| 개인 호출 "OO!" + 명령 | 한 슬롯의 개인 지시 임시 덮어쓰기 |
- **슬로우 ✅**: 소리치기 버튼을 누르면 경기가 **살짝 느려진다**(제안: 0.3배속, 선택 창 닫으면 0.3초에 걸쳐 복귀). 정지는 아님. 선택 입력은 **휠+숫자키 둘 다 ✅** (휠을 띄우고 숫자키로도 고름).
- **전달 모델 ✅ (약하게)**: 가까운 선수부터(벤치 쪽 터치라인) 전달, 먼 선수·관중 소음·낮은 카리스마면 약간 지연되거나 드물게 무시. 받은 선수 머리 위에 **'전달됨' 표시**(무시면 표시 없음 → 유저가 알 수 있음).
- **테크니컬 에어리어**: "흥분도" 게이지. 연속 소리치기, 판정 항의, 에어리어 밖으로 나가기가 쌓음. 임계값 넘으면 주의 → 경고 → 퇴장. 감독 성격(예민↔강성)이 게이지 상승 속도에, 스트레스가 기준선에 영향(SPEC 4.3 연결).
- **퇴장 후 ✅**: 관중석으로 이동, 소리치기 불가. 대신 **코치에게 문자로 지시**(같은 명령 목록, 수석코치를 거쳐 전달 → 지연 더 큼). 문자 지시는 **걸릴 위험**이 있다: 보낼 때마다 적발 확률(제안: 기본 낮음, 횟수·중계 카메라 노출에 따라 증가) → 적발 시 추가 징계(벤치 금지 경기 수 증가·벌금, 언론 기사·평판 이벤트). 하프타임엔 라커룸 출입 불가 → 하프타임 수정도 문자로(항목 수 제한) — 제안.

### 5.2 하프타임 (상세 수정)
- 정지 화면에서 §3 전부 수정 가능: 포메이션·역할·개인 지시·트리거 켜기/끄기·세트피스·교체.
- 팀 토크(카리스마·공감 사용)로 사기·집중 보정. (스트레스가 토크 선택지에 영향 줄지 — SPEC 4.3 열린 항목)
- 쿨링브레이크·부상 정지 시간에 "짧은 수정"(국면 설정 몇 개만) 허용할지는 질문.

### 5.3 분석력 — 상대 정보량
전술 실력은 유저 몫, 분석력은 **보이는 정보의 양과 정확도**:
| 분석력 | 경기 전 리포트 | 경기 중 |
|---|---|---|
| 낮음 | 상대 포메이션, 최근 결과, 주요 선수 이름 | 점유율·슈팅 수 |
| 중간 | + 블록 높이·압박 성향, 위험 선수 강점 | + 상대 공격 방향 히트맵, 압박 시작 높이 |
| 높음 | + 빌드업 형태(3-2 등), 주로 쓰는 트리거 2~3개, 세트피스 루틴 | + 실시간 "상대 전술 변화 감지" 알림, 상대 약점 존 표시 |
| 매우 높음 | + 상대 감독 성향(교체 타이밍, 리드 시 잠그기) | + 상대 트리거 발동을 리플레이 라벨로 보여줌 |
- v0.5 ✅: 분석력이 높으면 사실 위에 **가벼운 조언(코치 한마디)**이 조금 더 뜬다. 강한 처방은 없음(§8.5).
- 정보는 숨기기만 하고 **틀리게 주지 않는다 ✅**(낮은 분석력 = 정보 적음, 거짓말 아님).
- 분석력 성장(SPEC: 행동 많이 할수록) = 분석 리포트 열람·비디오 분석 행동 횟수.

### 5.4 상대 AI 감독 ✅ (성격·철학별 대응)
- AI 감독마다 **성격 5축**(SPEC 4.3과 같은 축: 예민↔강성, 엄격↔온화, 원칙↔유연, 내향↔외향, 겸손↔자신만만) + **전술 철학**(점유/직선/역습/압박/잠그기 등 Tactic 프리셋 묶음)을 갖는다.
- 경기 중 대응 규칙 = (상황 × 성격 × 철학) → 전술 변경. 상황: 스코어, 남은 시간, 수적 우위/열세, 우리 점유·xG 흐름, 특정 존 반복 실점.
  - 예: 원칙형 + 점유 철학은 지고 있어도 형태 유지, 교체만 공격적으로. 유연형은 포메이션까지 바꿈. 강성은 압박 강도 올리기, 예민은 이른 교체. 자신만만은 리드 중에도 안 잠금, 겸손은 1골 리드에 5백 전환.
  - 대응도 같은 Tactic 데이터 변경(블록 높이·역할 교체·트리거 켜기)이라 유저 전술과 같은 시뮬 경로.
- 상대도 소리치기(같은 명령 목록)·하프타임 수정을 한다.
- **분석력 연결 ✅**: 분석력이 높으면 상대 변화를 알림("상대가 5백으로 바꿨다", "상대 왼쪽 윙어가 안으로 좁히는 지시 받음"). 낮으면 알림 없음 → 유저가 화면으로 눈치채야 함.

### 5.5 세트피스 ✅ (여러 패턴 + 직접 짜기)
- 종류: 코너(공/수), 직접·간접 프리킥(거리·각도 구역별), 스로인(공격 1/3), 킥오프, 골킥(빌드업 형태), 페널티 키커 순서.
- **기본 패턴 제공**(제안): 공격 코너 — 니어포스트 플릭, 파포스트, 숏코너, 컷백 박스 앞, 스크린(블록) 후 침투, 인스윙/아웃스윙. 수비 코너 — 맨마킹, 존, 혼합(맨+니어 2~3 존), 숏코너 담당, 역습 대비 잔류 인원.
- **직접 짜기**: 정지 장면에서 선수 시작 위치·달릴 경로(화살표)·킥 목표 지점·타이밍(킥 전/킥 순간)을 지정. 트리거 편집기와 같은 UI 문법. 여러 개 저장하고 경기 중 순환/지정.
- 수행 품질은 능력치(세트피스 킥, 헤더, 점프, 위치 선정)와 시뮬 판정으로.

---


## 6. 구현 순서 (축소 없음 — 전부 만든다, 순서만)

결정: 역할 전부·트리거 편집기·세부 능력치·LimboAI를 **처음부터** 넣는다. "MVP로 줄이기"가 아니라 **쌓는 순서**만 제안한다. 각 단계 끝에 헤드리스 테스트가 통과해야 다음으로.

1. **경기 뼈대**: 공 물리, 조향(arrive·separation·pursuit), 오프사이드·라인아웃·골, 고정 dt·시드 결정성 테스트.
2. **LimboAI 연결**: 팀 국면 HSM, 선수 상위 상태 HSM, 공 소유 BT(패스/드리블/슈팅). 영향 맵·위치 점수.
3. **데이터 모델 전체**: Tactic JSON, 포메이션 프리셋 + 자유 배치, 역할 전체(§3.3 표), 개인 지시, 능력치 54개(PLAYERS §3) 연결·RoleDef weights 로드 검사.
4. **트리거 엔진 + 기본 트리거 세트**: 이벤트 수집, 우선순위 해결, 체인 깊이 제한, 형태 보존 보정.
5. **xG·판정 보정 + 밸런스**: 헤드리스 1,000경기 득점 분포 테스트, 역할별 튀는 값 잡기.
6. **개입**: 소리치기(슬로우·전달·흥분도·경고·퇴장·관중석 문자), 하프타임 수정, 교체.
7. **UI(UX 원칙)**: 전술 화면(프리셋 → 펼치기), 공격 형태 미리보기, 트리거 편집기(문장형), 세트피스 편집기, 능력치 육각형+펼치기.
8. **상대 AI 감독**: 성격·철학 대응 규칙, 분석력 알림.
9. **연출**: 중계 카메라(Phantom Camera), 시간 압축(중요도 판정), 하이라이트·리플레이 "왜" 라벨, VAR.
10. **디버그 오버레이는 1단계부터** (영향 맵·트리거 화살표 — godot_debug_draw_3d).

v0.5: 반응 층을 끼우는 위치는 §8.10(수비 자동 반응을 공격보다 먼저).

위험: 역할 45개 × 트리거 조합은 밸런스가 깨지기 쉽다 → 5단계 자동 테스트를 역할 추가 때마다 돌리는 걸 규칙으로.

## 7. 결정 현황

| # | 항목 | 결정 |
|---|---|---|
| 1 | 역할 수 | ✅ 처음부터 전부 (§3.3 약 45개, 목록은 제안) |
| 2 | 트리거 공개 | ✅ 편집기 처음부터 (§3.5) |
| 3 | 결과와 연출 | ✅ 시뮬이 곧 결과 + xG 보정 (§4.4) |
| 4 | 공격 형태 | ✅ 역할 조합으로 자동 생성 + 미리보기 |
| 5 | 소리치기 | ✅ 누르면 살짝 슬로우 / 입력은 휠+숫자키 둘 다 ✅ |
| 6 | 명령 전달 | ✅ 약하게 지연·무시, '전달됨' 표시 |
| 7 | 퇴장 후 | ✅ 관중석에서 코치에게 문자 지시, 걸리면 징계 |
| 8 | 분석력 | ✅ 정보 적을 뿐 틀린 정보 없음 |
| 9 | 선수 능력치 | ✅ PLAYERS.md 54개로 통일, RoleDef `weights` 형식도 PLAYERS §4.1 (§3.3·§3.7) |
| 10 | 시간 압축 | ✅ 움직임 실제 속도, 덜 중요한 시간 건너뜀 |
| 11 | 포메이션 | ✅ 4백·3백·5백 프리셋 전부 + 슬롯 자유 배치 |
| 12 | 세트피스 | ✅ 여러 패턴 + 직접 짜기 (§5.5) |
| 13 | 상대 AI 감독 | ✅ 성격·철학별 대응, 분석력 높으면 알림 (§5.4) |
| 14 | 역할 이름 | ✅ 실제 용어 + 한 줄 설명 |
| 15 | LimboAI | ✅ 처음부터 (§4.6) |
| 16 | 수비 조직 반응 공개 | ✅ 기본 자동+슬라이더, 깊이 들어가면 원칙까지 전부 편집 (§8.9) |
| 17 | 인지 모델(시야·스캔) | ✅ 넣음 (§8.2) |
| 18 | 경기 중 분석 | ✅ 사실 기본 + 분석력 높으면 가벼운 조언 (§8.5) |
| 19 | 선수 자율 구조 조정 | ✅ 자율성 슬라이더, 기본값 = 철학 |
| 20 | 리플레이 '왜' 라벨 | ✅ 우리 항상, 상대는 분석력 |
| 21 | 의도 화살표 | ✅ 슬로우·토글 때만 |
| 22 | 오프사이드 트랩 | ✅ 켜기·끄기, 리더 자동 + 직접 지정 |
| 23 | 대인 추적 한계선 | ✅ 역할별 기본 + 팀 슬라이더 일괄 가감 |
| 24 | 상성 목표 | ✅ 목표 사이클에 맞춤(행동 원인 수정) |
| 25 | 전술 vs 선수 질 | ✅ 상성 전술이 보통 OVR 5~6 차를 메움(감독이 정말 잘했을 때만 7~10), 세부 조정으로 반격이 계속되는 유연한 상성 |
| 26 | 경기 시청 | ✅ 기본 4+4분 시청, 내부 시뮬은 90분 전부 |

### 남은 미정
- **소리치기 선택 입력 방식**: (a) 라디얼 휠(마우스·패드 친화, 한눈에 보임) (b) 숫자키(빠름, 키보드 전용) (c) 휠을 띄우고 숫자키로도 고를 수 있게 / ✅ **(c) 둘 다**로 확정.

### 설계 제안 중 확인받으면 좋은 값 (사소, 기본값으로 진행 가능)
- 슬로우 배속 0.3배, 퇴장 후 하프타임 수정도 문자로(항목 수 제한), 문자 적발 확률 공식, 역할 45개 목록·역할별 weights 값, 프리셋 포메이션 15개 목록.

---

## 8. 반응 움직임 · 전술 대 전술 (v0.5 — 핵심 결정 ✅, 수치는 제안)

> 사용자 요구 ✅: 유저가 선수를 조종하는 게임이 아니라 **전술 대 전술로 맞붙는 게임**이다. 선수는 동료와 **특히 상대의 움직임에 반응**해서 움직여야 한다. 리서치는 §1.12.
> UX: 기본은 **알아서 잘 반응**(아무것도 안 만져도 축구 원칙대로 움직임). 깊게 만지고 싶으면 펼친다(§8.9).

### 8.1 큰 그림 — 세 갈래로 나눈다
| 갈래 | 무엇 | 어디에 얹나 | 유저가 만지는 방법 |
|---|---|---|---|
| **인지** | 선수가 상대·동료를 "보고 아는 것" (시야·스캔·지연) | 선수 두뇌 입력 | 못 만짐 (능력치가 정함) |
| **자동 반응** | 누구나 하는 축구 원칙: 라인 컨트롤, 인계, 1-2-3 수비, 블록 슬라이드, 커버 섀도, 빈자리 채우기, 지원각 | 영향 맵 점수항(§4.2) + 조직 의무(§3.6) | 기본: 팀 설정 슬라이더 + 슬롯별 덮어쓰기. **깊이 들어가면 원칙 규칙 자체를 트리거 편집기에서 전부 뜯어고칠 수 있음 ✅** (§8.9) |
| **반응 트리거** | 팀 고유 패턴: "상대 X가 Y하면 우리 Z" (상대를 이용하는 수) | 트리거 엔진(§3.5) | 트리거 편집기 — 상대 이벤트 조건 추가 |
- 원칙: **원칙은 자동, 노림수는 트리거.** 기본 화면에선 원칙이 알아서 돈다. 단 원칙도 내부적으로는 트리거와 같은 형식의 **원칙 규칙**(잠긴 기본 세트)이라, 원하는 유저는 편집기 깊은 층에서 풀어서 고칠 수 있다 ✅(§8.9).
- 모든 반응은 **진짜 위치가 아니라 그 선수가 인지한 위치**로 계산한다(§8.2). 그래야 블라인드사이드·인계 누수·늦은 반응이 화면에 실감 나게 나온다.
- 팀 두뇌(코칭 공유 이해: 형태·책임표·구역 수)는 진짜 위치를 쓰되 **2~4Hz로만 갱신** → 그 사이 지연이 자연스러운 조직 반응 속도가 된다.

### 8.2 인지 모델 (블라인드사이드의 바탕)
- **인지 모델 넣음 ✅.** 선수마다 **몸 방향**(조향이 이미 갖고 있음)과 **시야 원뿔**(제안: 중심 ±60°는 바로 인지, ±100°까지는 흐릿하게 = 위치 오차 큼, 그 밖은 안 보임).
- 시야 밖 상대는 **스캔**할 때만 갱신. 스캔 주기 = `anticipation`·`concentration`으로 0.6~2.0초, 공이 멀거나 위험이 낮으면 더 드물게. 스캔 사이엔 **마지막 본 위치 + 속도로 추정**.
- 인지 목록은 반경 25m 안 상대·동료만(대략 8~12명). 먼 선수는 팀 두뇌 값 사용.
- **수비수 자세**: 공과 마크 대상을 같이 보려고 몸을 반쯤 연다(조향의 "바라보기" 목표 = 공과 대상의 중간 각). 대상이 등 뒤로 돌면 둘 중 하나를 고름 → 공을 보면 대상을 놓치고(블라인드사이드 성공), 대상을 보면 공 쪽 반응이 늦다. 고르는 기준: 역할 마킹 엄격도 × `marking`·`decisions`.
- 공격수 쪽: 상대 수비수의 시야 원뿔은 팀 두뇌가 2~4Hz로 공개(공격수가 "저 수비수가 공을 보고 있다"를 읽는 것 = `off_ball`·`anticipation`이 높을수록 정확).

### 8.3 수비 조직의 자동 반응
**A. 라인 컨트롤** — 수비 라인 하나를 **라인 리더**(기본 자동: CB 중 `leading` 최고, **직접 지정 가능 ✅**)가 이끈다. 오프사이드 트랩은 **팀 설정 켜기/끄기 ✅**. 라인 상태기계(팀 두뇌 HSM의 하위):
| 상태 | 들어가는 조건 (리서치 §1.12) |
|---|---|
| 유지 | 기본 |
| 드롭 | 공 소유자에 **압박 없음**(가장 가까운 우리 선수 > 4m 또는 정면 아님) + 전방 시야 열림 + 우리 뒤에 주자 |
| 스텝업 | 상대 **백패스·횡패스**, 나쁜 첫 터치, 공 소유자에 강한 압박(전진 패스 불가), 공이 우리 반대 방향으로 움직임 |
| 트랩 | (팀 설정 켬일 때) 압박 있음 + 상대 공 소유자가 **킥 동작 시작(고개 숙임)** + 침투자가 라인 근처 → 짧게 한 발 전진 |
| 깊이 보호 | 우리 라인 뒤 공간 > GK 커버 범위(스위퍼키퍼면 넓음) → 강제 드롭 |
- 라인 높이 목표 = 팀 설정(블록 높이) × 상태 보정. 리더가 신호를 내면 나머지 수비수는 **반응 지연**(`anticipation` + 리더 `leading` 보정, 0.1~0.5초) 뒤에 따름.
- **평탄도 오차**: 각 수비수의 라인 z 오차 = `def_positioning`·`concentration`·체력. 한 명이 처지면 상대를 온사이드로 살려 줌 → 이벤트 `line_broken`(상대가 노릴 수 있음, 리플레이 라벨 "4번이 처져서 온사이드").

**B. 마킹 책임표와 인계** — 팀 두뇌가 수비 국면마다 **책임표**를 유지: 수비수 → (구역 | 담당 상대 | 둘 다).
- 수비 방식 축(철학 4축: 존↔대인)이 기본값: 존 쪽이면 구역 담당, 대인 쪽이면 상대 담당, 중간이면 "구역 안에선 대인, 경계 넘으면 인계".
- **인계 절차**: 담당 주자가 내 구역 경계(또는 대인 추적 한계선)를 넘으려 함 → 다음 구역 수비수에게 `넘김` → 받는 쪽이 **인지하고 여유 있으면** `받음` → 원래 수비수는 구역 복귀. 받는 쪽 인지 지연 = `anticipation`·`teamwork`, 리더 `leading`이 줄임.
- 받는 쪽이 이미 다른 주자를 맡고 있으면(2대1): 위험이 큰 쪽을 맡고, 원래 수비수는 **추적 계속** 또는 **지연**(§D 판단식).
- 실패 = **인계 누수**: 넘겼는데 아무도 안 받음 → 이벤트 `handover_gap`(상대 공격 트리거 재료, 리플레이 라벨).
- **대인 추적 한계선 ✅**: 역할별 기본(예: 스토퍼는 하프라인까지, 풀백은 측면 끝까지, 앵커는 중앙 1/3) + **팀 슬라이더로 일괄 가감** + 슬롯 덮어쓰기.

**C. 압박·커버·밸런스 + 블록 슬라이드** — 팀 두뇌가 틱마다 공 기준으로 배정:
- **1번**(공에 가장 빨리 닿는 선수): 압박 또는 지연(바깥으로 몰기). 압박 접근은 **커버 섀도 곡선**: 위험 수신자(공 소유자 다음 패스 가치가 가장 큰 상대)와 공 사이 패스길을 등 뒤로 지우는 각도로 휘어 접근. 품질 = `press_technique`, 속도 비용 있음(곡선이 느림).
- **2번**: 1번 뒤 대각 5~8m 커버(1번이 뚫리면 다음 1번).
- **3번 이상**: 밸런스 — 공 반대편은 "사이드 체인지 때 1번이 될 수 있을 거리"까지 좁힘.
- **동료가 튀어나가면**(`stepped_out`, 우리 쪽): 인접 수비수가 **한 칸 슬라이드**해 구멍을 메우고, 그 옆이 또 한 칸… (체인 최대 2칸). 자동, 트리거 불필요.
- **블록 슬라이드**: 블록 중심 x = 공 x × 슬라이드 계수(컴팩트 설정), 라인 간격(수비-미드) 목표 10~15m, 미드-공격 목표 10~15m. 반대편 윙어가 얼마나 좁힐지는 역할(수비형 윙어는 많이, 인사이드 포워드는 적게).

**D. 위험 주자 추적 vs 자리 지키기** — 수비수가 담당 밖 주자(또는 인계 못 받은 주자)를 만나면:
```
추적 가치 = 주자 도착 지점 위험도(가치 맵) × 주자가 자유일 확률
자리 가치 = 내가 떠나면 비는 구역 위험도 × (그 구역 커버 가능한 동료 없음 ? 1 : 0.4)
판단: 추적 가치 × (1 + 마킹 엄격도) > 자리 가치 × (1 + 레스트/최후방 보너스) → 추적
```
- 판단 노이즈 = `decisions`, 인지 = `anticipation`. 최후방·레스트 디펜스 최소 인원(§3.6)이면 자리 우선.

**E. 수적 열세 감지와 대응** — 팀 두뇌가 **구역 수 맵**(§8.5)에서 공 쪽 구역이 n vs n+1 이상 열세면, 팀 설정 "열세 대응" 순서대로:
1. 반대편 좁히기(밸런스 선수 공 쪽으로) 2. 가장 가까운 미드 한 명 내려와 균형 3. 1번은 지연(태클 금지에 가까움) 4. 라인 드롭(뒷공간 보호)
- 철학 압박 높이 축이 높으면 1→2 위주(전진 유지), 낮으면 4→2 위주(내려앉기). 상대 오버로드 투 아이솔레이트(§1.12)에 대해 "반대편 1v1이 얼마나 위험한가"(반대편 상대 윙어 1v1 능력)를 같이 본다.

**F. 압박 함정** — 압박 국면 설정에 "유도 방향"(측면으로/중앙으로)과 "함정 구역". 커버 섀도로 한 길을 일부러 열어 두고, 공이 함정 구역에 들어가면 압박 트리거 발동(기존 §1.3 트리거와 합침).

### 8.4 공격 조직의 자동 반응
**A. 자유인 찾기** — 팀 두뇌가 우리 선수마다 **자유도** = 가장 가까운 상대 도달 시간(피치 컨트롤 그대로) + 공에서 패스길 열림. 빌드업에서 자유인이 없으면 **구조 보정**(자율성 범위 안, §8.6):
- 상대 압박 인원 ≥ 우리 빌드업 바닥 인원 → `can_drop` 태그(내려앉는 6번·레지스타·하프백 등)가 CB 사이/옆으로 내려와 +1, GK 빌드업 역할이면 GK 참여.
- 상대가 **대인** 성향(§8.5 추정) → 마커를 **끌고 나가기**: 마커가 따라오는 선수는 자기 목표 칸 점수에 "끌고 갈 공간" 보너스 → 그 사람이 비운 칸에 동료 진입(아래 C).
- 상대가 **존** 성향 → 수비수 **사이**(구역 경계)와 줄 사이에 서기 점수 보너스, 폭·깊이로 라인을 묶는 **핀닝** 유지.

**B. 마커 끌기** — 팀 두뇌가 상대 각 선수의 **따라옴 비율**(최근 3초 이동 벡터가 특정 우리 선수 이동과 얼마나 같은가)을 계산. 비율이 높으면 이벤트 `marker_follows(우리 선수, 상대)`. 끌려 나간 수비수 자리 = `vacated_opp_zone` 이벤트 → 침투·진입 트리거 재료(폴스9 패턴 일반화).

**C. 빈자리 채우기(로테이션)** — 공격 형태(역할 조합으로 생긴 3-2-5 등)를 **구조 칸 목록**(5레인 × 줄)으로 저장. 필수 칸이 0.5초 이상 비면 → 가장 가까운 자격자(태그·거리·레스트 디펜스 제약 만족)가 채운다. **역할은 바뀌지 않고 "칸 책임"만 바뀐다** → 원래 선수가 돌아오면 다시 교환하거나 그대로(설정: 공격 구조 축 — 포지셔널이면 칸 고정·교환 빠름, 관계주의면 칸보다 공 근처 관계 우선).

**D. 지원각(삼각형·다이아몬드)** — 공 소유자 주변에 **다른 줄·다른 레인의 패스 선택지 최소 2개**를 유지하는 점수항. 같은 줄·같은 레인 겹침은 기존 감점(w5). 관계주의 축이 높으면 지원각 항 가중치↑·칸 고정 항↓(공 쪽 몰림 허용).

**E. 서드맨** — 이벤트 `teammate_pressed_receiving`(동료가 등지고 받는데 압박자가 끌려옴): 근처 선수 중 "그 동료가 원터치로 내줄 수 있고 + 압박자 등 뒤" 칸이 점수 최대인 선수가 서드맨 위치로. 기존 행동 `서드맨 위치`를 자동 반응으로도 쓴다(트리거로 강화 가능).

**F. 라인 높이에 따른 공략** — 상대 라인 높이 추정(§8.5)과 GK 스위퍼 범위로:
- 높은 라인 + 우리 공 소유자 압박 없음 + 소유자가 전방을 봄 → 침투 가치↑ (주자는 **소유자가 고개를 드는 순간** 출발, 오프사이드 회피 = `off_ball`).
- 낮은 블록 → 침투 가치↓, 박스 앞·컷백 칸·중거리 칸·반대편 고립 가치↑.

**G. 블라인드사이드** — 공격수 점수항: "가장 가까운 수비수의 시야 원뿔 밖 + 공 반대편 어깨 뒤" 보너스. 수비수가 공을 보며 등을 돌리는 순간(`defender_ball_watching`) 침투 시작 확률↑.

### 8.5 팀 두뇌의 상대 읽기 (전술 대 전술의 핵심)
팀 두뇌는 2~4Hz 틱과 별도로 **상대 모델**을 천천히(1Hz, 최근 30~60초 창) 갱신한다.
| 추정값 | 방법 | 신뢰도 |
|---|---|---|
| 상대 형태(국면별) | 상대 필드 10명의 창 평균 위치를 포메이션 템플릿 15개의 슬롯에 1:1 배정(헝가리안, 10×10) → 비용 최소 템플릿 (리서치: 역할 배정 방식) | 배정 비용이 작을수록↑ |
| 블록 높이·라인 높이 | 상대 최후방 라인 평균 z, 수비 시 무게중심 | 표본 수 |
| 컴팩트 | 수비 시 가로·세로 폭 | 〃 |
| 압박 방식 | 압박 시작 높이, 압박 트리거 발동 빈도, **따라옴 비율 평균 = 대인/존 정도** | 〃 |
| 매치업 | 따라옴 비율로 "누가 누구를 맡는가" 표 + 1v1 비교(속도·공중·드리블 vs 수비) | 〃 |
| 형태 변화 | 최근 10초 배정 비용이 창 평균보다 크게 튀면 "변화 의심" → 창을 짧게 리셋해 빨리 재추정 (리서치: 변화점 감지) | — |
- **구역 수 맵**: 5레인 × 4줄 = 20구역, 구역마다 우리/상대 "도달 가중 인원"(도달 시간 짧을수록 1에 가까움). 우위/열세 이벤트 `zone_overload` / `zone_underload`.
- **약한 매치업 맵**: 매치업 표에서 1v1 우위가 큰 쌍(예: 우리 빠른 윙어 vs 느린 풀백).

**선수들이 알아서 조정하는 범위 vs 감독 지시가 필요한 범위**
| 알아서 (자동, 자율성 범위 안) | 감독 지시 필요 |
|---|---|
| §8.3·§8.4의 모든 자동 반응 | 포메이션·역할·블록 높이 설정 변경 |
| 빌드업 바닥 +1(`can_drop` 태그가 있을 때만) | 압박 방식(존↔대인) 변경 |
| 약한 매치업 쪽으로 **패스 선호 소폭↑**(상한 있음) | 특정 상대 맨마킹 지시 |
| 상대 대인이면 끌기·진입 가치↑, 존이면 경계·핀닝 가치↑ | 공격 방향(어느 측면) 고정 |
| 열세 대응(§8.3-E) 순서 실행 | 트리거 켜기·끄기, 세트피스 |
- **자율성 ✅** = 팀 설정 슬라이더 1개(기본값은 철학: 관계주의↑ 자율↑). 낮으면 지시대로만(자동 구조 보정 끔), 높으면 위 왼쪽 열을 적극적으로. 선수별로는 `discipline`이 높을수록 자율보다 지시를 우선(PLAYERS §3.6).
- 경기 중 **유저가 보는 것은 사실만**(분석력에 따라 양): "상대가 4-4-2 → 5-3-2로 바뀐 듯", "상대 6번이 우리 10번을 따라다님", "왼쪽 구역 2대3 열세가 잦음". 기본은 사실만 ✅. **감독 분석력이 높으면 가벼운 조언(코치 한마디)이 조금 더 뜬다 ✅** — 예: "왼쪽이 계속 2대3인데요", "상대 6번이 10번만 따라다녀서 가운데가 비어요". 강한 처방("5백으로 바꾸세요")은 하지 않는다 → 전술 실력은 유저 몫(SPEC 4.6).
  - 분석력별(제안): 낮음 = 조언 없음 / 중간 = 경기당 1~2회, 사실에 가까운 한마디 / 높음 = 하프타임 포함 3~5회, 원인까지 짚음("…때문에 비어요") / 매우 높음 = + 상대 변화 직후 즉시 한마디. 조언은 사실 관측(§8.5 상대 모델·구역 수 맵)에서만 만들고 틀린 말은 안 함(§5.3 원칙). 능력치 차이가 체감되게 횟수·구체성을 단계별로 확실히 다르게.

**상대 AI 감독 변화에 대한 반응** (§5.4와 연결)
- 상대가 전술을 바꾸면 → 상대 모델의 "변화 의심" → 수 초 안에 재추정 → **자동 반응은 즉시 새 상황에 맞게** 돌아감(같은 규칙이 새 입력을 보므로). 구조적 대응(포메이션 등)은 유저 몫. 분석력이 높으면 알림이 더 빨리·자세히(§5.3).
- AI 감독도 **같은 상대 모델**로 우리를 읽고 자기 성격·철학 규칙으로 반응한다(대칭). 단, AI 감독이 보는 정보량 = 그 감독의 분석력 → 분석력 낮은 감독은 우리 변화에 늦게 반응.

### 8.6 기존 구조에 얹는 법 (구체)
**이벤트 확장 (§3.5 표에 추가)**
| 분류 | 새 이벤트 |
|---|---|
| 상대 수비 | `marker_follows`(나/동료를 따라옴), `vacated_opp_zone`(끌려 나간 자리), `line_step_up`, `line_drop`, `line_broken`(한 명 처짐/튀어나옴), `handover_gap`(인계 누수), `defender_ball_watching`(공 보느라 등 돌림), `defender_turned_back`(측면으로 끌려가 골문 등짐), `press_jump`(상대 압박 시작), `press_bypassed`(우리 패스가 압박선 통과) |
| 상대 공격 | `opp_runner_crosses_zone`(주자가 구역 경계 넘음), `opp_drop`(상대 공격수 내려옴), `opp_tuck_in`(상대 윙어 안으로), `opp_overload_side`(한쪽 과밀), `carrier_head_down` / `carrier_head_up`(공 소유자 고개), `opp_backward_pass`, `opp_free_man`(상대 자유인 생김) |
| 구조·관계 | `vacated_slot`(우리 구조 칸 빔), `teammate_pressed_receiving`(서드맨 신호), `support_lost`(지원각 0~1개), `zone_overload` / `zone_underload` |
| 상대 모델 | `opp_shape_change`, `opp_block_change`, `opp_press_style_change` (신뢰도 넘을 때만) |

**행동 확장 (§3.5 표에 추가)**
| 분류 | 새 행동 |
|---|---|
| 라인 | `step_up`, `drop`, `hold_line`, `trap` (라인 리더만 발신, 나머지는 따름) |
| 마킹 | `hand_over`, `take_over`, `track_runner`, `stay_zone`, `tight_mark`(일시 밀착) |
| 수비 이동 | `slide_cover`(튀어나간 동료 자리로 한 칸), `balance_weak_side`, `curved_press`(커버 섀도 곡선), `jockey`(지연), `drop_to_help`(미드가 내려와 균형) |
| 공격 이동 | `drag_marker`(끌고 나가기), `occupy_vacated`(빈 칸 진입), `split_defenders`(수비수 사이), `pin_line`(라인 묶기), `blind_run`, `third_man_receive`, `isolate_wide`(반대편 폭 최대 유지), `drop_into_line`(빌드업 하강) |

**영향 맵 점수항 확장 (§4.2 식에 추가)** — 위치 점수에 더해지는 항. 가중치는 역할·국면·설정·트리거가 바꾼다(전술 = 가중치 조작 그대로).
| 항 | 수비/공격 | 계산 |
|---|---|---|
| 라인 | 수비 | −│내 z − 라인 목표 z│ (라인 상태기계 결과) |
| 마킹 | 수비 | −담당 상대(인지 위치)와 거리 × 마킹 엄격도 |
| 커버 섀도 | 수비 | +위험 수신자 패스길 차단량 |
| 슬라이드·간격 | 수비 | −블록 중심·라인 간격 목표와 차이 |
| 1-2-3 배정 | 수비 | 배정된 역할 목표(압박점/커버점/밸런스점)와 거리 |
| 자유도 | 공격 | +가장 가까운 상대 도달 시간 (피치 컨트롤 재사용) |
| 지원각 | 공격 | +공 소유자 기준 다른 줄·레인 선택지 기여 |
| 구조 칸 | 공격 | +내가 책임진 칸 근처 / 빈 필수 칸 |
| 블라인드 | 공격 | +가장 가까운 수비수 시야 밖 |
| 끌기 | 공격 | +마커가 따라올 때, 동료에게 공간을 만들어 주는 방향 |
| 뒷공간 | 공격 | +상대 라인 뒤 칸 가치 × (라인 높이·압박 없음 조건) |

**우선순위 (§3.6 수정 제안)**
1. 규칙·안전 → 2. 즉시 상황 → **3. 조직 의무(신설)**: 라인 리더 신호 따르기, `넘김`을 받은 `받음` 의무, 레스트 디펜스 최소 인원, 1-2-3 배정 중 1번(압박/지연) → 4. 벤치 소리치기 → 5. 트리거 → 6. 개인·상대별 지시 → 7. 역할 기본 → 8. 팀 설정·철학
- 소리치기 "올라가!"는 라인 목표값 자체를 바꾸므로 조직 의무와 충돌하지 않는다(의무가 새 값을 따름).
- **형태 보존 보정**에 "구조 칸 채우기"(§8.4-C)와 "한 칸 슬라이드 체인"(§8.3-C)을 포함.

**능력치 연결 (§3.7 보강)**
| 반응 | 능력치 |
|---|---|
| 스캔 주기·시야 밖 갱신 | `anticipation`, `concentration` |
| 라인 따라가기 지연·평탄도 | `def_positioning`, `concentration`, 리더 `leading` |
| 인계 받기 지연·누수 확률 | `teamwork`, `anticipation`, 리더 `leading` |
| 추적 vs 자리 판단 노이즈 | `decisions`, `anticipation` |
| 대인 밀착 유지 | `marking`, `acceleration`, `agility` |
| 커버 섀도 곡선 품질 | `press_technique`, `work_rate` |
| 끌기·빈 칸 진입 타이밍 | `off_ball`, `teamwork` |
| 블라인드사이드 읽기·침투 출발 | `off_ball`, `anticipation` |
| 자유인 보고 패스 | `vision`, `decisions` |
| 자율 vs 지시 | `discipline` (높으면 지시 우선) |
- 역할·포지션 숙련(PLAYERS §3.10)은 기존대로 `decisions`·`anticipation`·`off_ball`·`def_positioning`·`teamwork`에 곱함 → 낯선 역할이면 반응이 눈에 띄게 둔해짐.

### 8.7 상대 반응 기본 트리거 세트 (기본 켜짐, 끌 수 있음)
"자동"은 §8.3·§8.4 원칙이라 트리거 목록에 안 보이고 설정 슬라이더로만 조절. 아래는 **노림수**라 트리거로 제공.
| # | 공/수 | 조건 (상대 X가 Y하면) | 행동 (우리 Z) | cancel_if |
|---|---|---|---|---|
| R1 | 공 | 상대 CB가 우리 9번을 따라 나옴(`marker_follows` + `vacated_opp_zone`) | 10번·인사이드 포워드가 빈 자리로 `blind_run` | 상대 DM이 그 자리 커버 |
| R2 | 공 | 상대 풀백이 우리 윙어를 따라 안으로 | 같은 쪽 풀백·윙백 `overlap`으로 빈 측면 | 우리 레스트 디펜스 미달 |
| R3 | 공 | 상대 라인 높음 + 우리 소유자 압박 없음 + `carrier_head_up` | 침투형 주자 `run_behind` | 오프사이드 위치 |
| R4 | 공 | 상대 2톱이 우리 CB 2명 압박(`press_jump`) | `can_drop` 선수 `drop_into_line`(3대2) | 자율성 낮음 |
| R5 | 공 | 상대 6번이 우리 10번 따라다님 | 10번 측면으로 `drag_marker`, 같은 쪽 8번 `occupy_vacated` | — |
| R6 | 공 | `defender_ball_watching`(내 수비수가 공 봄) | 반대편 윙어·ST `blind_run`(파포스트·컷백) | 공이 우리 1/3 |
| R7 | 공 | `opp_overload_side`(상대가 공 쪽으로 몰림) | 반대편 윙어 `isolate_wide`, 공 소유자 사이드 체인지 선호↑ | — |
| R8 | 공 | 상대 로우 블록(`opp_block_change` 낮음) | 풀백 높이↑, 8번 컷백 칸, 1명 중거리 칸 | — |
| R9 | 공 | `line_broken`(상대 한 명 처짐) | 그 선수 쪽 주자 침투 타이밍 앞당김 | — |
| R10 | 공 | `handover_gap`(상대 인계 누수) | 누수된 주자에게 패스 선호↑ | — |
| D1 | 수 | `opp_drop`(상대 공격수 내려옴) | 우리 DM이 커버 가능하면 CB `track_runner`, 아니면 DM에게 `hand_over` | 최후방 |
| D2 | 수 | `opp_tuck_in`(상대 윙어 안으로) | 풀백은 안 따라가고 `hand_over`(DM/CB), 풀백은 상대 풀백 오버랩 대비 | 대인 설정 |
| D3 | 수 | `opp_overload_side` | 반대편 윙어 `drop_to_help`(6백), 반대편 풀백 `balance_weak_side` | — |
| D4 | 수 | `opp_backward_pass` 또는 나쁜 첫 터치 | 라인 `step_up` + 가까운 2명 압박 점프 | 압박 높이 낮음 |
| D5 | 수 | `carrier_head_down` + 압박 있음 + 주자 라인 근처 | 라인 `trap` | 트랩 설정 꺼짐 |
| D6 | 수 | `zone_underload`(공 쪽 열세) | 가장 가까운 미드 `drop_to_help`, 1번 `jockey` | — |
| D7 | 수 | 상대 GK 짧은 빌드업 + CB에게 패스 | 공격수 `curved_press`로 반대 CB를 그림자에 가둠 | 압박 높이 낮음 |
- 기존 기본 트리거 #1(폴스9)·#6(사이드라인 압박)은 R1·D7과 통합.
- 상대 AI도 같은 세트를 성격·철학별로 켜고 끈다.

### 8.8 계산 비용 (22명 실시간, 추정)
| 작업 | 주기 | 크기 | 초당 대략 | 메모 |
|---|---|---|---|---|
| 인지(시야 원뿔·스캔) | 선수 두뇌 4~10Hz | 22명 × 근처 8~12명 | ~2,500 내적 | 무시 가능 |
| 피치 컨트롤 | 팀 두뇌 4Hz | **공 주변 40×40m만 2m 칸(400칸)** + 나머지 4m 칸(약 350칸) × 22명 | ~66,000 도달시간 | GDScript에서 가장 무거움. 1단계 벤치마크 후 넘치면 이 함수만 GDExtension |
| 위치 후보 점수 | 선수 두뇌 | 22명 × 후보 20~30칸 × 항 ~15개 | ~70,000 항 | 먼 선수 4Hz(LOD)면 절반 |
| 라인·책임표·1-2-3 배정 | 팀 두뇌 4Hz | O(11) × 2팀 | 수백 | 무시 |
| 따라옴 비율·매치업 | 2Hz | 11×11 × 2팀 | ~500 | 무시 |
| 구역 수 맵 | 4Hz | 20구역 × 22명 | ~1,800 | 무시 |
| 형태 추정(헝가리안 10×10 × 템플릿 15) | 1Hz | — | ~15회 | 무시 |
| 이벤트 감지·트리거 매칭 | 팀 두뇌 4Hz | 이벤트 ~20종 × 트리거 ~40개 | ~3,000 비교 | 이벤트 타입별 인덱스로 |
- 목표: 시뮬 전체 **물리 프레임당 평균 2ms 이하**(60Hz 기준 12%). 위 합계는 GDScript로도 들어갈 것으로 보지만 **추정치** → 구현 1~2단계에서 실측 벤치마크를 헤드리스 테스트로 고정.
- 빨리감기·하이라이트 모드는 렌더 없이 시뮬만 돌리므로 같은 비용 × 배속. 10배속이면 프레임당 20ms → 그때는 선수 두뇌 LOD를 더 낮추고(공 근처만 10Hz) 피치 컨트롤 4m 칸 전역으로.

### 8.9 화면에서 "왜"가 보이게
- **이유 코드**: 선수 두뇌가 목표를 고를 때마다 (출처, 이유, 관련 선수) 1개를 기록. 출처 = 자동 반응 / 조직 의무 / 트리거(이름) / 개인 지시 / 소리치기 / 역할 기본. 선수마다 최근 30초 링버퍼(작음).
- **리플레이 라벨**(하이라이트·실점 장면): 결정적 장면 앞 5~8초에서 이유 코드 상위 3~5개만 자막·피치 화살표로. 예:
  - "8번: 6번이 끌려 나간 자리 채움 (빈자리 채우기)"
  - "상대 4번 → 우리 2번에게 넘김, 2번 못 봄 (인계 누수)"
  - "11번: 상대 2번 시야 밖으로 침투 (블라인드사이드)"
  - "라인: 스텝업 — 상대 백패스 (라인 리더 5번)"
  - "R5 발동: 상대 6번이 10번을 따라감 → 8번 진입"
- **공개 범위 ✅**: 우리 팀 라벨은 항상(내 전술이니까), 상대 라벨은 분석력에 따라(§5.3 '매우 높음'과 일치).
- **경기 중 표시**: 기본은 깔끔한 중계 화면. 소리치기 슬로우 중이나 "전술 보기" 토글 때만 의도 화살표(선수 → 목표 칸)를 색으로: 트리거=노랑, 자동 반응=파랑, 지시=초록, 소리치기=빨강. **슬로우·토글 때만 ✅**.
- **개발용 디버그 오버레이**(godot_debug_draw_3d): 시야 원뿔, 마킹 선(책임표), 라인 높이 막대·라인 상태, 구역 수 맵 색칠, 피치 컨트롤 히트맵, 1-2-3 배정 번호, 상대 모델(추정 포메이션·신뢰도).
- **UX 펼치기**(전술 화면): 기본 = 철학 4축 + 프리셋만. "반응" 펼치면 슬라이더 6개 — 라인 스타일(트랩 사용/깊이 우선), 수비 방식(존↔대인, 철학 축과 같은 값), 추적 한계, 열세 대응(전진 유지↔내려앉기), 블록 컴팩트, 자율성. 더 펼치면 슬롯별 덮어쓰기(추적 한계선·마킹 엄격도·라인 리더 지정), 트리거 편집기에서 상대 이벤트 사용.
- **원칙 편집(가장 깊은 층) ✅**: 편집기에서 "원칙 보기"를 켜야 보인다. 자동 반응(라인 상태기계 조건, 인계 절차, 1-2-3 배정, 슬라이드 체인, 추적 vs 자리 판단식, 열세 대응 순서, 빈자리 채우기, 지원각)이 트리거와 같은 형식의 **원칙 규칙**으로 펼쳐진다.
  - 할 수 있는 것: 규칙 끄기, 조건·행동·수치(거리·시간·우선순위) 바꾸기, 슬롯별로만 바꾸기, 새 원칙 규칙 추가.
  - 안전장치: 원본은 잠긴 채로 남고 고친 건 "내 원칙"으로 저장(언제든 기본값 되돌리기). 레스트 디펜스 최소 인원·오프사이드 회피 같은 **규칙·안전 층(§3.6 1번)**은 못 끈다. 원칙을 끄면 충돌 경고와 "이걸 끄면 생기는 일" 한 줄 설명(예: "인계 끔 → 수비수가 주자를 끝까지 따라가 구역이 빔").
  - 시뮬 경로는 같다: 원칙 규칙도 조직 의무 층(§8.6 우선순위 3)에서 평가되므로, 고친 원칙도 실험실(§9) 검사 대상(유저 원칙 세트로 T0 드릴을 돌려 '말이 안 되는 움직임' 경고를 편집 화면에 보여주는 건 확장 기능).

### 8.10 구현 순서에 끼우기 (§6 보강)
- 1단계(경기 뼈대)에 **몸 방향·시야 원뿔** 포함, 디버그 오버레이에 시야·마킹 선.
- 2단계(LimboAI·영향 맵)에 **라인 상태기계·책임표·1-2-3 배정·블록 슬라이드**(수비 자동 반응) — 공격보다 먼저: 수비가 엉성하면 무엇을 해도 골이 들어가 밸런스를 볼 수 없다.
- 4단계(트리거 엔진)에 **상대 이벤트 감지·따라옴 비율·구역 수 맵·상대 모델**, 기본 트리거 R/D 세트.
- 5단계(밸런스)는 §9의 T0~T5로 구체화. 반응 자동 테스트 추가: "같은 전술 대 대인 압박/존 압박/로우 블록 상대로 각 200경기 → 자유인 생성 빈도, 인계 누수 빈도, 오프사이드 비율, 득점 분포"가 현실 범위인지.
- 9단계(연출)에 리플레이 라벨.

## 9. 시나리오 매트릭스 + 대량 시뮬 검증 계획 (v0.5, 제안)

> 사용자 요구 ✅: "시뮬레이션을 엄청 돌려서 최대한 많은 경우의 수를 넣어라 — 우리가 이렇게 움직일 때 이 전술이라면? 상대가 이렇게 나온다면?"
> 이 절은 **경기 시뮬 엔진 + 대량 시뮬 실험실**(다른 세션)의 합격 기준이다. 표는 사람용, `json` 블록은 실험실이 그대로 읽는 형식(예: `tests/scenarios/*.json`으로 복사). 수치는 **초기 목표**이고 실측으로 고친다.

### 9.1 축 (경우의 수)
| 축 | 값 | 개수 |
|---|---|---|
| 우리 전술 | 철학 12 + 쉬운 프리셋 8 (§1.11) | 20 |
| 상대 전술 | 같은 20 + AI 감독 성격 변형(§5.4) | 20 (+성격) |
| 상황 | 아래 9.2의 시나리오 S01~S20 | 20 |
| 선수 질 | 양 팀 평균 OVR 차: −15, −8, 0, +8, +15 | 5 |
| 피로 | 경기 시작 / 60분 / 80분 상태(체력 100·70·45) | 3 |
| 스코어·시간 | 동점, 1골 리드/열세 × 남은 30·10분 | 5 |
| 수적 | 11v11, 10v11, 11v10 | 3 |
| 변형 | 개인 지시·트리거 켜기/끄기·4축 ±20 | 표본 추출 |
- 전부 곱하면 수백만 → **전부 돌리지 않는다.** 단계별로 나눠 돌린다(9.6): 상황 드릴은 상황 축만, 상성 매트릭스는 전술×전술만, 나머지 축은 **민감도 검사**(한 축씩 바꿔 방향만 확인)와 표본 추출로.

### 9.2 상황별 정답표 (기대되는 반응 = 합격 기준)
기본 조건: 양 팀 OVR 70, 체력 100, 11v11, 동점(따로 적은 것 제외). "합격률" = 시드 N회 중 조건을 만족한 비율의 최소치.
| id | 상황 | 기대되는 반응 (누가 누구를, 어디가 비나) | 합격 기준 (기계 판정) |
|---|---|---|---|
| S01 | 상대 3백 빌드업(3-2-5) + 우리 4-4-2 존 압박 | 2톱 대 3CB = 2v3. 공이 사이드 CB로 가면 **공 쪽 측면 미드가 곡선 압박**(상대 윙백을 등 뒤 그림자에)하거나 **공 쪽 풀백이 윙백에 점프** 중 하나. 중앙 미드 둘은 상대 피벗 둘. 백라인은 공 뒤 ≥3명 유지. **비는 곳**: 반대편 하프스페이스·반대 윙백(예정된 약점) → 반대편 측면 미드가 밸런스로 커버 거리 안 | 사이드 CB 공 받고 1.5초 안에 1번 수비수 ∈ {공 쪽 측면 미드, 공 쪽 ST} ≥80% · 공 쪽 풀백–상대 윙백 ≤6m(2초 안) ≥75% · 공 뒤 우리 수비 ≥3명 ≥95% · 반대편 측면 미드→반대 윙백 도달 ≤2.2초 ≥80% |
| S02 | 우리 2CB 빌드업 vs 상대 2톱 대인 하이프레스 | `can_drop` 선수가 CB 사이·옆으로 내려와 3v2 → 자유인 생김. 없으면 GK(빌드업 GK 역할) 참여 | 압박 시작 2초 안 우리 빌드업 바닥 인원 ≥3 ≥85% · 첫 줄 통과(`press_bypassed`) ≥55% · 첫 줄에서 공 잃음 ≤20% |
| S03 | 우리 점유 4-3-3(3-2-5) vs 상대 저블록 4-5-1 | 공격 1/3에서 5레인 모두 점유, 레스트 디펜스 ≥3, 상대 라인은 박스 앞 18m 안. 크로스보다 컷백·하프스페이스 침투 | 공격 1/3 소유 시간 중 5레인 점유 ≥70% · 레스트 디펜스 ≥3명 ≥90% · 상대 최후방 라인 평균 ≤22m(골라인 기준) · 박스 진입당 xG ≥0.08 |
| S04 | 우리 역습: 중앙 1/3에서 탈취, 상대 6명 이상 공 앞 + 높은 라인 | 2초 안 전진 패스/운반, 2명 이상 뒷공간 질주, 10초 안 슈팅 시도 | 2초 안 전진 행동 ≥60% · 질주 주자 ≥2 ≥70% · 10초 안 슈팅 ≥30% |
| S05 | 우리 공 잃음, 역압박 켬(압박 높이 ≥80) | 반경 15m 안 2~3명이 1초 안 압박, 5초 안 탈취 아니면 블록 복귀 | 1초 안 압박자 ≥2 ≥80% · 5초 안 탈취 ≥30% · 실패 시 8초 안 블록 형태 회복(컴팩트 기준) ≥85% |
| S06 | 상대 역습 vs 우리 레스트 디펜스 2+1 | 1번 수비수 **지연**(바깥으로 몰기, 무리한 태클 X), 나머지 복귀 질주 | 1번의 태클 시도 ≤25%(지원 도착 전) · 3초 안 수비 인원 ≥ 공격 인원 ≥65% |
| S07 | 상대 6번이 우리 10번 대인 | R5: 10번 측면으로 끌기, 같은 쪽 8번 빈 자리 진입 | `marker_follows` 감지 후 2초 안 8번 `occupy_vacated` ≥70% · 그 칸으로 패스 시도 ≥35% |
| S08 | 상대 폴스9 내려옴 vs 우리 CB 2명 | D1: DM 커버가 있으면 CB 한 명만 따라감, 없으면 DM에게 인계. CB 둘 다 튀어나가는 일 없음 | CB 둘 동시 스텝아웃 ≤3% · 따라간 CB 자리 채움(DM/반대 CB) 1.5초 안 ≥80% |
| S09 | 존 인계: 상대 ST 대각 침투가 구역 2개를 가로지름 | 넘김→받음 완료, 원래 수비수 구역 복귀 | 인계 완료 ≥85%(수비 teamwork 70) · `handover_gap` ≤10% · **팀워크 50이면 누수율이 70보다 높아야 함**(단조) |
| S10 | 오프사이드 트랩: 압박 있음 + `carrier_head_down` + 주자 라인 근처 | 라인 `trap` → 오프사이드. 압박 없으면 드롭(트랩 금지) | 트랩 상황 오프사이드 성공 ≥45% · **압박 없는데 스텝업/트랩 = 0회**(엄격) · 트랩 실패 시 GK 1대1 허용 ≤25% |
| S11 | 상대 오버로드 투 아이솔레이트(왼쪽 4명) | 우리 블록 공 쪽 슬라이드, 반대편 풀백·윙어는 밸런스 거리 유지 → 사이드 체인지가 1v1이지 1v0이 아님 | 체인지 패스 도착 시 수신자 3m 안 우리 수비 ≥1명 ≥80% |
| S12 | 우리 10명(CB 퇴장) | 형태 4-4-1 / 4-3-2로 재편, 블록 한 단계 낮춤, 레스트 디펜스 유지 | 30초 안 재편(슬롯 재배정) 100% · 블록 높이 평균 −5m 이상 · 형태 붕괴 횟수 11v11 대비 ≤1.5배 |
| S13 | AI 감독(겸손·원칙) 1골 리드, 남은 10분 | 5백 전환 또는 블록 낮추기(§5.4), 교체 | 남은 10분 진입 후 3분 안 전술 변경 ≥80% · 변경 후 상대 모델 `opp_shape_change` 감지 ≤20초 |
| S14 | 피로: 80분, 체력 45 | 반응 지연↑, 압박 성공↓, 라인 평탄도 오차↑ (모두 체력 100 대비) | 체력 45의 평균 인지 지연 > 체력 100 (단조) · 압박 성공률 감소 · 오차 증가 |
| S15 | 선수 질 차이 OVR +8 / +15 (같은 전술) | 승률·xG 차가 질 차이에 따라 단조 증가 | 승점 기대값 단조 증가 · +15에서 승률 ≥70% |
| S16 | 수비 코너: 혼합 마킹 vs 니어포스트 루틴 | 니어 존 담당이 먼저 공에 닿음, 숏코너는 지정 선수가 대응(존 수비수 안 빠짐) | 니어 첫 접촉 우리 ≥55% · 숏코너 때 존 수비수 이탈 ≤10% |
| S17 | 상대 높은 라인 + 우리 CB 공 소유·압박 없음 | R3: `carrier_head_up` 순간 침투, 라인 뒤 패스 | 조건 성립 후 1초 안 침투 출발 ≥70% · 침투 시 오프사이드 ≤25% |
| S18 | 저블록 상대: 전통 윙어 크로스 vs 컷백 위주 | 두 방식의 박스 진입당 xG 차이가 보임(컷백 > 높은 크로스, 상대 공중 강할수록 차이 큼) | 컷백 xG/시도 > 높은 크로스 xG/시도 · 상대 `heading`·`jumping` 높이면 크로스 xG 감소(단조) |
| S19 | 맨마킹 상대 vs 우리 로테이션 많은 관계주의 | 끌기·진입으로 자유인 생성 빈도가 존 상대일 때보다 높다 | 대인 상대일 때 `vacated_opp_zone`→진입 빈도 > 존 상대 |
| S20 | 우리 하이프레스 vs 상대 다이렉트·롱볼 | 압박을 넘기는 롱볼 → 우리 라인 뒤 경합·세컨드볼. 깊이 보호 드롭이 작동 | 롱볼 직후 라인 드롭(깊이 보호) ≥70% · 롱볼 후 상대 슈팅 ≤20% |

### 9.3 기대 방향표 (민감도 = 손잡이를 돌리면 지표가 어느 쪽으로)
한 축만 바꿔(다른 건 고정, 같은 시드) 지표의 **부호**를 확인. 크기가 아니라 방향만 본다 → 빠르고 튼튼한 회귀 테스트.
| 손잡이 | 지표 | 기대 부호 |
|---|---|---|
| 압박 높이 ↑ | PPDA(낮을수록 압박 셈) | − |
| 압박 높이 ↑ | 우리 라인 뒤 노출(`behind_line_exposure`) | + |
| 압박 높이 ↑ | 체력 소모 | + |
| 소유 ↑ | 점유율, 패스 수 | + |
| 소유 ↑ | 롱볼 비율 | − |
| 수비 방식 → 대인 | 상대 `vacated_opp_zone` 생성 | + |
| 공격 구조 → 관계주의 | 공 쪽 몰림 지수, 지원각 | + |
| 공격 구조 → 관계주의 | 레인 고정도 | − |
| 블록 높이 ↓ | 상대 점유율 | + |
| 블록 높이 ↓ | 우리 슈팅 허용 거리 평균 | + |
| 상대 `teamwork` ↓ | 상대 인계 누수 | + |
| 우리 `anticipation` ↑ | 트리거 반응 지연 | − |
| 체력 ↓ | 형태 붕괴 횟수 | + |
| 트리거 R1 끔 | 폴스9 내려옴 후 침투 횟수 | − |
| 오프사이드 트랩 켬 | 오프사이드 유도 + GK 1대1 허용 | + / + |

### 9.4 측정 지표 (id·정의·현실 범위)
현실 범위는 **팀당 90분 기준 대략치**(리그 평균 근처, 초기 목표 — 실험실이 실제 리그 통계로 다시 맞출 것).
| id | 정의 | 현실 범위(대략) |
|---|---|---|
| `goals` | 득점 | 경기 합계 평균 2.5~2.9 |
| `xg` | 슈팅 xG 합 | 0.6~2.5 |
| `shots` | 슈팅 수 | 7~20 |
| `possession` | 점유율(%) | 28~72 |
| `passes` / `pass_acc` | 패스 수 / 성공률 | 300~700 / 72~90% |
| `progressive_passes` | 골문 쪽으로 10m 이상 전진한 성공 패스 | 25~70 |
| `final_third_entries` | 공격 1/3 진입 | 30~70 |
| `box_entries` | 박스 진입 | 12~35 |
| `ppda` | 상대 패스 수 / 우리 수비 행동 수(상대 진영 60%) | 7~18 |
| `press_success` | 압박 시작 5초 안 탈취 비율 | 15~40% |
| `counterpress_regain_5s` | 공 잃고 5초 안 되찾음 | 20~45% |
| `behind_line_exposure` | 우리 라인 뒤로 상대가 공 받은 횟수 | 2~12 |
| `shape_breaks` | 형태 붕괴: 수비 블록 국면 세로 폭 >45m 또는 라인 평탄도 표준편차 >3m가 2초 이상 | 0~6 |
| `offsides` | 오프사이드 걸림 | 0~5 |
| `fouls` / `cards` | 파울 / 카드 | 8~16 / 0~4 |
| `corners` | 코너 | 2~9 |
| `trigger_fired.<id>` / `trigger_success.<id>` | 트리거 발동 수 / 발동 후 의도 달성(패스 받음·칸 점유·탈취 등) 비율 | 트리거별 |
| `handover_gap` | 인계 누수 | 0~6 |
| `free_man_time` | 빌드업 중 자유인이 있는 시간 비율 | 30~80% |
| `reaction_latency` | 이벤트→반응 시작 평균(초) | 0.15~0.7 |

**"말이 안 되는 움직임" 감지 (전부 0에 가까워야 함 — 엄격 실패 조건)**
| id | 감지 규칙 | 허용치 |
|---|---|---|
| `nonsense_overlap` | 같은 팀 두 선수가 2m 안에 2초 이상(세트피스·경합·트리거 이유 코드 있는 경우 제외) | 경기당 ≤2 |
| `nonsense_offrole` | 국면·역할 앵커에서 35m 이상 벗어나 5초 이상 + 이유 코드 없음 (예: 오픈 플레이 중 CB가 상대 박스에 이유 없이) | 경기당 0 |
| `nonsense_no_reaction` | 반응 의무 이벤트(`넘김`, `vacated_slot`, 내 구역 주자, 압박 트리거) 뒤 담당자의 목표가 1.0초 안에 안 바뀜 | 의무 이벤트의 ≤5% |
| `nonsense_idle` | 공 25m 안 + 인플레이인데 속도 <0.3m/s가 4초 이상 | 경기당 ≤1 |
| `nonsense_jitter` | 목표 칸이 3초 안에 4번 이상 왔다 갔다 | 선수당 경기 ≤3 |
| `nonsense_line_without_pressure` | 압박 없는데 스텝업/트랩 | 0 |
| `nonsense_rest_defense` | 레스트 디펜스 최소 인원 미달이 3초 이상 | 경기당 ≤2 |
| `nonsense_no_reason` | 이유 코드 없이 목표를 바꾼 결정 | 0 (버그) |

### 9.5 지배 전략 탐지와 상성 확인
**보수 행렬**: `M[i][j]` = 전술 i가 j를 상대로 낸 90분당 **xG 차 기대값**(득점보다 분산이 작음), 보조로 승점 기대값. 홈/원정 바꿔 두 번, 같은 시드 쌍(공통 난수)으로 분산을 줄인다. `M[i][j] ≈ −M[j][i]`, 거울전 `M[i][i] ≈ 0`은 엔진 버그 검사.
1. **지배 전략**: 모든 j≠i에 대해 `M[i][j]`의 95% 신뢰구간 하한 > 0 → 경고(어떤 상대에도 이김). 평균만 높은 건 괜찮음.
2. **쓸모없는 전략**: 다른 전술 k가 모든 j에서 i보다 낫다(`M[k][j] > M[i][j]` 유의) → 경고.
3. **균형 지표**: 대칭 영합 게임으로 보고 내시 균형(선형계획)을 구한다. 균형에 들어가는 전술 수(서포트)가 많을수록 건강. 서포트 1개 = 사실상 정답 전술 하나 → 실패. 보조로 α-Rank(진화 동역학) 순위도 본다.
4. **가위바위보 사이클**: 유의한 3-사이클 A>B>C>A를 찾아 목록화. 아래 **목표 사이클 ✅**에 맞춘다(숫자 깎기가 아니라 행동 원인을 고쳐서):
   - 점유(포지셔널) > 실리 저블록 > 다이렉트·롱볼 > 하이프레스(게겐) > 점유
   - 대인 압박 < 관계주의·미끼 빌드업(끌기·진입) / 존 4-4-2 > 관계주의(공 쪽 몰림을 블록으로 막음)
   - 역습 > 높은 라인 점유(뒷공간), 역습 < 저블록 상대(공간이 없음)
5. **선수 질 대비 전술 가치 ✅ 목표 OVR 5~10**: 같은 매치업을 OVR 차 −10·−5·0·+5·+10으로 돌려 "최적 상성 전술이 메우는 OVR 차"를 잰다. 합격 = 일반적인 좋은 상성 운영은 OVR **5~6** 차, 최상의 운영(최적 상성 + 최적 세부 조정 + 경기 중 대응까지 다 맞음)만 **7~10** 차와 맞먹음. 5 미만이면 전술이 무의미, 10 초과면 선수 질이 무의미. 7~10은 드물어야 함(상위 소수 조합만).
5-1. **유연한 반격 ✅ (상성은 고정 가위바위보가 아니다)** — 사용자 요구: 철학 상성이 나빠도 세부 디테일(개인 지시·트리거·역할·4축 소폭)을 유연하게 가져가면 다시 대응이 되어야 하고, 그 대응에 또 반격이 있어야 한다. 검증(반격 루프, `kind: counter_loop`):
   - **0라운드**: 철학 상성이 나쁜 쌍 (i, j)를 고른다 (`M[i][j]` < 0 유의, 목표 사이클의 진 쪽 포함).
   - **1라운드(만회)**: i의 **철학(4축 ±15 안)·포메이션은 고정**하고 세부(개인 지시·트리거 켜기/끄기·원칙 규칙 수치·같은 슬롯 타입 안의 역할 교체)만 바꿔 j에 대한 최선 대응 `i₁`을 찾는다(연속 절반 줄이기, j 하나만 상대라 싸다).
     - **만회율** = (`M[i₁][j]` − `M[i][j]`) / |`M[i][j]`|. 합격: 나쁜 쌍의 **중앙값 ≥ 50%**, 그리고 쌍의 **20% 이상은 부호가 뒤집힘**(세부로 상성을 역전 가능). 만회율 0~10%인 쌍 = "세부가 안 먹는 철학 상성" → 원인 행동 조사.
   - **2라운드(반격)**: 이번엔 j가 철학 고정 + 세부만 바꿔 `i₁`에 대한 최선 대응 `j₂`를 찾는다. 합격: `M[j₂][i₁]` − `M[j][i₁]` ≥ **0.15 xG/90** 인 쌍이 **80% 이상**(반격 조정이 존재).
   - **3라운드(재반격)**: i가 다시 `j₂`에 대응 `i₃`. 같은 기준. 라운드가 갈수록 개선량이 0으로 수렴하는 쌍(어느 쪽도 더 대응 못 하는 고정점)이 생기면, 그 고정점 조합을 **지배 후보**로 9.5-1 검사(모든 상대 상대로)에 넣는다.
   - **지배 전략 없음** = 어떤 세부 변형 v도, 20개 철학 각각의 세부 최선 대응을 상대로 이기지 못함(`min_j M[v][BR_j(v)]` < 0). 하나라도 있으면 경고 → 원인 행동 수정.
   - 리플레이 연결: 각 라운드 최선 대응의 **바뀐 세부 목록**(예: "R5 켬, 왼쪽 8번 메짤라→박스투박스, 추적 한계 −10")을 리포트에 남겨, 사람이 "축구적으로 말이 되는 대응인가"를 검토.
6. **찾았을 때**: 숫자를 깎아 평평하게 만들지 않는다(리서치: 균형 맞추기가 메타를 획일화). 먼저 9.4 "말이 안 되는 움직임"과 9.2 정답표 실패를 찾아 **원인 행동**을 고친다. 현실 축구에서도 그 상성이 말이 되면 남긴다.
- 출처: [Gbadamosi & Goodman – 시뮬로 메타게임 상성 맞추기(arXiv)](https://arxiv.org/pdf/2006.04419v1.pdf), [Önal & Bülbül – 게임 이론 기반 유닛 밸런싱(JUCS)](https://doaj.org/article/3b46154a7ae848a98475c90b52240564), [플레이스타일과 AI 서베이 – α-Rank·획일화 위험(arXiv)](https://arxiv.org/pdf/2508.19152), [보수 행렬로 불균형 진단(USPTO 특허)](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/8425324), [Google Research Football – 아카데미 시나리오(상황 드릴의 선례)](https://arxiv.org/abs/1907.11180)

**반격 루프 작업** (`tests/scenarios/COUNTER_loop.json`)
```json
{
  "id": "COUNTER_loop_v1",
  "kind": "counter_loop",
  "pairs": "auto:bad_matchups",
  "rounds": 3,
  "fixed": ["formation", "philosophy_axes±15"],
  "vary": ["individual_instructions", "triggers_on_off", "principle_params", "role_swap_same_slot_type", "axes±15"],
  "search": {"method": "successive_halving", "variants": 32, "stages": [[32, 4], [8, 16], [2, 40]], "unit": "segment_600s"},
  "payoff": "xg_diff_per90",
  "pass": {"round1_recovery_median_min": 0.5, "round1_flip_share_min": 0.2,
           "counter_gain_min_xg90": 0.15, "counter_exists_share_min": 0.8,
           "no_dominant_variant": true},
  "report": ["changed_details_per_round"]
}
```

**변형 탐색(지배 조합 찾기)**: 프리셋 하나 주변에서 개인 지시·트리거·4축 ±20을 무작위(라틴 하이퍼큐브) 64개 뽑아 **연속 절반 줄이기**: 20개 상대 × 2시드 → 상위 16개 × 8시드 → 상위 4개 × 30시드. 어떤 변형이 모든 상대에 이기면 지배 조합 경고.

### 9.6 실행 단계·규모·시간 추정
**기본 가정**(실측으로 바꿀 것): 헤드리스 시뮬 프레임당 1.5ms(렌더·애니 없음) × 60Hz → 시뮬 1초에 0.09초 = 코어당 약 11배속. 경기 한 판의 시뮬 시간 `T_match` ✅ = **90분 전부 5,400초**(압축은 시청 화면에서만). 실측 1단계 엔진은 90분 약 7.5초라 아래 1,200초 기준 추정치는 실측으로 다시 계산할 것. 아래는 옛 가정(1,200초, 16코어(Godot 헤드리스 프로세스 16개 병렬, 시드 고정) 기준.
| 단계 | 언제 | 내용 | 규모 | 시간(16코어) |
|---|---|---|---|---|
| T0 스모크 | 매 커밋 | S01~S20 드릴 각 60초 × 20시드 + 거울전 2경기 + 말 안 되는 움직임 검사 | 400 드릴 ≈ 24,000초 시뮬 | 약 2~3분 |
| T1 정답표 | 매일 밤 | S01~S20 × 관련 프리셋 2~4쌍 × 100시드, 드릴 60~120초 | 약 6,000 드릴 | 약 1시간 |
| T2 민감도 | 매일 밤 | 9.3 표 15줄 × 3단계 값 × 40경기(공통 난수) | 1,800경기 | 약 3.5시간 |
| T3 상성 매트릭스 | 주 1회 / 밸런스 변경 시 | 20×20 → 고유 쌍 190 + 거울 20, 홈/원정 2, 순차 정지(신뢰구간이 0을 벗어나면 멈춤, 최대 50시드, 평균 ~15 예상) | ≈ 6,300경기 | 약 12시간 |
| T4 축 확장 | 주 1회 | 선수 질 5 × 피로 3 × 스코어·시간 5 × 수적 3 — 상성 상위·하위 쌍 10개만, 10분 구간 시뮬 × 20시드 | 약 45,000구간 × 600초 | 약 42시간 → 표본 1/5로 약 8.5시간 |
| T5 변형 탐색 | 필요할 때 | 프리셋 1개당 연속 절반 줄이기 | 약 7,500경기/프리셋 | 프리셋당 약 14시간 |
| T6 반격 루프 | 주 1회(나쁜 쌍 6개 표본) / 밸런스 변경 시 전체 | 9.5-1, 쌍당 라운드 3 × 상대 1명 연속 절반 줄이기(10분 구간) ≈ 336경기 환산/라운드 | 6쌍 ≈ 6,000경기 환산 | 약 11.5시간 (나쁜 쌍 20개 전체면 약 38시간) |
- 신뢰도: 드릴 비율 지표는 N=100이면 ±약 8%p(합격률 80% 근처). 90분 xG 차의 경기당 표준편차를 약 1.0으로 보면, 0.2 차이를 가르는 데 공통 난수 없이 ~100경기, 공통 난수로 대략 그 절반 이하(추정).
- 엔진이 GDExtension으로 빨라지면 위 시간은 그만큼 줄어든다. 결정성(같은 시드 = 같은 결과)이 깨지면 모든 단계가 무의미 → T0에 결정성 검사 포함.
- 결과는 시나리오·시드별 JSONL 한 줄, 집계기가 표·행렬·경고 목록을 만든다.

### 9.7 기계 판독 형식 (실험실용)
**시나리오 파일** (`tests/scenarios/S01.json` 예시)
```json
{
  "id": "S01_3back_buildup_vs_442_zone",
  "kind": "drill",
  "duration_s": 60,
  "seeds": {"from": 1, "count": 100},
  "home": {"tactic": "preset:zone_press_442", "ovr": 70, "stamina": 100,
           "overrides": {}, "triggers_off": []},
  "away": {"tactic": "preset:positional_play", "attack_shape": "3-2-5", "ovr": 70, "stamina": 100},
  "start": {"phase": "buildup", "possession": "away", "ball_at": {"team": "away", "slot": "GK"},
            "score": [0, 0], "minute": 10, "players": {"home": 11, "away": 11}},
  "expect": [
    {"id": "first_defender_on_side_cb",
     "when": {"event": "pass_received", "who": {"team": "away", "role_tag": "side_cb"}},
     "within_s": 1.5,
     "check": {"type": "assignment_in", "team": "home", "assignment": "defender_1",
               "any_of": [{"role_tag": "wide_mid", "side": "ball"}, {"slot_type": "ST", "side": "ball"}]},
     "pass_rate": 0.80},
    {"id": "fb_jumps_wingback",
     "when": {"event": "pass_received", "who": {"team": "away", "role_tag": "side_cb"}},
     "within_s": 2.0,
     "check": {"type": "distance_max", "a": {"team": "home", "slot_type": "FB", "side": "ball"},
               "b": {"team": "away", "role_tag": "wing_back", "side": "ball"}, "m": 6.0},
     "pass_rate": 0.75},
    {"id": "three_behind_ball",
     "check": {"type": "count_min", "team": "home", "region": "behind_ball", "n": 3,
               "during": {"phase": "defensive_block"}},
     "pass_rate": 0.95},
    {"id": "balance_covers_far_wingback",
     "check": {"type": "reach_time_max", "a": {"team": "home", "role_tag": "wide_mid", "side": "far"},
               "b": {"team": "away", "role_tag": "wing_back", "side": "far"}, "s": 2.2,
               "during": {"ball_zone": "wide_third"}},
     "pass_rate": 0.80}
  ],
  "metrics": ["ppda", "press_success", "behind_line_exposure", "free_man_time", "shape_breaks"],
  "strict": ["nonsense_overlap", "nonsense_offrole", "nonsense_no_reaction", "nonsense_no_reason"]
}
```
**판정 타입(`check.type`) 어휘** — 실험실은 이것만 구현하면 9.2 전부 표현 가능:
| type | 뜻 | 필드 |
|---|---|---|
| `assignment_in` | 팀 두뇌 배정(defender_1/2/3, line_leader 등)이 후보 중 하나 | `team`, `assignment`, `any_of` |
| `distance_max` / `distance_min` | 두 선수 거리 | `a`, `b`, `m` |
| `reach_time_max` | a가 b 위치에 닿는 시간(피치 컨트롤 도달시간) | `a`, `b`, `s` |
| `count_min` / `count_max` | 구역 안 인원 | `team`, `region`, `n` |
| `event_follows` | 이벤트 A 뒤 `within_s` 안 이벤트/행동 B | `then`: `{event|action, who}` |
| `event_absent` | 조건에서 이벤트가 0회(엄격) | `event`, `when` |
| `metric_range` | 지표 값 범위 | `metric`, `min`, `max` |
| `monotonic` | 변수 값 목록에 따라 지표가 단조 증가/감소 | `vary`, `values`, `metric`, `sign` |
- **선수 지정자(`who`, `a`, `b`)**: `team` + 하나 이상 — `slot`(LCB…), `slot_type`(CB/FB/WB/DM/CM/AM/W/ST), `role`(역할 id), `role_tag`(태그), `side`(ball/far/left/right), `assignment`.
- **조건 `when` / `during`**: `event`(§8.6 이벤트 id), `phase`(6국면), `ball_zone`(5레인×3줄 이름), `minute_range`, `score_diff`.
- `pass_rate` = 조건이 성립한 경우 중 만족 비율의 최소치. `when`이 없으면 `during` 동안 매 팀 두뇌 틱 샘플링.

**민감도 테스트** (`tests/scenarios/SENS_press_height.json` 예시)
```json
{
  "id": "SENS_press_height_vs_ppda",
  "kind": "sensitivity",
  "base": {"home": {"tactic": "preset:balanced_442"}, "away": {"tactic": "preset:positional_play"}},
  "vary": {"path": "home.axes.press", "values": [20, 50, 80]},
  "matches_per_value": 40, "common_random_numbers": true,
  "expect": [
    {"type": "monotonic", "metric": "home.ppda", "sign": -1},
    {"type": "monotonic", "metric": "home.behind_line_exposure", "sign": 1}
  ]
}
```
**상성 매트릭스 작업** (`tests/scenarios/MATRIX_presets.json`)
```json
{
  "id": "MATRIX_presets_v1",
  "kind": "matrix",
  "tactics": ["preset:*"],
  "ovr": 70,
  "payoff": "xg_diff_per90",
  "home_away_swap": true,
  "seeds": {"min": 10, "max": 50, "stop_when_ci_excludes_zero": true},
  "checks": ["mirror_near_zero", "antisymmetry", "dominant_strategy", "dominated_strategy",
             "nash_support_min:4", "cycles_report", "hypothesis:H1"],
  "hypotheses": {"H1": [["positional_play", ">", "low_block"], ["low_block", ">", "direct_long"],
                        ["direct_long", ">", "gegenpress"], ["gegenpress", ">", "positional_play"]]}
}
```
**결과 한 줄** (JSONL)
```json
{"scenario": "S01_3back_buildup_vs_442_zone", "seed": 17, "engine": "git:abc1234",
 "expect": {"first_defender_on_side_cb": {"n": 6, "ok": 5}, "three_behind_ball": {"n": 240, "ok": 238}},
 "metrics": {"home.ppda": 9.4, "home.press_success": 0.31},
 "strict": {"nonsense_overlap": 0, "nonsense_no_reason": 0}, "sim_s": 60.0, "wall_s": 5.6}
```
- id 규칙: 프리셋 id는 §1.11 프리셋의 영문 snake_case(실험실이 프리셋 파일에서 정함), 이벤트·행동 id는 §8.6, 지표 id는 §9.4, 능력치 id는 PLAYERS §3.

## 10. v0.5 질문 목록 (총괄 → 사용자)
1~11 모두 사용자 확정 ✅(2026-12-04).

| # | 질문 | 선택지 | 추천 / 결정 |
|---|---|---|---|
| 1 | 수비 조직 반응(라인·인계·1-2-3·슬라이드)을 어디까지 열까 | (a) 자동 + 슬라이더 6개만 (b) (a) + 슬롯별 덮어쓰기 (c) (b) + 이것도 전부 트리거로 편집 | ✅ **(c)** — 기본은 자동+슬라이더, 원하면 슬롯 덮어쓰기와 트리거 편집기로 원칙까지 전부 수정. 편집기는 깊이 들어가야 보임 (§8.1·§8.9) |
| 2 | 시야·스캔 인지 모델을 넣을까 | (a) 넣음(블라인드사이드·인계 누수가 진짜로 일어남, 비용 소폭) (b) 안 넣음(모두 진짜 위치를 앎, 블라인드사이드는 확률 판정으로 흉내) | ✅ **(a)** 넣음 (§8.2) |
| 3 | 경기 중 분석 정보가 처방(무엇을 하라)까지 줄까 | (a) 사실만 (b) 분석력 높으면 수석코치 제안까지 | ✅ 사실이 기본 + **분석력 높으면 가벼운 조언(코치 한마디)을 조금 더**, 능력치 차이가 체감되게. 강한 처방은 안 함 (§8.5) |
| 4 | 선수 자율 구조 조정(빌드업 바닥 +1, 매치업 쪽 선호 등) | (a) 없음, 지시대로만 (b) 자율성 슬라이더(기본값 = 철학) (c) 항상 최대 | ✅ **(b)** 자율성 슬라이더, 기본값 = 철학 (§8.5) |
| 5 | 리플레이 "왜" 라벨 공개 범위 | (a) 우리·상대 다 항상 (b) 우리 항상, 상대는 분석력 (c) 둘 다 분석력 | ✅ **(b)** 우리 항상, 상대는 분석력 (§8.9) |
| 6 | 경기 중 의도 화살표 | (a) 항상 (b) 슬로우·토글 때만 (c) 리플레이만 | ✅ **(b)** 슬로우·토글 때만 (§8.9) |
| 7 | 오프사이드 트랩 | (a) 팀 설정 켜기/끄기 + 리더 자동 (b) (a) + 리더 직접 지정 | ✅ **(b)** 켜기·끄기 + 리더 기본 자동, 직접 지정 가능 (§8.3-A) |
| 8 | 대인 추적 한계선 기본 | (a) 역할별 기본(스토퍼 하프라인, 풀백 측면 끝 등) (b) 팀 전체 하나 | ✅ **(a)** 역할별 기본 + 팀 슬라이더로 일괄 가감 (§8.3-B) |
| 9 | 상성 설계 목표 (§9.5 가설 사이클: 점유 > 저블록 > 롱볼 > 하이프레스 > 점유 등) | (a) 이 가설을 목표로 맞춤 (b) 목표 없이 시뮬 결과를 지켜봄(현실성만 검사) | ✅ **(a)** 목표 사이클에 맞춘다(행동 원인을 고쳐서) (§9.5-4) |
| 10 | 전술 상성 vs 선수 질 비중: 최적 상성 전술이 메우는 OVR 차 | (a) 약 3 (b) 약 5~6 (c) 약 10 | ✅ **보통 OVR 5~6, 감독이 정말 잘했을 때만 7~10**. 철학 상성이 나빠도 세부 조정으로 메우거나 뒤집을 수 있고, 그 조정에 또 반격이 있는 유연한 구조 (§9.5-5·5-1) |
| 11 | 경기 한 판의 시뮬 시간(`T_match`) — 실험실 비용이 4배 달라짐 | (a) 시간 압축 규칙으로 약 1,200초(덜 중요한 시간은 요약 계산) (b) 90분 전부 실제 속도로 시뮬(5,400초, 렌더만 건너뜀) | ✅ 기본 시청 **전·후반 4+4분**(슬로우·리플레이·경기 후 하이라이트), 내부 시뮬은 **90분 전부**(실측이 가벼워서 압축 불필요, 압축은 시청에서만). 하이라이트/풀경기 옵션 유지 (§4.3·§9.6) |
