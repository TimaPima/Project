shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

void vertex() {
	VERTEX += NORMAL * 0.023;
}

void fragment() {
	ALBEDO = vec3(0.10, 0.90, 1.0);
}
