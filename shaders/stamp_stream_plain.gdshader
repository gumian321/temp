shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/stamp_stream_declarations.gdshaderinc"
#include "res://shaders/blast_piece_declarations.gdshaderinc"
#include "res://shaders/contact_stream_declarations.gdshaderinc"
void vertex(){
#include "res://shaders/stamp_stream_vertex.gdshaderinc"
#include "res://shaders/blast_piece_vertex.gdshaderinc"
#include "res://shaders/contact_stream_vertex.gdshaderinc"
}
void fragment(){
 if(contact_sheet>=0.0){
  vec4 pigment;
  if(contact_sheet<.5){pigment=texture(contact_fx,UV);}
  else if(contact_sheet<1.5){pigment=texture(contact_details,UV);}
  else if(contact_sheet<2.5){pigment=texture(contact_links,UV);}
  else{pigment=texture(contact_accents,UV);}
  COLOR*=pigment;
 }
}
