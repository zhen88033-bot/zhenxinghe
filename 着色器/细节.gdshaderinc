// 城里通用的表面细节：楼、地标、店里和街上的设施都过一遍，免得平涂得像塑料。
// 只按世界坐标取噪声，不靠 UV，方块拼的东西也能用。噪声图是 资源/贴图/噪声.res（项目设置 → 着色器全局量 detail_noise）。
#ifndef DETAIL_FILTER
#define DETAIL_FILTER filter_linear_mipmap
#endif
global uniform sampler2D detail_noise : DETAIL_FILTER, repeat_enable;
global uniform vec3 detail_origin;  // 市区整体挪过多少（远行.gd 换原点时写），减掉它花纹才不会跟着跳

float dh21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}

// 平滑地取噪声：直接双线性取低频会看出一格一格的方块，这里按 smoothstep 插值（噪声图是 256×256）
vec4 dsm(vec2 uv){vec2 gx=dFdx(uv),gy=dFdy(uv),p=uv*256.-.5,i=floor(p),f=p-i;f=f*f*(3.-2.*f);return textureGrad(detail_noise,(i+f+.5)/256.,gx,gy);}

// 贴着表面的平面坐标：朝上朝下用 xz，朝东西用 zy，朝南北用 xy
vec2 dplane(vec3 p,vec3 n){vec3 a=abs(n);return a.y>.6?p.xz:(a.x>a.z?p.zy:p.xy);}

// 远了就淡掉的细纹：f 是一个像素跨过多少米
float dfade(float f,float size){return clamp(1.4-f/size*2.,0.,1.);}

// 一面墙、一块板的旧：大片深浅、中等斑驳、细颗粒，外加竖墙上往下淌的水印。
// 返回乘到底色上的系数；rough 加到粗糙度上
vec3 dwear(vec3 a,vec3 wp,vec3 wn,float amount,out float rough){
	vec2 uv=dplane(wp,wn);float f=max(fwidth(uv.x),fwidth(uv.y))+1e-4;
	vec4 big=dsm(uv*.017+.13),mid=dsm(uv*.11+.41),fine=texture(detail_noise,uv*.9+.77);
	float k=(.90+.20*big.x)*(.95+.10*mid.y)*mix(1.,.965+.07*fine.z,dfade(f,.08));
	rough=(mid.w-.5)*.16*amount;
	// 竖墙：雨水从上往下拉出的长条
	if(abs(wn.y)<.5){
		vec2 s=vec2(abs(wn.x)>abs(wn.z)?wp.z:wp.x,wp.y);
		float streak=dsm(vec2(s.x*.55,s.y*.018)+.27).x;
		k*=1.-.10*smoothstep(.52,.80,streak)*smoothstep(.4,.7,big.y);
	}
	// 朝上的面积灰，稍微发白发糙
	vec3 col=a*mix(1.,k,amount);
	if(wn.y>.6){float dust=smoothstep(.45,.85,mid.x*.6+big.z*.5)*amount;col=mix(col,vec3(dot(col,vec3(.3,.55,.15)))*1.08,dust*.25);rough+=dust*.10;}
	return col;
}

// 等宽的条纹，周期是 1：fract(x) 大于 a 的部分是 1。f 是一个像素跨过几个周期。
// 算的是像素里实际盖住多少，边是软的，远了自己变成均匀的 1-a，不会一根根跳
float dstripe(float x,float a,float f){f=max(f,1e-4);vec2 p=x+vec2(.5,-.5)*f,s=floor(p)*(1.-a)+max(fract(p)-a,0.);return clamp((s.x-s.y)/f,0.,1.);}

// 对缝铺的方砖：x 是砖面（缝里 0），y 是这一块的随机数。s 砖的边长，m 缝宽，都是米
vec2 dtiles(vec2 uv,vec2 s,float m,float f){vec2 q=uv/s,id=floor(q),r=(.5-abs(q-id-.5))*s;float d=min(r.x,r.y);
	float w=max(f,.0006);float e=clamp((d-m*.5)/w+.5,0.,1.);return vec2(mix(e,1.-m/min(s.x,s.y)*.6,clamp(f/m*.5-.3,0.,1.)),dh21(id+.5));}

// 错缝铺的长条砖
vec2 drun(vec2 uv,vec2 s,float m,float f){vec2 q=uv/s;q.x+=.5*mod(floor(q.y),2.);return dtiles(q*s,s,m,f);}

// 木纹：沿 dir 方向拉长的纹理
float dgrain(vec2 uv,float f){vec4 g=texture(detail_noise,vec2(uv.x*.08,uv.y*1.9)+.5),h=texture(detail_noise,vec2(uv.x*.5,uv.y*7.)+.2);
	return mix(.5,(g.x*.7+h.y*.3),dfade(f,.03));}
