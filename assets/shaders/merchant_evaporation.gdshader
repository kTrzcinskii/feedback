shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Break up the rising edge into small, briefly glowing flecks.
	vec2 cell = floor(UV * 32.0);
	float noise = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float remaining = 1.2 - UV.y + noise * 0.6 - progress * 2.0;
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.86, 0.53), 1.0 - smoothstep(0.0, 0.2, remaining));
	COLOR.a *= smoothstep(-0.2, 0.0, remaining);
}
