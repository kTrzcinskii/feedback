shader_type canvas_item;

// Full-screen impact effect driven by the GameFeel autoload.
// Parry: radial chromatic aberration centred on the parry, an expanding shockwave ring, a
// flash weighted toward the impact point and a brief vignette pulse.
// Damage: a red tint that creeps in from the screen edges (hurt) or floods most of the
// screen (death). Both can be active at once.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

/// Impact point in viewport UV space (0..1).
uniform vec2 impact_center = vec2(0.5, 0.5);
/// 0 right after the parry, 1 when the effect is over.
uniform float impact_progress : hint_range(0.0, 1.0) = 1.0;
/// Intensity of the parry effect, 0..1. 0 disables it.
uniform float impact_strength : hint_range(0.0, 1.0) = 0.0;
/// Chromatic aberration at the peak, in pixels.
uniform float aberration_px : hint_range(0.0, 40.0) = 2.5;
/// Half-width of the shockwave ring, in screen heights.
uniform float ring_width : hint_range(0.0, 0.5) = 0.025;
/// Brightness of the shockwave ring, 0..1.
uniform float ring_intensity : hint_range(0.0, 1.0) = 0.45;
/// Strength of the flash right after the hit, 0..1.
uniform float flash_strength : hint_range(0.0, 1.0) = 0.45;
/// Strength of the vignette pulse that pulls the eye to the impact, 0..1.
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.18;
/// Colour of the shockwave and the flash.
uniform vec4 impact_color : source_color = vec4(0.80, 0.74, 1.0, 1.0);
/// Colour of the damage tint; alpha is the tint's peak opacity at the edges.
uniform vec4 edge_color : source_color = vec4(0.9, 0.1, 0.15, 0.85);
/// Intensity of the damage tint, 0..1. 0 disables it.
uniform float edge_strength : hint_range(0.0, 1.0) = 0.0;
/// How far the damage tint reaches toward the centre: 0 = corners only, 1 = the whole screen.
uniform float edge_reach : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 screen_px = 1.0 / SCREEN_PIXEL_SIZE;

	vec3 color = texture(screen_tex, uv).rgb;

	// Everything eases out over the effect: `fade` linearly, `fade_fast` quadratically.
	float fade = 1.0 - impact_progress;
	float fade_fast = fade * fade;
	float active = impact_strength * fade;

	// --- Parry: everything is measured from the impact point, in screen heights ---
	vec2 rel_px = (uv - impact_center) * screen_px;
	float dist_px = length(rel_px);
	float dist = dist_px * SCREEN_PIXEL_SIZE.y;
	vec2 dir = rel_px / max(dist_px, 0.5);
	float near_impact = exp(-dist * 2.0);

	// Chromatic aberration: red and blue split away from the impact, strongest near it, gone quickly.
	float split = aberration_px * impact_strength * fade_fast * (0.35 + near_impact);
	color.r = texture(screen_tex, uv + dir * split * SCREEN_PIXEL_SIZE).r;
	color.b = texture(screen_tex, uv - dir * split * SCREEN_PIXEL_SIZE).b;

	// Shockwave ring expanding from the impact, thinning out as it goes.
	float radius = mix(0.06, 1.0, impact_progress);
	float ring = 1.0 - smoothstep(0.0, ring_width, abs(dist - radius));
	color += impact_color.rgb * ring * active * ring_intensity;

	// Flash right after the hit, brightest at the impact point.
	color = mix(color, impact_color.rgb, active * fade * (0.10 + 0.55 * near_impact) * flash_strength);

	// Vignette pulse pulls the eye to the impact for the first moments only.
	color *= 1.0 - smoothstep(0.45, 1.1, dist) * active * fade * vignette_strength;

	// --- Damage: a tint that grows in from the screen edges ---
	vec2 aspect = vec2(screen_px.x / screen_px.y, 1.0);
	float edge_dist = length((uv - vec2(0.5)) * aspect);
	float edge = smoothstep(0.75 - edge_reach * 0.6, 0.95, edge_dist);
	color = mix(color, edge_color.rgb, edge * edge_strength * edge_color.a);

	COLOR = vec4(color, 1.0);
}
