shader_type spatial;
// Dollhouse cutaway: how solid a panel is depends on which way it faces in the
// WORLD, worked out every frame. So a wall fades smoothly as its layer turns,
// and nothing changes when the next state takes over at the end of a turn.
render_mode blend_mix, cull_back, depth_draw_never;

uniform vec3 floor_color : source_color = vec3(0.54, 0.44, 0.33);
uniform float floor_opacity = 0.42;
uniform float back_opacity = 0.20;
uniform float front_opacity = 0.05;

instance uniform vec4 tint : source_color = vec4(1.0);
// Below 1 while the view is limited to another floor.
instance uniform float fade = 1.0;

varying float opacity;
varying float floorness;

void vertex() {
	// A panel's local +z points out of its room.
	vec3 outward = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
	// The vault is centred on the world origin.
	float toward_camera = dot(outward, normalize(CAMERA_POSITION_WORLD));
	floorness = smoothstep(0.5, 1.0, -outward.y);
	// A floor is only solid from above. Seen from below it is a front wall.
	opacity = mix(mix(back_opacity, floor_opacity, floorness), front_opacity, smoothstep(-0.3, 0.3, toward_camera));
}

void fragment() {
	ALBEDO = mix(tint.rgb, floor_color, floorness * 0.7);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(opacity * tint.a * fade, 0.0, 1.0);
}
