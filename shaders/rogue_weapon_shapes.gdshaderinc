uniform float clock;

float edge(float distance) {
	float aa = clamp(fwidth(distance), 0.018, 0.18);
	return 1.0 - smoothstep(-aa * 0.5, aa, distance);
}

float disk(vec2 p, float radius) {
	return edge(length(p) - radius);
}

float line_segment(vec2 p, vec2 a, vec2 b, float width) {
	vec2 span = b - a;
	return edge(length(p - a - span * clamp(dot(p - a, span) / dot(span, span), 0.0, 1.0)) - width);
}

float ring(float distance, float radius, float width) {
	return edge(abs(distance - radius) - width);
}

float falloff(float inner, float outer, float distance) {
	return 1.0 - smoothstep(inner, outer, distance);
}

float diamond(vec2 p, vec2 scale, float reach) {
	return edge(dot(abs(p), scale) - reach);
}

// The channels describe coverage, highlight and the soft edge around the shape.
vec3 flame(vec2 p, float time, int form) {
	float u = clamp((p.x + 0.97) / 1.83, 0.0, 1.0);
	float taper = smoothstep(0.0, 0.58, u) * (1.0 - smoothstep(0.77, 1.0, u));
	float flame_width = (form == 0 ? 0.69 : 0.47) * taper;
	float curl = sin(p.x * 8.8 - time * 1.8) * (1.0 - u) * 0.22;
	float heat = sin(p.x * 15.0 - time * 2.9 + sin(p.y * 9.0 + time)) * 0.5 + 0.5;
	float x_bounds = max(-0.97 - p.x, p.x - 0.87);
	float outer = edge(max(x_bounds, abs(p.y - curl) - flame_width * mix(0.74, 1.0, heat)));
	float tongue = abs(p.y - curl * 1.7 - sin(p.x * 4.8 - time) * 0.22);
	outer = max(outer, 0.73 * edge(max(x_bounds, tongue - taper * (0.11 + 0.13 * heat))) * (1.0 - u));
	float core = disk((p - vec2(0.39, 0.0)) * vec2(form == 0 ? 1.53 : 1.23, 2.8), 0.57);
	float seam = edge(max(x_bounds, abs(p.y - curl * 0.53) - taper * 0.13)) * (.28 + heat * .4);
	if (form == 2) {
		float coil = sin(p.x * 19.5 - time * 2.2) * taper * 0.44;
		seam = max(seam, edge(max(x_bounds, abs(p.y - coil) - 0.042)) * taper);
	}
	float glow = falloff(.24, 1.07, length((p - vec2(.18, 0.0)) * vec2(.9, 1.04)));
	return vec3(max(outer * .93, core), max(core, seam), glow);
}

vec3 water_drop(vec2 p, float time, int form) {
	vec2 body = (p - vec2(.19, 0.0)) * vec2(1.36, 1.30);
	if (form == 1) {
		body.x *= .84;
		body.y *= 1.35;
	}
	body.y *= mix(1.48, .88, smoothstep(-.70, .44, p.x));
	float d = length(body);
	float drop = edge(d - .77);
	float tail = line_segment(p, vec2(-.83, -.22), vec2(.07, 0.0), .13) * .57;
	float lip = ring(d, .68, .039) * (.28 + .72 * falloff(-.55, .24, p.y));
	float shine = disk((p - vec2(.31, -.22)) * vec2(1.8, 3.8), .35);
	float flow = sin(body.x * 9.0 + body.y * 4.6 - time * .8) * .12 + .24;
	return vec3(max(drop * .84, tail), (lip * .76 + shine + flow * drop) * drop,
		falloff(.28, .94, length(body)) * .73);
}

vec3 wind(vec2 p, float time, int form) {
	vec2 q = p * vec2(.97, 1.06);
	float d = length(q);
	float a = atan(q.y, q.x);
	float turn = a - d * 4.3 - time * .66;
	float turn_mask = smoothstep(-.1, .84, cos(turn * 2.0));
	float turbine = ring(d, .40 + .09 * sin(turn * 2.0), .048) * turn_mask;
	float wake = line_segment(p, vec2(-.9, -.31), vec2(.24, -.04), .059)
		* smoothstep(-.91, .07, p.x);
	float strand = line_segment(p, vec2(-.71, .44), vec2(.57, -.11), .040) * .60;
	float knot = disk((p - vec2(.16, 0.0)) * vec2(1.32, 1.55), form == 2 ? .20 : .28);
	float light = max(turbine, max(knot, wake * .87));
	float mist = falloff(.20, .98, d) * .89;
	return vec3(max(light, strand), max(knot, turbine * .66 + wake * .46), mist);
}

