shader_type sky;
#include "res://着色器/昼夜.gdshaderinc"
uniform samplerCube sky_cube : filter_linear_mipmap;
uniform float ambient_gain = 1.0;
// 白天的天：头顶到天边渐变，太阳那一侧有霞光，对面天边泛一点粉
vec3 day_sky(vec3 d,bool disc){
	float h=max(d.y,0.),mu=dot(d,day_sun_dir);
	vec2 s=normalize(day_sun_dir.xz+vec2(1e-5)),a=d.xz/max(length(d.xz),1e-4);float side=clamp(.5+.5*dot(a,s)*(1.-smoothstep(.5,1.,h)),0.,1.);  // 不夹住会有负数进 pow，算出坏点，地面整片变黑
	vec3 c=mix(day_zenith,day_horizon,exp(-h*4.2));
	c+=day_glow*(exp(-h*7.5)*(.06+.94*pow(side,3.5))+.22*pow(max(mu,0.),6.));
	c+=day_glow.rbg*vec3(.10,.10,.16)*(1.-side)*(1.-side)*exp(-(h-.16)*(h-.16)/.0081);
	c+=day_sun*(.10*pow(max(mu,0.),48.)+.22*pow(max(mu,0.),900.));
	if(disc)c+=day_sun*26.*smoothstep(.99990,.99994,mu);  // 日轮画得比真的略大一点
	return c*mix(1.,.62,smoothstep(0.,.25,-d.y));
}
void sky(){
	COLOR=vec3(0.);
	if(star_night>0.)COLOR+=texture(sky_cube,EYEDIR).rgb*star_night;
	if(star_night<1.){
		COLOR+=day_sky(EYEDIR,!AT_CUBEMAP_PASS);
		COLOR*=1.+(fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))-.5)*.012;}  // 打散霞光里的色带
	if(AT_CUBEMAP_PASS)COLOR*=ambient_gain;}
