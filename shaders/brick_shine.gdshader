shader_type canvas_item;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Un destello diagonal recorre todos los ladrillos
void fragment() {
	float d = wpos.x * 0.6 + wpos.y * 0.8;
	float t = mod(TIME * 320.0, 1800.0) - 300.0;
	float band = smoothstep(60.0, 0.0, abs(d - t));
	COLOR.rgb += band * 0.35 * COLOR.a;
}
