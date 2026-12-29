shader_type canvas_item;
render_mode unshaded;

// All distances below are in mine units. Only the pool's own quad uses this material.
uniform int kind = 0; // poison, spores, lava
uniform float radius;
uniform float strength;
uniform float elapsed;
uniform vec2 origin;
uniform bool rich;
uniform sampler2D reach : repeat_enable, filter_nearest;

vec2 seed(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

float cloud(vec2 pt) {
	vec2 cell = floor(pt);
	vec2 f = fract(pt);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(seed(cell).x, seed(cell + vec2(1,0)).x, f.x),
			   mix(seed(cell + vec2(0,1)).x, seed(cell + vec2(1,1)).x, f.x), f.y);
}

vec4 slag(vec2 p, float shore, float mist) {
	// The gaps between adjacent, stationary chunks of basalt carry the heat.
	vec2 grid = p / 39.0 + vec2(mist, cloud(p / 11.0)) * .28;
	vec2 near = vec2(9.0);
	vec2 chunk = vec2(0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 tile = vec2(float(x),float(y));
			vec2 delta = tile + .12 + .76 * seed(floor(grid)+tile) - fract(grid);
			float d = dot(delta,delta);
			if (d < near.x) {
				near = vec2(d, near.x);
				chunk = floor(grid) + tile;
			} else {
				near.y = min(near.y, d);
			}
		}
	}
	float gap = sqrt(near.y) - sqrt(near.x);
	float breath = .5 + .5 * sin(elapsed * 1.8 + mist * 7.0 + seed(chunk).x * 3.0);
	float ember = 1.0 - smoothstep(.01, .078 + breath * .05, gap);
	float hot = max(ember, .85 * (1.0 - smoothstep(1.0, 4.5, shore)));
	float grain = rich ? cloud(p / 4.0) : mist;
	vec3 coal = mix(vec3(.095,.068,.068),vec3(.32,.17,.11), .52 * seed(chunk).y + .48 * grain);
	vec3 fire = mix(vec3(.94,.205,.038),vec3(1.0,.76,.26), hot * (.28 + .72 * breath));
	vec3 crust = coal + vec3(.44,.09,.01) * (1.0 - smoothstep(.0,.31,gap)) * strength;
	return vec4(mix(crust,fire,hot * strength), .94);
}

vec4 fumes(vec2 p, float shore, float mist) {
	bool spores = kind == 1;
	vec2 drift = vec2(sin(elapsed * .37) * 10.0, -elapsed * 6.0);
	float vapor = cloud((p + drift) / 74.0 + vec2(mist * .6));
	if (rich) vapor = mix(vapor,cloud((p - drift * .64) / 28.0),.33);
	vec3 deep = spores ? vec3(.22,.25,.15) : vec3(.065,.29,.18);
	vec3 light = spores ? vec3(.94,.85,.53) : vec3(.74,.89,.29);
	float density = smoothstep(.16,.91, .65 * vapor + .35 * mist);
	vec3 hue = mix(deep,light,density);
	float lip = (1.0 - smoothstep(1.0,5.5,shore)) * (.52 + .41 * mist);
	float glint = 0.0;
	if (strength > 0.0) {
		vec2 cell = p / (rich ? 46.0 : 65.0);
		vec2 rnd = seed(floor(cell));
		float age = fract(elapsed * (.36 + rnd.y * .31) + rnd.x);
		vec2 center = .22 + .56 * rnd - vec2(0,age * .11);
		float d = length(fract(cell) - center);
		float drop = spores ? 1.0 - smoothstep(.012,.072,d) :
			1.0 - smoothstep(.009,.035,abs(d - .032 - age * .082));
		glint = drop * sin(age * PI);
	}
	float edge = smoothstep(0.0,17.0,shore);
	float alpha = (.18 + .46 * density) * edge;
	return vec4(mix(hue, light, max(lip,glint)), max(max(alpha,lip),glint) * strength);
}

void fragment() {
	vec2 local = (UV * 2.0 - 1.0) * radius;
	float dist = length(local);
	float shore = radius - dist;
	if (shore < 0.0 || strength <= 0.0) discard;
	float turn = dist < .001 ? 0.0 : atan(local.y,local.x) / TAU;
	float limit = texture(reach,vec2(turn + .5/256.0,.5)).r * radius;
	if (dist > limit) discard;
	vec2 p = local + mod(origin,512.0);
	float mist = rich || kind == 2 ? cloud(p / 21.0) : .48;
	vec4 pool;
	if (kind == 2) pool = slag(p,shore,mist);
	else pool = fumes(p,shore,mist);
	pool.a *= smoothstep(0.0,1.15,min(shore,limit - dist));
	COLOR = pool;
}
