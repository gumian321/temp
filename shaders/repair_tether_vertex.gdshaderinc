repair_flag=0.0;repair_uv=vec2(0.0);
if(INSTANCE_CUSTOM.b<-66.5 && INSTANCE_CUSTOM.b>-67.5){
 int slot=int(INSTANCE_CUSTOM.r);vec4 pose=texelFetch(repair_data,ivec2(9,slot),0);
 if(UV.y<1.5){repair_flag=1.0;repair_uv=UV;VERTEX=VERTEX*pose.z*1.4+pose.xy;COLOR=vec4(.7,1.0,.85,.9);}
 else{
  repair_flag=2.0;int i=int(VERTEX.x);float bank=VERTEX.y;repair_uv=vec2(float(i)/8.0,bank*.5+.5);
  vec2 axis=repair_point(min(i+1,8),slot)-repair_point(max(i-1,0),slot);
  vec2 normal=length(axis)<.00001?vec2(0.0,-1.0):normalize(vec2(axis.y,-axis.x));
  VERTEX=repair_point(i,slot)+normal*bank*2.0*pose.w;COLOR=vec4(.65,1.0,.82,.9);
 }
 UV=vec2(0.0);
}
