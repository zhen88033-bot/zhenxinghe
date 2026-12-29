shader_type sky;
#include "res://着色器/昼夜.gdshaderinc"
uniform samplerCube sky_cube : filter_linear_mipmap;
uniform samplerCube milky_way : filter_linear_mipmap;
uniform sampler2D moon_face : source_color, filter_linear_mipmap, repeat_disable;  // 月亮正面，工具/月亮.gd 画的
uniform float milky_light = 2.1;  // 醒着时银河有多明显
uniform float ambient_gain = 1.0;
uniform vec2 city_dir = vec2(0.1387,-0.9903);  // 呼和浩特在哪个方向，脚本/远行.gd 跟着人走的地方改
uniform float city_near = 0.0;  // 0 在布袋沟，1 在城里
// 白天的天：头顶到天边渐变，太阳那一侧有霞光，对面天边泛一点粉
vec3 day_sky(vec3 d,bool disc){
	float h=max(d.y,0.),mu=dot(d,day_sun_dir);
	vec2 s=normalize(day_sun_dir.xz+vec2(1e-5)),a=d.xz/max(length(d.xz),1e-4);float side=clamp(.5+.5*dot(a,s)*(1.-smoothstep(.5,1.,h)),0.,1.);  // 不夹住会有负数进 pow，算出坏点，地面整片变黑
	vec3 c=mix(day_zenith,day_horizon,exp(-h*4.2));
	c+=day_glow*(exp(-h*7.5)*(.06+.94*pow(side,3.5))+.22*pow(max(mu,0.),6.));
	c+=day_glow.rbg*vec3(.10,.10,.16)*(1.-side)*(1.-side)*exp(-(h-.16)*(h-.16)/.0081);
	c+=day_sun*(.10*pow(max(mu,0.),48.)+.22*pow(max(mu,0.),900.));
	if(disc)c+=day_sun*26.*smoothstep(.99990,.99994,mu);  // 日轮画得比真的略大一点
	c*=mix(1.,.62,smoothstep(0.,.25,-d.y));
	if(!disc){  // 给环境光和反射用的那份：地平线以下是被太阳照亮的地面，屋檐底、墙根映着暖光
		vec3 ground=vec3(.23,.205,.165)*(day_sun*2.1*max(day_sun_dir.y,0.)+(day_zenith+day_horizon)*.45);
		c=mix(c,vec3(dot(c,vec3(.2126,.7152,.0722))),.38);  // 真的天光里有云和四周墙面反来的白光，没有头顶那么蓝，不然背阴的地面发蓝
		c=mix(c,ground,smoothstep(.02,-.10,d.y));}
	return c;
}
// 月亮：一颗被太阳照着的球，盈亏由日、月的真实方位算出来。rgb 是月轮的光，a 是挡住后面多少（暗的那半边也挡星星）
const float moon_fill=.97;  // 和 工具/月亮.gd 的 FILL 一致
vec4 moon(vec3 d,float pixel){
	vec3 r=normalize(cross(moon_dir,moon_up)),u=cross(r,moon_dir);
	vec2 p=vec2(dot(d,r),dot(d,u))/sin(moon_size);float q=length(p),w=pixel/moon_size;
	if(q>1.+w||dot(d,moon_dir)<0.)return vec4(0.);
	float mu=sqrt(max(1.-q*q,0.));vec3 n=r*p.x+u*p.y-moon_dir*mu;float mu0=dot(n,day_sun_dir);
	vec3 stone=textureLod(moon_face,vec2(p.x,-p.y)*moon_fill*.5+.5,max(log2(256.*w),0.)).rgb;
	// 月面满是尘土，满月时从中间到边上一样亮，不像皮球；明暗交界处慢慢暗下去
	float lit=min(2.*max(mu0,0.)/(max(mu0,0.)+mu+.03),1.25)*smoothstep(-.01,.16,mu0);
	float ash=.5+.5*dot(moon_dir,day_sun_dir);  // 地球照：月牙越细，暗面越能隐约看见
	vec3 c=stone*(vec3(1.12,1.07,.98)*lit+vec3(.030,.038,.050)*ash*ash*star_night);
	c*=pow(vec3(.965,.925,.85),vec3(1./(max(d.y,0.)+.06)-.94));  // 贴近地平线时又暗又红
	return vec4(c*mix(.50,1.,star_night),1.)*(1.-smoothstep(1.-w,1.+w,q));}