vec3 stone(vec2 p) {
	float facet = diamond(p - vec2(.05, -.03), vec2(.96, 1.39), .75);
	float chipped = edge(max(-.72 - p.x, abs(p.y - p.x * .25) - .69));
	float body = facet * chipped;
	float bevel = line_segment(p, vec2(-.50, -.04), vec2(.02, -.48), .038)
		+ line_segment(p, vec2(.02, -.48), vec2(.71, -.04), .041);
	float grain = sin(p.x * 33.1 + p.y * 42.7) * sin(p.x * 51.3 - p.y * 7.5);
	float seam = line_segment(p, vec2(-.61, .01), vec2(.49, -.12), .035);
	return vec3(body * (.84 + .14 * grain), body * (.24 + .61 * bevel + .52 * seam),
		falloff(.24, 1.0, length(p)) * .38);
}

vec3 prism(vec2 p, float time, int form) {
	vec2 q = p - vec2(.11, 0.0);
	float core = diamond(q, vec2(form == 1 ? .84 : 1.31, 1.72), .65);
	float rim = diamond(q, vec2(form == 1 ? .77 : 1.0, 1.25), .74) * (1.0 - core);
	float ray = line_segment(p, vec2(-.85, 0.0), vec2(.78, 0.0), .048);
	float spoke = line_segment(p, vec2(.12, -.67), vec2(.12, .67), .042);
	float shine = .63 + .22 * sin(time + p.x * 7.5);
	float frame = form == 2 ? ring(length(q), .59, .032) * smoothstep(.12, .68, abs(q.y)) : rim;
	return vec3(max(core, max(ray * .78, max(frame * .76, spoke * .71))), max(core * shine, ray * .90),
		falloff(.19, 1.0, length(p)) * .82);
}

vec3 wraith(vec2 p, float time, int form) {
	float u = clamp((p.x + 1.0) * .54, 0.0, 1.0);
	float wiggle = sin(p.x * 7.2 - time * 1.35) * (.27 - u * .16);
	float wing = diamond(vec2(p.x + .18, p.y - wiggle), vec2(.97, 1.33), .69);
	float tooth = diamond(p - vec2(.38, 0.0), vec2(1.09, 2.10), .44);
	float spine = edge(max(abs(p.x) - .84, abs(p.y - wiggle * .39) - .05)) * u;
	float shiver = sin(p.x * 19.0 + p.y * 10.0 - time * 2.6) * .5 + .5;
	float hollow = form == 2 ? 1.0 - disk(p * vec2(1.38, 1.4), .22) : 1.0;
	float shade = form == 2 ? .44 + shiver * .27 : .81 + shiver * .18;
	return vec3(max(tooth, max(wing * shade, spine)) * hollow, tooth * .60 + spine * .37,
		falloff(.23, 1.0, length(p)) * .88);
}

vec3 pellet(vec2 p, int form) {
	float belly = line_segment(p, vec2(-.40, 0.0), vec2(.41, 0.0), .28);
	float tip = line_segment(p, vec2(-.09, 0.0), vec2(.49, 0.0), .14);
	float seam = line_segment(p, vec2(-.53, -.22), vec2(.25, -.22), .057);
	if (form == 1) {
		belly = max(belly, ring(length(p * vec2(1.47, .93)), .61, .055) * .83);
	}
	return vec3(belly, max(tip, seam * .69), falloff(.21, .97, length(p)));
}

vec4 pistol_round(vec2 p, vec4 tint) {
	float outline = line_segment(p, vec2(-.40, 0.0), vec2(.36, 0.0), .53);
	float fill = line_segment(p, vec2(-.38, 0.0), vec2(.38, 0.0), .30);
	float glint = line_segment(p, vec2(-.12, -.04), vec2(.39, -.04), .15);
	vec3 shade = mix(vec3(.18, .10, .17), tint.rgb, fill);
	return vec4(mix(shade, vec3(1.0, .985, .89), glint * fill), outline * tint.a);
}

