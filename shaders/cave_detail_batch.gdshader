shader_type canvas_item;
render_mode unshaded;
uniform vec4 hatch_ink : source_color = vec4(.08,.08,.07,.24);
uniform vec4 crack_ink : source_color = vec4(0.0);
uniform vec4 fracture_ink : source_color = vec4(.12,.12,.10,.75);
uniform vec4 chip_ink : source_color = vec4(0.0);
uniform vec4 edge_ink : source_color = vec4(0.0);
uniform vec4 rim_ink : source_color = vec4(.82,.81,.76,.55);
uniform sampler2D combat_details : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 art_scratch=vec4(0.0);
uniform vec4 art_fissure=vec4(0.0);
uniform vec4 art_hatches=vec4(0.0);
uniform ivec2 chip_range;
varying vec4 art_region;
varying float half_length;
varying float half_width;
varying vec4 ink;
varying float is_fill;
void vertex(){
 is_fill=VERTEX_ID>=chip_range.x && VERTEX_ID<chip_range.y ? 1.0 : 0.0;
 half_length=(round(COLOR.r*255.0)*256.0+round(COLOR.g*255.0))/256.0;
 int kind=int(round(COLOR.b*255.0));
 // Match CaveStrokeBatch.setup: only the 2.0/1.8px strokes use fissures.
 art_region=(kind==1 || kind==4)?art_fissure:art_scratch;
 if(kind==0){ink=hatch_ink;half_width=1.1*.5;}
 else if(kind==1){ink=crack_ink;half_width=2.0*.5;}
 else if(kind==2){ink=fracture_ink;half_width=1.1*.5;}
 else if(kind==3){ink=chip_ink;half_width=.8*.5;}
 else if(kind==4){ink=edge_ink;half_width=1.8*.5;}
 else{ink=rim_ink;half_width=.9*.5;}
}
void fragment(){
 if(is_fill>.5){COLOR*=texture(combat_details,UV);}
 else{
  vec2 local=clamp(vec2(UV.x/(2.0*(half_length+1.5))+.5,UV.y/(2.0*(half_width+1.5))+.5),vec2(0.0),vec2(1.0));
  vec4 art=texture(combat_details,art_region.xy+local*art_region.zw);
  COLOR=vec4(art.rgb*ink.rgb,art.a*ink.a);
 }
}
