shader_type canvas_item;
// Nyx : tout est noir, sauf autour des sources de lumière.
uniform vec3 lights[32];   // x, y, rayon (pixels de l'arène)
uniform int count = 0;
uniform vec2 size = vec2(384.0, 216.0);

void fragment() {
	vec2 p = UV * size;
	float light = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 d = abs(p - lights[i].xy);
		d = min(d, size - d);   // la lumière passe aussi par les bords
		light += smoothstep(lights[i].z, lights[i].z * 0.25, length(d));
	}
	COLOR = vec4(0.015, 0.01, 0.05, 0.97 * (1.0 - clamp(light, 0.0, 1.0)));
}
