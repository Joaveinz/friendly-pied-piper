shader_type spatial;
render_mode cull_disabled;

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float side = min(UV.x, 1.0 - UV.x);
	float hem = 1.0 - UV.y;
	float border = min(side, hem);
	float band = abs(hem - 0.087);
	float diamond = abs(fract(UV.x * 9.0) - 0.5) + band * 9.0;
	float thread = min(abs(band - 0.052) - 0.007, abs(border - 0.014) - 0.005);
	float gold = 1.0 - smoothstep(-0.003, 0.003, min(thread, (diamond - 0.32) * 0.1));
	vec3 wool = mix(vec3(0.003, 0.01, 0.025), vec3(0.008, 0.085, 0.16), step(0.15, hem));
	ALBEDO = mix(wool, vec3(0.82, 0.49, 0.14), gold);
	ROUGHNESS = mix(0.92, 0.48, gold);
}
