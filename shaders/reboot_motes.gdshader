shader_type canvas_item;
render_mode unshaded, blend_mix;

// Instances are emitters. A group contains 32 quads with stable particle indices.
// All trajectories use the simulation clock, including pause, replay and slow motion.
uniform float seconds;
varying float shape;
uniform sampler2D flecks : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 samples[4];
const int SPRAY = 0;
const int ERUPT = 1;
const int JET = 2;
const int WHIRL = 3;
const int PEARL = 4;
const int TRAIL = 5;
const int BLAST = 6;
const int POOL = 7;
const int CUT = 8;
const int ARC = 9;
const int ORBIT = 10;
const int PRISM = 11;
const int PIN = 12;
const int CHOIR = 13;
float hash(float p) {
	p = fract(p*0.1031);
	p *= p + 33.33;
	return fract(p*(p+p));
}
vec2 axis(float a) { return vec2(cos(a),sin(a)); }
void vertex() {
	float id = round(VERTEX.x);
	float key = round(INSTANCE_CUSTOM.x*32.0);
	int kind = int(floor(0.5*key));
	float evo = mod(key,2.0);
	float length_px = INSTANCE_CUSTOM.y*1536.0;
	float width_px = INSTANCE_CUSTOM.z*512.0;
	float phase = INSTANCE_CUSTOM.w;
	float t = seconds;
	float h = hash(12.2+id*11.0);
	float z = hash(id*3.275+7.0);
	float sign_y = mod(id,2.0)*2.0-1.0;
	float speed = 0.8+h*0.4;
	float start = fract(id*0.618034+0.135);
	float u = fract(t*speed*2.8+start);
	float twinkle = sin(u*PI);
	float a = 0.0;
	float opacity = 1.0;
	vec2 pos = vec2(0.0);
	vec2 size = vec2(6.0,3.0);
	float limit = 32.0;
	shape = 0.0;
	if (kind == SPRAY) {
		limit = 11.0+21.0*evo;
		float s = (0.32+0.69*z)*sign_y;
		pos = vec2(u*length_px, u*width_px*s + (5.0+u*11.0)*sin(12.0*u+h*20.0));
		a = atan(s*width_px,max(1.0,length_px)) + 0.27*sin(u*10.0+7.0*z);
		size = vec2(10.0+24.0*h, 4.0+4.6*z)*(0.75+evo*0.55)*twinkle;
		opacity = smoothstep(0.02,0.40,twinkle);
	} else if (kind == ERUPT) {
		limit = 12.0+20.0*evo;
		float q = clamp((phase - h*0.17)*1.24,0.0,1.0);
		float vx = sign_y*(0.40 + z*1.13)*width_px;
		float vy = (0.48+h*0.70)*length_px;
		pos = vec2(vx*q, vy*(-2.55*q+1.81*q*q));
		a = atan(vy*(-2.55+3.62*q), vx);
		opacity = smoothstep(0.0,0.12,q)*(1.0-smoothstep(0.56,1.0,q));
		size = vec2(11.0+21.0*abs(1.45*q-1.0),4.6+z*5.1)*(0.77+evo*0.34);
		shape = h < 0.23 ? 3.0 : 0.0;
	} else if (kind == JET) {
		limit = 14.0 + 12.0*evo;
		float wave = 16.3*u-15.0*t+sign_y*1.57;
		pos = vec2(length_px*u, width_px*(0.39+z*0.32+u*0.85)*sign_y + 5.0*sin(wave));
		a = 0.17*sign_y + 0.16*cos(wave);
		size = vec2(11.0+15.0*z,3.4+3.8*h)*twinkle;
		shape = 1.0;
		if(id < 7.0) {
			pos = vec2(length_px - u*(24.0+h*63.0),sign_y*(width_px*0.37+u*(11.0+z*43.0)));
			a = -sign_y * (0.66+z*0.55);
			size = vec2(12.0,6.0)*twinkle;
		}
		opacity = smoothstep(24.0,98.0,length_px);
	} else if (kind == WHIRL || kind == PEARL || kind == POOL) {
		if (kind == WHIRL) {
			limit = 9.0+23.0*evo;
			u = fract(t*speed*0.83+start);
			a = 6.283*z + u*5.8 + 1.68*t;
			pos = axis(a)*length_px*(1.10-0.87*u);
			a += 1.83;
			size = vec2(16.0+10.0*z,5.0+h*5.0)*sin(PI*u);
			shape = 1.0;
		} else if (kind == PEARL) {
			limit = 2.0 + 9.0*evo;
			a = 6.283*start + t*speed*2.75;
			pos = axis(a)*length_px*(1.1+0.19*h);
			size = vec2(5.0+6.0*twinkle);
			shape = h < 0.5 ? 2.0 : 1.0;
		} else {
			limit = 3.0+9.0*evo;
			u = fract(t*(0.58+0.37*h)+start+phase);
			pos = axis(6.283*z)*length_px*(0.37+0.47*h);
			pos += vec2(9.0*sin(6.283*u+5.0*h),-(0.22+0.35*z)*length_px*u);
			size = vec2(5.0+10.0*z)*(0.61+0.48*evo)*sin(u*PI);
			opacity = 0.60+evo*0.34;
			shape = 1.0;
		}
	} else if (kind == TRAIL) {
		limit = 2.0+6.0*evo;
		u = fract(t*speed*4.0+start+phase);
		pos = vec2(-length_px*(u+0.13),sign_y*width_px*(0.25+0.73*u)*z);
		a = sign_y*0.14*sin(4.0*u+5.0*z);
		size = vec2(11.0+18.0*h,3.0+4.0*z)*(1.0-u)*(0.70+0.38*evo);
		if (z > 0.83) {
			shape = 2.0;
			size = vec2(10.0*sin(PI*u));
		}
		opacity = 1.0-u*u;
	} else if (kind == BLAST || kind == CUT) {
		limit = 5.0+evo*10.0;
		float q = clamp((phase-0.08*h)*1.18,0.0,1.0);
		float ease = 1.0-(1.0-q)*(1.0-q);
		a = 6.283*start + 0.47*z;
		float r = length_px * (0.18+ease*(0.62+0.50*z));
		if (kind == CUT) {
			a = (z*2.0-1.0)*width_px;
			r = length_px*(0.52+ease*(0.3+0.43*h));
		}
		pos = axis(a)*r + vec2(0.0,30.0*q*q);
		size = vec2((13.0+22.0*h)*(1.1-q),4.0+5.0*z)*(0.55+0.55*evo);
		if (h < 0.23) {
			shape = 2.0;
			size = vec2(9.0+12.0*evo)*sin(q*PI);
			a += q;
		} else if (h < 0.51) {
			shape = 3.0;
			a += q*4.0;
		}
		opacity = smoothstep(0.0,0.08,q)*(1.0-smoothstep(0.51,1.0,q));
	} else if (kind == ARC || kind == PRISM) {
		limit = kind == ARC ? 2.0+4.0*evo : 7.0+7.0*evo;
		float k = clamp((phase-h*0.36)*1.63,0.0,1.0);
		pos = vec2((z+0.15*k)*length_px,sign_y*k*width_px*(0.44+z));
		a = sign_y*(0.22+0.91*h);
		size = vec2(13.0+7.0*z,3.3+3.0*h)*sin(k*PI);
		shape = kind == PRISM ? 3.0 : 0.0;
	} else {
		limit = 2.0+6.0*evo;
		a = 6.283*start + t*(2.24+0.60*z);
		pos = axis(a)*length_px;
		if (kind == PIN || kind == CHOIR) {
			pos.y = pos.y*0.42 - u*width_px;
			a = -1.57;
			size = vec2(13.0+11.0*z,4.1+z*2.7)*twinkle;
			shape = kind == PIN ? 0.0 : 3.0;
		} else {
			size = vec2(11.0,4.0)*twinkle;
			a += 1.57;
		}
	}
	if(id >= limit || opacity < 0.02) {
		VERTEX = vec2(0.0);
	} else {
		vec2 unit = axis(a);
		VERTEX = pos + mat2(unit,vec2(-unit.y,unit.x))*((UV - 0.5)*size);
	}
	COLOR.a *= opacity;
}

void fragment() {
	vec4 tile = samples[int(round(shape))];
	vec4 ink = texture(flecks, (tile.xy + UV * tile.zw) / vec2(textureSize(flecks, 0)));
	float lum = dot(ink.rgb, vec3(0.33, 0.51, 0.16));
	// Preserve hand-inked charcoal edge definition on outer contours while lifting
	// the fleck interior to an incandescent, unmuddied elemental core.
	float core = smoothstep(0.20, 0.76, lum) * smoothstep(0.26, 0.88, ink.a);
	vec3 rim_tone = COLOR.rgb * (0.54 + 0.50 * lum);
	vec3 hot_core = mix(COLOR.rgb * 1.18, vec3(1.0, 0.98, 0.93), 0.30);
	vec3 mote_rgb = mix(rim_tone, hot_core, core);
	COLOR = vec4(clamp(mote_rgb, 0.0, 1.0), COLOR.a * ink.a * 0.94);
}
