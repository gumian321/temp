uniform sampler2D repair_data : filter_nearest, repeat_disable;
varying float repair_flag;
varying vec2 repair_uv;
vec2 repair_point(int i,int slot){return texelFetch(repair_data,ivec2(i,slot),0).xy;}
