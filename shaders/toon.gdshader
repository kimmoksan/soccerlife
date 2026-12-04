shader_type spatial;
// 카툰 셰이딩. 스타일별로 파라미터만 바꾼다 (main.gd STYLES)
uniform vec4 albedo : source_color = vec4(1.0);
uniform float shadow_level = 0.35;   // 그늘 밝기
uniform bool hatch = false;          // 코믹 스타일: 그늘에 사선 해칭
uniform float rim = 0.0;             // SD 스타일: 가장자리 하이라이트
uniform bool use_color = false;      // MultiMesh 인스턴스 색(COLOR)을 곱한다 (도시 건물 등)

void fragment() {
	ALBEDO = use_color ? albedo.rgb * COLOR.rgb : albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * rim * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * ATTENUATION;
	float lit = smoothstep(0.0, 0.03, ndl);
	float hi = smoothstep(0.55, 0.58, ndl);
	float band = shadow_level + lit * (0.75 - shadow_level) + hi * 0.25;
	if (hatch && lit < 0.5) {
		float line = step(0.6, fract((FRAGCOORD.x + FRAGCOORD.y) / 6.0));
		band *= 1.0 - line * 0.6;
	}
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band / PI;
}
