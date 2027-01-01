shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Modus: 0 = Einfarbig, 1 = Intermediär (Mischfarbe), 2 = Kodominant (Blau-Gelb gefleckt)
uniform int pattern_mode = 0;
uniform vec4 color_primary : source_color = vec4(0.20, 0.50, 0.80, 1.0);
uniform vec4 color_secondary : source_color = vec4(0.93, 0.75, 0.24, 1.0);
uniform vec4 color_intermediate : source_color = vec4(0.25, 0.65, 0.44, 1.0);
uniform float spot_seed = 1.0;
uniform float highlight_boost = 0.0;
uniform bool has_normal_map = false;
uniform sampler2D velvet_normal_map : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 local_pos;

// Kompakte prozedurale 3D-Fleckenfunktion (WebGL2 / GL Compatibility sicher)
float spot_field(vec3 p, float seed) {
	vec3 q = p * 5.2 + vec3(seed * 1.73, seed * 2.41, seed * 0.89);
	float v1 = sin(q.x) * cos(q.y) + sin(q.y * 1.27 + 1.1) * cos(q.z * 1.15);
	float v2 = cos(q.z * 1.65 - 0.7) * sin(q.x * 1.45 + 0.4);
	float v3 = sin((q.x + q.z) * 1.3 + seed * 3.1) * cos((q.y - q.x) * 1.1);
	return (v1 * 0.50 + v2 * 0.30 + v3 * 0.25);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 base_col = color_primary.rgb;

	if (pattern_mode == 1) {
		float micro = 0.025 * sin(local_pos.y * 18.0 + local_pos.x * 14.0);
		base_col = clamp(color_intermediate.rgb + vec3(micro), 0.0, 1.0);
	} else if (pattern_mode == 2) {
		float f = spot_field(local_pos, spot_seed);
		float mask = smoothstep(0.06, 0.20, f);
		base_col = mix(color_primary.rgb, color_secondary.rgb, mask);
	}

	// Sanfter, samtiger Animal-Crossing-Fresnel-Effekt für weichere, plastische Figuren
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);
	vec3 rim_tint = mix(base_col, vec3(0.98, 0.97, 0.93), 0.48);
	vec3 final_col = mix(base_col, rim_tint, fresnel * 0.28);

	// Feine Plüsch-/Filz-Mikrovariation gegen Plastik-Look
	float fuzz = 0.016 * sin(local_pos.x * 64.0) * sin(local_pos.y * 64.0) * sin(local_pos.z * 64.0);
	final_col = clamp(final_col + vec3(fuzz), 0.0, 1.0);

	ALBEDO = final_col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	SPECULAR = 0.08;

	if (has_normal_map) {
		NORMAL_MAP = texture(velvet_normal_map, UV * 3.0).rgb;
		NORMAL_MAP_DEPTH = 0.42;
	}

	if (highlight_boost > 0.001) {
		EMISSION = mix(final_col, vec3(1.0, 0.95, 0.78), 0.45) * (0.14 + fresnel * 0.30) * highlight_boost;
	}
}
