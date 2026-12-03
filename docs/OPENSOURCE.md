# 오픈소스 조사 (Godot 4.7 기준)

> 2026-12-03 조사. 조사·추천만 했고 아무것도 설치·통합하지 않았다. 통합은 역할별 세션이 하고, 넣을 때 `docs/THIRD_PARTY.md`에 기록한다.
> 수치(스타, 마지막 push)는 GitHub API로 이날 확인한 값. "4.7 근거"는 README 버전표·릴리스 노트에서 직접 본 문구. 못 본 건 **미확인**.
> 원칙(SPEC 6장): MIT/Apache/CC0 우선, GPL 류는 경고. 우리 구조는 **씬 파일 없이 코드로 월드 생성**이라 에디터에서 칠하고 배치하는 툴은 덜 맞는다.

## 0. 한눈에: 3단 추천

### 지금 바로 넣을 것 (싸고, 런타임 영향 없거나 개발용)
| 무엇 | 왜 |
|---|---|
| **Jolt 물리로 전환** (엔진 내장, 4.6부터 새 프로젝트 기본값) | `project.godot`에 물리 엔진 설정이 없어서 지금은 GodotPhysics. 기존 프로젝트는 자동으로 안 바뀐다. 설정 한 줄, 경기 공·충돌 성능·안정성에 이득 |
| **godot_debug_draw_3d** (MIT, GDExtension) | 행인 경로·카메라 레이·포메이션 칸을 한 줄로 그려 보는 디버그. 릴리스 빌드에서 자동으로 빠지는지는 **미확인** — 넣을 때 확인 |
| **godot-debug-menu** (MIT) | 게임 안 FPS·프레임타임 그래프. 도시 밀도 늘릴 때 수치 확인용 |
| **gdtoolkit** (gdlint/gdformat, MIT, 파이썬 툴) | 엔진 밖 툴이라 게임에 안 들어간다. 세션 여러 개가 같은 파일을 만지니 포맷 통일 |

### 해당 기능 만들 때 넣을 것
| 기능 | 넣을 것 |
|---|---|
| 대화·선택지(기자회견·면담·연애) | **Dialogue Manager 4** (MIT) |
| NPC·선수 AI | **LimboAI** (MIT, BT+HSM) — 단, 행인 14명 왕복 수준이면 지금 코드로 충분 |
| 감독 GLB 애니 | **엔진 내장 리타기팅**(BoneMap + SkeletonProfileHumanoid) + **Quaternius Universal Animation Library**(CC0) |
| 경기장 관중 | **Godot_Vertex_Animation_Textures_Plugin** (MIT, MultiMesh VAT) |
| 카메라 고도화(컷신·기자회견 연출·경기 관전 시점) | **Phantom Camera** (MIT) |
| 192팀 데이터 편집 | 데이터는 **JSON/CSV(엔진 내장)**, 편집이 필요하면 **Edit Resources as Table 2** (MIT) |
| 테스트 늘어날 때 | **gdUnit4** (MIT) 또는 **GUT** (MIT) |

### 보류
Imposter 플러그인(4.5 베타까지만 검증), Tracy 프로파일러(2024 이후 멈춤), Sky3D(실시간 시계 없음), 데이터테이블 애드온(스타 적음), Dialogic 2(아직 alpha), 콘솔 애드온(필요해지면 jitspoe).

---

## 1. 3인칭 카메라 (벽·얇은 기둥 가림)

현재: `main.gd`에 `SpringArm3D`(margin 0.3, 기본 레이 캐스트) + `Camera3D`(h_offset 0.6).

