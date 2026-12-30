shader_type spatial;
render_mode cull_back, depth_draw_never, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.03, 0.17, 0.2);
uniform vec3 clear_tint : source_color = vec3(0.62, 0.86, 0.84);
uniform float clarity : hint_range(0.1, 5.0) = 0.75;
uniform float flow_speed = 1.1;
uniform float refraction = 0.035;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

float scene_distance(vec2 uv, mat4 inverse_projection) {
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return -view.z / view.w;
}

void fragment() {
	float fall = smoothstep(0.1, 0.8, COLOR.r);
	float speed = flow_speed * mix(1.0, 4.0, fall);
	vec2 flow = vec2(UV.x, UV.y - TIME * speed);
	vec3 ripples = texture(ripple_normal, flow * vec2(0.16, 0.1)).xyz;
	ripples += texture(ripple_normal, vec2(UV.x * 0.31 + TIME * 0.02, (UV.y - TIME * speed * 0.6) * 0.21)).xyz;
	ripples *= 0.5;
	NORMAL_MAP = ripples;
	NORMAL_MAP_DEPTH = mix(0.55, 1.4, fall);

	float surface = -VERTEX.z;
	vec2 offset = (ripples.xy - 0.5) * refraction * clamp(scene_distance(SCREEN_UV, INV_PROJECTION_MATRIX) - surface, 0.0, 1.0);
	vec2 behind_uv = SCREEN_UV + offset;
	if (scene_distance(behind_uv, INV_PROJECTION_MATRIX) < surface) {
		behind_uv = SCREEN_UV;
	}
	float thickness = max(scene_distance(behind_uv, INV_PROJECTION_MATRIX) - surface, 0.0);
	float clear = exp(-thickness * clarity) * (1.0 - fall);

	float bubbles = texture(foam_noise, flow * vec2(0.22, 0.09)).r * texture(foam_noise, flow * vec2(0.09, 0.05) + 0.4).r;
	float shore = smoothstep(0.45, 0.0, thickness);
	float streaks = texture(foam_noise, flow * vec2(0.5, 0.025)).r;
	float foam = smoothstep(0.42, 0.7, bubbles + shore * 0.2 + COLOR.g * 0.3);
	foam = mix(foam * mix(0.3, 0.8, max(shore, COLOR.g)), smoothstep(0.25, 0.65, streaks), fall);

	ALBEDO = mix(deep_color * (1.0 - clear), vec3(0.85, 0.92, 0.93), foam);
	EMISSION = texture(screen_texture, behind_uv).rgb * clear_tint * clear * (1.0 - foam);
	ROUGHNESS = mix(0.06, 0.7, foam);
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.0, 0.06, thickness);
}
