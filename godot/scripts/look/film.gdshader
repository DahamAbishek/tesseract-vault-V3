shader_type canvas_item;
// Grain and a vignette over the 3D picture, under the HUD. It only adds a
// little grey or black, so it never has to read the screen back.
render_mode unshaded, blend_premul_alpha;

uniform float grain = 0.0;
uniform float vignette = 0.0;
// Changes every frame in play. Fixed for tests, so the grain stands still.
uniform float seed = 0.0;

float noise(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233)) + seed) * 43758.5453);
}

void fragment() {
	// Mixing in noise by `grain` moves a pixel by at most half of that.
	float speck = noise(floor(FRAGCOORD.xy)) * grain;
	float corner = smoothstep(0.45, 1.0, length((UV - 0.5) * vec2(1.25, 1.1)) * 1.25) * vignette;
	COLOR = vec4(vec3(speck) * (1.0 - corner), grain + corner * (1.0 - grain));
}
