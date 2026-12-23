shader_type spatial;
render_mode cull_disabled,specular_disabled;
#include "头像.gdshaderinc"
void fragment(){
	vec4 t=dye(UV);
	if(t.a<(part==5?.8:.5))discard;
	v_turn=normalize(NORMAL);
	if(part!=1&&part!=5)NORMAL=normalize(mix(v_turn,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz*.55+VIEW*.45,.75));
	ALBEDO=t.rgb*(1.-.10*climate.y*step(float(part),1.5));ROUGHNESS=1.;
}
