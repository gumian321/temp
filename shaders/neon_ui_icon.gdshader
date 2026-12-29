shader_type canvas_item;
render_mode unshaded;
// Keep the shared field-guide atlas palette, including its sparse rose detail.
varying vec4 vertex_tint;
void vertex() { vertex_tint=COLOR; }
void fragment() {
 vec4 t=texture(TEXTURE,UV);
 COLOR=t*vertex_tint;
}
