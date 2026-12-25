shader_type spatial;
render_mode cull_disabled;
// 写字楼里头的墙、顶、地和家具。0–47 号跟 材质.gdshaderinc 一样；60 往后是这儿才有的，编号见 脚本/写字楼.gd：
// 60 矿棉板吊顶 61 方块地毯 62 抛光大理石 63 喷粉铝框 64 吸音毡 65 木格栅 66 拉丝铜
// 屋里的明暗由反射探针和灯管，不像 实体.gdshader 那样按离街面多高压天光，不然天花板是黑的
global uniform vec4 climate;
#include "res://着色器/材质.gdshaderinc"
void vertex(){v_local=VERTEX;v_lnormal=NORMAL;v_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;v_mat=int(COLOR.a*255.+.5);COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){
	vec3 a=COLOR.rgb,em=vec3(0.);float g=0.;vec2 h=vec2(0.);
	if(v_mat<60){
		surface(v_mat,COLOR.rgb,UV,length(VERTEX),a,h,g,em);
		ROUGHNESS=mix(.95,.28,g);SPECULAR=mix(.18,.5,g);METALLIC=v_mat==29?.75:(v_mat==40?.68:0.);
	}else{
		vec3 an=abs(v_lnormal);vec2 uv=an.y>.6?v_local.xz:(an.x>an.z?v_local.zy:v_local.xy);
		vec2 fw=fwidth(uv);float f=max(fw.x,fw.y)+1e-5,rough=.6,spec=.4,metal=0.;
		if(v_mat==60){  // 60 厘米一块，明装龙骨；近看有细孔
			vec2 t=tile(uv,vec2(.6),.018,f);float near=clamp(1.3-f*260.,0.,1.);
			float hole=smoothstep(.60,.72,texture(noise_tex,uv*3.7).x)*near;
			a*=(.965+.035*t.y)*(1.-.22*hole);a=mix(a*.80,a,t.x);rough=.94;spec=.15;
		}else if(v_mat==61){  // 50 厘米一块，一块横一块竖地铺，绒圈成行
			vec2 q=uv/.5,id=floor(q);bool turn=mod(id.x+id.y,2.)<.5;vec2 p=turn?uv.yx:uv;float r=h21(id+3.7);
			float near=clamp(1.4-f*330.,0.,1.),mid=clamp(1.3-f*30.,0.,1.);
			float band=texture(noise_tex,vec2(p.x*.9+r*3.,p.y*.03+r)).x,wide=texture(noise_tex,vec2(p.x*.16+r,p.y*.012)).y;
			a*=(.86+.22*r)*mix(1.,.72+.56*band,mid*.8)*(.86+.28*wide);
			a*=mix(1.,.74+.36*abs(sin(p.x*520.))*(.6+.4*abs(sin(p.y*430.))),near);
			vec2 t=tile(uv,vec2(.5),.003,f);a*=mix(.72,1.,t.x);rough=.98;spec=.08;
		}else if(v_mat==62){  // 120×60 一块，纹路大体接得上，只差一点
			vec2 t=tile(uv,vec2(1.2,.6),.0025,f);vec2 p=uv+t.y*.35;
			vec4 big=tn(p*.0024+.13),fine=tn(p*.011+.5);
			float v1=1.-smoothstep(0.,.045,abs(big.x+(fine.y-.5)*.28-.5)),v2=1.-smoothstep(0.,.018,abs(big.z+(fine.x-.5)*.40-.52));
			float lum=dot(a,vec3(.3,.6,.1));vec3 vein=lum>.18?a*vec3(.56,.55,.54):mix(a*2.4,vec3(.30,.27,.22),.35);
			a*=.90+.16*big.y+.05*t.y;a=mix(a,vein,v1*.42+v2*.38);a=mix(a*.45,a,t.x);
			rough=mix(.5,.13,t.x)+.05*fine.z;spec=.5;
		}else if(v_mat==63){a*=.96+.06*texture(noise_tex,uv*.9).x;rough=.42;spec=.5;metal=.25;}
		else if(v_mat==64){  // 毡面压出一道道浅槽
			float gx=abs(fract(uv.x/.12)-.5)*.12,w=max(f,.002);a*=.84+.30*texture(noise_tex,uv*2.1).x;a*=mix(.55,1.,smoothstep(.0,.004+w,.06-gx))*(an.y>.6?1.2:1.);rough=.97;spec=.1;
		}else if(v_mat==65){  // 格栅条 4 厘米宽、6 厘米一根，条子两边圆，缝里是黑的
			float q=uv.x/.06,id=floor(q),x=(fract(q)-.5)*.06,fade=clamp(f/.03-.3,0.,1.);
			float bar=smoothstep(.021,.021-max(f,.0015),abs(x)),side=smoothstep(.021,.012,abs(x));
			float gr=texture(noise_tex,vec2(uv.x*2.1+id*.37,uv.y*.05+h21(vec2(id,2.)))).x;
			vec3 wood=a*(.74+.42*gr)*(.90+.16*h21(vec2(id,9.)));
			a=mix(mix(a*.07,wood*mix(.62,1.,side),bar),a*.62,fade);rough=.55;spec=.35;
		}else{float br=texture(noise_tex,vec2(uv.x*.05,uv.y*2.6)).x;a*=.82+.30*br;rough=.30+.10*br;metal=.8;spec=.5;}
		ROUGHNESS=rough;SPECULAR=spec;METALLIC=metal;
	}
	ALBEDO=a;EMISSION=em;NORMAL=bump(normalize(NORMAL),VERTEX,h.x,h.y);
}
