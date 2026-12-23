shader_type spatial;
render_mode cull_disabled,specular_disabled,depth_draw_never;
#include "头像.gdshaderinc"
void fragment(){
	vec4 t=dye(UV);
	v_turn=normalize(NORMAL);
	NORMAL=normalize(mix(v_turn,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz*.55+VIEW*.45,.75));
	ALBEDO=t.rgb;ALPHA=part==4?min(1.,t.a*1.8):t.a;ROUGHNESS=1.;
}
