shader_type spatial;
// Skin and clothes on one mesh. CharacterModel bakes the clothes into COLOR:
// rgb is the cloth, a is 1 where there is cloth and 0 on bare skin.
//
// Drawn in the see-through pass after the walls, and writing depth, so walls
// never tint a person. The prepass is what lets it cast a shadow.
render_mode blend_mix, depth_prepass_alpha, cull_back;

uniform sampler2D albedo_map : source_color;
uniform sampler2D normal_map : hint_normal;
uniform sampler2D roughness_map : hint_default_white;
// Hair and eyes have no COLOR, which would read as white cloth.
uniform bool has_clothes = false;

// The colour of the person's state, as light along their outline.
instance uniform vec4 rim : source_color = vec4(0.0);
instance uniform float rim_strength = 0.0;
// See LookPreset.person_lift.
instance uniform float lift = 0.0;

void fragment() {
	float covered = has_clothes ? COLOR.a : 0.0;
	vec3 cloth = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(texture(albedo_map, UV).rgb, cloth, covered);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	// Cloth hides the muscles underneath.
	NORMAL_MAP_DEPTH = mix(1.0, 0.0, covered);
	ROUGHNESS = mix(texture(roughness_map, UV).g, 0.85, covered);
	SPECULAR = 0.3;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	EMISSION = rim.rgb * rim_strength * edge + ALBEDO * lift;
	ALPHA = 1.0;
}