vec3 spark(vec2 p, int element) {
	if (element == 1) {
		float bead = disk(p * vec2(1.0, 1.15), .69);
		float highlight = disk(p + vec2(.23, .27), .23);
		return vec3(bead * .84, highlight * bead, disk(p, .82) * .60);
	}
	if (element == 2) return stone(p);
	if (element == 5) {
		float flare = max(diamond(p, vec2(.72, 3.9), .61), diamond(p, vec2(3.9, .74), .61));
		return vec3(flare, disk(p, .34), falloff(.0, .94, length(p)) * .8);
	}
	float d = length(p * vec2(.91, 1.83));
	float dot_light = edge(d - .55);
	return vec3(dot_light, falloff(.09, .59, d), falloff(.14, 1.03, d));
}

vec3 surface(vec2 p, float time, int form) {
	float a = atan(p.y, p.x);
	float r = length(p) + .020 * sin(a * 7.0 + time * .23) + .012 * cos(a * 11.0 - time * .4);
	float bank = 1.0 - smoothstep(.87, .97, r);
	float swirl = sin(a * 3.0 + r * 18.0 - time * .84);
	float current = smoothstep(.82, 1.0, swirl) * bank * smoothstep(.09, .41, r);
	float caustic = smoothstep(.66, 1.0, cos(p.x * 19.0 + sin(p.y * 12.0 + time * .45) * 2.3)
		* sin(p.y * 22.0 + sin(p.x * 8.0 - time * .31) * 1.4));
	float lip = ring(r, .88, .024) * (.46 + .54 * sin(a * 4.0 + time * .34) * .5 + .27);
	float ripple = ring(r, .44 + .10 * sin(time * .43), .018) * .40;
	float deep = form == 1 ? falloff(.18, .78, r) * .57 : .13;
	return vec3(bank * (.16 + caustic * .15 + deep) + lip * .48 + current * .20,
		(lip * .74 + caustic * .31 + ripple + current * .34) * bank, bank * .41);
}

vec3 shock(vec2 p, float age, float time, int element) {
	float a = atan(p.y, p.x);
	float wobble = (element == 1 ? .021 : .050) * sin(a * 9.0 + time);
	float r = length(p) + wobble;
	float front = mix(.21, .90, 1.0 - (1.0 - age) * (1.0 - age));
	float outer = ring(r, front, mix(.090, .030, age));
	float inner = ring(r, front * .71, .025);
	float beat = .54 + .46 * smoothstep(-.2, .64, sin(a * (element == 5 ? 4.0 : 7.0) + r * 4.0 + time));
	float flash = disk(p * vec2(.93, 1.23), .40) * (1.0 - smoothstep(.0, .42, age));
	return vec3(max(flash, outer * beat + inner * .46), flash + outer * beat * .65,
		falloff(.02, front + .08, r) * .78);
}

vec4 weapon_fx_ink(vec2 uv, vec4 parameters, vec4 ink) {
	vec2 p = uv * 2.0 - 1.0;
	int element = int(round(parameters.x));
	int kind = int(round(parameters.y));
	if (kind == 5) return pistol_round(p, ink);
	float age = parameters.z;
	int form = int(floor(parameters.w + .001));
	float time = clock * 7.4 + fract(parameters.w) * 12.0;
	vec3 shape;
	if (kind == 1) {
		shape = spark(p, element);
	} else if (kind == 2) {
		shape = shock(p, age, time, element);
	} else if (kind == 3) {
		shape = surface(p, time, form);
	} else if (kind == 4) {
		float glow = falloff(0.015, 0.94, length(p)) * falloff(0.01, 1.0, length(p));
		shape = vec3(glow, glow * .55, 0.0);
	} else if (element == 3) {
		shape = flame(p, time, form);
	} else if (element == 1) {
		shape = water_drop(p, time, form);
	} else if (element == 4) {
		shape = wind(p, time, form);
	} else if (element == 2) {
		shape = stone(p);
	} else if (element == 5) {
		shape = prism(p, time, form);
	} else if (element == 6) {
		shape = wraith(p, time, form);
	} else {
		shape = pellet(p, form);
	}
	vec3 light = mix(ink.rgb, vec3(1.0, .985, .955), .89);
	if (element == 3) light = vec3(1.0, .929, .65);
	float heat = clamp(shape.y, 0.0, 1.0);
	vec3 base = ink.rgb * (.75 + .25 * clamp(shape.x, 0.0, 1.0));
	float alpha = max(shape.x, shape.z * .27) * ink.a * falloff(.86, 1.0, max(abs(p.x), abs(p.y)));
	return vec4(mix(base, light, heat), clamp(alpha, 0.0, 1.0));
}
