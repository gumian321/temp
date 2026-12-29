if(INSTANCE_CUSTOM.b < -79.5 && INSTANCE_CUSTOM.b > -80.5){
 int stamp_slot=int(INSTANCE_CUSTOM.r);
 vec4 stamp_upper=texelFetch(stamp_data,ivec2(0,stamp_slot),0);
 vec4 stamp_lower=texelFetch(stamp_data,ivec2(1,stamp_slot),0);
 vec4 stamp_uv_upper=texelFetch(stamp_data,ivec2(2,stamp_slot),0);
 vec4 stamp_uv_lower=texelFetch(stamp_data,ivec2(3,stamp_slot),0);
 bool stamp_right=UV.x>0.5;
 bool stamp_bottom=UV.y>0.5;
 VERTEX=stamp_bottom?(stamp_right?stamp_lower.xy:stamp_lower.zw):(stamp_right?stamp_upper.zw:stamp_upper.xy);
 UV=stamp_bottom?(stamp_right?stamp_uv_lower.xy:stamp_uv_lower.zw):(stamp_right?stamp_uv_upper.zw:stamp_uv_upper.xy);
 COLOR*=texelFetch(stamp_data,ivec2(4,stamp_slot),0);
}
