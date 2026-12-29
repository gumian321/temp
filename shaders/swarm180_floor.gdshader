shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D shale : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 hall;
uniform vec2 camera_world;
uniform vec2 viewport_size;
uniform float camera_zoom = 1.0;
uniform float time_s;
uniform float late;
uniform float hurt;
uniform float feast;

// Use two offsets of the lithograph across each seam. Every mark stays fixed to the floor.
void fragment() {
	vec2 rel = UV - vec2(0.5);
	vec2 p = rel * viewport_size / camera_zoom + camera_world;
	vec2 tile = fract(p / 1430.0 + vec2(0.64,0.39));
	vec2 alt = fract(tile + 0.5);
	vec2 seam = smoothstep(vec2(0.0),vec2(0.06),min(tile,1.0-tile));
	vec3 a = mix(texture(ground_texture,vec2(alt.x,tile.y)).rgb,texture(ground_texture,tile).rgb,seam.x);
	vec3 b = mix(texture(ground_texture,alt).rgb,texture(ground_texture,vec2(tile.x,alt.y)).rgb,seam.x);
	vec3 rock = mix(b,a,seam.y);
	float shade = texture(shale, p / 1210.0 + vec2(0.13,0.19)).r;
	float r = length(p/hall);
	float grain = rock.g * 0.60 + (shade-0.18)*0.54;
	float v = dot(rel,rel);
	float stain = 0.5 + 0.25*sin(p.x*0.0053+sin(p.y*0.01)) + 0.25*cos(p.y*0.0065+p.x*0.0034);
	vec3 base = mix(vec3(0.094,0.110,0.139),vec3(0.085,0.177,0.178),stain);
	base = mix(base,vec3(0.186,0.089,0.119),late*(0.35+stain*0.48));
	base += vec3(grain*0.63-0.019);
	base *= 1.0-smoothstep(0.04,0.6,v)*0.58;
	base += vec3(0.10,0.076,0.037)*exp(-v*14.0)*(0.43+feast);
	float rough = (shade - 0.2) * 0.14;
	float rim = smoothstep(0.93,1.0,r + rough);
	float line = (1.0-smoothstep(0.0,0.005,abs(r-0.98-rough*0.24)));
	base *= 1.0 - rim * 0.82;
	base += (line * 0.74 + exp(-abs(r-0.98)*55.0)*0.24) * vec3(0.77,0.47,0.22);
	base += smoothstep(0.07,0.46,v)*hurt*vec3(0.64,0.026,0.04);
	COLOR = vec4(max(base,vec3(0.008)),1.0);
}
