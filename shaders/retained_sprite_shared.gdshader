shader_type canvas_item;
render_mode unshaded;
uniform vec4 occlusion=vec4(0.0);
void fragment(){
 if(occlusion.z>0.0 && SCREEN_UV.x>=occlusion.x && SCREEN_UV.y>=occlusion.y && SCREEN_UV.x<=occlusion.x+occlusion.z && SCREEN_UV.y<=occlusion.y+occlusion.w){discard;}
 COLOR=COLOR;
}
