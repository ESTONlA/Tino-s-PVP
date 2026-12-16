shader_type canvas_item;
render_mode unshaded;

uniform bool card = false;

void fragment() {
	vec4 tint = COLOR;
	vec2 scale = max(fwidth(UV), vec2(0.00001));
	vec2 pixels = UV / scale;
	vec2 extent = 1.0 / scale;
	if (card) {
		vec3 fill = vec3(mix(0.076, 0.036, UV.y));
		bool border = min(min(pixels.x, extent.x - pixels.x), min(pixels.y, extent.y - pixels.y)) < 1.0;
		vec2 far_edge = extent - pixels;
		bool top_left = (pixels.x < 16.0 && pixels.y < 2.0) || (pixels.x < 2.0 && pixels.y < 16.0);
		bool bottom_right = (far_edge.x < 16.0 && far_edge.y < 2.0) || (far_edge.x < 2.0 && far_edge.y < 16.0);
		COLOR = vec4(top_left || bottom_right ? vec3(0.90) : (border ? vec3(0.25) : fill), tint.a);
	} else {
		vec2 cell = mod(pixels, 48.0);
		float grid = 1.0 - smoothstep(0.0, 1.0, min(cell.x, cell.y));
		float shade = mix(0.042, 0.018, UV.y) + grid * 0.027;
		COLOR = vec4(vec3(shade), tint.a * 0.93);
	}
}
