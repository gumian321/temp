shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// Local pigment only: source alpha, collision silhouettes and atlas margins stay exact.
// No screen reads, added glow quads or per-projectile material instances.
uniform sampler2D combat_fx : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D combat_details : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 art_streak=vec4(0.0);
uniform vec4 art_stream=vec4(0.0);
uniform vec4 art_speed_trail=vec4(0.0);
uniform vec4 art_nerve=vec4(0.0);
uniform vec4 art_glint=vec4(0.0);
uniform vec4 occlusion = vec4(0.0);
uniform int material_kind = 0;
uniform float clock = 0.0;
uniform float rate = 1.0;
uniform vec4 accent : source_color = vec4(0.3,0.9,0.8,1.0);
uniform sampler2D muzzle_data : filter_nearest, repeat_disable;
uniform sampler2D muzzle_halo : filter_linear, repeat_disable;
uniform sampler2D muzzle_art : source_color, filter_linear, repeat_disable;
uniform sampler2D flight_data : filter_nearest, repeat_disable;
varying float flight_flag;
varying vec4 flight_tint;
varying float actor_clip;
varying vec4 actor_uv_bounds;
uniform vec4 muzzle_color : source_color = vec4(1.0);
uniform vec4 muzzle_accent : source_color = vec4(1.0);
uniform float muzzle_weight = 1.0;
uniform bool muzzle_husk = false;
varying float muzzle_flag;
varying vec2 muzzle_uv;
varying vec4 muzzle_tint;
varying vec2 muzzle_edge;
varying vec2 ink_position;
varying vec4 egg_ring;
varying vec3 ribbon_uv;
varying float ribbon_flag;
#include "res://shaders/repair_tether_declarations.gdshaderinc"
#include "res://shaders/stamp_stream_declarations.gdshaderinc"
#include "res://shaders/blast_piece_declarations.gdshaderinc"
void vertex(){
 vec2 actor_original_local=VERTEX;
#include "res://shaders/stamp_stream_vertex.gdshaderinc"
#include "res://shaders/blast_piece_vertex.gdshaderinc"
#include "res://shaders/repair_tether_vertex.gdshaderinc"
 flight_flag=0.0;flight_tint=vec4(1.0);actor_clip=0.0;actor_uv_bounds=vec4(0.0);
 if(INSTANCE_CUSTOM.b<-28.5 && INSTANCE_CUSTOM.b>-29.5){
  int slot=int(INSTANCE_CUSTOM.r);
  vec4 head=texelFetch(flight_data,ivec2(0,slot),0);
  if(UV.y>=2.0){
   flight_flag=1.0;
   int point=min(int(UV.x),int(head.z));
   vec4 placement=texelFetch(flight_data,ivec2(4+point*2,slot),0);
   vec4 pigment=texelFetch(flight_data,ivec2(5+point*2,slot),0);
   VERTEX=point==0?head.xy:placement.xy;
   COLOR=vec4(placement.zw,pigment.xy);
   if(head.z<0.5){COLOR.a=0.0;}
   UV=vec2(float(point)/max(1.0,head.z),(head.w>0.5?2.0:3.0)+fract(UV.y));
  }else{
   vec4 pose=texelFetch(flight_data,ivec2(1,slot),0);
   vec4 region=texelFetch(flight_data,ivec2(2,slot),0);
   vec2 local=VERTEX*pose.xy;
   VERTEX=head.xy+vec2(local.x*cos(pose.z)-local.y*sin(pose.z),local.x*sin(pose.z)+local.y*cos(pose.z));
   COLOR=vec4(1.0,1.0,1.0,pose.w);
   UV=region.xy+UV*region.zw;
   actor_clip=texelFetch(flight_data,ivec2(3,slot),0).r;
   actor_uv_bounds=vec4(region.xy+TEXTURE_PIXEL_SIZE*0.5,region.xy+region.zw-TEXTURE_PIXEL_SIZE*0.5);
  }
 }
 ink_position=VERTEX;egg_ring=vec4(0.0);
 muzzle_flag=0.0;muzzle_uv=vec2(0.0);muzzle_tint=vec4(1.0);muzzle_edge=vec2(0.0);
 ribbon_uv=vec3(0.0);ribbon_flag=0.0;
 if(UV.y>=20.0 && UV.y<21.0){
  int slot=int(INSTANCE_CUSTOM.r)*3;
  vec4 state=texelFetch(muzzle_data,ivec2(slot%64,slot/64),0);
  vec4 placement=texelFetch(muzzle_data,ivec2((slot+1)%64,(slot+1)/64),0);
  float reach=(24.0+muzzle_weight*14.0)*state.z;
  vec2 axis=placement.zw;vec2 side=vec2(-axis.y,axis.x);
  muzzle_uv=vec2(UV.x,fract(UV.y)/.99);muzzle_flag=1.0;
  VERTEX=placement.xy+axis*(VERTEX.x+.25)*reach+side*VERTEX.y*reach*.46;
  muzzle_tint=vec4(1.0,1.0,1.0,pow(1.0-state.x,1.3));COLOR=muzzle_tint;ink_position=VERTEX;
 }
 // UV rows 2..7 are reserved for fluid flight, beam and pressure-jet strips.
 // All illustrated
 // sprites and other primitives retain their ordinary 0..1 UV coordinates.
 if(UV.y>=2.0 && UV.y<20.0){
  float along=clamp(UV.x,0.0,1.0);
  float bank=fract(UV.y)*2.0-1.0;
  vec2 normal=(COLOR.rg-vec2(0.5))*(UV.y>=4.0?128.0:16.0);
  float phase=COLOR.b;
  ribbon_flag=floor(UV.y);
  bool hostile=mod(ribbon_flag,2.0)>0.5;
  bool beam=ribbon_flag>=4.0 && ribbon_flag<6.0;
  bool jet=ribbon_flag>=6.0;
  ribbon_uv=vec3(along,bank,phase);
  float profile=pow(1.0-along,0.55);
  if(beam){profile=0.65+0.35*sin(along*3.14159265);}
  if(jet){profile=0.2+0.8*pow(max(0.0,sin(along*3.14159265)),0.6);}
  float taper=profile*(0.88+0.12*sin(along*14.0-clock*21.0+phase));
  float sway=sin(along*10.0-clock*18.0+phase)*sin(along*3.14159265)*(beam?1.05:(hostile?0.95:0.65));
  VERTEX+=normal*(bank*taper+sway);
  vec3 pigment=vec3(0.725,0.804,0.282);
  if(material_kind==1){pigment=vec3(0.929,0.722,0.231);}
  else if(material_kind==2){pigment=vec3(0.898,0.749,0.506);}
  else if(material_kind==3 || material_kind==4 || material_kind==6){pigment=vec3(0.925,0.682,0.596);}
  else if(material_kind==5){pigment=vec3(0.275,0.871,0.835);}
  else if(material_kind==7){pigment=vec3(0.675,0.506,0.961);}
  else if(material_kind==11){pigment=vec3(0.322,0.875,0.690);}
  else if(material_kind==12){pigment=vec3(0.969,0.773,0.420);}
  if(beam && material_kind==3){pigment=vec3(0.329,0.839,0.914);}
  if(beam && material_kind==4){pigment=vec3(0.318,0.843,1.0);}
  if(beam && material_kind==6){pigment=vec3(0.588,0.627,1.0);}
  if(hostile){pigment=vec3(0.847,0.153,0.275);}
  // Match the matte atlases: local pigment with only a shallow lower-bank shadow.
  float shadow=0.04*(1.0-smoothstep(-1.0,-0.3,bank));
  COLOR.rgb=pigment*(1.0-shadow);
  COLOR.a*=0.94*((beam || jet)?1.0:1.0-along);
  flight_tint=COLOR;
  ink_position=VERTEX;
 }
 // ACTOR_SCREEN_TRANSFORM_BEGIN
 if(actor_clip>0.5){
  int actor_slot=int(INSTANCE_CUSTOM.r);
  vec4 actor_pose=texelFetch(flight_data,ivec2(20,actor_slot),0);
  vec4 actor_basis=texelFetch(flight_data,ivec2(21,actor_slot),0);
  vec2 actor_origin=texelFetch(flight_data,ivec2(22,actor_slot),0).xy;
  vec2 actor_local=actor_original_local*actor_pose.xy;
  VERTEX=vec2(actor_basis.x*actor_local.x+actor_basis.z*actor_local.y,actor_basis.y*actor_local.x+actor_basis.w*actor_local.y)+actor_origin;
 }else{
  VERTEX=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
 }
 // ACTOR_SCREEN_TRANSFORM_END
}
void fragment(){
 if(occlusion.z>0.0 && SCREEN_UV.x>=occlusion.x && SCREEN_UV.y>=occlusion.y && SCREEN_UV.x<=occlusion.x+occlusion.z && SCREEN_UV.y<=occlusion.y+occlusion.w){discard;}
 vec4 base=COLOR;
 if(actor_clip>.5){base=texture(TEXTURE,clamp(UV,actor_uv_bounds.xy,actor_uv_bounds.zw));}
 if(muzzle_flag>.5){COLOR=muzzle_tint*texture(muzzle_art,art_streak.xy+clamp(muzzle_uv,vec2(0.0),vec2(1.0))*art_streak.zw);}
 else if(repair_flag>.5){
  if(repair_flag<1.5){COLOR=base*texture(combat_fx,art_glint.xy+repair_uv*art_glint.zw);}
  else{COLOR=base*texture(combat_details,art_nerve.xy+repair_uv*art_nerve.zw);}
 }else if(ribbon_flag>0.0){
  vec4 region=ribbon_flag>=4.0?art_stream:art_speed_trail;
  vec2 art_uv=vec2(ribbon_uv.x,(ribbon_uv.y+1.0)*.5);
  COLOR=flight_tint*texture(combat_details,region.xy+clamp(art_uv,vec2(0.0),vec2(1.0))*region.zw);
 }else{COLOR=base;}
}
