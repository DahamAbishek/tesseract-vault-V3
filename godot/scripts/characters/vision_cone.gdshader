shader_type spatial;
// A beam of light you can see, drawn flat so its colour stays the state's.
// Unshaded and without depth, so it never hides what is inside it.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 beam : source_color = vec4(1.0);
instance uniform float shown = 1.0;

void fragment() {
	// UV.x runs from the guard (0) to the far end (1).
	float along = mix(1.0, 0.45, UV.x);
	// The rim of the beam faces sideways. Softer there, like light in dust.
	float facing = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = beam.rgb;
	ALPHA = clamp(beam.a * along * mix(0.45, 1.0, facing) * shown, 0.0, 1.0);
}
