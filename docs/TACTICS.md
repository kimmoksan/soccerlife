# soccerlife 전술 설계안 v0.1 (제안 — 사용자와 함께 확정할 것)

> 2026-12-03. 전술 리서치·설계 담당 작성. **아무것도 확정 아님.** 확정되면 `SPEC.md` 4.6에 ✅로 올리고 이 문서를 고친다.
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

---

## 2. 설계 원칙 (제안)

1. **계층은 위에서 아래로, 덮어쓰기는 아래에서 위로.** 팀 철학 → 국면 설정 → 포메이션 슬롯 → 역할 → 개인 지시 → 트리거. 더 구체적인 쪽이 이긴다(단, 예외는 §3.6).
2. **수비 포메이션과 공격 형태를 분리.** 유저는 포메이션 하나를 고르고, 역할 조합으로 공격 형태(3-2-5 등)가 "나온다". 결과 형태를 미리보기로 보여준다.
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
```
- `anchor_offset`: 슬롯 기본 위치에서 국면별로 어디로 이동하나(공 위치에 따라 블렌딩).
- 행동 성향 0~1 값들(침투, 내려오기, 폭, 받으러 오기, 마킹 엄격도, 압박 점프, 드리블/패스/슈팅/크로스 성향 등) — 약 15~25개 공통 파라미터.
- `tags`: 트리거와 자동 보정이 참조(누가 레스트 디펜스, 누가 폭 담당 등).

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

**기본 트리거 세트 예시** (역할에 딸려 옴, 유저가 켜고 끌 수 있음)
1. 9번(폴스9)이 내려오면 → 10번·인사이드 윙어가 그 뒷공간으로 침투 (CB가 따라 나왔을 때만: `cancel_if 상대 CB 안 나옴`)
2. 윙어가 터치라인에서 공 받으면 → 같은 쪽 메짤라가 언더랩 / 윙어가 안으로 좁히면 → 풀백이 오버랩
3. 풀백이 오버랩하면 → DM 또는 반대 CB가 그 쪽 커버(빈자리 채우기)
4. 인버티드 풀백이 안으로 들어오면 → 같은 쪽 8번이 앞으로 한 줄 올라감
5. CB가 공 몰고 전진하면 → DM이 CB 자리로 내려옴
6. 상대가 사이드라인 쪽으로 등지고 받으면 → 가까운 3명 압박 점프, 나머지 한 칸씩 이동 (압박 트리거)
7. 공 잃으면 → 반경 15m 안 2~3명 역압박 5초, 레스트 디펜스 태그는 잔류
8. 반대편 윙어: 공이 반대 측면에 있으면 → 블라인드사이드 박스 침투 (컷백·파 포스트 대비)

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
- 결과는 "목표 위치 1개 + 행동 1개"로 합쳐짐. 위치는 상위 몇 개 후보를 점수 가중합(§4.2)으로 고름.

### 3.7 선수 능력치가 개입하는 곳
전술은 "하고 싶은 것", 능력치는 "할 수 있는 것". (선수 능력치 체계는 아직 SPEC에 없음 — 별도 결정 필요)
- 트리거 **인지 확률·반응 지연**: 판단력/시야 계열 (낮으면 트리거를 늦게 보거나 놓침)
- 역할 수행 품질: 패스·드리블·마무리·헤더·태클 등
- 지시 준수 vs 즉흥: 규율 성향 (높으면 지시대로, 낮으면 가끔 자기 판단 — 좋을 수도 나쁠 수도)
- 체력: 압박 강도·트리거 반복이 체력을 깎음 → 후반 반응 지연 증가. 하프타임 수정의 이유가 됨.
- 역할 숙련도: 선수가 익숙한 역할이 아니면 결정 품질 감소(훈련으로 올림 → 감독 '선수 육성'과 연결).

---

## 4. 시뮬레이션 구조 제안

### 4.1 3층 구조
| 층 | 주기 | 내용 |
|---|---|---|
| **팀 두뇌** | 2~4Hz | 국면 판정, 공 위치 기준 팀 형태 계산(슬롯별 목표 위치), 압박 트리거 판정, 트리거 이벤트 수집·발동 |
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
- 패스 선택도 같은 맵: 받는 지점의 우리 소유 확률 × 가치 − 실패 위험.

### 4.3 LOD
- 시뮬 LOD: 공에서 먼 선수는 선수 두뇌 틱을 낮춤(4Hz), 가까운 6~8명만 10Hz.
- 렌더 LOD: 카메라 거리별 메시·애니 업데이트 빈도(Godot 기본 LOD/visibility range).
- 빨리감기(SPEC: 주요 장면만 느리게): 시뮬은 같은 고정 dt로 여러 스텝 돌리고 렌더만 건너뜀. 아주 빠른 구간은 "요약 모드"(§4.4-B) 선택지.
- 다른 경기(192팀)는 지금처럼 결과만(리그 세션의 포아송). 내 경기만 이 시뮬.

### 4.4 결과와 연출 일치 — 두 안
- **A안 (추천): 시뮬이 곧 결과.** 3D 시뮬을 고정 dt·시드 난수로 결정적으로 돌리고, 그 결과가 경기 결과. 연출은 카메라·슬로모·리플레이만. 장점: 전술이 정말로 결과를 바꾸고, 리플레이에서 "왜"가 보임. 단점: 밸런스(득점 수·현실성) 튜닝이 어려움 → 보정 노브 필요(아래).
- **B안: 결과 먼저, 연출이 맞춰감.** 매 구간 확률로 이벤트(슈팅·골)를 뽑고 3D가 그 이벤트로 수렴하게 조향. 장점: 득점 분포 통제 쉬움. 단점: 전술 디테일이 화면과 따로 놀기 쉬움 → "변태적 전술"과 상충.
- **절충**: A안 + "현실성 보정": 슈팅 성공은 xG 모델(거리·각도·압박·발/머리)로 확률 판정, 패스·태클 성공도 확률 판정. 이 확률표가 밸런스 노브. 장기적으로 시뮬 1,000경기 자동 돌려 득점 분포(경기당 2.5~2.8골 근처) 맞추는 헤드리스 테스트.
- 하이라이트 모드: 같은 시뮬을 렌더 없이 빠르게 돌리고 xG 높은 장면 앞뒤만 렌더(시드 고정이라 재현 가능 — 장면 시작 시점 스냅샷 저장).

### 4.5 VAR·심판
- 심판 판정은 시뮬 이벤트(파울 접촉 강도, 오프사이드 위치)를 확률적으로 "놓치거나 잡음". VAR은 놓친 명백한 사건을 일정 확률로 되돌림 → 같은 스냅샷에서 리플레이 연출.

### 4.6 오픈소스 활용 (OPENSOURCE.md 연계)
- 경기 AI 상위 구조에 **LimboAI**(MIT, BT+HSM) 후보: 팀 두뇌의 국면 상태기계(HSM), 공 가진 선수 행동 선택(BT). 단 위치 잡기 점수·영향 맵은 직접(수십~수백 줄). 조향은 직접(Reynolds 공식은 짧다).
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
- **전달 모델**: 소리친 명령은 즉시가 아니라 가까운 선수부터(벤치 쪽 터치라인 근처) 전달, 먼 선수는 지연. 소음(홈/원정·관중)에 따라 지연 증가. 선수의 감독 존중(카리스마)이 낮으면 일부 무시.
- **테크니컬 에어리어**: "흥분도" 게이지. 연속 소리치기, 판정 항의, 에어리어 밖으로 나가기가 쌓음. 임계값 넘으면 주의 → 경고 → 퇴장(이후 관중석: 소리치기 불가, 하프타임 지시만 / 혹은 코치가 대리). 감독 성격(예민↔강성)이 게이지 상승 속도에, 스트레스가 기준선에 영향(SPEC 4.3 연결).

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
- 정보는 숨기기만 하고 **틀리게 주지 않는다**(낮은 분석력 = 정보 적음, 거짓말 아님) — 질문 목록에 넣음.
- 분석력 성장(SPEC: 행동 많이 할수록) = 분석 리포트 열람·비디오 분석 행동 횟수.

---

## 6. 단계 계획

### MVP (1차) — "전술이 결과를 바꾸는 게 보인다"
- 포메이션 4~5개 (4-4-2, 4-3-3, 4-2-3-1, 3-5-2, 5-3-2 중)
- 국면 6개 × 팀 설정 각 2~4개
- 역할 **약 12~16개** (포지션당 2~3)
- 개인 지시 5~6개 공통
- 트리거: **역할에 딸린 기본 트리거 ~10종, 켜기/끄기만**
- 시뮬: 3층 구조, 영향 맵, 조향, xG 슈팅, 단순 공 물리, 오프사이드, 파울(카드 단순)
- 벤치 소리치기 6개, 흥분도·경고·퇴장
- 하프타임 전체 수정·교체 3명
- 분석력 2단계 정보 차이
- 디버그 오버레이(영향 맵·트리거 라벨)
- 헤드리스 1,000경기 밸런스 테스트

### 확장 2 — "변태적 깊이"
- 역할 25~30개, 비대칭 빌드업 미리보기
- **트리거 편집기**(조건·행동 조합해 유저가 직접 만들기)
- 트리거 체인 시각화, 리플레이 "왜" 라벨
- 상대별 지시, 세트피스 루틴 편집(코너·프리킥)
- VAR, 쿨링브레이크 수정

### 확장 3
- 상대 AI 감독이 경기 중 전술 바꾸기(성격 기반)
- 선수 역할 숙련도·훈련 연계, 전술 친숙도
- 전술 프리셋 공유(파일)

---

## 7. 사용자와 같이 정할 질문 목록

각 항목: 선택지 / **추천**.

1. **MVP 역할 수**: (a) 8개(포지션당 1~2) (b) 12~16개 (c) 25개+ / **추천 (b)** — 포지션당 2~3개면 비대칭 조합이 이미 나온다.
2. **트리거를 유저에게 얼마나 열까**: (a) 역할에 고정, 안 보임 (b) 기본 트리거 켜기/끄기 (c) 조건·행동 블록으로 직접 조립하는 편집기 (d) (c) + 체인까지 / **추천: MVP (b), 확장 2에서 (c)~(d)**. 처음부터 편집기를 열면 튜닝 지옥 + 신규 유저 이탈.
3. **결과와 연출**: A안(시뮬이 곧 결과) vs B안(결과 먼저) vs 절충 / **추천 A + xG 확률 보정**. "전술이 진짜로 먹힌다"가 게임성의 전부라서.
4. **수비 포메이션 / 공격 형태 분리 표시**: 포메이션 하나만 고르고 공격 형태는 역할로 자동 생성 + 미리보기 (추천) vs 두 포메이션을 각각 직접 짜기(더 하드코어).
5. **벤치 소리치기 입력 방식**: (a) 라디얼 메뉴(휠) (b) 단축키 (c) 둘 다 / 3D 벤치에서 일어나는 애니메이션이 필요한지. 소리치기 중 경기 일시정지 없음이 SPEC 의도인지 확인. **추천 (c), 일시정지 없음**.
6. **명령 전달 지연·무시**: 거리·소음·카리스마로 지연·무시를 넣을까(현실감↑, 답답함↑) / **추천: 넣되 약하게, UI로 "전달됨" 표시**.
7. **테크니컬 에어리어 퇴장 후**: 관중석에서 하프타임 지시만 가능 vs 수석코치 대리(코치 능력 따라) vs 다음 경기 벤치 금지까지 / **추천: 경기 중엔 코치 대리 + 다음 1경기 벤치 금지**(리그 세션에 코치 대리 지휘 로직 있음).
8. **분석력 낮을 때 틀린 정보를 줄까**: 정보 적게만 (추천) vs 가끔 틀린 정보(긴장감, 대신 억울함).
9. **선수 능력치 체계**: 전술 시뮬이 쓸 선수 능력치 목록이 아직 없음. FM식 세분화(20개+) vs 간단(6~8개: 속도·체력·패스·드리블·마무리·수비·판단·공중) / **추천 간단 8개로 시작**, 트리거 인지에 '판단' 사용.
10. **경기 길이 vs 시뮬 속도**: 기본 5~8분이면 90분을 약 12~18배 압축. 선수 이동은 실제 속도로 보이게 하고 "덜 중요한 시간"을 건너뛸지(추천), 전체를 일정 배속으로 돌릴지.
11. **포메이션 MVP 목록**: 위 5개로 충분한지, 3백 계열을 MVP에 꼭 넣을지.
12. **세트피스 MVP 범위**: 기본 배치만(추천) vs 코너 루틴 2~3개 선택까지.
13. **상대 AI 감독**: MVP에서 상대가 경기 중 전술을 바꾸나(스코어 기반 단순 규칙) / 추천: 단순 규칙 2~3개만.
14. **역할 이름**: 실제 축구 용어 그대로(인버티드 풀백, 메짤라, 레지스타 — 실제 용어라 문제없음, 추천) vs 우리말 풀이(안으로 들어오는 풀백) vs 둘 다(이름 + 한 줄 설명).
15. **LimboAI 도입 여부**: 팀 두뇌·공 가진 선수 판단을 BT/HSM 애드온으로 vs 순수 GDScript 상태기계 / 추천: MVP는 순수 GDScript(규칙 수 적음), 판단 트리가 커지면 LimboAI.
