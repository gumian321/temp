shader_type canvas_item;
render_mode unshaded;
uniform float sim_time=0.0;
uniform vec2 viewport_size=vec2(1440.0,900.0);
uniform int effect_mode=0;
uniform vec4 atlas_rect=vec4(0.0,0.0,1.0,1.0);
varying vec4 state;
varying vec4 event_data;
void vertex(){state=COLOR;event_data=INSTANCE_CUSTOM;}
void fragment(){
 vec2 screen=SCREEN_UV*viewport_size;
 if((screen.x>viewport_size.x-210.0 && screen.x<viewport_size.x-30.0 && screen.y>viewport_size.y-235.0 && screen.y<viewport_size.y-85.0) || state.a<=0.0){discard;}
 vec2 local=UV;
 local.y+=sin(local.x*6.0-sim_time*2.2)*.007;
 vec4 art=texture(TEXTURE,atlas_rect.xy+clamp(local,vec2(.002),vec2(.998))*atlas_rect.zw);
 float alpha=state.a*.45;
 vec3 tint=vec3(1.0);
 if(effect_mode==0){
  float hit=clamp(event_data.z/.25,0.0,1.0);
  float breaking=clamp(event_data.w/.7,0.0,1.0);
  float live=max(state.r,breaking);
  float contact=exp(-distance(UV*2.0-1.0,event_data.xy)*8.0)*hit;
  alpha=state.a*(.12+.20*state.r+contact*.5)*live*(1.0-state.g*.55);
  tint=mix(vec3(.45,.88,.95),vec3(1.0,.40,.64),state.b);
  tint=mix(tint,vec3(1.0),contact);
 }else if(effect_mode==2){alpha*=state.b;tint=vec3(.64,1.0,.75);}
 else if(effect_mode==3){alpha*=.4+.6*state.b;}
 else if(effect_mode==4){alpha*=.25+.75*state.b;tint=vec3(.75,1.0,.77);}
 else if(effect_mode==5){alpha*=.65;tint=vec3(.73,.70,1.0);}
 COLOR=vec4(art.rgb*tint,art.a*alpha);
}
