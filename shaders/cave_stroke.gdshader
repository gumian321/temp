shader_type canvas_item;
render_mode unshaded;
uniform sampler2D combat_details : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 art_stroke=vec4(0.0);
uniform vec4 ink_color : source_color = vec4(1.0);
uniform float half_width=.5;
uniform bool mine_contact_shadow = false;
varying float half_length;
void vertex(){half_length=(round(COLOR.r*255.0)*256.0+round(COLOR.g*255.0))/256.0;}
void fragment(){
 if(mine_contact_shadow){
  float cross_fade=1.0-smoothstep(.15,1.0,abs(UV.y)/half_width);
  float end_fade=1.0-smoothstep(half_length,half_length+1.5,abs(UV.x));
  COLOR=vec4(.04,.03,.025,.34*cross_fade*end_fade);
 }else{
 vec2 local=clamp(vec2(UV.x/(2.0*(half_length+1.5))+.5,UV.y/(2.0*(half_width+1.5))+.5),vec2(0.0),vec2(1.0));
 vec4 art=texture(combat_details,art_stroke.xy+local*art_stroke.zw);
 COLOR=vec4(art.rgb*ink_color.rgb,art.a*ink_color.a);
 }
}
