if(INSTANCE_CUSTOM.b < -81.5 && INSTANCE_CUSTOM.b > -82.5){
 int slot=int(INSTANCE_CUSTOM.r);
 vec4 basis=texelFetch(blast_piece_data,ivec2(0,slot),0);
 vec4 placement=texelFetch(blast_piece_data,ivec2(1,slot),0);
 int kind=int(UV.y/2.0);
 UV.y=mod(UV.y,2.0);
 VERTEX=placement.xy+vec2(basis.x*VERTEX.x+basis.z*VERTEX.y,basis.y*VERTEX.x+basis.w*VERTEX.y);
 COLOR*=texelFetch(blast_piece_data,ivec2(2,slot),0);
 if(kind!=int(placement.z)){VERTEX=placement.xy;COLOR.a=0.0;}
}
