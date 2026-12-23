shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
uniform float anime_cel_mix = 1.0;

float luminance(vec3 color) {
	return dot(color, vec3(.22, .69, .09));
}

// Use the neighbourhood colour as well as the centre: a dark one-pixel gap in a flower
// is part of the spray, while a branch several pixels across retains its silhouette.
vec2 foliage_pigment(vec3 color) {
	float green = smoothstep(.025, .085, color.g - max(color.r * 1.04, color.b * 1.02));
	float rosy = smoothstep(.006, .078, color.r - color.g) * smoothstep(-.050, .004, color.b - color.g);
	float lilac = smoothstep(.011, .08, color.b - color.g) * smoothstep(-.042, .006, color.r - color.g);
	float flower = max(rosy, lilac) * smoothstep(.12, .37, luminance(color));
	return vec2(green, flower);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dx = SCREEN_PIXEL_SIZE * vec2(1.95, .60);
	vec2 dy = SCREEN_PIXEL_SIZE * vec2(-.60, 1.95);
	vec3 center = texture(frame, uv).rgb;
	vec3 left = texture(frame, uv - dx).rgb;
	vec3 right = texture(frame, uv + dx).rgb;
	vec3 top = texture(frame, uv - dy).rgb;
	vec3 bottom = texture(frame, uv + dy).rgb;
	vec3 gx = right - left;
	vec3 gy = top - bottom;
	bool along_x = dot(gx, gx) < dot(gy, gy);
	vec2 along = along_x ? dx : dy;
	vec3 near_pair = along_x ? left + right : top + bottom;
	vec3 far_pair = texture(frame, uv - 2.02 * along).rgb + texture(frame, uv + 2.02 * along).rgb;
	vec3 painted = center * .18 + near_pair * .22 + far_pair * .11
		+ (top + bottom + left + right) * .04;
	vec3 solid = (left + right + top + bottom + center * 1.5) / 5.5;
	vec2 pigment = max(foliage_pigment(center), foliage_pigment(solid) * .94);
	vec2 neighbours = (foliage_pigment(left) + foliage_pigment(right)
		+ foliage_pigment(top) + foliage_pigment(bottom)) * .25;
	pigment = max(pigment, smoothstep(vec2(.36), vec2(.74), neighbours));
	float botanical = max(pigment.x, pigment.y);
	float boundary = max(length(gx), length(gy));
	vec3 architectural = mix(center, near_pair * .5, .21 * (1. - smoothstep(.09, .32, boundary)));
	vec3 col = mix(architectural, painted, botanical * .94);
	float value = luminance(col);
	vec3 green_shadow = mix(vec3(.13, .22, .15), vec3(.36, .53, .23), smoothstep(.08, .45, value));
	vec3 greens = mix(green_shadow, vec3(.71, .83, .42), smoothstep(.40, .80, value));
	float ochre=smoothstep(.014,.075,solid.r-solid.b)*(1.-smoothstep(.012,.058,solid.g-solid.r));
    float isolated=pigment.x*(1.-smoothstep(.22,.61,neighbours.x))*ochre;
    col=mix(col,solid,isolated*.58);
    col=mix(col,greens,pigment.x*.61*(1.-.86*isolated));
    col+=vec3(.014,.006,-.006)*ochre*(1.-pigment.y);
	vec3 lavender = mix(vec3(.46, .38, .50), vec3(.89, .75, .88), smoothstep(.16, .56, value));
	vec3 blossom = mix(lavender, vec3(1., .95, .992), smoothstep(.55, .83, value));
	col = mix(col, blossom, pigment.y * .83);
	float sky = smoothstep(.045, .25, col.b - col.r) * smoothstep(.35, .76, col.b);
	col = mix(col, col * vec3(.91, 1.025, 1.04) + vec3(.014, .025, .015), sky * .51);
	col = mix(col, col * .94 + vec3(.034, .031, .032), 1. - smoothstep(.07, .47, value));
	COLOR = vec4(mix(center, col, anime_cel_mix), 1.);
}
