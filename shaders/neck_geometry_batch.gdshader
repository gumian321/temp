shader_type canvas_item;
uniform sampler2D neck_data : filter_nearest, repeat_disable;
uniform sampler2D body_shells : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D body_legs : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D body_tail : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D body_line_data : filter_nearest, repeat_disable;
varying float body_active;
varying float body_kind;
varying vec4 body_clip;
uniform vec4 body_region_0 = vec4(0.0);
uniform vec4 body_rect_0 = vec4(0.0);
uniform vec2 body_size_0 = vec2(1.0);
uniform vec4 body_region_1 = vec4(0.0);
uniform vec4 body_rect_1 = vec4(0.0);
uniform vec2 body_size_1 = vec2(1.0);
uniform vec4 body_region_2 = vec4(0.0);
uniform vec4 body_rect_2 = vec4(0.0);
uniform vec2 body_size_2 = vec2(1.0);
uniform vec4 body_region_3 = vec4(0.0);
uniform vec4 body_rect_3 = vec4(0.0);
uniform vec2 body_size_3 = vec2(1.0);

uniform sampler2D combat_fx : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D combat_details : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 art_shadow=vec4(0.0);
uniform vec4 art_connector=vec4(0.0);
varying float neck_flag;
varying vec2 tissue_uv;
varying vec4 pigment;
varying vec2 body_link_uv;
vec2 point_at(int i,int slot){return texelFetch(neck_data,ivec2(i,slot),0).xy;}
vec2 safe_normal(vec2 direction){return length(direction)<0.00001?vec2(0.0,-1.0):normalize(vec2(direction.y,-direction.x));}
void vertex(){
 body_active=0.0;body_kind=INSTANCE_CUSTOM.r;body_clip=vec4(0.0);neck_flag=0.0;tissue_uv=vec2(0.0);body_link_uv=vec2(0.0);pigment=vec4(1.0);
 if(INSTANCE_CUSTOM.b < -60.5 && INSTANCE_CUSTOM.b > -61.5){
  body_active=body_kind < -.5 ? 1.0 : 2.0;
  if(body_kind < -.5){
   if(UV.y < .5){VERTEX=vec2(0.0);}
   else{
    vec4 points=texelFetch(body_line_data,ivec2(0,int(INSTANCE_CUSTOM.g)),0);
    vec2 source_point=VERTEX;
    body_link_uv=vec2(source_point.x,source_point.y*.5+.5);
    vec2 axis=points.zw-points.xy;
    vec2 normal=length(axis)<.00001?vec2(0.0,1.0):normalize(vec2(-axis.y,axis.x));
    VERTEX=mix(points.xy,points.zw,source_point.x)+normal*source_point.y*INSTANCE_CUSTOM.a*.5;
   }
  }else{
   if(UV.y>.5){VERTEX=vec2(0.0);}
   else{
    vec4 rect=body_rect_0;vec4 region=body_region_0;vec2 source_size=body_size_0;
    if(body_kind>.5 && body_kind<1.5){rect=body_rect_1;region=body_region_1;source_size=body_size_1;}
    else if(body_kind>1.5 && body_kind<2.5){rect=body_rect_2;region=body_region_2;source_size=body_size_2;}
    else if(body_kind>2.5){rect=body_rect_3;region=body_region_3;source_size=body_size_3;}
    UV=(region.xy+VERTEX*region.zw)/source_size;
    body_clip=vec4((region.xy+vec2(.5))/source_size,(region.xy+region.zw-vec2(.5))/source_size);
    VERTEX=rect.xy+VERTEX*rect.zw;
   }
  }
 }
 if(INSTANCE_CUSTOM.b<-42.5 && INSTANCE_CUSTOM.b>-43.5){
  int slot=int(INSTANCE_CUSTOM.r);vec4 pose=texelFetch(neck_data,ivec2(9,slot),0);vec4 opacity=texelFetch(neck_data,ivec2(10,slot),0);
  if(UV.y<1.5){
   neck_flag=1.0;tissue_uv=UV;VERTEX=VERTEX*pose.z+pose.xy;pigment=vec4(1.0,1.0,1.0,opacity.x);
  }else{
   neck_flag=2.0;int i=int(VERTEX.x);float bank=VERTEX.y;
   tissue_uv=vec2(float(i)/8.0,bank*.5+.5);
   vec2 axis=point_at(min(i+1,8),slot)-point_at(max(i-1,0),slot);
   VERTEX=point_at(i,slot)+safe_normal(axis)*bank*pose.w*3.5;
   pigment=vec4(1.0,1.0,1.0,opacity.z);
  }
 }
}
void fragment(){
 if(neck_flag>.5){
  if(neck_flag<1.5){COLOR=pigment*texture(combat_fx,art_shadow.xy+tissue_uv*art_shadow.zw);}
  else{COLOR=pigment*texture(combat_details,art_connector.xy+tissue_uv*art_connector.zw);}
 }else if(body_active>1.5){
  vec2 tex_uv=clamp(UV,body_clip.xy,body_clip.zw);
  if(body_kind<.5){COLOR*=texture(body_tail,tex_uv);}
  else if(body_kind<1.5){COLOR*=texture(body_shells,tex_uv);}
  else{COLOR*=texture(body_legs,tex_uv);}
 }else if(body_active>.5){COLOR*=texture(combat_details,art_connector.xy+body_link_uv*art_connector.zw);}
}
