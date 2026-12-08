// Vesoljsko nebo: temno modro-vijoličen gradient, meglice in dve plasti zvezd.
// Uporablja ga glavni meni in ScenePolish (namesto enobarvnega ozadja v scenah).
shader_type sky;

uniform float nebula_strength : hint_range(0.0, 2.0) = 1.0;
uniform float star_brightness : hint_range(0.0, 5.0) = 3.0;

// Svetloba neba za osvetljevanje (ambient + odsevi). Vidno ozadje je temno vesolje,
// osvetljava pa "hemisfera": hladno od zgoraj, vijoličasto ob obzorju, toplo-sivo od spodaj.
// Tako ima vsaka stran modela nekaj svetlobe – nobena ploskev ni čisto črna.
uniform vec3 light_top : source_color = vec3(0.62, 0.70, 1.0);
uniform vec3 light_horizon : source_color = vec3(0.72, 0.64, 0.86);
uniform vec3 light_ground : source_color = vec3(0.30, 0.27, 0.34);
uniform float light_energy : hint_range(0.0, 3.0) = 1.0;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i + vec3(0.0, 0.0, 0.0)), hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		v += a * noise3(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

float stars(vec3 d, float scale, float threshold) {
	vec3 p = d * scale;
	vec3 c = floor(p);
	float h = hash13(c);
	if (h < threshold) {
		return 0.0;
	}
	vec3 off = vec3(hash13(c + 1.7), hash13(c + 3.1), hash13(c + 5.3)) - 0.5;
	float dist = length(fract(p) - 0.5 - off * 0.5);
	return (1.0 - smoothstep(0.0, 0.16, dist)) * (0.4 + 0.6 * (h - threshold) / (1.0 - threshold));
}

void sky() {
	vec3 d = normalize(EYEDIR);

	if (AT_CUBEMAP_PASS) {
		// Svetloba za osvetljevanje (ambient + odsevi)
		vec3 light;
		if (d.y > 0.0) {
			light = mix(light_horizon, light_top, smoothstep(0.0, 0.8, d.y));
		} else {
			light = mix(light_horizon, light_ground, smoothstep(0.0, 0.4, -d.y));
		}
		COLOR = light * light_energy;
	} else {
		// Vidno ozadje: vesolje z meglicami in zvezdami
		vec3 col = mix(vec3(0.010, 0.012, 0.040), vec3(0.035, 0.025, 0.085), d.y * 0.5 + 0.5);

		float n1 = fbm(d * 2.2);
		float n2 = fbm(d * 3.4 + vec3(5.0, 1.0, 7.0));
		float band = exp(-pow((d.y + d.x * 0.35) * 2.2, 2.0));
		vec3 neb = vec3(0.0);
		neb += vec3(0.40, 0.12, 0.60) * pow(smoothstep(0.42, 0.85, n1), 2.0) * (0.6 + band);
		neb += vec3(0.05, 0.38, 0.60) * pow(smoothstep(0.50, 0.90, n2), 2.5) * (0.4 + band * 0.8);
		neb += vec3(0.9, 0.5, 0.3) * pow(smoothstep(0.62, 0.95, n1 * n2 * 1.6), 3.0) * 0.4;
		col += neb * nebula_strength;

		col += vec3(1.0, 0.96, 0.9) * stars(d, 180.0, 0.975) * star_brightness;
		col += vec3(0.8, 0.9, 1.0) * stars(d, 420.0, 0.985) * star_brightness * 0.55;

		COLOR = col;
	}
}
