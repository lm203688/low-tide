shader_type canvas_item;

// Shimmer layer drawn over the horizon sea band (y 104..166).
// Keeping the animated surface above the backdrop gives the street a living tide
// without touching the pixel art underneath.
uniform float motion = 1.0;
uniform float intensity = 0.35;

void fragment() {
	vec2 uv = UV;
	float t = TIME * motion;
	float w1 = sin(uv.x * 34.0 + t * 1.6 + sin(uv.y * 16.0 + t * 0.7) * 0.8);
	float w2 = sin(uv.x * 13.0 - t * 1.1 + uv.y * 26.0);
	float w3 = sin(uv.x * 58.0 + t * 2.3);
	float waves = w1 * 0.45 + w2 * 0.4 + w3 * 0.15;
	float vertical = smoothstep(0.0, 0.16, uv.y) * (1.0 - smoothstep(0.84, 1.0, uv.y));
	float shimmer = smoothstep(0.55, 0.95, waves) * vertical;
	// Keep the colour close to the painted sea so it reads as glints, not a wash.
	vec3 sea = vec3(0.06, 0.24, 0.32);
	vec3 glint = vec3(0.62, 0.88, 0.88);
	vec3 col = mix(sea, glint, shimmer);
	float alpha = (0.10 + 0.55 * shimmer) * vertical * intensity * 2.2;
	COLOR = vec4(col, alpha);
}