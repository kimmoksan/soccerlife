# soccerlife 선수 시스템 설계 v1.0

> 2026-12-03 선수 시스템 담당 작성. v0.1 제안을 사용자가 검토해서 **v1.0으로 확정**했다(총괄 세션 경유). v1.2 (2026-12-04): 역할 69개 가중치 전체 확정(§4.3). v1.1: 남은 질문 4개 확정(실제 국적·1군 25명·면담 하루 3명·수수료는 사는 구단). ✅ = 사용자가 확정한 것. ✅가 없는 수치·공식은 구현 시작값이라 플레이해 보고 조정한다.
> SPEC 연결: `SPEC.md` 4.7(선수·피로·이적), 4.6(경기·전술), 4.3(감독 능력치·성격). 전술 용어(국면·역할·트리거·영향 맵·선수 두뇌)는 `docs/TACTICS.md`를 따른다. **능력치 목록과 RoleDef `weights` 형식은 이 문서가 기준**이다(TACTICS §3.7은 이 문서에 맞춘다).
> 원칙: 상업 게임은 "세부 능력치 + 숨은 잠재력 + 역할 적합도" 같은 **개념만** 참고. 능력치 이름·묶음·수치·문구는 실제 축구·스포츠 과학 용어로 새로 짓는다.

## 0. 확정된 결정 ✅
| # | 항목 | 결정 |
|---|---|---|
| 1 | 능력치 표시 | **등급 S~E + 막대**, 숫자는 설정에서 켜는 옵션. 내부값 0~100 |
| 2 | 능력치 수 | **54개**(필드 45 + GK 9)로 늘림. 약발·기술 세분, 정신 세분(팀워크·용기·결단력·집중력·선도력 등), 신체 세분(균형·회복력·체격), 수비 세분(마크·서서/슬라이딩 태클·가로채기 등). **기본 화면은 간단 요약, 누르면 전체가 펼쳐짐.** 전 능력치에 시뮬 연결 |
| 3 | 숨은 값 | 숨기고 **범위**로 보여줌, 스카우트로 좁혀짐. 틀린 정보 없음 |
| 4 | 잠재력 | 3과 같이 **범위**(별) 표시 |
| 5 | 부상 빈도 | **현실보다 약간 적게** (주 2경기 강팀 시즌 결장 부상 약 15건) |
| 6 | 훈련 | **자동 스케줄 + 날짜별 강도·주제 + 개인 관리** |
| 7 | 스태프·시설 | 수준은 피로·부상·성장에 반영, **고용·해고는 2차** |
| 8~10 | 계약·협상 | **현실 협상처럼 1차부터 전부**: 역할 약속, 역제안+협상력, 임대(사서 바로 원 소속팀/다른 팀에 1년 임대 포함), 바이아웃, 바이백, 우선협상권, 선수 트레이드(스왑), 에이전트(대리 협상·수수료) |
| 11 | 보드진 모드 | 권한 3단계 + 스카우트 한도 |
| 12 | 선수 성격 | 6축(프로의식·야망·충성·멘탈 안정·자존심·리더십) |
| 13 | 면담 | **둘 다, 1차부터**: 메뉴 탭으로 바로 처리 + 훈련장에서 직접 걸어가 대화. **하루 행동 시간은 안 쓰고, 대신 하루 최대 3명** |
| 14 | 유스 | 여름 휴식기 1주차에 구단당 8~12명, 유스 리그 없음 |
| 15 | 외국인·홈그로운 | 1차엔 제한 없음 |
| 16 | 선수 외형 | 데이터(키·체중·피부·머리 등)로 파라미터 생성 |
| 17 | 국적·이름 | **실제 나라 국적 전부 사용**(리그 8개국도 실제: 잉글랜드·스페인·독일·이탈리아·프랑스·터키·포르투갈·네덜란드). 선수 이름은 **실제 나라별 이름 풍**으로 짓되 실존 선수 이름은 피한다. 감독은 유저가 직접 만든다(국적·이름·외모) |
| 19 | 1군 등록 | **최대 25명**(21세 이하 제외) |
| 20 | 에이전트 수수료 | **사는 구단**이 낸다 |
| 18 | 메모리 구조 | 묶음 배열(Packed*Array) |

---

## 1. 리서치 요약

