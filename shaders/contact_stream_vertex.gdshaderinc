contact_sheet=-1.0;
if(INSTANCE_CUSTOM.b < -80.5 && INSTANCE_CUSTOM.b > -81.5){
 int slot=int(INSTANCE_CUSTOM.r);
 int role=int(UV.y)/2;
 vec2 corner=vec2(UV.x,mod(UV.y,2.0));
 vec4 head=texelFetch(contact_data,ivec2(0,slot),0);
 vec4 shape=texelFetch(contact_data,ivec2(1,slot),0);
 vec4 axes=texelFetch(contact_data,ivec2(2,slot),0);
 vec4 bases=texelFetch(contact_data,ivec2(3,slot),0);
 vec4 identity=texelFetch(contact_data,ivec2(4,slot),0);
 int family=int(identity.x);
 vec4 flags=texelFetch(contact_meta,ivec2(2,family),0);
 bool shell=flags.y>0.5;
 bool electric=flags.z>0.5;
 bool shell_impact=flags.w>0.5;
 float progress=head.z;
 float extent=shape.y;
 float zoom=shape.z;
 float fade=pow(max(0.0,1.0-progress),1.15);
 float travel=1.0-pow(1.0-progress,2.0);
 vec2 normal=axes.zw;
 vec2 center=head.xy;
 vec2 size=vec2(shape.x*.77);
 vec2 basis=axes.xy;
 vec4 pigment=texelFetch(contact_meta,ivec2(3,family),0);
 if(identity.y<0.5){pigment=contact_enemy_pigment;}
 vec4 tint=identity.y>0.5?vec4(1.0):contact_enemy_tint;
 tint.a=shape.w;
 vec4 region=vec4(0.0);
 contact_sheet=flags.x;
 bool hidden=false;
 if(role==0){
  hidden=shell_impact;
  center+=normal*shape.x*.12;
  vec4 upper=texelFetch(contact_meta,ivec2(0,family),0);
  vec4 lower=texelFetch(contact_meta,ivec2(1,family),0);
  UV=corner.y>0.5?(corner.x>0.5?lower.xy:lower.zw):(corner.x>0.5?upper.zw:upper.xy);
 }else if(role==1){
  hidden=progress>=.38;
  float flash_size=shell_impact?max(21.0,shape.x*.60):max(7.0,shape.x*.22);
  size=vec2(flash_size);tint=vec4(1.0,1.0,1.0,1.0-progress/.38);
  region=contact_glint;contact_sheet=contact_fixed_sheets.z;
 }else if(role>=2 && role<=5){
  int i=role-2;
  hidden=i>=(shell?4:3);
  vec4 particle=texelFetch(contact_data,ivec2(5+i,slot),0);
  float reach=4.0+extent*particle.z*travel;
  center+=particle.xy*reach+vec2(normal.y,-normal.x)*particle.w*progress*5.0;
  float chip_size=clamp((shell?4.8:3.8)*zoom,2.5,6.2)*(1.0-progress*.45);
  size=vec2(chip_size*1.55,chip_size*(shell?.8:.5));
  tint=shell && i%2==0?contact_paper:pigment;tint.a=fade;
  vec4 angles=texelFetch(contact_data,ivec2(9,slot),0);
  float angle=angles[i]+progress*(i%2==0?2.0:-2.0);
  basis=vec2(cos(angle),sin(angle));
  region=shell?contact_shard:contact_streak;
  contact_sheet=shell?contact_fixed_sheets.y:contact_fixed_sheets.x;
 }else if(role==6){
  hidden=progress>=.3;
  float flash=1.0-progress/.3;
  size=vec2(clamp(extent*.52,10.0,20.0)*(.7+.3*flash));basis=bases.xy;
  tint=vec4(1.0,1.0,1.0,flash);region=contact_glint;contact_sheet=contact_fixed_sheets.z;
 }else if(role==7 && electric){
  center+=normal*extent*(.15+travel*.31);size=vec2(.47,.72)*extent;basis=bases.zw;
  tint=pigment;tint.a=fade*.65;
  bool sonic=identity.z>0.5;
  region=sonic?contact_sonic:contact_crescent;contact_sheet=sonic?contact_sonic_sheet:contact_fixed_sheets.w;
 }else{
  hidden=!shell || electric;
  int i=role-7;
  vec4 directions=texelFetch(contact_data,ivec2(10,slot),0);
  vec2 direction=i==0?directions.xy:directions.zw;
  center+=direction*(5.0+extent*travel*.65);size=vec2(clamp(4.0*zoom,2.5,5.0));
  vec4 spins=texelFetch(contact_data,ivec2(11,slot),0);basis=i==0?spins.xy:spins.zw;
  tint=pigment;tint.a=fade*.8;region=contact_glint;contact_sheet=contact_fixed_sheets.z;
 }
 if(role!=0){UV=mix(region.xy,region.zw,corner);}
 vec2 local=(corner-vec2(.5))*size;
 VERTEX=center+vec2(local.x*basis.x-local.y*basis.y,local.x*basis.y+local.y*basis.x);
 if(hidden || tint.a<=0.0){VERTEX=center;tint.a=0.0;}
 COLOR*=tint;
}
