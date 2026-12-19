shader_type spatial;
render_mode cull_disabled;  // 碗、缸这类薄壁要看得见里面
#include "res://着色器/材质.gdshaderinc"
void vertex(){v_local=VERTEX;v_lnormal=NORMAL;v_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;v_mat=int(COLOR.a*255.+.5);COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){vec3 a,em;float g;vec2 h;surface(v_mat,COLOR.rgb,UV,length(VERTEX),a,h,g,em);
	ALBEDO=a;EMISSION=em;ROUGHNESS=mix(.95,.28,g);SPECULAR=mix(.18,.5,g);METALLIC=v_mat==29?.45:0.;NORMAL=bump(normalize(NORMAL),VERTEX,h.x,h.y);}
