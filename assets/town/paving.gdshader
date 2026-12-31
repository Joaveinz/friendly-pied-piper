shader_type spatial;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	vec2 p = abs(ground);
	vec2 uv = ground * 0.32;
	vec3 block = texture(stone, uv).rgb;
	float market = max(p.x - 10.7, p.y - 11.8);
	float street = max(p.x - 23.35, p.y - 2.85);
	float lanes = max(p.x - 21.0, abs(p.y - 9.35) - 1.8);
	float south = max(abs(ground.x - 4.0) - 3.0, abs(ground.y - 14.0) - 7.0);
	float edge = min(min(market, street), min(south, lanes));
	float court = max(abs(ground.x - 7.6) - 7.4, abs(ground.y - 20.6) - 3.5);
	float shortcut = max(abs(ground.x - 15.55) - 1.6, abs(ground.y - 14.5) - 5.0);
	float bend = smoothstep(18.0, 25.0, ground.x);
	float alley = max(abs(ground.x - 19.0) - 6.0, abs(ground.y - mix(19.6, 22.2, bend)) - 1.55);
	edge = min(edge, min(court, min(shortcut, alley)));
	float wear = texture(stone, ground * 0.051).r;
	if (edge > 1.5 * wear + 0.8 * block.r - 0.42) discard;
	float radius = length(ground + vec2(1.3, 0.0));
	float apron = 1.0 - smoothstep(2.22, 2.4, radius);
	float dirt = smoothstep(-1.8, 0.05, edge);
	ALBEDO = block * vec3(0.83,0.79,0.72) * (0.77 + wear - 0.35 * apron - 0.38 * dirt);
	NORMAL_MAP = texture(stone_normal, uv).rgb;
	NORMAL_MAP_DEPTH = 0.65;
	ROUGHNESS = 0.84;
}
