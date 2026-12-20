shader_type canvas_item;
render_mode unshaded;

// 东院实景。按窗口宽高比裁掉边缘，超宽屏多留些屋檐与院子。
void fragment() {
	vec2 uv = UV;
	float ratio = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x * TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	vec2 span = min(vec2(1.0), vec2(ratio, 1.0/ratio));
	vec2 p = (uv-vec2(.58,.65))*span + vec2(.58,.65);
	vec3 c = texture(TEXTURE, p).rgb;
	// 只让天空里的小亮点闪动，窗户与院灯保持不变。
	float t = TIME;
	float seed = sin(p.x*47.+sin(p.y*73.)) + cos(p.y*48.-p.x*42.);
	float star = smoothstep(.56,.99,min(c.b,c.g)) * (1.0-smoothstep(.32,.58,p.y));
	star *= smoothstep(.08,.35,fwidth(c.g));
	c += star * (.26*sin(t*2.1+seed*3.)-.1);
	float shade = 1.0-smoothstep(.14,.62,uv.x);
	float edge = smoothstep(.65,1.12,length((uv-.5)*vec2(1.38,1.68)));
	c = mix(c,vec3(.016,.043,.101), .79*shade);
	c *= 1.0 - .52*edge - .28*smoothstep(.78,1.,uv.y);
	COLOR = vec4(c,1.);
}
