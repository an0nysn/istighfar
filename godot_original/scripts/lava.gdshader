shader_type spatial;
render_mode unshaded, cull_disabled;

// 0 = molten lava, 1 = calm heavenly water (used for the Jannah ending)
uniform float heaven : hint_range(0.0, 1.0) = 0.0;

varying vec3 wpos;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * 0.28 + vec2(TIME * 0.02, TIME * 0.035);
	vec2 n = floor(uv);
	vec2 f = fract(uv);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(n + g);
			o = 0.5 + 0.5 * sin(TIME * 0.35 + 6.2831 * o);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	float crack = 1.0 - smoothstep(0.0, 0.14, edge);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.3 + wpos.z * 0.2);
	vec3 crust = mix(vec3(0.10, 0.015, 0.01), vec3(0.32, 0.05, 0.02), sqrt(d1));
	vec3 lava_col = crust + crack * vec3(1.7, 0.6, 0.1) * pulse;
	vec3 water_col = mix(vec3(0.05, 0.32, 0.42), vec3(0.55, 0.95, 0.95), crack * 0.45 + 0.1 * (1.0 - sqrt(d1)));
	ALBEDO = mix(lava_col, water_col, heaven);
}
