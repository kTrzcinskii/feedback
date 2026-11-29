shader_type canvas_item;

// Soft ambient glow behind the player, used as the parry cooldown indicator.
// A bright core inside a wide halo with a faint static rim: plain and non-animated.
// ParryAura drives `strength`: 0 hides the glow completely.

/// Tint of the glow; alpha scales the overall opacity.
uniform vec4 aura_color : source_color = vec4(0.68, 0.45, 1.0, 1.0);
/// Overall intensity, 0..1. 0 disables the glow.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
/// How tightly the bright core is focused (higher = smaller, brighter core).
uniform float core_sharpness : hint_range(0.5, 8.0) = 4.0;
/// Exponent of the wide halo falloff (higher = the halo hugs the core more).
uniform float halo_falloff : hint_range(0.5, 4.0) = 1.6;
/// Radius of the faint rim, 0 (centre) to 1 (edge of the rect).
uniform float rim_radius : hint_range(0.2, 0.95) = 0.7;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float d = length(p) * 2.0;          // 0 at the centre, 1 at the edge of the rect

	float core = exp(-d * d * core_sharpness);
	float halo = pow(1.0 - clamp(d, 0.0, 1.0), halo_falloff);
	float rim = 1.0 - smoothstep(0.0, 0.09, abs(d - rim_radius));

	float alpha = clamp(core * 0.55 + halo * 0.45 + rim * 0.3, 0.0, 1.0) * strength;
	// Never touch the edge of the rect, so the glow never shows a hard border.
	alpha *= 1.0 - smoothstep(0.80, 1.0, d);

	COLOR = vec4(aura_color.rgb, aura_color.a * alpha);
}
