shader_type canvas_item;
// Mixes the winter and summer pictures of a slice. Each pixel turns white once the
// snow at its height reaches its own mark, so a new day costs nothing to show.
// The slope difficulty view goes over that. See slope_painter.gd for what is in lay.

uniform sampler2D summer : filter_linear_mipmap;
uniform sampler2D marks : filter_linear_mipmap;   // red: height, green: how much cover whitens it
uniform float cover[13];                          // 0 to 1, every 50 pixels of height
uniform bool crisp;

uniform sampler2D lay : filter_nearest, repeat_disable;
uniform float lay_shown = 0.0;                    // 0 to 1, fading in and out
uniform float line_every = 13.5;                  // height between two lines
uniform float thick_every = 5.0;                  // every so many lines is a thick one
uniform float line_width = 1.4;                   // screen pixels
uniform vec3 easy : source_color;
uniform vec3 middling : source_color;
uniform vec3 hard : source_color;
uniform vec3 extreme : source_color;
uniform vec3 edge : source_color;                 // around extreme ground
uniform vec3 ink : source_color;
uniform vec3 backdrop : source_color;

float height_of(vec4 at) {
	return (floor(at.g * 255.0 + 0.5) * 256.0 + floor(at.b * 255.0 + 0.5)) / 65535.0 * 600.0;
}

vec3 slope_view(vec2 uv, vec2 texel) {
	vec2 at = (floor(uv / texel) + 0.5) * texel;
	vec4 here = textureLod(lay, at, 0.0);
	if (here.a == 0.0) {
		return backdrop;
	}
	// Lines are at least one art pixel wide, and never thinner than line_width on screen.
	float reach = max(1.0, floor(line_width * fwidth(uv.x) / texel.x + 0.5));
	vec4 below = textureLod(lay, at + vec2(0.0, reach) * texel, 0.0);
	vec4 beside = textureLod(lay, at + vec2(reach, 0.0) * texel, 0.0);
	vec4 further = textureLod(lay, at + vec2(0.0, reach * 2.0) * texel, 0.0);
	vec4 aside = textureLod(lay, at + vec2(reach * 2.0, 0.0) * texel, 0.0);
	below = below.a == 0.0 ? here : below;
	beside = beside.a == 0.0 ? here : beside;
	further = further.a == 0.0 ? here : further;
	aside = aside.a == 0.0 ? here : aside;
	float slope = here.r;
	int code = int(here.a * 255.0 + 0.5) - 1;
	float shade = float(code % 8);
	int sign_part = code / 8;
	bool dark = slope >= 0.4;
	vec3 color = slope < 0.25 ? easy : slope < 0.4 ? middling : slope < 0.6 ? hard : extreme;
	color *= 1.12 - 0.1 * shade;
	float level = floor(height_of(here) / line_every);
	float big = floor(level / thick_every);
	vec3 line = dark ? mix(color, vec3(1.0), 0.32) : mix(color, ink, 0.78);
	if (level != floor(height_of(below) / line_every) || level != floor(height_of(beside) / line_every)) {
		color = line;
	}
	float thick = line_every * thick_every;
	if (big != floor(height_of(further) / thick) || big != floor(height_of(aside) / thick)) {
		color = dark ? mix(color, vec3(1.0), 0.45) : ink;
	}
	if ((slope >= 0.6) != (below.r >= 0.6) || (slope >= 0.6) != (beside.r >= 0.6)) {
		color = edge;
	}
	// Far out the signs would only be specks.
	if (reach < 2.0 && sign_part > 0) {
		color = sign_part == 1 ? vec3(1.0) : ink;
	}
	return color;
}

void fragment() {
	vec4 mark;
	vec4 green;
	if (crisp) {
		vec2 at = (floor(UV / TEXTURE_PIXEL_SIZE) + 0.5) * TEXTURE_PIXEL_SIZE;
		mark = textureLod(marks, at, 0.0);
		green = textureLod(summer, at, 0.0);
	} else {
		mark = texture(marks, UV);
		green = texture(summer, UV);
	}
	float at_height = clamp(mark.r * 12.0, 0.0, 11.999);
	int below = int(at_height);
	float here = mix(cover[below], cover[below + 1], fract(at_height));
	float need = mark.g * 1.25 - 0.25;
	// Seen from far off, one screen pixel covers several of ours, so its edge is softer.
	float soft = crisp ? 0.001 : 0.05;
	float white = smoothstep(need - soft, need + soft, here * (1.0 + 2.0 * soft) - soft);
	COLOR = mix(green, COLOR, white);
	if (lay_shown > 0.0) {
		COLOR.rgb = mix(COLOR.rgb, slope_view(UV, TEXTURE_PIXEL_SIZE), lay_shown);
	}
}
