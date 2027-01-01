shader_type spatial;
// Every piece of architecture: CC0 PBR textures plus the dollhouse cutaway.
//
// How solid a surface is depends on which way it faces in the WORLD, worked
// out every frame. So a wall fades smoothly as its layer turns, a floor turns
// into a wall the same way, and nothing changes at the end of a turn.
render_mode blend_mix, cull_back, depth_draw_never;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.5);
// Average brightness of albedo_map, so `tint` is the colour you actually get.
uniform float albedo_mean = 0.5;
uniform float metallic = 0.0;

uniform float front_opacity = 0.05;
uniform float back_opacity = 0.3;
uniform float floor_opacity = 0.7;

// A second colour for parts marked as accents (COLOR.a is 0). Two see-through
// surfaces at the same depth have no fixed drawing order, one surface does.
uniform vec3 accent_tint : source_color = vec3(0.6);
uniform vec3 accent_opacity = vec3(0.14, 0.75, 0.9);
uniform float accent_light = 0.0;

// A second look for surfaces that turn into walkable floor.
uniform bool has_floor_look = false;
uniform sampler2D floor_albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 floor_tint : source_color = vec3(0.4);
uniform float floor_albedo_mean = 0.5;

// Below 1 while the view is limited to another floor, or a door is opening.
instance uniform float fade = 1.0;
// Colour of this room's painted marks. Without one the accent colour is used.
instance uniform vec4 mark_tint : source_color = vec4(0.0);
// Lights up a doorway the player can step through.
instance uniform float glow = 0.0;

// Darkening toward the edges of a room, which is where light gets lost. In the
// room's own space, so it turns along. 0 is off.
uniform float corner_shade = 0.0;
// Half the inside of a room, and how far the shade reaches from the edge.
const float INNER_HALF = 1.84;
const float SHADE_REACH = 0.45;
// Extra solidity of a near wall toward its edges, and a faint light there.
uniform float edge_hold = 0.0;
uniform float edge_light = 0.0;
const float HOLD_REACH = 0.22;
// The far side of the vault sinks into haze. Measured from the vault's middle,
// so zooming doesn't change it.
uniform float haze = 0.0;
uniform vec3 haze_color : source_color = vec3(0.1, 0.13, 0.18);
const float VAULT_RADIUS = 9.0;

varying float opacity;
varying float nearness;
varying vec2 from_edge;
varying float floorness;

void vertex() {
	// The mesh says which way out of the room this surface looks (COLOR).
	vec3 outward = normalize(mat3(MODEL_MATRIX) * (COLOR.rgb * 2.0 - 1.0));
	// The vault is centred on the world origin.
	float toward_camera = dot(outward, normalize(CAMERA_POSITION_WORLD));
	floorness = smoothstep(0.5, 1.0, -outward.y);
	// A face lies in its own XY plane.
	from_edge = INNER_HALF - abs(VERTEX.xy);
	// A floor is only solid from above. Seen from below it is a front wall.
	vec3 solid = COLOR.a > 0.5 ? vec3(front_opacity, back_opacity, floor_opacity) : accent_opacity;
	nearness = smoothstep(-0.3, 0.3, toward_camera);
	opacity = mix(mix(solid.y, solid.z, floorness), solid.x, nearness);
}

// Keeps the texture's light and dark, and takes the colour from `wanted`.
vec3 tinted(vec3 texel, vec3 wanted, float mean) {
	return clamp(wanted * dot(texel, vec3(0.2126, 0.7152, 0.0722)) / mean, 0.0, 1.0);
}

void fragment() {
	vec3 albedo = tinted(texture(albedo_map, UV).rgb, COLOR.a > 0.5 ? tint : (mark_tint.a > 0.5 ? mark_tint.rgb : accent_tint), albedo_mean);
	vec3 bumps = texture(normal_map, UV).rgb;
	if (has_floor_look) {
		// Painted marks stay visible on the floor.
		float plated = floorness * step(0.5, COLOR.a);
		albedo = mix(albedo, tinted(texture(floor_albedo_map, UV).rgb, floor_tint, floor_albedo_mean), plated);
		bumps = mix(bumps, texture(floor_normal_map, UV).rgb, floorness);
	}
	vec2 shade = 1.0 - corner_shade * exp(-max(from_edge, 0.0) / SHADE_REACH);
	ALBEDO = albedo * shade.x * shade.y;
	// The same for light that comes from everywhere: reflections and ambient.
	AO = shade.x * shade.y;
	float depth = -VERTEX.z - length(CAMERA_POSITION_WORLD);
	FOG = vec4(haze_color, haze * smoothstep(-VAULT_RADIUS, VAULT_RADIUS, depth));
	NORMAL_MAP = bumps;
	ROUGHNESS = texture(roughness_map, UV).r;
	METALLIC = metallic;
	EMISSION = vec3(0.75, 0.9, 1.0) * glow + vec3(0.72, 0.82, 1.0) * edge_light + albedo * accent_light * step(COLOR.a, 0.5);
	float hold = edge_hold * nearness * exp(-max(min(from_edge.x, from_edge.y), 0.0) / HOLD_REACH);
	ALPHA = clamp((opacity + hold) * (1.0 + glow) * fade, 0.0, 1.0);
}
