shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D portrait : filter_linear;
uniform float face;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float wave = sin(p.y * 59.0 + p.x * 4.0 + TIME * 2.5);
	float rim = length(p) + 0.033 * sin(17.0 * p.x + 2.0 * p.y)
		+ 0.06 * sin(8.0 * p.y - 5.0 * p.x) + 0.006 * wave;
	vec2 ripple = vec2(0.002 * wave, 0.002 * sin(p.y * 85.0 + TIME * 3.0));
	vec4 rat = texture(portrait, 1.0 - UV + ripple);
	vec3 water = mix(vec3(0.019, 0.041, 0.089), vec3(0.085, 0.165, 0.34), UV.y);
	float lights = 0.48 + 0.33 * wave + 0.19 * sin(p.y * 191.0 + TIME);
	water += vec3(0.95, 0.41, 0.086) * lights * exp(-pow(abs(p.x + 0.68 + 0.035 * wave) * 15.0, 2.0));
	water = mix(water, rat.rgb * vec3(0.88, 0.94, 1.0), rat.a * face * 0.91 * smoothstep(0.02, 0.27, UV.y));
	water += vec3(0.35, 0.50, 0.65) * lights * smoothstep(0.88, 0.94, rim);
	ALBEDO = water;
	ALPHA = (1.0 - smoothstep(0.94, 0.965, rim)) * 0.955;
}
