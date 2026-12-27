shader_type canvas_item;
// Mixes the winter and summer pictures of a slice. Each pixel turns white once the
// snow at its height reaches its own mark, so a new day costs nothing to show.

uniform sampler2D summer : filter_linear_mipmap;
uniform sampler2D marks : filter_linear_mipmap;   // red: height, green: how much cover whitens it
uniform float cover[13];                          // 0 to 1, every 50 pixels of height
uniform bool crisp;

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
}
