shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/cave_mineral_lighting.gdshaderinc"
#include "res://shaders/open_mine_strata.gdshaderinc"
uniform sampler2D rock_first : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rock_repeat : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ore_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D combat_details : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 art_scratch=vec4(0.0);
uniform vec4 art_fissure=vec4(0.0);
uniform vec4 hatch_ink : source_color;
uniform vec4 crack_ink : source_color;
uniform vec4 fracture_ink : source_color;
uniform vec4 chip_ink : source_color;
uniform vec4 edge_ink : source_color;
uniform vec4 rim_ink : source_color;
uniform ivec4 layer_ends;
uniform ivec2 chip_range;
uniform bool mine_contact_shadow = false;
varying float mode;
varying float half_length;
varying float half_width;
varying vec4 ink;
varying vec3 mineral_tint;
varying vec2 mineral_position;
varying float is_fill;
varying vec4 art_region;
void vertex(){
 mode=VERTEX_ID<layer_ends.x?0.0:(VERTEX_ID<layer_ends.y?1.0:(VERTEX_ID<layer_ends.z?4.0:(VERTEX_ID<layer_ends.w?2.0:3.0)));
 mineral_tint=COLOR.rgb;
 mineral_position=VERTEX;
 is_fill=VERTEX_ID>=chip_range.x && VERTEX_ID<chip_range.y ? 1.0 : 0.0;
 half_length=(round(COLOR.r*255.0)*256.0+round(COLOR.g*255.0))/256.0;
 int kind=int(round(COLOR.b*255.0));
 art_region=(mode<.5 || kind==1 || kind==4)?art_fissure:art_scratch;
 if(mode<.5){ink=vec4(0.0,0.0,0.0,.38);half_width=mine_contact_shadow ? 6.5 : 3.5;}
 else if(kind==0){ink=hatch_ink;half_width=1.1*.5;}
 else if(kind==1){ink=crack_ink;half_width=1.0;}
 else if(kind==2){ink=fracture_ink;half_width=1.1*.5;}
 else if(kind==3){ink=chip_ink;half_width=.8*.5;}
 else if(kind==4){ink=edge_ink;half_width=1.8*.5;}
 else{ink=rim_ink;half_width=.9*.5;}
}
void fragment(){
 if(mode<.5 && mine_contact_shadow){
  float cross_fade=1.0-smoothstep(.15,1.0,abs(UV.y)/half_width);
  float end_fade=1.0-smoothstep(half_length,half_length+1.5,abs(UV.x));
  COLOR=vec4(.04,.03,.025,.34*cross_fade*end_fade);
 }else if((mode>.5 && mode<1.5)||mode>3.5){
  vec3 sample_rgb=mode<1.5?texture(rock_first,UV).rgb:texture(rock_repeat,UV).rgb;
  float value=dot(sample_rgb,vec3(.299,.587,.114));COLOR=vec4(mine_rock_color(.44+value*.24,mineral_position),COLOR.a);
 }else if(mode>1.5 && mode<2.5){
  COLOR=shade_mineral(texture(ore_texture,UV),mineral_tint,mineral_position);
 }else if(is_fill>.5){
  COLOR*=texture(combat_details,UV);
 }else{
  vec2 local=clamp(vec2(UV.x/(2.0*(half_length+1.5))+.5,UV.y/(2.0*(half_width+1.5))+.5),vec2(0.0),vec2(1.0));
  vec4 art=texture(combat_details,art_region.xy+local*art_region.zw);
  COLOR=vec4(art.rgb*ink.rgb,art.a*ink.a);
 }
}