// 月亮周围的光晕，和被月光照亮的夜空
vec3 moon_air(vec3 d){
	float h=max(d.y,0.),mu=max(dot(d,moon_dir),0.);
	return moon_light*(vec3(.0052,.0088,.0165)*(1.+.9*exp(-h*4.))+vec3(.016,.018,.022)*pow(mu,14.)+vec3(.050,.052,.054)*pow(mu,320.));}
// 醒着时的夜空：银河淡淡一道，天边有一点大气的微光，北边远处是呼和浩特的灯火；月亮越亮，银河越淡
vec3 real_sky(vec3 d,float hidden){
	float h=max(d.y,0.),air=1./(h+.12);
	vec3 c=vec3(.0046,.0064,.0112)+vec3(.0070,.0092,.0112)*exp(-h*5.);
	c+=texture(milky_way,d*sky_turn).rgb*milky_light*(1.-hidden)*(1.-.75*moon_light)*exp(-.16*(air-.9))*smoothstep(-.01,.10,d.y);
	c+=moon_air(d);
	float toward=max(dot(d.xz,city_dir)/max(length(d.xz),1e-4),0.);
	c+=vec3(.0200,.0138,.0084)*(exp(-h*11.)*pow(toward,5.)*(1.+1.5*city_near)*(1.-city_near)+1.5*exp(-h*3.2)*city_near);  // 进了城，四面天边都被灯火映亮
	return c*mix(1.,.35,smoothstep(0.,.2,-d.y));
}
global uniform vec4 weather_sky;
void sky(){
	COLOR=vec3(0.);vec4 m=vec4(0.);
	if(!AT_CUBEMAP_PASS&&moon_size>0.&&star_dream<1.)m=moon(EYEDIR,length(fwidth(EYEDIR))*.7);
	if(star_night>0.){
		if(star_dream>0.)COLOR+=texture(sky_cube,EYEDIR).rgb*star_night*star_dream;
		if(star_dream<1.){COLOR+=real_sky(EYEDIR,m.a)*star_night*(1.-star_dream);
			COLOR+=(fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))-.5)*.0005*(1.-star_dream);}}  // 夜空很暗，不打散会看出一圈圈色带
	if(star_night<1.){
		COLOR+=day_sky(EYEDIR,!AT_CUBEMAP_PASS);
		COLOR*=1.+(fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))-.5)*.012;}  // 打散霞光里的色带
	COLOR+=m.rgb*(1.-star_dream);
	float daylight=1.-star_night;
	float high=smoothstep(0.,.72,EYEDIR.y);
	COLOR*=mix(vec3(1.),vec3(.67,.88,1.12),weather_air.w*high*daylight);
	COLOR=mix(COLOR,vec3(.77,.86,.83)*daylight,weather_air.y*.22*(1.-high)*daylight);
	COLOR=mix(COLOR,mix(vec3(.58,.302,.108),vec3(.29,.17,.094),high)*(.026+daylight),weather_sky.x*.94);
	COLOR=mix(COLOR,mix(vec3(.16,.206,.26),vec3(.04,.055,.082),high)*(.06+daylight),weather_sky.y*.95);
	COLOR=mix(COLOR,mix(vec3(.68,.75,.81),vec3(.25,.31,.42),high)*(.024+daylight),weather_air.x*.94);
	COLOR+=vec3(.52,.66,1.)*weather_air.z;
	if(!AT_CUBEMAP_PASS && weather_sky.z>0.){
		// 反日点外侧红、内侧紫。主虹以内的雨幕散射略亮。
		float arc=(dot(EYEDIR,-day_sun_dir)-.753)*58.;
		vec3 spectrum=exp(-pow(abs(vec3(arc)+vec3(.65,0.,-.65))*1.72,vec3(2.)));
		float visibility=weather_sky.z*smoothstep(.01,.1,day_sun_dir.y)*smoothstep(0.,.06,EYEDIR.y);
		COLOR+=(spectrum*.44+vec3(.055)*smoothstep(-1.,1.,arc))*visibility;
	}
	if(AT_CUBEMAP_PASS)COLOR*=ambient_gain;}
