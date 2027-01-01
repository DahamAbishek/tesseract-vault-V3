shader_type spatial;
// Motes that hang in a room's air and only show in its lamp light. All their
// motion is worked out here from the time, so nothing has to be simulated.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float drift = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.7);
uniform float strength = 0.35;
// The lamp, in the room's own space, and how far its light shows dust.
instance uniform vec3 lamp = vec3(0.0);

varying float shown;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 sway = sin(drift * (0.1 + 0.15 * seed) + seed.yzx * 40.0) * 0.22;
	shown = smoothstep(3.0, 0.6, length(INSTANCE_CUSTOM.xyz * 3.2 - 1.6 - lamp)) * strength;
	// A flat speck that faces the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(at + sway, 1.0));
}

void fragment() {
	ALBEDO = color;
	ALPHA = shown * smoothstep(0.5, 0.1, length(UV - 0.5));
}
