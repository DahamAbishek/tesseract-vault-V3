shader_type spatial;
// A soft dark patch behind a person or a treasure, so they stand out from a
// lit room without having to glow themselves. Gone when seen from close by.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float strength = 0.0;
// From here to there, in metres from the camera, it fades in.
const float NEAR = 11.0;
const float FAR = 25.0;

void vertex() {
	// Upright, and turned to the camera.
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - centre));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(centre + across * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y, 1.0);
	COLOR.a = smoothstep(NEAR, FAR, distance(CAMERA_POSITION_WORLD, centre));
}

void fragment() {
	float edge = length((UV - 0.5) * 2.0);
	ALBEDO = vec3(0.006, 0.008, 0.012);
	ALPHA = strength * COLOR.a * smoothstep(1.0, 0.5, edge);
}
