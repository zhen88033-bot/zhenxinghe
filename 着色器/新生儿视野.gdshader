shader_type canvas_item;
// 刚出生时看东西：颜色很淡，亮处晕开一团。远近的虚实由镜头的景深管，这里只管颜色和光。垫在所有界面下面。
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float haze : hint_range(0., 1.) = 0.;
void fragment(){
	vec3 c=texture(screen,SCREEN_UV).rgb;
	vec3 soft=(textureLod(screen,SCREEN_UV,3.).rgb+textureLod(screen,SCREEN_UV,4.5).rgb+textureLod(screen,SCREEN_UV,6.).rgb)/3.;
	c=mix(c,soft,.38*haze);
	c+=max(soft-.55,0.)*.5*haze;
	float grey=dot(c,vec3(.299,.587,.114));
	c=mix(c,vec3(grey)*vec3(1.03,1.,.95),.62*haze);
	// 眼角更暗、更糊
	vec2 d=SCREEN_UV-.5;
	c*=1.-dot(d,d)*.7*haze;
	COLOR=vec4(c,1.);
}
