shader_type spatial;
// 뒤집힌 껍데기 방식 외곽선
render_mode unshaded, cull_front;
uniform vec4 outline_color : source_color = vec4(0.12, 0.12, 0.18, 1.0);
uniform float thickness = 0.12;

void vertex() {
	// shortcut: 원점 중심 볼록 도형용(박스 모서리 틈 방지), Tripo 모델 들어오면 NORMAL 기반으로 바꿀 것
	VERTEX += normalize(VERTEX) * thickness;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