### 1.1 선수 평가 체계 — 실제 축구는 어떻게 나누나
- 잉글랜드 FA의 **4코너 모델**: 기술·전술 / 신체 / 심리 / 사회 4영역으로 선수를 평가·육성. 프리미어리그 유스 체계(EPPP)의 틀이기도 하다. → 우리 능력치 묶음(기술·정신·신체 + 성격)의 근거.
- 스카우트·코치는 신체보다 **판단력·심리(코치 받아들이는 태도, 자신감, 멘탈)** 를 더 중시한다는 조사가 반복해서 나온다. → 정신 능력치가 시뮬에서 "보이는 차이"를 만들어야 한다(§3).
- 숙련 선수는 **예측·판단이 더 정확하고 시선 탐색이 효율적**이다. 고개 돌려 주변 보기(스캐닝)는 중앙 미드·센터백이 가장 많이, 공격수가 가장 적게 한다(Jordet). 다만 실험실 테스트 점수가 실제 경기력을 잘 예측하지는 못했다는 연구도 있다. → "시야/예측"은 시뮬 안에서 **인지 범위·반응 지연**으로 직접 구현하는 게 맞다(시험 점수가 아니라 행동으로).
- 출처: [PMC – 유스 스카우트가 보는 핵심 속성](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5395184/), [PMC – 재능 발굴 다영역 리뷰](https://pmc.ncbi.nlm.nih.gov/articles/pmc9611883), [Springer – 축구 재능 발굴 방법론 리뷰](https://link.springer.com/article/10.1007/s40279-019-01113-w), [PMC – Jordet 외, EPL 선수 스캐닝](https://pmc.ncbi.nlm.nih.gov/articles/PMC7573254), [LJMU – Roca, 숙련도별 예측·판단](https://researchonline.ljmu.ac.uk/6109/1/555808.pdf), [Frontiers – 지각·인지 테스트 vs 실제 경기력](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.553813/pdf)

### 1.2 피로·회복
- 경기 후 회복: 스프린트 같은 수행력은 **48~72시간**이면 대체로 돌아오지만, 근손상 지표(CK)·햄스트링 근력·근육통은 **72시간 뒤에도 남아 있다**(메타분석). 축구는 다른 팀 스포츠보다 회복이 더 오래 걸린다.
- 경기 다음 날 **회복 훈련(가벼운 활동)** 이 근육통·CK 회복을 앞당긴다는 실험도 있다.
- 주간 훈련 구조(마이크로사이클): 경기 다음 날(MD+1)은 뛴 선수 회복 / 안 뛴 선수는 경기 대체 훈련, 경기 전날(MD-1)은 가볍게 전술·세트피스. 경기 간격이 3~4일이면 훈련일이 1~2일밖에 없어 **강도 높은 훈련을 넣을 수가 없다**.
- 출처: [PubMed – 경기 피로 메타분석(Silva 2018)](https://pubmed.ncbi.nlm.nih.gov/29098658/), [BMJ Open SEM – 팀 스포츠 회복 리뷰](https://bmjopensem.bmj.com/content/4/1/e000264), [Sports 2022 – 72시간 회복](https://pmc.ncbi.nlm.nih.gov/articles/PMC9610486), [Biology of Sport – 과밀 일정 마이크로사이클](https://www.termedia.pl/Characterizing-microcycles-workload-when-combining-two-days-r-nstructure-within-single-training-sessions-during-congested-fixtures-r-nin-an-elite-male-soccer-team,78,51821,1,1.html), [PMC – 출전 시간별 MD+1 훈련](https://pmc.ncbi.nlm.nih.gov/articles/PMC8919886), [Firstbeat – 주간 구조](https://firstbeat.com/en/blog/micro-cycle-periodization-in-soccer-how-to-structure-the-game-week)

### 1.3 부상
- UEFA 엘리트 구단 부상 연구(Ekstrand): 전체 약 **8건/1,000시간**, 경기 중이 훈련보다 훨씬 높음(**27.5 vs 4.1건/1,000시간**, 2001~08). 햄스트링이 가장 흔한 부상(최근 전체의 약 24%)이고 경기 중 발생률이 훈련의 약 9배. 전체 부상률은 해마다 줄었지만 **근육 부상은 줄지 않았다**.
- **일정 과밀**: 같은 연속 경기 구간 안에서 경기 부담이 크면 근육 부상률이 오르고, 이어지는 구간의 훈련 인대 부상도 오른다(Bengtsson 2013). 한 구단 연구에서는 2경기 과밀 구간과 3경기 구간 마지막 경기에서 부상 위험이 높았다(Carling 2015). 반대로 차이가 없다는 연구도 있다.
- **급성:만성 부하 비율(ACWR)**: 최근 1주 부하 ÷ 최근 4주 평균 부하. 비율이 높을수록 부상과 연관된다는 결과가 많지만, "안전한 구간(스윗 스팟)"은 확인되지 않았고 지표 자체에 대한 방법론 비판도 있다. → 게임에서는 "갑자기 많이 뛰면 위험"이라는 **직관을 표현하는 장치**로만 쓴다(정밀 의학 모델이라고 주장하지 않음).
- 출처: [BJSM – UEFA 부상 연구 2001~08](https://bjsm.bmj.com/content/early/2009/06/23/bjsm.2009.060582.full.pdf), [BJSM – 햄스트링 13시즌](https://bjsm.bmj.com/content/50/12/731.full), [PMC – 햄스트링 24%(2001~2022)](https://pmc.ncbi.nlm.nih.gov/articles/PMC9985757), [PMC – 18시즌 부상 추세](https://pmc.ncbi.nlm.nih.gov/articles/PMC8458074), [PubMed – Bengtsson 2013 일정 과밀](https://pubmed.ncbi.nlm.nih.gov/23851296/), [Carling 2015 BJSM](https://knowledge.lancashire.ac.uk/id/eprint/14080/1/Injury%20match%20congestion%20bjsports-2015.pdf), [PubMed – 주 2경기 수행력·부상률(Dupont 2010)](https://pubmed.ncbi.nlm.nih.gov/20400751/), [PubMed – ACWR 메타분석 2025](https://pubmed.ncbi.nlm.nih.gov/41029871/), [PMC – 프로 축구 부하·부상 체계적 리뷰](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9602492/), [PMC – 스윗 스팟은 있나(프랑스 엘리트)](https://pmc.ncbi.nlm.nih.gov/articles/PMC7485291/), [PMC – ACWR 베이지안 비판](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9572878/)

### 1.4 성장·노화
- 필드 플레이어 전성기는 대략 **25~28세**. **골키퍼·센터백은 늦게 오르고 31세 무렵까지** 유지, **윙어는 가장 일찍 오르고 일찍 떨어진다**. 수비수는 나이에 따른 곡선 자체가 완만하다.
- 신체 능력(스프린트·고강도 활동)이 먼저 떨어지고, 경험·판단 계열은 늦게까지 유지된다(신체 노화 곡선 연구). 다만 "잘 늙은 선수만 남아서 곡선이 좋아 보이는" 생존 편향이 있다.
- **상대 나이 효과(RAE)**: 유스 아카데미는 1~3월생이 10~12월생보다 수 배 많다. 조숙한 선수가 뽑히고 늦게 크는 선수는 떨어져 나간다 → 아카데미가 잠재력 있는 선수를 놓친다. 성숙도와 생일은 따로 작동한다.
- 출처: [ESPN – 포지션별 나이 곡선](https://global.espn.com/football/story/_/id/37467220/soccer-age-curves-show-goalkeepers-central-defenders-peak-latest), [Frontiers – UCL 포지션별 전성기](https://www.doi.org/10.3389/fpsyg.2019.00076), [J. Sports Analytics – 포지션별 전성기](https://journals.sagepub.com/doi/full/10.3233/JSA-160021), [PMC – 엘리트 축구 신체 노화 곡선](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12551122/), [LJMU – 유럽 아카데미 RAE](https://researchonline.ljmu.ac.uk/id/eprint/26397/1/The%20absence%20of%20changes%20in%20the%20relative%20age%20effect%20present%20an%20opportunity%20for%20lower%20income%20soccer%20clubs%20to%20be%20more%20efficient%20than%20Europes%20elite.pdf), [Leeds Beckett – 상대 나이와 성숙도 선발 편향](https://eprints.leedsbeckett.ac.uk/id/eprint/9001/7/RelativeAgeAndMaturationSelectionBiasesInAcademyFootballAM-HILL.pdf), [PMC – U-15 RAE·신체](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12258587/)

### 1.5 이적·계약
- 이적료 모델(CIES): 핵심 변수는 **남은 계약 기간**(이적료는 사실상 계약 파기 보상금), **나이**(재판매 가치·남은 전성기), 경기력·출전, 국가대표, **사고파는 구단의 재정력**. 이 변수들로 이적료 차이의 약 85%를 설명한다고 주장(반론도 있음).
- **보스만 판결(1995)**: 계약이 끝나면 이적료 없이 이동. 계약 **6개월 이하** 남으면 다른 구단과 사전 계약 가능. 그래서 구단들은 계약을 길게(약 5년) 맺어 피해 간다.
- **FIFA 임대 규정(2022~)**: 임대 최소 "두 이적 창 사이", **최대 1년**, 재임대 금지, 국제 임대는 구단당 들어오고 나가는 것 각각 **최대 6명**(2024/25부터), **21세 이하·자체 육성 선수는 예외**. 국내 임대는 각 협회가 맞춰 감.
- 재정: UEFA **스쿼드 비용 규정** — 연봉+이적료+에이전트 비용이 매출의 **70% 이하**(2025/26부터). 유럽 구단 평균 연봉/매출은 약 47% 수준, 상위 구단 사이에서도 32~70%로 차이가 크다.
- 이적 동기: 연봉 차이, 받아 줄 확률, 친구·인맥, 현 구단 불만, 새 구단 명성(이동 의향 연구). **출전 시간**이 선수 가치·이동 이유로 반복해서 나온다. 임대 적응에는 위치(도시), 훈련 질, 생활 지원, 팬·경기장 규모, 선택권이 영향.
- 출처: [CIES – 이적 가치 모델](https://football-observatory.com/IMG/sites/mr/mr53/en/), [MDPI – 글로벌 이적료 결정요인](https://mdpi.com/2227-7072/12/3/93), [Wikipedia – 보스만 판결](https://wikiwand.com/en/Bosman_rule), [Goal – 자유 이적 설명](https://www.goal.com/en/news/free-transfer-football-bosman-ruling-explained/blt911adb4c29331153), [FIFA – 새 임대 규정](https://inside.fifa.com/organisation/media-releases/fifa-to-introduce-new-loan-regulations), [FIFA – 임대 규정 해설](https://digitalhub.fifa.com/m/785652de48694c8c/original/Explanatory-Notes-on-the-New-Loan-Provisions-in-the-Regulations-on-the-Status-and-Transfer-of-Players.pdf&ved=2ahUKEwjmqvGnuuf5AhWxhc4BHT74A-kQFnoECBMQAQ&usg=AOvVaw1dJ0y7P0LOi3xXWAPMOdbM), [ESPN – 임대 상한](https://www.espn.com/soccer/soccer-transfers/story/4574365/fifa-set-to-cap-number-of-loan-transfers-from-next-season-to-prevent-player-hoarding), [UEFA – 클럽 재정 리포트](https://www.uefa.com/news-media/news/028a-1a2fad734da9-ea895f3058dc-1000--club-finance-report-highlights-record-revenue/), [UEFA ECFIL 2025](https://ecfil.uefa.com/2025), [Fruchart – 선수 이동 의향 연구](https://www.uv.es/revispsi/articulos3.12/2_Fruchart.pdf), [Glos – 임대와 적응](https://www.glos.ac.uk/content/how-loan-moves-can-impact-on-footballers-match-performance/), [FIFPRO 2016 고용 보고서](https://www.fifpro.org/media/difl314u/2016-fifpro-global-employment-report.pdf)

### 1.6 성격·사기·감독과의 관계
- 엘리트 축구 선수는 일반인보다 **성실성·외향성·개방성**이 높았다(카롤린스카, 브라질·스웨덴). 팀 스포츠에서는 성실성·외향성이 주요 성격으로 꼽히지만, 효과 크기·방향은 연구마다 다르다.
- 감독의 **자율성 지지**(선택권 주기, 이유 설명)는 기본 욕구 충족 → 헌신으로 이어지고, **위협·통제형 보상**은 반대로 작용한다. 자율적 동기는 팀 응집력(과제·사회)을 올리고, 통제된 동기는 낮춘다(브라질 프로 선수). 동료 지지도 감독만큼 중요하다.
- → 감독 **공감**(마음 읽기·자율성 지지)과 **카리스마**(존중·통제력), 감독 성격 **엄격↔온화**가 선수 성격과 맞물려 결과가 달라지게 하는 근거.
- 출처: [KI – 좋은 축구 선수의 성격](https://news.ki.se/good-footballers-are-quick-witted-but-not-always-agreeable), [PMC – 빅5와 경기력 리뷰](https://pmc.ncbi.nlm.nih.gov/articles/PMC10756238), [PMC – 팀 스포츠 남성 빅5](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8175891/), [PMC – 코치 자율성 지지·통제와 헌신](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8394926/), [Redalyc – 동기와 팀 응집력(브라질 프로)](https://www.redalyc.org/pdf/3010/301042304001.pdf), [Purdue – 코치·동료와 동기](https://docs.lib.purdue.edu/dissertations/AAI10160093)

---

## 2. 설계 원칙

1. **능력치는 시뮬의 손잡이다.** 모든 능력치는 3D 시뮬에서 **눈에 보이는 행동 차이 1개 이상**을 만든다(§3 표의 "시뮬 연결"). 연결이 없는 능력치는 만들지 않는다.
2. **전술 = 하고 싶은 것, 능력치 = 할 수 있는 것** (TACTICS §3.7). 역할·트리거는 "무엇을"을, 능력치는 "얼마나 잘·빨리·자주"를 정한다.
3. **같은 데이터, 두 해상도.** 내 경기는 세부 능력치 전부로 3D 시뮬, 나머지 경기는 같은 선수 데이터를 요약한 팀 전력으로 결과만 계산.
4. **정보는 숨기되 거짓말은 안 한다** ✅ (분석력 원칙과 같음). 모르는 값은 **범위**, 스카우트·관찰이 쌓이면 좁아진다. 정답은 항상 범위 안.
5. **많이 만들고, 적게 보여준다** ✅. 능력치 54개는 기본 화면에 다 나오지 않는다. 그룹 등급 → 핵심 몇 개 → 전체, 세 층으로 펼친다(§10).

---

## 3. 능력치 ✅ (54개)

### 3.1 스케일 ✅
- 내부값 **0~100 정수**(1바이트). 1부 평균 주전 대략 60~70, 세계 최고급 85+.
- 화면: **등급 문자 + 막대** — S 85+ / A 75+ / B 65+ / C 55+ / D 45+ / E 그 아래. 숫자는 설정 옵션.

### 3.2 그룹 구성
| 그룹 | 개수 | 누가 쓰나 |
|---|---|---|
| 공격 기술 | 12 | 필드 |
| 세트피스 | 3 | 필드 (키커) |
| 수비 | 7 | 필드 |
| 정신 | 14 | 전원 (GK 포함) |
| 신체 | 9 | 전원 |
| 골키퍼 | 9 | GK |
| **합계** | **54** | 필드 선수 화면 45개, GK 화면 32개(GK 9 + 정신 14 + 신체 9) |

- `id`는 코드·세이브·RoleDef `weights`에서 쓰는 키(영문 snake_case). 배열 인덱스는 이 표 순서(0~53)로 고정하고, 새 능력치는 **뒤에만 추가**(세이브 호환).
- "시뮬 연결" 열의 층: **선수 두뇌**(4~10Hz 의사결정) / **몸**(60Hz 조향) / **판정**(확률표·xG) / **팀**(팀 두뇌·명령 전달) — TACTICS §4.

### 3.3 공격 기술 (12)
| # | id | 능력치 | 뜻 | 시뮬 연결 |
|---|---|---|---|---|
| 0 | `first_touch` | 첫 터치 | 받는 순간 공을 원하는 곳에 두기 | 판정: 받은 뒤 공이 튀는 거리·방향 오차. 나쁜 터치는 상대 **압박 트리거**("나쁜 첫 터치") 발동 |
| 1 | `short_pass` | 짧은 패스 | 25m 이내 정확도·세기 | 판정: 각도·세기 오차 / 선수 두뇌: 좁은 틈 짧은 패스를 후보에 넣는 허용치 |
| 2 | `long_pass` | 긴 패스 | 사이드 체인지·롱볼 | 판정: 거리 비례 낙하 지점 오차 / 선수 두뇌: 긴 패스 후보 최대 거리 |
| 3 | `through_pass` | 스루 패스 | 수비 사이·뒤로 찔러주기(무게·타이밍) | 판정: 침투하는 동료와 만나는 지점 오차, 수비수 발에 걸릴 확률 / 선수 두뇌: 라인 사이·뒤 패스 후보 허용 |
| 4 | `crossing` | 크로스 | 측면에서 박스로 | 판정: 낙하 지점 오차, 낮은/높은/컷백별 보정 |
| 5 | `dribbling` | 드리블 | 몰고 가기·제치기 | 몸: 공 소유 중 속도 감소율 / 판정: 1대1 돌파 성공 |
| 6 | `shielding` | 볼 키핑 | 등지고·압박 속에서 공 지키기 | 판정: 등지고 받을 때 소유 유지 확률(근력·체격·균형과 곱). 상대 압박 트리거 "등지고 받음"을 버텨냄 |
| 7 | `finishing` | 마무리 | 박스 안 슈팅 정확도 | 판정: 같은 위치 xG ×0.7~1.3 |
| 8 | `long_shot` | 중거리 슛 | 박스 밖 슈팅·킥 파워 | 판정: 박스 밖 xG 보정, 공 초속 / 선수 두뇌: 중거리 슈팅을 고려하는 거리 |
| 9 | `heading` | 헤더 | 머리로 정확히 보내기 | 판정: 헤딩 슈팅·클리어 방향 오차 (닿느냐는 점프·체격·위치) |
| 10 | `technique` | 테크닉 | 어려운 공 처리·발리·감아차기 | 판정: 높게·빠르게 온 공 처리 성공, 발리·감아차기 xG 보정 |
| 11 | `weak_foot` | 약발 | 반대발 능숙도 | 판정: 약발 사용 시 패스·슈팅 오차 배수(×1.0~2.0) / 선수 두뇌: 주발로 고쳐 잡는 시간(낮을수록 자주) → 상대 압박 트리거 "약발 쪽 터치" |

### 3.4 세트피스 (3)
| # | id | 능력치 | 시뮬 연결 |
|---|---|---|---|
| 12 | `free_kick` | 프리킥 | 판정: 직접 프리킥 xG 보정, 간접 프리킥 낙하 지점 오차 |
| 13 | `corner` | 코너킥 | 판정: 코너 낙하 지점 오차(니어·파·숏 루틴별, TACTICS 세트피스) |
| 14 | `penalty` | 페널티킥 | 판정: PK 성공률(침착·큰 경기와 곱) |

### 3.5 수비 (7)
| # | id | 능력치 | 뜻 | 시뮬 연결 |
|---|---|---|---|---|
| 15 | `marking` | 마크 | 맡은 상대에게 붙어 있기 | 선수 두뇌: 맨마킹 대상과 거리 유지·이탈 확률 (트리거 이벤트 "맨마커가 나를 놓침"의 발생 확률을 낮춤) |
| 16 | `interception` | 가로채기 | 패스길에 발 뻗어 끊기 | 판정: 패스 궤적에 닿는 범위·끊기 성공 (예측은 "미리 움직이기", 가로채기는 "닿았을 때 끊기") |
| 17 | `standing_tackle` | 서서 태클 | 선 채로 공만 뺏기 | 판정: 성공 / 파울 / 제침 비율 |
| 18 | `sliding_tackle` | 슬라이딩 태클 | 미끄러지며 뺏기 | 판정: 도달 거리 + 성공 / 파울 / 카드(위험 큼) / 선수 두뇌: 슬라이딩을 선택지에 넣는 허용치 |
| 19 | `blocking` | 블로킹 | 슈팅·크로스를 몸으로 막기 | 판정: 블록 성공(몸 크기·반응), 시도 여부는 용기와 곱 |
| 20 | `def_positioning` | 수비 위치 | 수비 때 서야 할 곳 | 선수 두뇌: 수비 국면 목표 칸 선택 오차(영향 맵 점수 노이즈), 라인 맞추기(오프사이드 트랩) 정확도 |
| 21 | `press_technique` | 압박 기술 | 각도 잡아 몰기·패스길 지우기 | 선수 두뇌: 압박 접근 각도·커버 섀도 정확도, 상대를 사이드로 모는 정도 (활동량은 "뛰느냐", 이건 "잘 막느냐") |

### 3.6 정신 (14)
| # | id | 능력치 | 뜻 | 시뮬 연결 |
|---|---|---|---|---|
| 22 | `vision` | 시야 | 주변을 얼마나 넓게 보나 | 선수 두뇌: 패스 후보 평가 **반경·시야각·후보 수**(3~8명). 낮으면 반대편 빈 동료를 못 봄 |
| 23 | `decisions` | 판단 | 보이는 선택지 중 좋은 걸 고르기 | 선수 두뇌: 행동 선택 무작위성(softmax 온도) |
| 24 | `anticipation` | 예측 | 다음 장면을 미리 읽기 | 선수 두뇌: **트리거 인지 지연**(0.1~0.6초)·인지 실패 확률, 상대 패스길 반응 |
| 25 | `off_ball` | 공격 움직임 | 공 없을 때 빈 공간 찾기 | 선수 두뇌: 공격 국면 목표 칸 오차, 침투 타이밍(오프사이드 회피) |
| 26 | `creativity` | 창의성 | 남들이 안 보는 선택 | 선수 두뇌: 고위험·고보상 후보(로빙 스루, 힐패스, 개인기)를 후보에 넣는 빈도 (판단은 "고르는 질", 창의성은 "후보의 폭") |
| 27 | `concentration` | 집중력 | 90분 내내 실수 없이 | 선수 두뇌: 경기 시간·체력 저하에 따른 실수 확률 증가(마크 놓침, 라인 이탈)를 완화 |
| 28 | `composure` | 침착 | 압박 속에서 흔들리지 않기 | 판정: 압박 강도·사기에 따른 성공률 감소폭 완화 |
| 29 | `determination` | 결단력 | 끝까지 포기 안 하기 | 판정·선수 두뇌: 지고 있을 때·막판 10분 수행 저하 완화, 활동량 유지. 재활 속도 소폭 |
| 30 | `bravery` | 용기 | 몸을 던지기 | 선수 두뇌: 헤더 경합·블로킹·슬라이딩을 **시도할** 확률 (부상 위험도 같이 감수) |
| 31 | `teamwork` | 팀워크 | 동료와 맞춰 움직이기 | 선수 두뇌: **동료가 발동시킨 트리거**(actor가 동료)에 반응해 연계 행동을 수행할 확률, 패스 vs 개인 플레이 선호 보정 |
| 32 | `work_rate` | 활동량 | 계속 뛰려는 의지 | 선수 두뇌: 압박 점프·복귀 런·역압박을 실제로 수행할 확률 |
| 33 | `discipline` | 규율 | 감독 지시를 따르기 | 선수 두뇌: **감독 지시**(개인 지시·소리치기) 준수 확률 vs 즉흥. 소리치기 무시 확률(카리스마와 곱) — 팀워크는 동료와의 연계, 규율은 감독과의 약속 |
| 34 | `aggression` | 공격성 | 경합에 거칠게 들어가기 | 판정: 경합·태클 적극성, 파울·카드 성향, 압박 첫 접촉 강도 |
| 35 | `leading` | 선도력 | 경기장 안에서 동료를 지휘 | 팀: 반경 안 동료 침착·집중 +보정, **감독 명령 중계**(멀리 있는 선수에게 전달 지연 감소 — TACTICS 명령 전달 모델), 수비 라인 정렬(오프사이드 트랩) 보정. *성격 축 '리더십'은 라커룸 영향력이고, 선도력은 경기 중 지휘 기술* |

### 3.7 신체 (9)
| # | id | 능력치 | 시뮬 연결 |
|---|---|---|---|
| 36 | `acceleration` | 가속 | 몸: 최대 가속도 (3.5~6.5 m/s²) |
| 37 | `top_speed` | 최고 속도 | 몸: 최고 속도 (7.0~9.6 m/s, 공 없을 때) |
| 38 | `agility` | 민첩 | 몸: 회전 속도·방향 전환 감속 |
| 39 | `balance` | 균형 | 판정: 접촉 후 넘어짐 저항, 드리블 중 부딪혀도 공 유지 |
| 40 | `strength` | 근력 | 판정: 어깨 싸움·등지고 버티기·공중 경합 승률 |
| 41 | `physique` | 체격 | **키·체중에서 계산되는 값**(따로 굴리지 않음). 판정: 경합 질량, 블로킹 면적. 화면엔 등급으로 보여 줌 |
| 42 | `jumping` | 점프 | 몸: 공중볼 도달 높이 = 키 + 점프 |
| 43 | `stamina` | 지구력 | 경기 중 체력 소모율, 경기 후 컨디션 소모량(§5.2) |
| 44 | `recovery` | 회복력 | 경기 후 하루 회복량 ×0.9~1.1(§5.3), 경기 중 데드볼 시간에 체력 소폭 회복 |

### 3.8 골키퍼 (9)
| # | id | 능력치 | 시뮬 연결 |
|---|---|---|---|
| 45 | `reflexes` | 반사 신경 | 판정: 슈팅 선방(공 속도·거리 대비 반응) |
| 46 | `handling` | 핸들링 | 판정: 잡기 vs 쳐내기, 리바운드 확률 |
| 47 | `one_on_one` | 1대1 | 판정: 나오는 타이밍·각 좁히기, 1대1 선방 |
| 48 | `aerial_command` | 공중 장악 | 선수 두뇌: 크로스에 나올지 판단 / 판정: 처리 성공(체격·점프와 곱) |
| 49 | `gk_positioning` | 골문 위치 | 판정: 슈팅 순간 각도 선점 보정 |
| 50 | `sweeping` | 스위퍼 범위 | 선수 두뇌: 라인 밖으로 나오는 범위·판단(스위퍼키퍼 역할) |
| 51 | `penalty_saving` | 페널티 선방 | 판정: PK 방향 읽기 |
| 52 | `distribution` | 짧은 배급 | 판정: 발밑·손 배급 정확도(빌드업 골키퍼 역할) |
| 53 | `long_kick` | 롱킥 | 판정: 골킥·펀트 거리·정확도 |

### 3.9 신상·숨은 값
| 값 | 공개 | 쓰임 |
|---|---|---|
| 주발(왼/오/양) | 공개 | 약발 능력치와 같이 |
| 키·체중 | 공개 | 체격 계산, 공중볼, 3D 외형 |
| 국적(1~2개) | 공개 | 이적 선호(감독·동료와 같은 국적·언어), 면담 보너스(§8.4) |
| 잠재력(0~100) | **범위(별)** ✅ | 성장 상한 |
| 부상 내성 | 숨김 → 팀닥터·시간으로 범위 | 부상 확률 ×0.6~1.6 |
| 기복 | 숨김 → 경기 수 쌓이면 범위 | 경기마다 수행 보정 폭 |
| 큰 경기 | 숨김 → 범위 | 결승·더비·대륙대회에서 침착 보정 |
| 성숙 시기 | 숨김 | 유스 조숙형/만숙형(§6.3) |
| 성격 6축 | 공감·면담으로 서서히 ✅ | §8 |

### 3.10 포지션 숙련과 역할 숙련
- **포지션 숙련** 0~100: GK / CB / FB(좌·우) / WB(좌·우) / DM / CM / AM / W(좌·우) / ST = 12칸. 주 포지션 90~100, 부 포지션 60~85, 낯선 곳 20~40.
- **역할 숙련** 0~100: TACTICS 역할(약 45개)마다. 그 역할로 뛴 시간·훈련(전술 주제)으로 오름, 감독 '선수 육성'이 속도 배수. 처음엔 포지션이 같은 역할끼리 비슷하게 시작.
- 적용: 시뮬에서 **판단·예측·공격 움직임·수비 위치·팀워크**에만 곱한다(낯선 자리여도 빠른 건 빠르다).

---

## 4. 역할 적합도와 전력

### 4.1 RoleDef `weights` 형식 ✅ (TACTICS §3.3 RoleDef에 추가)
```
RoleDef "inverted_fullback"
  slot_types: [FB_L, FB_R, WB_L, WB_R]
  phases: ...           (TACTICS 그대로)
  on_ball: ...
  tags: [...]
  weights:              # 능력치 id → 1(보조) / 2(중요) / 3(핵심). 0은 적지 않음
    short_pass: 3, decisions: 3, def_positioning: 3,
    vision: 2, first_touch: 2, composure: 2, teamwork: 2,
    acceleration: 1, standing_tackle: 1, interception: 1
```
- JSON에서는 `"weights": {"short_pass": 3, ...}`. 키는 §3 `id`만 허용(로드 때 검사, 모르는 키는 에러).
- 역할 하나에 **핵심 3~4개 / 중요 3~5개 / 보조 2~5개** 권장 — 너무 많이 적으면 모든 역할이 비슷해진다.
- 화면에서 선수 상세를 "이 역할 기준"으로 볼 때 핵심·중요 능력치에 표시가 붙는다(§10.3).

### 4.2 적합도 계산
```
적합도(선수, 역할, 슬롯) =
    Σ (weights[id] × 능력치[id]) / Σ weights[id]      ← 0~100
  × (0.6 + 0.4 × 포지션 숙련/100)
  × (0.85 + 0.15 × 역할 숙련/100)
```
- **종합(OVR)** = 주 포지션에서 가장 높은 역할 적합도. 목록·검색·AI 판단용 한 숫자.
- 캐시: 주 1회 성장 처리 때 선수별 **상위 역할 3개 + OVR**만 저장. 내 팀은 화면 열 때 전부 계산(25명 × 45역할, 순간).

### 4.3 역할 가중치 전체 ✅ (69개 = 45 + ★ v1.2 추가 24개, TACTICS §3.3 역할 목록 순서)
| 슬롯 | 역할 | 핵심(3) | 중요(2) | 보조(1) |
|---|---|---|---|---|
| GK | 전통 골키퍼 | reflexes, handling, gk_positioning | aerial_command, long_kick, concentration, jumping | penalty_saving, one_on_one, physique |
| GK | 스위퍼키퍼 | gk_positioning, sweeping, one_on_one | reflexes, distribution, decisions, acceleration | composure, short_pass |
| GK | 빌드업 골키퍼 | distribution, composure, reflexes | short_pass, first_touch, decisions, gk_positioning | vision, long_kick, weak_foot |
| CB | 스토퍼 | standing_tackle, aggression, marking | heading, strength, acceleration, anticipation | bravery, jumping |
| CB | 커버 CB | def_positioning, anticipation, concentration | top_speed, interception, marking, decisions | heading, acceleration, composure |
| CB | 볼 플레잉 CB | short_pass, def_positioning, composure | long_pass, vision, interception, standing_tackle | heading, strength, through_pass, first_touch |
| CB | 운반형 CB | dribbling, def_positioning, composure | short_pass, acceleration, first_touch, decisions | balance, strength, through_pass |
| CB | 사이드 CB (3백) | def_positioning, standing_tackle, short_pass | dribbling, acceleration, stamina, marking | crossing, work_rate, first_touch |
| CB | 리베로 | def_positioning, vision, composure | anticipation, short_pass, long_pass, decisions | dribbling, first_touch, leading |
| CB | 미드필드 CB ★ | short_pass, composure, def_positioning | first_touch, decisions, interception, vision | standing_tackle, teamwork, agility |
| CB | 라인 리더 CB ★ | def_positioning, leading, anticipation | concentration, interception, decisions, acceleration | heading, composure, standing_tackle |
| CB | 박스 수비 CB ★ | heading, blocking, concentration | strength, jumping, marking, bravery, def_positioning | physique, aggression, sliding_tackle |
| CB | 대인 수비 CB ★ | marking, standing_tackle, acceleration | strength, aggression, agility, top_speed, concentration | anticipation, heading |
| FB | 수비형 풀백 | marking, standing_tackle, def_positioning | concentration, acceleration, interception, discipline | heading, strength |
| FB | 공격형 풀백 | crossing, stamina, acceleration | work_rate, top_speed, dribbling, off_ball, standing_tackle | def_positioning, teamwork |
| FB | 인버티드 풀백 | short_pass, decisions, def_positioning | vision, first_touch, composure, teamwork | acceleration, standing_tackle, interception |
| FB | 스리백 풀백 | def_positioning, standing_tackle, marking | strength, heading, concentration, short_pass | composure, interception |
| FB | 언더랩 풀백 | off_ball, acceleration, stamina | short_pass, dribbling, decisions, work_rate | crossing, first_touch, teamwork |
| FB | 플레이메이킹 풀백 ★ | crossing, long_pass, vision | through_pass, stamina, first_touch, technique | free_kick, def_positioning, decisions |
| FB | 자유형 풀백 ★ | short_pass, teamwork, stamina | first_touch, creativity, off_ball, decisions | dribbling, def_positioning, work_rate |
| WB | 윙백 | stamina, crossing, work_rate | acceleration, top_speed, dribbling, standing_tackle, def_positioning | off_ball, teamwork |
| WB | 인버티드 윙백 | short_pass, stamina, decisions | first_touch, work_rate, vision, def_positioning | acceleration, teamwork, interception |
| WB | 수비형 윙백 | def_positioning, marking, stamina | standing_tackle, acceleration, concentration, work_rate | crossing, heading |
| WB | 공격형 윙백 ★ | crossing, acceleration, dribbling | stamina, top_speed, off_ball, work_rate | finishing, standing_tackle, first_touch |
| WB | 플레이메이킹 윙백 ★ | crossing, long_pass, vision | stamina, through_pass, first_touch, short_pass | technique, def_positioning, work_rate |
| DM | 앵커 | def_positioning, interception, concentration | short_pass, anticipation, discipline, composure | strength, standing_tackle, decisions |
| DM | 레지스타 | vision, long_pass, decisions | short_pass, through_pass, first_touch, composure | creativity, free_kick |
| DM | 내려앉는 6번 | short_pass, composure, def_positioning | long_pass, first_touch, decisions, interception | teamwork, vision |
| DM | 볼 위닝 미드 | interception, standing_tackle, work_rate | aggression, anticipation, stamina, press_technique | strength, bravery |
| DM | 하프백 | def_positioning, marking, anticipation | heading, standing_tackle, concentration, discipline | strength, blocking, short_pass |
| DM | 피보테 ★ | short_pass, decisions, composure | first_touch, agility, vision, def_positioning | anticipation, teamwork, interception |
| DM | 역압박 6번 ★ | interception, anticipation, def_positioning | press_technique, acceleration, standing_tackle, composure | short_pass, concentration, strength |
| DM | 대인 추적 미드 ★ | marking, work_rate, stamina | standing_tackle, acceleration, aggression, concentration | interception, agility |
| DM | 미끼 6번 ★ | composure, first_touch, shielding | short_pass, agility, decisions, balance | vision, teamwork |
| CM | 박스투박스 | stamina, work_rate, off_ball | short_pass, standing_tackle, finishing, determination | long_shot, interception, recovery |
| CM | 메짤라 | off_ball, dribbling, short_pass | work_rate, finishing, acceleration, teamwork | vision, long_shot |
| CM | 깊은 8번 | short_pass, decisions, composure | long_pass, def_positioning, first_touch, teamwork | interception, vision |
| CM | 지원 8번 | short_pass, first_touch, teamwork | off_ball, agility, decisions, work_rate | composure, vision |
| CM | 침투형 8번 | off_ball, finishing, anticipation | stamina, acceleration, work_rate, first_touch | long_shot, composure |
| CM | 로밍 플레이메이커 | vision, short_pass, off_ball | creativity, stamina, first_touch, decisions, dribbling | work_rate, through_pass |
| CM | 프리 8 ★ | through_pass, first_touch, off_ball | vision, creativity, finishing, decisions | long_shot, agility, composure |
| CM | 측면 커버 8번 ★ | work_rate, stamina, def_positioning | teamwork, short_pass, standing_tackle, discipline | interception, concentration |
| CM | 수직 런너 8번 ★ | off_ball, acceleration, work_rate | stamina, dribbling, finishing, decisions | through_pass, top_speed |
| CM | 세컨드볼 미드 ★ | anticipation, aggression, work_rate | strength, standing_tackle, bravery, stamina | balance, short_pass, long_shot |
| AM | 10번 | through_pass, vision, first_touch | creativity, decisions, technique, shielding | long_shot, agility |
| AM | 트레콰르티스타 | creativity, technique, through_pass | dribbling, vision, first_touch, off_ball | long_shot, agility, composure |
| AM | 섀도 스트라이커 | off_ball, finishing, anticipation | acceleration, first_touch, composure, dribbling | long_shot, work_rate |
| AM | 압박형 10번 | press_technique, work_rate, stamina | through_pass, anticipation, aggression, first_touch | short_pass, teamwork, decisions |
| AM | 전환 플레이메이커 ★ | through_pass, vision, decisions | first_touch, long_pass, composure, dribbling | technique, work_rate, agility |
| AM | 하프스페이스 10번 ★ | press_technique, through_pass, first_touch | work_rate, agility, off_ball, finishing | stamina, decisions, short_pass |
| W | 전통 윙어 | crossing, dribbling, top_speed | acceleration, agility, stamina, off_ball | first_touch, technique |
| W | 인버티드 윙어 | dribbling, acceleration, long_shot | finishing, first_touch, agility, technique | off_ball, creativity |
| W | 인사이드 포워드 | off_ball, finishing, acceleration | dribbling, first_touch, composure, anticipation | top_speed, long_shot |
| W | 와이드 플레이메이커 | vision, through_pass, first_touch | short_pass, creativity, decisions, dribbling | technique, crossing, agility |
| W | 와이드 타깃 | heading, strength, jumping | shielding, first_touch, physique, crossing | bravery, balance |
| W | 수비형 윙어 | work_rate, marking, stamina | standing_tackle, def_positioning, teamwork, discipline | crossing, acceleration |
| W | 폭 고정 윙어 ★ | dribbling, acceleration, agility | balance, first_touch, top_speed, discipline | crossing, finishing |
| W | 측면 미드필더 ★ | work_rate, stamina, teamwork | crossing, def_positioning, short_pass, press_technique | standing_tackle, acceleration, discipline |
| W | 역습 윙어 ★ | acceleration, top_speed, dribbling | stamina, decisions, finishing, work_rate | through_pass, recovery |
| W | 접근형 윙어 ★ | short_pass, first_touch, teamwork | dribbling, creativity, agility, off_ball | technique, decisions |
| ST | 타깃맨 | heading, strength, shielding | jumping, physique, first_touch, finishing | teamwork, bravery |
| ST | 포처 | finishing, off_ball, anticipation | composure, first_touch, acceleration, heading | weak_foot, agility |
| ST | 폴스9 | first_touch, vision, short_pass | decisions, dribbling, off_ball, creativity | finishing, teamwork |
| ST | 침투형 공격수 | off_ball, acceleration, finishing | top_speed, anticipation, composure, first_touch | dribbling, agility |
| ST | 압박형 공격수 | work_rate, press_technique, acceleration | anticipation, finishing, stamina, aggression | off_ball, determination |
| ST | 완성형 공격수 | finishing, off_ball, first_touch, composure | dribbling, heading, short_pass, strength, acceleration | long_shot, technique, decisions |
| ST | 연계형 공격수 | first_touch, shielding, short_pass | strength, teamwork, decisions, vision | finishing, balance |
| ST | 압박형 폴스9 ★ | press_technique, first_touch, work_rate | vision, short_pass, off_ball, teamwork | anticipation, finishing, stamina |
| ST | 세컨드 스트라이커 ★ | off_ball, work_rate, first_touch | finishing, press_technique, short_pass, teamwork | stamina, long_shot, anticipation |
- 세트피스(코너·PK)·슬라이딩 태클은 역할이 아니라 키커 지정·판정에서 쓰이므로 weights에 넣지 않았다.

### 4.4 팀 전력 = 선수에서 계산 (지금 `world_db.strength` 대체)
```
팀 전력 = 평균(선발 11명 적합도 × 컨디션 보정 × 사기 보정) + 벤치 깊이 보정(+0~2)
컨디션 보정 = 0.80 + 0.20 × 컨디션/100      (컨디션 70 → ×0.94)
사기 보정   = 0.97 ~ 1.03
```
- 선수 생성 때 **선발 11명 평균 OVR ≈ 지금 구단 strength**로 맞춘다 → 리그 세션이 맞춘 밸런스(포아송 득점·이사회 기대치) 유지.
- career.gd `_end_season`의 "전력 ±2 무작위" shortcut은 성장·노화·이적 결과로 대체.

### 4.5 다른 경기(가벼운 계산) 선발
- AI 구단: 포메이션 슬롯별로 `적합도 × 컨디션 보정`이 가장 높은 선수(부상·정지 제외). 컨디션 70 아래는 구단 로테이션 성향 따라 뺀다.
- 그 팀 전력을 지금의 포아송 득점(`competition.gd`)에 넣고, 출전 시간·피로·부상은 선수 단위로 기록 → **AI 강팀도 빡빡한 일정에 지친다**.

---

## 5. 피로·회복·부상

### 5.1 상태값 3개 (화면에선 하나의 아이콘으로 합침)
| 값 | 범위 | 뜻 | 변화 |
|---|---|---|---|
| **컨디션** | 0~100 | 지금 몸 상태(단기 피로의 반대) | 경기·훈련으로 깎이고, 하루마다 회복 |
| **부하 비율** | 0~3 | 최근 7일 부하 ÷ 최근 28일 평균(ACWR 개념) | 갑자기 많이 뛰면 오름 → 부상 위험 |
| **경기 감각** | 0~100 | 실전 감각 | 출전하면 오르고, 안 뛰면 천천히 내림. 낮으면 판단·첫 터치 소폭 감소 |

### 5.2 깎이는 양 (시작값, 플레이로 조정)
- 경기: `소모 = 40 × (출전 분/90) × 강도 × (1.25 − 지구력/200)`
  - 강도 = 팀 압박 강도·블록 높이·템포 설정에서 0.85~1.20 (전술이 체력값을 가진다 → TACTICS 압박/전환 설정과 연결)
  - 내 경기는 3D 시뮬에서 실제 뛴 거리·스프린트 수로 계산, 다른 경기는 위 공식
- 훈련: 회복 −(회복 훈련은 회복을 오히려 +2) / 가볍게 3 / 보통 6 / 강하게 10
- 경기 중 체력(에너지): 시작값 = 컨디션. 뛸수록 줄고, **70 아래부터 속도·가속·예측 지연이 점점 나빠짐** → 후반 교체·하프타임 수정 이유

### 5.3 회복 (하루마다)
```
회복/일 = 13 × 스태프·시설 배수(0.8~1.3) × 나이 배수 × 정책 배수 × 회복력 배수(0.9~1.1)
  스태프·시설 배수 = 피지컬 코치·팀닥터 수준 + 시설 등급 (명문 ≈1.25, 약팀 ≈0.85)
  나이 배수      = 23세 이하 1.10 / 24~29 1.00 / 30~32 0.90 / 33+ 0.80
  정책 배수      = 휴식일 1.2 / 회복 훈련 1.1 / 일반 훈련일 1.0
```

### 5.4 강팀 일정이 체감되는가 — 계산 예
리그 토 + 대륙대회·컵 수(season.gd 기준 22주 중 약 16주에 주중 경기)인 팀에서 **매 경기 풀타임** 뛰는 선수, 지구력 60(경기당 −38), 강도 1.0. 수 경기 전은 회복 3일·가벼운 훈련 2번(−6), 토 경기 전은 회복 2일·경기 전날 가볍게(−3):
| 컨디션 | 회복 배수 0.85 (지원 약함, 11/일) | 1.0 (보통, 13/일) | 1.25 (명문, 16/일) |
|---|---|---|---|
| 토 경기 후 | 62 | 62 | 62 |
| 수 경기 직전 | 89 | 95 | 100 |
| 수 경기 후 | 51 | 57 | 62 |
| 토 경기 직전 | **70** | 80 | 92 |
| 토 경기 후 | 32 | 42 | 54 |
| 다음 수 직전 | **59** | **75** | 96 |
- 지원이 약하면 **두 번째 경기부터 컨디션 70 아래**로 떨어져 팀 전력 −6% 이상 + 부상 위험 ×1.5 → **로테이션 안 하면 손해**가 숫자로 드러난다. 보통 구단도 2주째엔 무너지고, 명문은 같은 일정을 거의 버틴다(SPEC: "돈 많은 구단일수록 빡빡한 일정을 버틴다"). 숫자는 시작점 — 플레이해 보고 조정.
- 주중 경기가 없는 약팀은 주 1경기라 매주 100 근처로 회복.

### 5.5 부상
```
경기 부상 확률/선수/90분 = 2.0% × 배수들
훈련 부상 확률/선수/세션  = 0.15% (가볍게 ×0.5, 강하게 ×2)
배수: 컨디션 <70 ×1.5, <50 ×2.5 / 부하 비율 >1.3 ×1.3, >1.6 ×2.0 / 72시간 안에 또 경기 ×1.3
      부상 내성 ×0.6~1.6 / 31세+ ×1.2 / 복귀 4주 안 ×1.5(재부상) / 피지컬 코치 ×0.8~1.1
```
- 심각도: 경미 55%(1~7일) / 중간 30%(1~4주) / 심각 13%(1~3개월) / 장기 2%(3~9개월). 종류 표(햄스트링 최다·근육 부상은 과부하 배수를 더 받음, 발목·무릎 인대는 접촉·태클에서).
- 결과(목표, 빈도 방향 ✅): 주 2경기 강팀 시즌 **결장 부상 약 15건**, 주 1경기 약팀 약 8건. 현실(엘리트 구단은 경미한 것 포함 훨씬 많음)보다 **일부러 적게** — 결장 관리가 재미 이상으로 귀찮지 않게.
- 복귀: 팀닥터 수준이 기간 ×0.8~1.1. 복귀 직후 컨디션 70·경기 감각 낮음 → 바로 풀타임 투입 시 재부상 위험(부하 비율로 자연스럽게 생김).

### 5.6 훈련 ✅ (자동 스케줄 + 날짜별 강도·주제 + 개인 관리)
- 하루 1회(지금 `career.train()` 구조 유지). 감독은 **강도**와 **주제**만 고른다:
  - 강도: 휴식 / 회복 / 가볍게 / 보통 / 강하게
  - 주제: 체력 / 기술 / 전술(역할 숙련↑) / 세트피스 / 경기 대비(다음 상대)
- **자동 스케줄(기본값)**: 다음 경기까지 남은 일수로 경기 다음 날 회복 → 중간 강도 → 경기 전날 가볍게를 자동 배치. 깊게 하고 싶으면 날짜별로 바꾼다(UX 원칙).
- 개인 관리: 선수별 "관리 대상"(강도 한 단계 낮춤), "집중 훈련"(능력치 1개 또는 새 역할 숙련).
- 성장 효과는 §6, 피로·부상은 위 수치.

### 5.7 선수 관리 정책 (팀 단위 설정)
| 정책 | 효과 |
|---|---|
| 성적 우선 | 자동 선발이 컨디션을 덜 봄, 회복 배수 기본 |
| 균형(기본) | 컨디션 70 아래는 자동 선발에서 뺌 |
| 체력 우선 | 75 아래 제외, 회복 배수 +5%, 대신 경기 감각 낮은 선수 늘어남 |
- **로테이션 추천 버튼**: 다음 2~3경기 일정과 상대 강도를 보고 선수별 출전 권장(풀/교체/휴식)을 보여준다. 유저는 확인만 해도 되고 무시해도 된다.

### 5.8 스태프·시설 ✅ (수준 값만 반영, 고용·해고는 2차)
| 스태프 | 수준 0~100 영향 |
|---|---|
| 피지컬 코치 | 회복 배수, 부상 확률 |
| 팀닥터 | 부상 기간, 부상 내성 정보 공개 |
| 코치(기술·전술·GK) | 성장 배수, 역할 숙련 속도 |
| 스카우트 | 정보 범위 좁히는 속도, 동시 조사 수(§7.9) |
| 유스 코치 | 유스 입단 품질, 유스 성장 |
- 시설: 훈련장·의료·유스 각 1~5단계. 구단 등급이 기본값, 이사회 예산으로 업그레이드(2차).

---

## 6. 성장·노화

### 6.1 구조
- 선수마다 **잠재력(PA, 0~100)**. 능력치들은 각자 상한 = `PA × 그 선수 성향 프로필`(빠른 윙어는 신체·드리블 상한이 높고 헤더 상한이 낮음).
- **주 1회** 성장 처리(선수를 요일별로 나눠 매일 1/7씩 → 프레임 부담 분산).
```
주간 변화(능력치 i) = 나이 곡선_i(나이) × 성장 배수 × (1 − 현재/상한)^1.5   (성장 구간)
                    또는 −노화량_i(나이) × (1 − 관리 보정)                   (노화 구간)
성장 배수 = 훈련 질(코치·시설) × 감독 '선수 육성' (0.85~1.25) × 출전 시간 × 프로의식(성격) × 훈련 주제 집중
출전 시간  = 주전 1.15 / 로테이션 1.0 / 벤치 0.85 / 1군 출전 없음 0.7 (유스·임대로 해결 → 임대의 이유)
```

### 6.2 나이 곡선 (능력치 그룹별, 시작값)
| 그룹 | 성장 | 정점 유지 | 하락 시작 |
|---|---|---|---|
| 신체(가속·최고 속도·민첩·균형) | ~23세 | 24~27 | **28~29세부터**, 31+ 가파름 |
| 신체(근력·점프·지구력·회복력) | ~25 | 26~30 | 30~31 |
| 공격 기술·세트피스 | ~26 | 27~31 | 32 |
| 수비(마크·가로채기·태클·수비 위치 등) | ~27 | 28~32 | 33 |
| 정신(판단·예측·집중력·침착·선도력 등) | ~29까지 천천히 | 30~33 | 34 |
| 골키퍼 | ~28 | 29~33 | 34 |
- 결과: 속도에 기대는 **윙어는 일찍 정점·일찍 하락**, 판단·위치로 버티는 **CB·GK는 늦게까지**(리서치 1.4와 일치). 같은 선수가 30대에 역할을 바꾸면(윙어 → 와이드 플레이메이커) 오래 간다 → 역할 시스템과 연결되는 재미.
- 큰 부상(장기)은 신체 상한 −1~3 영구.

### 6.3 유스 ✅ (여름 1주차 8~12명, 유스 리그 없음)
- **여름 휴식기 1주차**에 구단마다 유스 8~12명 입단(15~16세). 품질 = 유스 시설·유스 코치·나라 수준 + 무작위.
- **성숙 시기**(숨김): 조숙형은 16세 때 신체가 좋아 보여도 상한이 그 근처, 만숙형은 16세엔 약해 보이지만 19~21세에 크게 오름. 스카우트 리포트는 범위로 정직하게(만숙형은 잠재력 범위가 넓게 나옴) → "**남들이 놓친 늦게 크는 선수**"를 데려가는 재미(RAE 리서치).
- 17세부터 1군 등록 가능. 21세까지 1군 출전이 없으면 성장 배수 0.7 → 임대 보내기 선택이 생김.
- 은퇴: 33세부터 매 시즌 말 확률(능력·출전·부상·성격 야망으로). 은퇴 선수는 일부 코치·스카우트 후보로 남김(2차).

### 6.4 잠재력 보여주기 ✅
- 정확한 값은 안 보여준다. **별 범위**(예: ★★★~★★★★★)로, 스카우트 수준·관찰 기간·내 팀 선수 여부에 따라 좁아진다. 틀린 범위는 주지 않는다(정답은 항상 범위 안).

---

## 7. 이적·계약 ✅ (현실 협상, 1차부터 전부)

### 7.1 계약 조항
| 항목 | 규칙 |
|---|---|
| 기간 | 1~5년. 시즌 단위, 시즌 마지막 날 만료 |
| 연봉 | 주급(월요일 지급). 구단 연봉 총액 한도 = 예산 × 등급별 50~65% |
| 계약금 | 서명 때 1번 (분할 가능) |
| 수당 | 출전 수당, 득점·도움 수당, 무실점 수당(GK·수비) |
| 연봉 인상 조건 | 대륙대회 진출·승격 시 +N%, 출전 N경기 달성 시 +N% |
| 충성 보너스 | 계약 끝까지 남으면 지급 |
| **역할 약속** ✅ | 핵심 / 주전 / 로테이션 / 백업 / 유망주 — 사기의 기준(§8.2) |
| **바이아웃** ✅ | 금액 이상 제안이 오면 구단은 거절 못 함 → 바로 선수 개인 협상으로. 선수·에이전트는 낮게, 구단은 높게(또는 없음) 원함 |
| 재계약 | 남은 기간 2년 이하부터. 1년 이하는 선수 협상 우위 |
| 사전 계약 | 남은 기간 **6개월 이하**(마지막 시즌 겨울 창부터) 다른 구단과 자유 이적 합의 가능 |
| 자유 계약 | 계약 끝난 선수 풀. 창 밖에서도 영입 가능 |
| 1군 등록 ✅ | 최대 25명(21세 이하 제외) — 1군 인원이 임대 보내기의 자연스러운 이유가 됨 |

### 7.2 구단 간 거래 조항
| 조항 | 내용 |
|---|---|
| 이적료 | 일시불 또는 **분할**(최대 3년, 시즌마다). 분할은 미래 예산을 묶는다 → 이사회 예산 화면에 표시 |
| 성과 옵션 | 출전 N경기·우승·대륙대회 진출 시 추가 지급 |
| 재판매 % | 다음에 팔 때 이익(또는 금액)의 10~30%를 원 소속팀에 |
| **바이백** ✅ | 판 구단이 **기한(1~3년) 안에 정해 둔 금액**(고정 또는 연차별)으로 되살 수 있는 권리. 사는 쪽 구단은 거절 못 함, 선수 동의는 필요 |
| **우선협상권** ✅ | 판 구단의 매칭권: 기한 안에 그 선수에게 다른 구단 제안이 오면 **같은 조건으로 먼저 살 수 있음** |
| **트레이드(스왑)** ✅ | 선수 + 현금 패키지. 넘어가는 선수 전원 각자 개인 협상(선호 공식 §7.6) 통과해야 성립 |
| **임대** ✅ | 아래 §7.3 |

### 7.3 임대 ✅
- 기간: 반시즌(겨울 창 → 시즌 끝) 또는 1시즌, **최대 1년**, 재임대 금지(현실 규정 반영).
- 조건: 임대료, **연봉 분담 %**, 출전 보장(미달 시 위약금), **리콜**(겨울 창에 불러올 수 있음), **구매 옵션**(금액) / **구매 의무**(조건: 출전 N경기·잔류 등 달성 시 자동 완전 이적).
- **사서 바로 임대 보내기** ✅: 영입 협상 안에 "임대로 보냄" 항목 — **원 소속팀으로 1년 임대(loan-back)** 또는 **다른 팀으로 1년 임대**를 같은 창에서 한 번에 처리. 다른 팀 임대는 그 구단과 별도 임대 협상이 붙는다(같은 화면에서 이어서).
- 임대 중 선수: 임대 팀 출전 시간으로 성장(§6.1 출전 배수) → **매주 임대 리포트**(출전·평점·성장 화살표).
- 임대 보내기 수 제한: 1차엔 없음(외국인·홈그로운 제한 없음 결정과 같은 결). 현실 규정(국제 임대 구단당 6명)은 3차 후보.

### 7.4 에이전트 ✅
- 선수마다 에이전트 1명(유스 일부는 없음). 에이전트 약 **300명**, 한 명이 여러 선수를 맡는다.
- 에이전트 값: **탐욕**(수수료·연봉 요구 높이기), **끈기**(협상 결렬 전 버티는 라운드), **영향력**(맡은 선수 수·평균 수준), **나와의 관계**(0~100, 감독마다).
- 역할: 선수 개인 협상을 **대리**한다(감독은 선수가 아니라 에이전트와 협상). 관계가 좋으면 요구가 낮아지고, 같은 에이전트가 맡은 다른 선수 협상에도 이어진다.
- **수수료**: 이적 성사 시 이적료의 5~10% 또는 정액, 재계약 시 연봉 1년치의 5~10%. **사는 구단이 낸다** ✅. 금액(%)은 협상 항목.
- 이벤트: 선수 사기가 낮거나 계약이 끝나 가면 에이전트가 **이적을 부추긴다**(다른 구단에 선수를 돌림, 언론 흘리기 — 평판 시스템 언론과 연결).

### 7.5 시장 가치 (CIES 개념 단순화)
```
가치 = 기준가(OVR) × 나이 배수 × 계약 배수 × 리그 배수 × 폼 배수 × 포지션 배수
  기준가     = 1억 × exp((OVR − 50) / 7)          (OVR 60 ≈ 4억, 70 ≈ 17억, 80 ≈ 73억, 85 ≈ 150억)
  나이 배수  = 18~21: 1.0 + 잠재력 여유×0.03 / 22~27: 1.0 / 28: 0.85 / 30: 0.6 / 32+: 0.35
  계약 배수  = 남은 3년+ 1.0 / 2년 0.85 / 1년 0.6 / 6개월 이하 0.3
  리그 배수  = 빅 리그 1.0 / 중소 리그 0.6 (팔 때)
  포지션 배수 = 공격 1.1 / 미드 1.0 / 수비 0.9 / GK 0.7
```
- 수치는 world_db 예산 규모에 맞춘 시작값. 시즌 몇 개 돌려 이적료 총액이 예산의 20~40%쯤 되게 조정.

### 7.6 선수 선호 — "이 팀에 오고 싶은가"
```
선호 = 연봉 만족 ×w1 + 출전 기대 ×w2 + 구단 위상 ×w3 + 감독 명성 ×w4 + 대륙대회 ×w5 + 도시 생활 ×w6 + 같은 국적·언어 ×w7
  출전 기대 : 그 포지션 경쟁자 OVR 대비 예상 역할 vs 선수 기대 (역할 약속을 하면 약속이 대신함)
  구단 위상 : 구단 등급·리그 수준
  감독 명성 : 감독 명성 − 선수 수준에 맞는 기대 명성
  도시 생활 : 도시 규모·날씨·물가 (도시 데이터 — 오픈월드 팀별 도시와 같은 값 사용)
  같은 국적 : 유저가 만든 감독 국적 또는 동료 중 같은 국적·언어가 있으면 +
  가중치 w : 선수 성격(§8.1)이 정함 — 야망 높으면 위상·대륙대회, 젊은 선수는 출전 기대
```
- 화면: **관심도 막대 + 이유 3줄**("출전 시간이 보장되면 관심 ↑"). 공식 숫자는 숨기고 이유는 정직하게.

### 7.7 협상 진행 ✅
1. **관심 표시·조사** — 스카우트가 정보 범위를 좁힘(며칠~몇 주). 보드 모드에선 조사 완료가 영입 요청 조건(§7.9)
2. **구단 간 협상** — 패키지 = 이적료(분할) + 옵션 + 재판매 % + 바이백 + 우선협상권 + 스왑 선수 + 임대 형태
   - 상대 구단 평가: `패키지 가치 = 현금 현재가치 + 옵션 기대값 + 재판매 기대값 + 스왑 선수 가치×필요도 − 바이백·매칭권 부담` ≥ **판매 기준선**(가치 × 판매 의향: 핵심 선수·남은 계약·자금 사정·라이벌 여부)
   - 수락 / 거절 / **역제안**(기준선과 차이가 큰 항목부터 고쳐서 돌려줌). **최대 3라운드**, 감독 **협상력**이 기준선을 낮추고(−0~10%) 높으면 라운드 +1
   - 구단 인내심: 터무니없는 제안을 반복하면 협상 중단 + 몇 주 거래 거부
3. **선수 개인 협상(에이전트 대리)** — 연봉·기간·계약금·수당·역할 약속·바이아웃·인상 조건·**에이전트 수수료**. 같은 라운드 규칙, 선호(§7.6)가 문턱을 넘어야 성립
4. **메디컬** — 부상 내성이 아주 낮으면 팀닥터가 경고(정보 공개, 막지는 않음)
5. (선택) **바로 임대 보내기** — §7.3
- **화면 원칙**: 한 화면에서 위에서 아래로 "구단 협상 → 선수 협상 → (임대)" 단계가 보이고, 조항은 기본 몇 개만 열려 있고 나머지는 "조항 추가"로 펼침. 각 조항 옆에 상대 반응 힌트(협상력·관계가 높을수록 자세히, 틀린 힌트 없음).

### 7.8 이적 창 ✅
- 여름 = 휴식기 6주 전체, 겨울 = 경기 11~12주(`career.transfer_window()`). 창 밖엔 구단 간 이적·임대 없음, 자유 계약 선수와 재계약만.
- 바이백·우선협상권·임대 리콜도 창 안에서만 행사.
- 마감일: AI 구단이 급하게 움직일 확률 ↑.

### 7.9 보드진 권한 모드 ✅ (시작 옵션 2)
| 권한 단계 | 감독이 할 수 있는 것 |
|---|---|
| 0 요청만 | 원하는 포지션·선수를 보드에 요청 → 보드·스카우트가 한도 안에서 협상 |
| 1 한도 내 직접 | 이적료 X억·연봉 Y 이하는 직접 협상(조항 전부 사용), 넘거나 분할·바이백처럼 미래 예산을 묶는 조항은 보드 승인 |
| 2 전권 | 전부 직접 (이사회 신뢰가 높을 때만 유지) |
- 권한은 **부임 협상** + **시즌 말 평가** 때 따낸다(명성·협상력·이사회 신뢰). 성적 나쁘면 한 단계 내려감.
- **스카우트 한도**: 조사 완료 선수만 요청 가능 / 동시 조사 수 = 스카우트 수준 3~10명 / 스카우트가 다니는 나라 범위(약팀은 자국 + 인접국).

### 7.10 AI 구단 이적 규칙 (가볍게)
- 창 동안 하루 1번, AI 구단 몇 개씩 돌아가며 판단(192팀 전부 매일 X):
  1. **필요 판단**: 포지션별 인원·평균 적합도가 기준 미달이면 구매 목록
  2. **후보 검색**: 예산 안에서 `OVR 상승 / 가격`이 좋은 선수(구단 성향: 키워 팔기 / 즉시 전력)
  3. **판매**: 포지션 과잉, 30세+ 고연봉, 기준선 이상 제안
  4. 유망주는 **임대**로 내보내고 받는다(출전 시간 확보)
  5. 조항: AI끼리는 이적료·분할·재판매·임대만(가벼움). **유저와 거래할 때는 같은 평가 함수로 모든 조항을 이해**하고, 가끔 스왑·바이백 조건을 먼저 제안해 온다
- 선수 선호 공식은 AI 이적에도 그대로(스타가 약팀에 안 가는 이유). 목표 규모: 구단당 여름 3~6명, 겨울 0~2명.

---

## 8. 성격·사기·면담

### 8.1 선수 성격 6축 ✅ (0~100, 숨김 → 공감·면담으로 드러남)
| 축 | 높으면 | 쓰임 |
|---|---|---|
| 프로의식 | 훈련 성실, 자기 관리 | 성장 배수, 부상 복귀 속도, 규율 능력치와 상관 |
| 야망 | 더 큰 무대 원함 | 이적 선호 가중치, 재계약 난이도, 큰 경기 동기 |
| 충성 | 지금 구단에 남고 싶음 | 재계약 쉬움, 강등돼도 남을 수 있음, 에이전트의 이적 부추김에 덜 흔들림 |
| 멘탈 안정 | 감정 기복 적음 | 사기 변동폭, 침착 보정, 질책 반응 |
| 자존심 | 대우에 민감 | 벤치·역할 강등에 사기 크게 하락, 공개 비판에 반발 |
| 리더십 | 라커룸 영향력 | 팀 분위기 전파력, 주장 후보 (경기 중 지휘는 능력치 '선도력') |
- 감독 성격 5축과 짝: 감독 엄격↔온화 × 선수 자존심·멘탈 안정, 감독 원칙↔유연 × 선수 프로의식·규율.

### 8.2 사기 (0~100, 화면엔 얼굴 5단계)
- 기준점: **계약 때 약속한 역할**. 실제 출전이 약속보다 적으면 매주 하락, 많으면 상승.
- 그 외: 팀 성적(최근 5경기), 개인 폼, 연봉 불만(동료 대비), 감독과의 신뢰, 면담 결과, 팀 분위기, 원했던 이적을 막음(큰 하락), 에이전트 부추김.
- 효과(작게): 침착 ±5, 판단 노이즈 소폭, 훈련 성장 ×0.9~1.1. 아주 낮으면 이적 요청·면담 요청·언론에 불만 이벤트(평판 "선수단" 그룹과 연결).
- **팀 분위기** = 사기 평균 + 리더십 높은 선수 영향 + 감독 스트레스 전염(SPEC 4.3) → 팀 토크 효과 배수.

### 8.3 감독과의 신뢰 (선수별 0~100)
- 오름: 약속 지키기, 출전 기회, 적절한 칭찬, 잘 맞는 면담. 내림: 약속 어김, 기자회견에서 선수 탓, 원치 않는 포지션 연속 기용.
- 쓰임: 지시·소리치기 준수(규율·카리스마와 곱), 재계약, 이적 요청 확률.

### 8.4 면담 ✅ (두 방식 다, 1차부터)
- **방식 A — 탭(메뉴)**: 선수단 화면에서 선수 고르고 [면담] → 바로 대화. 바쁠 때 한 번에 처리. 장소는 **감독실로 부른 것**으로 처리(비공개).
- **방식 B — 직접 걸어가기**: 훈련장·라커룸에 있는 선수에게 걸어가 [E]. 같은 대화 시스템이고, 장소 맥락이 붙는다:
  - 훈련장(동료 앞, 공개): 칭찬은 효과 ↑, 질책은 자존심 높은 선수에게 역효과
  - 라커룸·감독실(비공개): 민감한 주제(계약·개인 문제)에 유리
  - 직접 찾아가면 신뢰 소폭 보너스(진정성)
- 두 방식 모두 대화 선택지(오픈소스 노트의 Dialogue Manager 4 후보). 주제: 출전 시간 / 역할 변경 / 칭찬 / 질책 / 계약 / 폼 부진 / 개인 문제 / 이적 요청.
- **공감**: 선택지 옆 **선수 반응 힌트**(공감 높을수록 많고 범위가 좁음, 틀린 힌트 없음). 면담할수록 성격 축이 하나씩 드러난다.
- **카리스마**: 설득 성공률(약속 없이 참게 하기, 질책을 받아들이게 하기).
- **감독 성격**: 엄격한 질책은 프로의식 높은 선수에게 먹히고 자존심 높은 선수에겐 역효과, 온화는 반대. 정답이 선수마다 다르다.
- **같은 국적·언어**: 감독과 국적·언어가 같으면 공감 힌트 +1단계(통역 없이 통함).
- **시간·횟수 ✅**: 면담은 하루 행동 시간을 쓰지 않는다. 대신 **하루 최대 3명**(탭·직접 합산). 팀 토크는 이 횟수에 안 들어감.
- 쿨다운: 같은 선수·같은 주제 2주 1번. 하프타임·경기 전 **팀 토크**도 같은 공식(대상이 팀 전체).

---

## 9. 데이터 생성과 저장 (성능)

### 9.1 규모
| 대상 | 수 |
|---|---|
| 1군 192팀 × 25 | 4,800 |
| 유스(구단당 ~10) | ~1,900 |
| 자유 계약 풀 | ~300 |
| 에이전트 | ~300 |
| **선수 합계** | **약 7,000명** (유스 입단 ≈ 은퇴로 유지) |

### 9.2 생성 (월드 생성 때 1번, 시드 고정)
1. 구단 `strength`(world_db)를 목표로 정함
2. 포지션 틀(예: GK 3, CB 4, FB 4, DM 2, CM 4, AM 2, W 3, ST 3 = 25)
3. 선수마다 **원형** 선택(예: "빠른 침투형 ST", "공중볼 CB", "배급형 GK") → 54개 능력치 프로필 + 노이즈. 체격은 키·체중에서 계산
4. 목표 OVR에 맞게 스케일. 선발 11명 평균 ≈ 구단 strength, 벤치 −3~−8
5. 나이 17~35(평균 26 근처). 잠재력 = OVR + 나이별 여유(17세 +5~+30, 27세 +0~+3)
6. **국적 ✅ 실제 나라 전부**: 구단 나라(잉글랜드·스페인·독일·이탈리아·프랑스·터키·포르투갈·네덜란드 중 소속국) 약 50% + 다른 리그 7개국 약 20% + 그 밖의 세계 여러 나라 약 30%(상위 구단일수록 외국인 비율 ↑). 이중 국적 약 10%(현실의 흔한 조합 위주)
7. **이름 ✅ 실제 나라별 이름 풍**: 나라(언어권)마다 흔한 이름·성 풀을 따로 두고 무작위 조합 → 그 나라 사람처럼 들리게. **실존 선수 이름은 피한다**: 유명 선수 이름(이름+성 조합) 차단 목록과 같으면 다시 뽑고, 흔한 성만 겹치는 건 괜찮음. 리그·구단명은 가상(SPEC)
8. 계약: 남은 기간 1~5년 고르게, 연봉 = OVR·구단 등급 기준, 에이전트 배정, 일부 바이아웃·재판매 조항 미리 붙여 둠(세계가 처음부터 "계약이 얽힌" 상태)
9. **외형** ✅: 키·체중·피부·머리색·헤어스타일·얼굴 유형을 국적 분포 + 무작위로 생성 → 3D 경기 22명 파라미터(캐릭터 담당 `character.gd`와 형식 맞춤)
- 예상 시간(추정): 7,000명 × 약 70개 값 ≈ 50만 번 난수 → GDScript **0.2~0.5초**. 1차 헤드리스 벤치로 측정.

### 9.3 메모리 구조 ✅ 묶음 배열
- `PlayerDB` 하나가 전체를 `PackedByteArray`(능력치 54 + 포지션 12 + 성격 6 + 숨은 값·신상 ≈ 96바이트/명), `PackedInt32Array`(구단·연봉·가치·계약 만료·생일·에이전트·임대 상태), `PackedFloat32Array`(컨디션·부하·감각·사기)로 들고 인덱스로 접근.
- 계약의 가변 조항(옵션·바이백·우선협상권·임대 조건)은 **있는 선수만** 별도 Dictionary(`contract_extras[id]`) — 대부분 없음.
- 메모리: 7,000 × 약 200바이트 + 조항 ≈ **1.5~2 MB**(추정)
- 매일 회복 7,000명 루프 ≈ 1~3ms, 주간 성장은 요일별 1/7 → 하루 수 ms(추정)
- 내 경기 22명만 경기 시작 때 `MatchPlayer` 객체로 풀어서 3D 시뮬에 넘기고, 끝나면 결과(출전 분·피로·부상·평점)만 되돌려 씀

### 9.4 저장
- JSON 헤더(버전·시드·날짜) + 묶음 배열은 `Marshalls.raw_to_base64`. `.tres` 안 씀(코드 실행 위험).
- 크기 추정 ≈ 2~3 MB. 이적·경기 기록은 `FileAccess` 압축 모드로 따로.
- 로드 목표 1초 이내. 능력치 인덱스는 뒤에만 추가하고 헤더에 능력치 수를 적어 옛 세이브는 기본값으로 채움.

### 9.5 처리 주기
| 주기 | 처리 | 대상 |
|---|---|---|
| 경기마다 | 출전 분·피로·부상·폼·사기(출전) | 그날 뛴 팀만 |
| 매일 | 컨디션 회복, 부상 일수, 부하 비율 | 전원(가벼운 루프) |
| 매일 1/7씩 | 성장·노화, 상위 역할·OVR 캐시 | 요일별 나눠서 |
| 매주 | 임대 리포트, 사기(출전 약속 대비) | 해당 선수 |
| 창 기간 매일 | AI 이적·임대 판단 | 구단 몇 개씩 |
| 시즌 말 | 나이 +1, 계약 만료·은퇴·유스 입단, 가치 재계산, 구매 의무·바이백 기한 처리 | 전원 |

---

## 10. UI — 54개를 눈 안 아프게 ✅

### 10.1 세 층으로 펼치기
| 층 | 언제 | 보이는 것 |
|---|---|---|
| **1. 카드** | 목록·전술 슬롯·이적 검색 | 이름·나이·포지션·국기 · **종합 등급** · 잠재력 별 범위 · **그룹 등급 5개**(공격 기술·세트피스·수비·정신·신체 — 작은 막대, GK는 골키퍼·정신·신체) · 강점 태그 3 · 상태 아이콘 줄 |
| **2. 요약** | 카드를 누르면 | **레이더 6축** + 그룹마다 **핵심 3개** 막대 + 베스트 역할 3개(별) |
| **3. 전체** | "전체 보기" | 54개 전부, 그룹별 접기/펴기, 막대 + 등급, 한 달 변화 화살표 |
- 강점 태그: 상위 능력치를 말로("폭발적 가속", "넓은 시야", "공중볼 장악"). 약점 1개도 같이("약발 약함").
- 상태 아이콘 줄: 컨디션(하트 %, 초록/노랑/빨강) · 부상(십자 + 남은 일수) · 사기(얼굴) · 폼(최근 5경기 화살표) · 경기 감각(낮을 때만) · 임대 중(표시).

### 10.2 레이더 6축 (세부에서 자동 계산)
- 필드: **속도**(가속·최고 속도·민첩) · **슈팅**(마무리·중거리·테크닉) · **패스**(짧은·긴·스루 패스·시야) · **드리블**(드리블·첫 터치·볼 키핑·균형) · **수비**(마크·가로채기·태클 2종·수비 위치) · **피지컬**(근력·체격·점프·지구력)
- GK: 반사·핸들링·1대1·공중 장악·골문 위치·배급(짧은+롱킥)
- 두 선수 겹쳐 비교(영입 후보 vs 내 주전).

### 10.3 역할 기준 보기
- 상세 화면에서 역할을 고르면(또는 전술 슬롯에서 열면) 그 역할 `weights`의 **핵심(●●●)·중요(●●)** 능력치만 위로 올리고 나머지는 흐리게 → 54개 중 그 역할에 중요한 10개 남짓만 눈에 들어온다.
- 역할 적합도 표: 모든 역할 별점(포지션별 탭).

### 10.4 모르는 값
- 남의 선수는 **범위 막대**(최소~최대), 스카우트 조사할수록 좁아짐. 그룹 등급도 범위("B~A").
- 숨은 성격: 드러난 축만 짧은 문장("벤치에 앉으면 불만을 표현한다").

### 10.5 선수단 화면
- 표(정렬): 등급·포지션·컨디션·사기·계약 남은 기간·연봉·에이전트. 위험 강조(컨디션 70↓ 노랑, 부하 높음 주황, 계약 6개월↓ 빨간 테두리).
- **다음 경기 3개 + 선수별 예상 컨디션 미니 그래프**, "추천 선발/로테이션" 버튼(§5.7) — 피치 위 미리보기 후 한 번에 적용.
- 임대 보낸 선수 탭: 임대 팀·출전·평점·성장.

### 10.6 이적·협상 화면
- 검색: 포지션·역할·나이·가격·국적·"우리 주전보다 나은 선수만" 필터.
- 후보 카드: 관심도 막대 + 이유 3줄, 예상 역할, 예상 이적료 범위, 에이전트(관계 표시).
- 협상: §7.7 화면 원칙(단계가 위→아래, 조항은 접어 두고 추가, 상대 반응 힌트).

---

## 11. 1차 구현 범위

**1차 — "선수가 팀 전력을 만들고, 일정이 몸으로 느껴지고, 협상이 진짜 같다"**
- `scripts/player_db.gd`(신설): 7,000명 생성(시드), 묶음 배열, 능력치 54 + 신상 + 숨은 값 + 성격 6축 + 국적·이름·외형 파라미터, 에이전트 300명
- 역할 적합도·OVR(RoleDef `weights` — 역할 45개 가중치 표는 전술 담당과 같이 채움), 팀 전력을 선수 계산으로 `strength` 대체(밸런스 보정)
- 피로·회복·부상(§5) 전 구단, 훈련 자동 스케줄 + 날짜별 강도·주제 + 개인 관리, 선수 관리 정책 3개, 스태프·시설 **수준 값만**(고정, 고용·해고 없음)
- 성장·노화, 시즌 말 나이·은퇴·유스 입단
- **계약·협상 전부**: 역할 약속, 역제안+협상력, 바이아웃, 바이백, 우선협상권, 분할·옵션·재판매, 스왑, 임대(사서 바로 임대 포함), 에이전트·수수료, 재계약, 사전 계약·자유 계약, AI 이적·임대
- **두 이적 모드**(전부 직접 / 보드진 권한 3단계 + 스카우트 한도) — 시작 옵션이라 1차에 같이
- 사기·감독 신뢰, **면담 두 방식**(탭 + 훈련장 직접), 팀 토크
- UI: 세 층 카드(카드·요약·전체), 역할 기준 보기, 범위 막대, 선수단 표, 협상 화면
- 테스트 `tests/test_players.gd`: 생성(팀 평균 ≈ strength, 54개 값 범위), 하루·시즌 처리 시간, 강팀 주 2경기에서 로테이션 안 하면 컨디션 하락, 협상 평가 함수(바이백·스왑 포함 패키지 수락/거절), 임대 만료·구매 의무, 저장/로드 왕복

**2차**
- 스태프 고용·해고·연봉, 시설 업그레이드
- 레이더 비교·예상 컨디션 그래프 고도화

**3차**
- 3D 시뮬에 정신·수비 능력치 연결 전부(LimboAI 선수 두뇌 — 전술 시뮬 구현 시점에 맞춤)
- 만숙형 유스 스카우팅 재미, 은퇴 선수 → 스태프, 임대 수 상한·홈그로운 규정

---

## 12. 남은 질문

없음. v0.1 질문 18개와 v1.0 작은 질문 4개(국적·1군 인원·면담 시간·에이전트 수수료)는 모두 사용자가 정했고 §0 표에 반영했다. 구현하며 생기는 수치 조정(✅ 없는 시작값)은 플레이 테스트로 정한다.
