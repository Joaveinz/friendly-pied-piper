shader_type spatial;
render_mode cull_disabled;

uniform float sway = 0.09;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.7 + world.x * 0.35 + world.z * 0.25) + 0.4 * sin(TIME * 4.1 + world.x * 1.3);
	VERTEX.xz += vec2(0.8, 0.5) * gust * sway * COLOR.a;
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = COLOR.rgb * 0.4;
}
