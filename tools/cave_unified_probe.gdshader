shader_type canvas_item;
render_mode unshaded;
uniform sampler2D rock_first : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_repeat : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ore_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 hatch_ink : source_color;
uniform vec4 crack_ink : source_color;
uniform vec4 fracture_ink : source_color;
uniform vec4 chip_ink : source_color;
uniform vec4 edge_ink : source_color;
uniform vec4 rim_ink : source_color;
uniform ivec4 layer_ends;
varying float mode;
varying float half_length;
varying float half_width;
varying vec4 ink;
varying vec3 mineral_tint;
varying float is_fill;
void vertex(){
 mode=VERTEX_ID<layer_ends.x?0.0:(VERTEX_ID<layer_ends.y?1.0:(VERTEX_ID<layer_ends.z?4.0:(VERTEX_ID<layer_ends.w?2.0:3.0)));
 mineral_tint=COLOR.rgb;
 is_fill=UV.y < -4000.0 ? 1.0 : 0.0;
 half_length=(round(COLOR.r*255.0)*256.0+round(COLOR.g*255.0))/256.0;
 int kind=int(round(COLOR.b*255.0));
 if(mode<.5){ink=vec4(0.0,0.0,0.0,.38);half_width=3.5;}
 else if(kind==0){ink=hatch_ink;half_width=1.1*.5;}
 else if(kind==1){ink=crack_ink;half_width=1.0;}
 else if(kind==2){ink=fracture_ink;half_width=1.1*.5;}
 else if(kind==3){ink=chip_ink;half_width=.8*.5;}
 else if(kind==4){ink=edge_ink;half_width=1.8*.5;}
 else{ink=rim_ink;half_width=.9*.5;}
}
void fragment(){
 if((mode>.5 && mode<1.5)||mode>3.5){
  vec3 sample_rgb=mode<1.5?texture(rock_first,UV).rgb:texture(rock_repeat,UV).rgb;
  float value=dot(sample_rgb,vec3(.299,.587,.114));COLOR=vec4(vec3(.44+value*.24),COLOR.a);
 }else if(mode>1.5 && mode<2.5){
  vec4 sample_color=texture(ore_texture,UV);
  float value=dot(sample_color.rgb,vec3(.299,.587,.114));
  float exposed=smoothstep(.015,.065,min(sample_color.g,sample_color.b)-sample_color.r);
  float tint_value=max(dot(mineral_tint,vec3(.299,.587,.114)),.01);
  vec3 mineral=clamp(vec3(value)*mineral_tint/tint_value,vec3(0.0),vec3(1.0));
  COLOR=vec4(mix(vec3(value),mineral,exposed),sample_color.a);
 }else if(is_fill<.5){
  vec2 q=abs(UV)-vec2(half_length,half_width);
  float distance_to_ink=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0);
  float pixel=max(length(vec2(dFdx(UV.y),dFdy(UV.y))),.0001);
  float coverage=clamp(.5-distance_to_ink/pixel,0.0,1.0);
  COLOR=vec4(ink.rgb,ink.a*coverage);
 }
}
