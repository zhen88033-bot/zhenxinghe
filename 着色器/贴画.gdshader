shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
void fragment(){vec4 t=texture(atlas,UV);ALBEDO=t.rgb*.9;ALPHA=t.a;ALPHA_SCISSOR_THRESHOLD=.5;ROUGHNESS=.8;SPECULAR=.2;}
