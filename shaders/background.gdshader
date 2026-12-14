shader_type canvas_item;

// Fondo animado: degradado + nebulosa suave + viñeta
void fragment() {
	vec2 uv = UV;
	vec3 top = vec3(0.04, 0.04, 0.12);
	vec3 bot = vec3(0.10, 0.05, 0.18);
	vec3 col = mix(top, bot, uv.y);
	float g1 = 0.5 + 0.5 * sin(uv.x * 6.0 + TIME * 0.6 + sin(uv.y * 4.0 + TIME * 0.4) * 2.0);
	float g2 = 0.5 + 0.5 * sin(uv.y * 8.0 - TIME * 0.5 + uv.x * 3.0);
	col += vec3(0.05, 0.03, 0.10) * g1 * g2;
	float v = smoothstep(0.9, 0.3, distance(uv, vec2(0.5)));
	col *= 0.6 + 0.4 * v;
	COLOR = vec4(col, 1.0);
}