| 구분 | 후보 | 라이선스 | ★ | 마지막 push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|---|
| 1순위(나중) | [ramokz/phantom-camera](https://github.com/ramokz/phantom-camera) | MIT | 3693 | 2026-12-02 | README 배지 "Godot 4.4+", 최신 릴리스 v0.12.1.1 노트에 "Godot 4.6 or later" 언급 | Cinemachine식. Third Person 모드(내부적으로 SpringArm 사용), 우선순위로 카메라 전환·트윈. 코드에서 `PhantomCamera3D` 노드 생성 가능 |
| 내장 | `SpringArm3D.shape` | 엔진 | — | — | — | **얇은 기둥 문제의 실제 해결은 이것**: 레이 대신 `SphereShape3D`(반지름 0.2~0.3)를 주면 가로등·나무 기둥 틈으로 카메라가 들어가는 걸 막는다 |

- 가림 처리 애드온은 GitHub 검색(`godot camera occlusion`, `see through wall`)에서 쓸 만한 게 **안 나왔다**. 권장: ① SpringArm에 구 모양 ② 카메라↔플레이어 사이 `ShapeCast3D`에 걸린 **작은 물체(가로등·나무·간판)는 당기지 말고 반투명/디더로 숨기기**(SpringArm에서 해당 충돌 레이어 제외 + 머티리얼 alpha) ③ 플레이어 실루엣을 벽 뒤에서 보이게 하려면 4.5의 **스텐실 버퍼**(X-ray 효과가 공식 사용 예).
- 지금 카메라는 잘 돌아가므로 Phantom Camera는 **연출 카메라가 필요할 때**(기자회견 컷, 경기 관전 시점 전환) 넣는다. 그 전엔 이득 작음.
- 채택 안 함: 소규모 3인칭 카메라 저장소들(★ 한 자리, 유지보수 없음).

## 2. 캐릭터 컨트롤러 · 애니메이션 (Tripo GLB)

| 구분 | 후보 | 라이선스 | 상태 | 메모 |
|---|---|---|---|---|
| 1순위 | **엔진 내장 리타기팅** — 임포트 시 `BoneMap` + `SkeletonProfileHumanoid` ([4.7 문서](https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/retargeting_3d_skeletons.html)) | 엔진 | 4.7 문서 있음 | Tripo 리깅 GLB의 본 이름을 휴머노이드 프로필에 매핑하면 다른 애니 라이브러리를 그대로 쓸 수 있다. 기준 포즈는 T-포즈 |
| 1순위(애니 소스) | [Quaternius Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) (+ UAL 2, 2026-01) | **CC0** | Godot 에셋 스토어에도 있음 | 120+ 휴머노이드 애니(걷기·뛰기·앉기·대화 등). 무료는 Standard 판. itch 포럼에 "자동 리타기팅이 까다로웠다"는 일화 1건 — **우리 Tripo 리그로 실제 될지 미확인** |
| 내장 | `AnimationTree` + `AnimationNodeBlendSpace1D`(idle/walk/run 속도 블렌드), `LookAtModifier3D`, `SpringBoneSimulator3D`(머리카락·옷 흔들림), 4.6 **IK 프레임워크**(IKModifier3D, FABRIK/CCDIK 등) | 엔진 | IK는 4.6 릴리스 노트 | SD 캐릭터 고개 돌리기(행인이 감독 쳐다보기), 발 IK |
| 참고만 | [gdquest-demos/godot-4-3d-third-person-controller](https://github.com/gdquest-demos/godot-4-3d-third-person-controller) | 코드 MIT / **아트 CC-BY-NC-SA(상업 불가)** | ★1053, 2026-08 | 코드 구조만 참고. 아트 파일은 절대 가져오지 말 것 |
| 채택 안 함 | [expressobits/character-controller](https://github.com/expressobits/character-controller) | MIT | ★440, 2026-03 | FPS 중심(헤드밥·수영·비행). 우리 `player.gd`(17줄)가 더 단순하고 충분 |

## 3. NPC AI (행동트리·상태머신·군중)

| 구분 | 후보 | 라이선스 | ★ | 마지막 push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|---|
| 1순위 | [limbonaut/limboai](https://github.com/limbonaut/limboai) | MIT | 3162 | 2026-11-29 | README 표: 1.8.x = GDExtension "Godot 4.6 or higher", 모듈 "Godot 4.7"; 릴리스 노트 "Update engine builds to Godot 4.7" | C++이라 빠름. BT + 계층 상태머신(LimboHSM) 둘 다, 블랙보드, 비주얼 디버거. 코드로 트리 조립 가능 → 코드 생성 구조와 맞음. 선수 22명 의사결정에 적합 |
| 대안 | [bitbrain/beehave](https://github.com/bitbrain/beehave) | MIT | 3338 | 2026-09-20 | v2.9.3 노트 "compatible with latest Godot 4.7" | 순수 GDScript라 설치 쉬움. 노드 트리 기반이라 많은 개체에서 LimboAI보다 느릴 수 있음(벤치 미확인) |
| 대안(상태머신만) | [derkork/godot-statecharts](https://github.com/derkork/godot-statecharts) | MIT | 1636 | 2026-06-26 | **미확인**(README에 버전 문구 없음) | 하루 일과·연애 단계 같은 상태 흐름에 좋음. 노드 기반 |
| 내장 | `NavigationAgent3D` 회피(RVO) + `NavigationRegion3D` | 엔진 | — | — | — | 행인 군중은 이걸로 충분. 도시가 코드 생성이니 내비메시도 런타임 `bake_navigation_mesh()` 또는 도로 그래프(현 방식) 유지 |
| 참고만 | [GDQuest/godot-steering-ai-framework](https://github.com/GDQuest/godot-steering-ai-framework) | MIT | 1605 | 2024-09-13 | **미확인**(2024 이후 멈춤) | arrive/separation/pursue 공식 참고용. 경기 선수 움직임 직접 짤 때 읽어볼 만함 |

- 지금 행인 14명은 경로 왕복이라 **애드온 불필요**. 행인이 상점에 들어가고, 감독을 알아보고, 기자가 따라오는 등 행동이 늘면 LimboAI.

## 4. 대화 · 선택지 (기자회견·연애·면담)

| 구분 | 후보 | 라이선스 | ★ | 마지막 push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|---|
| 1순위 | [nathanhoad/godot_dialogue_manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT | 4018 | 2026-11-29 | README "Dialogue Manager 4 for Godot 4.6+", 최신 v4.2.0 (2026-10-30) | 대사를 **텍스트 스크립트 파일**(`.dialogue`)로 쓰고 조건·변수·분기·`do` 호출 지원. UI는 우리 `_show_dialog`에 연결하면 됨 → 씬 없는 구조와 잘 맞음. 성격·스트레스로 선택지 숨기기/추가가 조건문 한 줄 |
| 대안 | [dialogic-godot/dialogic](https://github.com/dialogic-godot/dialogic) | MIT | 6202 | 2026-11-19 | README "requires at least Godot 4.5", 2.0-alpha-20 노트 "fixes things that broke in Godot 4.7" | 비주얼노벨형 타임라인 에디터·캐릭터 포트레이트. 무겁고 **아직 alpha + 브레이킹 체인지 예고** |
| 채택 안 함 | [paulloz/godot-ink](https://github.com/paulloz/godot-ink), [YarnSpinner-Godot](https://github.com/YarnSpinnerTool/YarnSpinner-Godot) | MIT | 794 / 219 | 2026 | — | 둘 다 **C#(.NET) 필요**. 우리는 GDScript 전용 |

## 5. 툰 / 외곽선 셰이더

현재: `shaders/toon.gdshader` + `outline.gdshader`(next_pass 뒤집힌 헐) + `ink_edges.gdshader`(화면 공간). 이미 직접 짜서 잘 동작.

| 구분 | 후보 | 라이선스 | 메모 |
|---|---|---|---|
| 참고 | [eldskald/godot4-cel-shader](https://github.com/eldskald/godot4-cel-shader) | MIT, ★317, 2025-11 | 라이트별 셀 단계·스페큘러·림. 우리 toon에 다중 라이트 대응을 붙일 때 참고. 4.7 **미확인** |
| 내장(4.5+) | **스텐실 버퍼** | 엔진 | 외곽선·X-ray·선택 강조가 공식 사용 예. 플레이어가 건물 뒤에 있을 때 실루엣 표시에 씀 |
| 참고 | godotshaders.com | **셰이더마다 다름**(CC0/MIT/기타) | 가져올 때 개별 라이선스 확인 필수 |
| 채택 안 함 | GitHub "godot toon shader" 검색 상위들(★ 37 이하, 대부분 2020~2023) | MIT | 우리 것보다 나은 점 없음 |

- 성능 팁: 뒤집힌 헐 외곽선은 **드로우콜 2배**. 먼 건물·창문 MultiMesh는 외곽선 끄거나(지금 `outline` 인자 있음), 외곽선을 `ink_edges`(화면 공간 1패스)로 통일하는 게 오브젝트 많을수록 싸다.

## 6. 도시 · 프랍 배치 최적화

| 구분 | 후보 | 라이선스 | ★ / push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|
| 1순위 | **엔진 내장**: `MultiMeshInstance3D`(이미 사용), `GeometryInstance3D.visibility_range_*`(HLOD·거리 페이드), 자동 메시 LOD, `OccluderInstance3D` | 엔진 | — | — | 아래 7장 팁 참고 |
| 보류 | [zhangjt93/godot-imposter](https://github.com/zhangjt93/godot-imposter) | MIT | 169 / 2025-08 | README "Verified compatibility: Godot v4.5.beta5" — **4.7 미확인** | 먼 건물·나무를 옥타헤드럴 임포스터로. 지금 도시(±140m)는 박스 건물이라 폴리곤이 적어 이득 작음. Tripo 고폴리 건물이 들어오면 재검토 |
| 기능 때 | [antzGames/Godot_Vertex_Animation_Textures_Plugin](https://github.com/antzGames/Godot_Vertex_Animation_Textures_Plugin) | MIT | 132 / 2026-10 | README "Godot 4.5+", "Godot 4.7" 표기 | MultiMesh로 **애니메이션되는** 수천 명 — 경기장 관중, 먼 행인. 스켈레톤 없이 GPU에서 재생 |
| 채택 안 함 | [HungryProton/scatter](https://github.com/HungryProton/scatter) (ProtonScatter) | MIT | 3048 / 2026-09 (4.7 호환 수정 커밋 2026-07) | — | 에디터에서 영역 그려 흩뿌리는 툴. 우리는 코드로 배치하므로 불필요 |
| 채택 안 함 | [dreadpon/godot_spatial_gardener](https://github.com/dreadpon/godot_spatial_gardener) | MIT | 1326 / 2025-03 | 미확인 | 에디터 페인팅 툴 |
| 채택 안 함 | [TheDuckCow/godot-road-generator](https://github.com/TheDuckCow/godot-road-generator) | MIT | 1297 / 2026-11 | README "For Godot 4.4+" | 곡선 도로·교차로·차량 AI 경로. 우리 격자 도로는 이미 있음. **차량 운전/택시를 넣을 때** 차선 그래프 용도로 재검토 |
| 에셋 참고 | Kenney 키트(CC0, 예: [Starter-Kit-City-Builder](https://github.com/KenneyNL/Starter-Kit-City-Builder) MIT 코드), Quaternius 도시·프랍 팩(CC0) | CC0 | — | — | 임시 도형 대신 쓸 로우폴리 프랍. Tripo 전까지 자리 채우기 |

## 7. 경기 3D 관전 (22명·포메이션·공)

- GitHub `godot soccer` / `godot football` 상위 결과가 전부 ★ 0~3, 라이선스 없거나 데모 수준 → **쓸 만한 오픈소스 없음**. 직접 짠다.
- 권장 구조(조사 결론):
  - 경기 **결과·이벤트는 `career.gd`/match 로직이 먼저 계산**(이미 포아송), 3D는 그 이벤트(슛·골·파울 타임라인)를 **연출**만 한다. 3D가 결과를 정하면 192팀 시뮬과 불일치하고 무거워진다.
  - 선수 22명: 물리 바디 대신 **키네마틱 이동**(포메이션 기준점 + 공 위치 오프셋 + arrive/separation 조향). 조향 공식은 GDQuest Steering 프레임워크 참고. 의사결정이 복잡해지면 LimboAI HSM.
  - 공: 연출이라면 포물선을 직접 계산하는 게 가장 싸고 예측 가능. 굴러가는 물리가 필요하면 `RigidBody3D` 1개 + **Jolt**.
  - 렌더: 선수 22명은 스켈레톤 그대로 OK. 관중은 VAT MultiMesh(6장).

## 8. UI · HUD

| 구분 | 후보 | 라이선스 | ★ / push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|
| 1순위 | **엔진 내장** `Theme` + Container (지금 방식) | 엔진 | — | — | 우리 HUD는 코드 생성이라 그대로 확장 |
| 참고 | [Maaack/Godot-Game-Template](https://github.com/Maaack/Godot-Game-Template) / Menus-Template | MIT | 1769 / 2026-11 | README "For Godot 4.7" | 메인메뉴·옵션(해상도·음량·키 리바인드)·일시정지·로딩 화면. **씬 기반**이라 통째로는 안 맞음. 옵션 화면 만들 때 코드 참고 |
| 기능 때 | [nathanhoad/godot_input_helper](https://github.com/nathanhoad/godot_input_helper) | MIT | 1123 / 2025-06 | 미확인 | 키 리바인드 저장·패드/키보드 감지. 옵션 화면 만들 때 |
| 에셋 | Kenney UI Pack | CC0 | — | — | 아이콘·패널 |

## 9. 세이브 / 로드

- **엔진 내장으로 충분**: 상태를 `Dictionary` → `JSON.stringify` → `FileAccess`(`user://`). 192팀·선수 데이터도 수 MB 이하일 것(추정).
- **주의**: 세이브를 `.tres`/`.res` 리소스로 저장하고 `ResourceLoader.load()`로 읽으면, 남이 준 세이브 파일에 스크립트가 들어 있을 때 **임의 코드 실행** 위험. 리소스 세이브를 꼭 쓰려면 [derkork/godot-safe-resource-loader](https://github.com/derkork/godot-safe-resource-loader)(MIT, ★210, 2026-04) — 그보다 JSON을 권장.
- 채택 안 함: GitHub "godot save system" 상위(★ 11 이하) — 내장 대비 이득 없음.

## 10. 데이터 테이블 (192팀)

| 구분 | 후보 | 라이선스 | ★ / push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|
| 1순위 | **JSON 또는 CSV 파일 + 로더 함수** | — | — | — | league-system 세션이 `world_db.gd`를 만드는 중. 데이터는 `data/*.json`으로 두고 코드가 읽는 게 diff·병합에 유리 |
| 기능 때 | [don-tnowe/godot-resources-as-sheets-plugin](https://github.com/don-tnowe/godot-resources-as-sheets-plugin) (Edit Resources as Table 2) | MIT | 1041 / 2026-11 | 미확인(최근 push로 추정만) | 에디터에서 리소스·**CSV를 표로 편집**(타입 있는 열). 에디터 전용이라 런타임 영향 0 |
| 보류 | [bitbrain/pandora](https://github.com/bitbrain/pandora) | MIT | 1141 / 2026-08 | 미확인 | RPG 아이템·엔티티 DB. 상속형 데이터 모델 — 소비 항목(집·차·옷)이 많아지면 검토 |
| 보류 | [yulrun/godot-data-tables-addon](https://github.com/yulrun/godot-data-tables-addon) | MIT | 45 / 2026-07 | README "Godot 4.7+" | Unreal DataTable식. 스타 적어 검증 부족 |

## 11. 로컬라이제이션

- **엔진 내장**: `TranslationServer` + CSV(키,ko,en…) 또는 gettext `.po`. 코드에서 `tr("KEY")`. 문자열이 지금 한국어 하드코딩이므로, 넣는다면 **새 UI 문자열부터 `tr()`로** 쓰는 습관만.
- 채택 안 함: [VP-GAMES/LocalizationEditor](https://github.com/VP-GAMES/LocalizationEditor)(★86, 마지막 push 2022-09, Godot 4 **미확인**), 기타 검색 결과(★ 19 이하).
- 대화는 Dialogue Manager가 번역 키 추출을 지원(README 기준 — 세부 미확인).

## 12. 프로파일링 · 디버그

| 구분 | 후보 | 라이선스 | ★ / push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|
| 1순위 | **엔진 내장**: 디버거 Profiler·Visual Profiler·Monitors, `Performance.get_monitor()`, `--print-fps` | 엔진 | — | — | 캡처 자동화(`--capture`)에 `Performance` 수치를 같이 찍으면 회귀 확인 가능 |
| 지금 | [DmitriySalnikov/godot_debug_draw_3d](https://github.com/DmitriySalnikov/godot_debug_draw_3d) | MIT | 1091 / 2026-04 | **미확인**(최신 1.7.3, 2026-04; 4.7 출시 전) | GDExtension. 3D 선·박스·텍스트 즉석 그리기 |
| 지금 | [godot-extended-libraries/godot-debug-menu](https://github.com/godot-extended-libraries/godot-debug-menu) | MIT | 674 / 2025-11 | "Godot 4.x"만 표기, 4.7 **미확인** | F3식 FPS·프레임타임 오버레이 |
| 필요 시 | [jitspoe/godot-console](https://github.com/jitspoe/godot-console) | MIT-0 | 311 / 2026-11 | 미확인 | 인게임 콘솔(돈 지급·날짜 넘기기 치트로 테스트 빠르게) |
| 대안 | [quentincaffeino/godot-console](https://github.com/quentincaffeino/godot-console) | MIT | 678 / 2026-08 | 미확인(마지막 릴리스 2022) | |
| 채택 안 함 | [Ark2000/PankuConsole](https://github.com/Ark2000/PankuConsole) | MIT | 1439 / **2025-01** | 미확인 | 기능은 많지만 1년 가까이 멈춤 |
| 보류 | [Pineapple/GodotTracy](https://github.com/Pineapple/GodotTracy), [AndreaCatania/godot_tracy](https://github.com/AndreaCatania/godot_tracy) | MIT | 133 / 2024 | 미확인 | 엔진 모듈(엔진 재빌드 필요). 내장 프로파일러로 부족할 때만 |

## 13. 테스트 프레임워크

현재: `tests/test_*.gd`를 `--headless --script`로 직접 실행(assert 방식). 잘 돌아가므로 **급하지 않다**.

| 구분 | 후보 | 라이선스 | ★ / push | 4.7 근거 | 메모 |
|---|---|---|---|---|---|
| 1순위(나중) | [godot-gdunit-labs/gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) (구 MikeSchulze) | MIT | 1327 / 2026-12-02 | README 배지 v4.4~**v4.7.1**, v6.2.3 노트에 4.7 수정 | 씬 러너·모킹·파라미터 테스트, CLI/CI 지원, 에디터 인스펙터 |
| 대안 | [bitwes/Gut](https://github.com/bitwes/Gut) | MIT(`addons/gut/LICENSE.md`) | 2802 / 2026-08 | README 표: **9.7.1 = Godot 4.7.x**(`godot_4_7` 브랜치) | Godot 버전마다 GUT 버전이 갈림 → 엔진 올릴 때 같이 올려야 함 |

- 테스트가 10개 넘어가거나 CI를 붙일 때 gdUnit4로. 지금 assert 스크립트는 그대로 둬도 된다.

## 14. 기타 툴

| 후보 | 라이선스 | 판단 |
|---|---|---|
| [Scony/godot-gdscript-toolkit](https://github.com/Scony/godot-gdscript-toolkit) (gdlint, gdformat) | MIT, ★1634, 2025-10 | **지금**. 파이썬 `pip`로 설치하는 외부 툴. 4.x 문법 지원 여부는 4.7 신문법까지는 **미확인** |
| [TokisanGames/Sky3D](https://github.com/TokisanGames/Sky3D) | MIT, ★974, 2026-11 | 보류. 낮/밤·날씨. README "Godot 4.3+", 4.5·4.6 수정 내역 있음. 시간이 "행동 단위"라 저녁 자유시간 연출에만 쓸 수 있음 |
| [godotengine/godot-git-plugin](https://github.com/godotengine/godot-git-plugin) | MIT | 채택 안 함. 세션들이 CLI git을 씀 |
| [expressobits/inventory-system](https://github.com/expressobits/inventory-system) | MIT, ★744 | 채택 안 함. 소비 항목은 인벤토리보다 "소유 목록"이라 Dictionary로 충분 |

---

## 15. 성능 · 최적화 팁 (엔진 기능, Godot 4.7)

**물리**
- Jolt 전환: 프로젝트 설정 `physics/3d/physics_engine = "Jolt Physics"`. 4.6부터 새 프로젝트 기본값이지만 **기존 프로젝트는 그대로 GodotPhysics**(4.6 릴리스 노트).
- `city.gd`처럼 StaticBody 1개에 Shape 여러 개는 좋은 패턴(이미 적용). 행인은 충돌체 없이 경로 이동 유지.

**드로우콜·인스턴싱**
- 반복 오브젝트는 MultiMesh(창문·나무·가로등 이미 적용). 남은 개별 MeshInstance(건물 본체·간판 Label3D)도 같은 메시+색이면 MultiMesh로, 색만 다르면 `MultiMesh.use_colors` + 셰이더에서 `COLOR` 사용 → 머티리얼 1개.
- 외곽선 next_pass는 드로우콜 2배: 멀리 있는 것·작은 것은 끄기.
- `Label3D` 간판이 많으면 텍스트 셰이딩 비용 → 멀리선 `visibility_range_end`로 숨김.

**거리 기반**
- `GeometryInstance3D.visibility_range_begin/end` + `visibility_range_fade_mode`: 가로수·벤치·간판은 60~80m 밖에서 숨기기. 부모-자식 HLOD(가까우면 디테일, 멀면 단순 박스)도 이 기능으로.
- 자동 메시 LOD는 **임포트한 메시(GLB)에만** 생성된다. 코드로 만든 `BoxMesh` 등에는 해당 없음 → Tripo GLB 들어오면 임포트 설정 LOD 켜기.
- `OccluderInstance3D` + 베이크된 오클루더: 번화가처럼 큰 건물이 시야를 막는 곳에서 효과. 코드 생성 월드면 `BoxOccluder3D`를 건물 박스와 같은 크기로 붙이는 방식(베이크 불필요). 프로젝트 설정 `rendering/occlusion_culling/use_occlusion_culling = true` 필요.

**렌더링 설정**
- 셰이더 컴파일 끊김: 4.5 **Shader Baker**(익스포트 옵션)로 미리 컴파일. 개발 중엔 로딩 화면에서 모든 머티리얼을 한 번 그려 주는 워밍업.
- MSAA 3D 2x(현재) 유지가 툰+외곽선에 깔끔. 더 무거워지면 MSAA 끄고 FXAA/SMAA로.
- 그림자: `DirectionalLight3D`의 `directional_shadow_max_distance`를 40~60m로 줄이기(3인칭 도시엔 충분), 작은 프랍은 `cast_shadow = OFF`.
- SSAO/SSR/SDFGI/볼류메트릭 포그는 툰 스타일에 효과 대비 비용이 큼 → 기본 끔. 4.7 AreaLight3D·HDR 출력은 필요 없음.
- 저사양 대응: `Viewport.scaling_3d_mode`(FSR2/FSR1)와 `scaling_3d_scale` 0.75 옵션을 그래픽 설정에 노출.

**스크립트**
- `_process`를 개체마다 두지 말고 매니저 1개에서 배열을 돌기(`city.gd` 행인 이미 이 방식).
- 정적 타입(`var x: int`)은 GDScript 최적화 경로를 탄다. 핫 루프는 `PackedFloat32Array`/`PackedVector3Array`.
- 192팀 시즌 시뮬은 내 경기 외엔 결과만, 무거운 계산은 `WorkerThreadPool` 또는 프레임 분할(SPEC 6장).

**측정**
- 기준선: 지금 FPS가 vsync 상한(240)에 붙어 있어 차이가 안 보인다(월드 세션 노트). 측정할 때는 `--disable-vsync`(또는 `display/window/vsync/vsync_mode` 끔)와 `Performance.TIME_PROCESS`, `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_OBJECTS_IN_FRAME`을 같이 기록할 것.

---

## 출처 (이날 확인)
- 저장소 수치·라이선스·릴리스: GitHub REST API (`gh api repos/...`), 각 README·릴리스 노트
- [Godot 4.7 릴리스](https://godotengine.org/releases/4.7/) · [4.6 릴리스](https://godotengine.org/releases/4.6/) · [4.6 IK 복귀](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/) · [4.5 릴리스](https://godotengine.org/releases/4.5/)
- [Godot 4.7 문서: 스켈레톤 리타기팅](https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- [Quaternius UAL](https://quaternius.com/packs/universalanimationlibrary.html) · [UAL 2](https://quaternius.com/packs/universalanimationlibrary2.html)
- 다운로드한 코드는 없다(README·LICENSE만 API로 읽음).
