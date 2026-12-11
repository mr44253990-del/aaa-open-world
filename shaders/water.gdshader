// RAKIB OPEN WORLD — animated water (sea + river + lake share one plane at y=0)
// Vertex waves + fresnel fake + depth-ish colour gradient. No real reflection
// (cheap fake: sun glint band). Runs on Forward+ and mobile.
// v0.6.0 Phase 3: deeper, more opaque blue (the old 0.75-alpha teal let
// the pale sand riverbed show through as a flat pale slab), no more
// checkerboard ripple (the sin(x)*sin(z) term tiled into a grid at
// grazing angles), shoreline foam from a baked height mask.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.02, 0.24, 0.34, 0.88);
uniform vec4 deep_color : source_color = vec4(0.005, 0.09, 0.24, 0.96);
uniform vec4 sky_reflect_color : source_color = vec4(0.55, 0.68, 0.85, 1.0);
uniform vec4 sun_glint_color : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform sampler2D shore_mask;
uniform float shore_foam = 0.0; // 1.0 when the mask texture is set (world.gd)
uniform float wave_height = 0.35;
uniform float wave_speed = 0.8;
uniform vec3 sun_dir = vec3(-0.38, 0.85, 0.38); // v0.5: matches the daytime sun (SW, 58 deg up)

varying vec3 world_pos;

float wave(vec2 p, vec2 dir, float freq, float speed) {
	return sin(dot(p, dir) * freq + TIME * speed);
}

float wave_sum(vec2 p) {
	return wave(p, vec2(1.0, 0.3), 0.08, 1.1 * wave_speed)
		+ wave(p, vec2(-0.6, 1.0), 0.16, 1.6 * wave_speed)
		// v0.9.0 Update 4 Part A: the 0.35-freq (18 m) wave at half
		// strength — at full strength its per-pixel normal aliased
		// into a checker pattern at steep/grazing angles (the town
		// aerial's sea and the beach horizon band).
		+ wave(p, vec2(0.8, -0.8), 0.35, 2.3 * wave_speed) * 0.5;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos = wp;
	// v0.6.0 Phase 3b: ONLY the coarse displacement here. The old
	// code computed wave_h and the analytic normal at the vertices
	// and interpolated them across the 125 m quads of the 16 km
	// plane — the 0.35-freq wave (18 m wavelength) aliased into
	// blocky patches, and the crest foam turned on/off per block:
	// the blue-white checkerboard in bridge.png. The fragment
	// shader now evaluates the waves per pixel instead.
	VERTEX.y += wave_sum(wp.xz) * wave_height;
}

