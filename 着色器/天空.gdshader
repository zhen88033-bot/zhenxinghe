shader_type sky;
uniform samplerCube sky_cube : filter_linear_mipmap;
uniform float ambient_gain = 1.0;
void sky(){COLOR=texture(sky_cube,EYEDIR).rgb;if(AT_CUBEMAP_PASS)COLOR*=ambient_gain;}
