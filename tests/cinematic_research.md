# Cinematic research — v1.0.0 final update (written BEFORE any graphics change)

Sources: Godot 4 graphics docs (godot-toolkit graphics SKILL, cosmiclearn
Godot Compositor & Post-Processing, godot-ecs-gamedev-playbook 3D lighting,
Godot Forum "Realistic lighting in godot 4"), PlayCanvas CameraFrame docs,
Feather Engine post-processing docs, Autodesk Stingray shading docs,
Cinematix shader feature list. What makes GTA-style / Palworld-style /
cinematic-trailer footage look cinematic is NOT more polygons — it is light,
air and the lens. Our game stays low-poly; the win is making each frame read
like a photograph.

## 10 concrete techniques (Godot 4.7.2 equivalents)

1. **ACES filmic tonemapping + exposure** — `Environment.tonemap_mode =
   TONE_MAPPER_ACES`, exposure ~1.0, white ~6. ACES rolls highlights off
   smoothly instead of clipping to white; it is the single biggest
   "filmic" switch. Keep per-time-of-day exposure (dawn/dusk slightly
   lower, noon 1.0).
2. **Low warm sun + long soft shadows** — DirectionalLight3D at a low
   angle for golden hour (energy ~0.8–1.2, warm colour), PSSM shadow
   cascades tuned near/mid/far, shadow blur 0.1–0.8 (sharper at noon,
   softer at dawn/dusk). Long shadows are what sell "cinematic" in
   open-world trailers; a noon top-down sun looks flat.
3. **Height + aerial-perspective fog** — `fog_enabled`, warm light colour,
   density ~0.003–0.005, `fog_aerial_perspective` ~0.5, height fog for
   valleys. Fog must be COLOURED (warm at sunset, blue-grey at dawn),
   never plain grey — aerial perspective is what gives distant mountains
   depth instead of a white wall (our peak shot is currently a fogged
   white blur).
4. **Volumetric fog / light shafts (Forward+ only; gate it)** —
   `volumetric_fog_enabled`, density ~0.01–0.02 for misty jungle/morning.
   Expensive on mobile: enable on Med/High/Ultra, OFF on Low + FPS
   Booster. God-ray shafts through trees are the trailer money-shot.
5. **Glow / bloom with an HDR threshold** — `glow_enabled`, intensity
   ~0.6–1.0, strength ~1.2, `glow_bloom` ~0.1, HDR threshold ~1.0 so only
   the sun, water glint and lamps bloom — not the whole frame. Softlight
   blend. This makes sunsets and water shimmer read as "cinematic".
6. **Colour grading (LUT + adjustment)** — `adjustment_enabled` with a
   warm golden-hour LUT (or saturation ~1.15, contrast ~1.05, slight warm
   tint), cooler blue grade at night, desaturated cold grade on the snow
   peak. One grade per time-of-day, crossfaded with the day/night cycle.
   This is the "movie colour" of trailers.
7. **SSAO + subtle SSR (screen-space)** — `ssao_enabled` for contact
   shadows where houses/trees meet the ground (kills the floating look),
   `ssr_enabled` low for wet roads / water edges. SSAO is cheap-ish and
   grounds objects; keep it OFF on Low.
8. **Depth of field for cinematic camera only** — `dof_blur_far_enabled`
   on the cinematic/orbit camera (not the gameplay camera): subject
   sharp, background softly blurred. Trailers cut to a shallow-DOF
   beauty shot; gameplay stays sharp for playability.
9. **Vignette + film grain (subtle)** — a light vignette (darkened
   corners, ~0.2–0.3) focuses the eye to frame centre like a camera
   lens; a whisper of grain hides low-poly banding. Keep both very
   subtle — heavy vignette looks like a filter, not a film.
10. **Cinematic camera language** — slow dolly/orbit sweeps (not static
    shots), low-angle hero shots looking up at the peak/town, golden-hour
    time-of-day for beauty shots, rule-of-thirds framing, foreground
    framing (branches/rocks at the frame edge). The existing cinematic
    camera (`scripts/cinematic.gd`) should get golden-hour presets +
    slow eased moves + a letterbox option for trailer shots.

## Performance guardrails (must hold)
- Low preset + FPS Booster ON must stay playable on a normal phone:
  volumetric fog OFF, SSAO OFF, glow OFF or minimal, DoF OFF on Low.
- All of 1–3 + 6 are nearly free (tonemap/fog/grading); 4, 5, 7, 8 are
  the gated ones. Gate every expensive effect by quality preset.
- Mobile renderer path: verify the chosen settings also work under the
  Mobile/Compatibility renderer where they apply, and never crash it.