void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - world_pos);
	// per-pixel wave height + analytic normal (no vertex aliasing)
	float h = wave_sum(world_pos.xz);
	float e = 2.0;
	float hx = wave_sum(world_pos.xz + vec2(e, 0.0));
	float hz = wave_sum(world_pos.xz + vec2(0.0, e));
	vec3 N = normalize(vec3(-(hx - h) * wave_height / e, 1.0, -(hz - h) * wave_height / e));
	// fine animated ripple detail so the surface is not a flat sheet.
	// v0.6.0 Phase 3: the old sin(x*1.7)*sin(z*2.3) term is a regular
	// grid — at grazing angles it read as a blue checkerboard
	// (bridge.png). Two non-aligned travelling waves instead.
	float rip = sin(world_pos.x * 1.31 + world_pos.z * 0.83 + TIME * 1.9)
		* 0.5 + sin(world_pos.x * 0.47 - world_pos.z * 1.93 - TIME * 1.3) * 0.5;
	N = normalize(N + vec3(rip * 0.05, 0.0, rip * 0.04));
	// v0.9.0 Update 4 Part A: the second detail layer was a
	// sin* sin product — two crossed standing waves whose
	// interference reads as a checkerboard at grazing angles.
	// Two non-aligned TRAVELLING waves instead (same family as
	// rip above), at lower amplitude so the surface keeps its
	// deep blue instead of sparkling white at a distance.
	vec2 scroll_uv = world_pos.xz + TIME * vec2(3.0, 1.5);
	float rip2 = sin(scroll_uv.x * 0.55 + scroll_uv.y * 0.31 + TIME * 0.7) * 0.5
		+ sin(scroll_uv.x * 0.23 - scroll_uv.y * 0.47 - TIME * 0.5) * 0.5;
	N = normalize(N + vec3(rip2 * 0.02, 0.0, rip2 * 0.016));
	// v0.9.0 Update 4 Part A: tighter fresnel (pow 4) so the sky
	// reflection only bites at true grazing angles, and a weaker
	// sky mix (0.35 -> 0.12, threshold 0.25 -> 0.45). The old
	// values washed the whole near sea pale white in the foam
	// close-up: at a 2 m camera the near water is ALL grazing
	// angle, so a 0.35 sky mix + crest foam + broad glint turned
	// the sea into milk. Near water must stay deep blue; the sky
	// mirror belongs at the horizon only.
	float fres = pow(1.0 - max(dot(V, N), 0.0), 4.0);
	// deep blue body, sky reflection at grazing angles (like the
	// reference coast: the sea mirrors the pale sky near the horizon).
	// v0.6.0 Phase 3d: the 0.7 sky mix + 0.35 crest foam whitened
	// the whole river into white marble (bridge.png 3b). Half the
	// sky mix, weaker foam — the river must stay blue.
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, clamp(fres * 1.2, 0.0, 1.0));
	col = mix(col, sky_reflect_color.rgb, clamp(fres * 0.9 - 0.45, 0.0, 1.0) * 0.12);
	float glint = pow(max(dot(reflect(-normalize(sun_dir), N), V), 0.0), 90.0);
	col += sun_glint_color.rgb * glint * 1.15;
	// v0.9.0 Update 3 Worker 2: broad secondary glint — a wide soft
	// sun-path shimmer so the glint is not one hard sparkle dot.
	// v0.9.0 Update 4 Part A: 0.18 -> 0.08 — the broad glint was
	// part of the near-field white wash.
	float glint2 = pow(max(dot(reflect(-normalize(sun_dir), N), V), 0.0), 18.0);
	col += sun_glint_color.rgb * glint2 * 0.08;
	// moving crest foam: whitens wave tops (weaker than before — the
	// old 0.55 whitened half the river at grazing angles)
	// v0.9.0 Update 4 Part A: 0.18 -> 0.10 for the same reason.
	// Round 2: 0.10 -> 0.06 — the U4 foam close-up still speckled
	// white in the near water.
	float foam = smoothstep(2.0, 2.8, h) * 0.06;
	col = mix(col, vec3(0.92, 0.96, 0.98), foam);
	// shoreline foam from the baked mask (terrain height near 0):
	// a ragged white edge where water meets land, pulsing slowly
	// with the waves so it reads as surf, not a painted line.
	// v0.9.0 Update 3 Worker 2: the old foam was invisible in the
	// water close-up — the mask line is 1-2 px (8-16 m) AND the
	// ripple factor could zero it (0.6+0.4*rip with rip=-1). Now:
	// multi-tap max sampling widens the band ~2x, the ripple floor
	// never drops below 0.6, and a soft wider outer wash (second
	// tap ring) gives the foam a real edge instead of a hairline.
	// The mask PNG itself was also dilated (2.3x). RED-FOAM TEST
	// (probe_u3_w2_foamred): the foam DOES render, but the first
	// version was far too wide (±4 texel wash at 0.30) and striped
	// by the wave ripple (0.8+0.2*rip) — it read as pale water, not
	// a foam edge. Narrowed: core taps ±1.0 texel, wash ±2.0 at
	// 0.12, ripple 0.9+0.1*rip, so the band is a solid white edge.
	// CORRECTION (red-foam test 2): the band was STILL ~90 m wide
	// and striped — the width came from the DILATED mask itself
	// (40-48 m) and the stripes from the SPATIAL pulse term
	// (sin(x*0.35+z*0.5) = ~10 m diagonal bands). So the mask was
	// re-baked to the generator's original (1-2 px, 8-16 m; see
	// tests/regen_u3_w2_foam.gd), the pulse is now time-only
	// (0.85+0.15*sin(TIME*0.9)), and the core has no ripple term —
	// the foam is a solid white edge that breathes with time.
	if (shore_foam > 0.5) {
		vec2 muv = (world_pos.xz + 4096.0) / 8192.0;
		// v0.9.0 Update 4 Part A (round 2): the foam was STILL a
		// wide flat white wash with a texel grid in the U4 foam
		// close-up. The width came from the 4-tap max (widens the
		// 8-16 m mask by a texel in every direction) PLUS the
		// ±2-texel outer wash (another ~16 m of white) — together
		// ~40 m of white — and the mask's 8 m texels (nearest)
		// read as squares. Now: core ONLY (single centre tap, no
		// max widening, no outer wash), so the band is the mask's
		// own 8-16 m edge, banded by the travelling surf stripe.
		// The crest foam above is also weaker (0.10 -> 0.06) so
		// the near water keeps its deep blue instead of speckling
		// white.
		// v1.0.0 Final (cinematic, W3): foam patches still read
		// broad — the mask was narrowed in the generator (band
		// |h+0.4|/1.6 -> /0.8) and the shader caps the mix at 0.85
		// with a sharper surf stripe (0.55+0.45 instead of
		// 0.7+0.3), so the edge is a ragged white line that
		// breathes, not a flat white wash.
		float shore = texture(shore_mask, muv).r;
		float pulse = 0.85 + 0.15 * sin(TIME * 0.9);
		float surf = 0.55 + 0.45 * sin(dot(world_pos.xz, vec2(0.22, 0.13)) + TIME * 1.4);
		float sfoam = shore * pulse * surf * 0.85;
		col = mix(col, vec3(0.93, 0.97, 0.99), clamp(sfoam, 0.0, 1.0));
	}
	ALBEDO = col;
	ALPHA = mix(shallow_color.a, deep_color.a, fres);
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
	NORMAL = N;
}
