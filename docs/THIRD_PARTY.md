# 사용 중인 오픈소스

| 이름 | 버전 | 출처 | 라이선스 | 위치 | 용도 |
|---|---|---|---|---|---|
| Jolt Physics | Godot 4.7 내장 | Godot 엔진 | MIT | `project.godot` `physics/3d/physics_engine` | 3D 물리 엔진 |
| godot_debug_draw_3d | 1.7.3 | https://github.com/DmitriySalnikov/godot_debug_draw_3d | MIT | `addons/debug_draw_3d/` | 개발용 3D 디버그 그리기 (`DebugDraw3D.draw_line` 등). 바이너리는 Windows·Linux·macOS만 포함. 릴리스 빌드는 그리기가 빠진 라이브러리를 쓴다(`.enabled` 없는 template_release) |
| godot-debug-menu | v1.2.0 (d8a24c1) | https://github.com/godot-extended-libraries/godot-debug-menu | MIT | `addons/debug_menu/`, 자동 로드 `DebugMenu` | 게임 안 F3: FPS·프레임타임 표시 |
| gdtoolkit | 4.5.0 | https://github.com/Scony/godot-gdscript-toolkit | MIT | 엔진 밖 파이썬 툴 (`pip install "gdtoolkit==4.*"`) | `gdformat`(포맷), `gdlint`(린트). 게임에 포함 안 됨 |
