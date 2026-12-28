shader_type spatial;

// 单晶硅片、倒角、焊带和细栅线，远景按像素覆盖率收掉细线。
void fragment() {
	vec2 cell = UV * vec2(24.,8.);
	vec2 edge = abs(fract(cell)-.5);
	vec2 pixel = max(fwidth(cell),vec2(.0001));
	float gap = max(max(edge.x,edge.y)-.48,edge.x+edge.y-.89);
	float aa = max(pixel.x,pixel.y);
	float seam = smoothstep(-aa,aa,gap)*(1.-smoothstep(.06,.55,aa));
	float ribbon = (1.-smoothstep(.009,.01+pixel.x,abs(fract(cell.x*2.)-.5)))*(1.-smoothstep(.025,.13,pixel.x));
	float grain = fract(sin(dot(floor(cell),vec2(15.7,71.3)))*4375.);
	ALBEDO = mix(vec3(.006,.018,.052),vec3(.023,.066,.149),grain*.6+UV.y*.35);
	ALBEDO += vec3(.34,.41,.45)*(seam*.86+ribbon*.5);
	ROUGHNESS = .21;
	METALLIC = .32;
}
