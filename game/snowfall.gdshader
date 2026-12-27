shader_type canvas_item;
// Falling snow over the whole screen: three layers of square flakes, big ones nearest,
// under a grey haze that makes them show against white slopes.

uniform vec2 size;        // screen points
uniform vec2 moved;       // how far the view has scrolled, in screen points
uniform float clock;      // seconds of snowfall. Stands still while the game is paused
uniform float heavy;      // 0 to 1
uniform float wind;       // points a second, sideways
uniform float shown;      // fades the whole thing in and out

float roll(ivec2 cell, uint salt) {
	uint n = uint(cell.x) * 374761393u + uint(cell.y) * 668265263u + salt * 974634777u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	n = (n ^ (n >> 16u)) * 1911520717u;
	return float((n ^ (n >> 15u)) & 65535u) / 65535.0;
}

void fragment() {
	vec2 here = UV * size;
	float flake = 0.0;
	for (int layer = 0; layer < 3; layer++) {
		float near = float(layer);
		float wide = 21.0 + near * 11.0;
		vec2 at = here + moved * (0.55 + near * 0.25);
		at.y -= clock * (60.0 + near * 45.0);
		at.x -= clock * wind * (0.6 + near * 0.4) + sin(clock * (0.8 - near * 0.15) + at.y * 0.012 + near * 2.0) * 9.0;
		ivec2 cell = ivec2(floor(at / wide));
		if (roll(cell, uint(layer)) < mix(0.3, 0.95, heavy)) {
			float half_size = 1.2 + near * 0.7 + floor(roll(cell, uint(layer) + 7u) * 2.0) * 0.5;
			vec2 middle = 4.0 + vec2(roll(cell, uint(layer) + 11u), roll(cell, uint(layer) + 17u)) * (wide - 8.0);
			vec2 off = abs(at - vec2(cell) * wide - middle);
			if (max(off.x, off.y) <= half_size) {
				flake = max(flake, 0.8 + near * 0.1);
			}
		}
	}
	float haze = mix(0.14, 0.34, heavy);
	COLOR = vec4(mix(vec3(0.44, 0.53, 0.68), vec3(1.0), flake), max(haze, flake) * shown);
}
