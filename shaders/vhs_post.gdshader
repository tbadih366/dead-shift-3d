shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float scanline_strength : hint_range(0.0, 0.4) = 0.05;
uniform float noise_strength : hint_range(0.0, 0.2) = 0.018;
uniform float warp_strength : hint_range(0.0, 0.05) = 0.001;
uniform float bleed_strength : hint_range(0.0, 0.02) = 0.002;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.0;
uniform float jitter_strength : hint_range(0.0, 0.03) = 0.0008;
uniform float blackout_mix : hint_range(0.0, 1.0) = 0.0;

float rand(vec2 coord) {
	return fract(sin(dot(coord, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME * 0.9;
	uv.x += (rand(vec2(floor(uv.y * 220.0), floor(t * 18.0))) - 0.5) * jitter_strength;
	float warp = sin(uv.y * 9.0 + t * 3.7) * warp_strength;
	uv.x += warp;
	uv.y += sin(uv.x * 12.0 + t * 1.7) * warp_strength * 0.3;

	vec2 drift = vec2(bleed_strength, 0.0);
	float r = textureLod(screen_tex, uv + drift, 0.0).r;
	float g = textureLod(screen_tex, uv, 0.0).g;
	float b = textureLod(screen_tex, uv - drift, 0.0).b;
	vec3 col = vec3(r, g, b);

	float scan = sin((uv.y + t * 0.6) * 720.0) * 0.5 + 0.5;
	col *= 1.0 - scan * scanline_strength;

	float grain = rand(floor(uv * vec2(640.0, 360.0)) + vec2(fract(t * 13.0), fract(t * 7.0))) - 0.5;
	col += grain * noise_strength;

	if (vignette_strength > 0.001) {
		float dist = distance(SCREEN_UV, vec2(0.5));
		col *= 1.0 - smoothstep(0.2, 0.8, dist) * vignette_strength;
	}

	if (blackout_mix > 0.001) {
		float bm = blackout_mix;
		col *= mix(1.0, 0.34, bm);
		float gray = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(gray), bm * 0.58);
		col.r += (rand(floor(uv * vec2(900.0, 500.0)) + vec2(t * 3.1, t * 1.7)) - 0.5) * 0.035 * bm;
	}

	COLOR = vec4(col, 1.0);
}
