shader_type spatial;
// 카툰 셰이딩: 빛을 3단계로 끊어서 칠한다
uniform vec4 albedo : source_color = vec4(1.0);

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * ATTENUATION;
	float band = 0.35 + smoothstep(0.0, 0.04, ndl) * 0.4 + smoothstep(0.55, 0.59, ndl) * 0.25;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band / PI;
}
