shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D mineral : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D moss : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap,repeat_enable;
global uniform vec4 shrine_weather;
varying vec3 world;
varying vec3 up_normal;
varying float local_height;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local_height=VERTEX.y;
}
void fragment(){
	vec2 uv=world.xz*1.06+world.y*vec2(.46,-.24);
	vec3 grain=texture(mineral,uv).rgb;
	vec3 growth=texture(moss,uv*.53+vec2(.3,.17)).rgb;
	vec2 chips=texture(relief,uv*2.4).rg-.5;
	float mossiness=smoothstep(.13,.73,up_normal.y+.85*(grain.g-.14)+1.7*(growth.g-.18));
	float skirt=smoothstep(-.06,.52,local_height);
	vec3 stone=grain*vec3(.79,.94,.97);
	vec3 lichen=growth*vec3(.75,1.08,.77);
	vec3 rock=mix(stone,lichen,.80*mossiness)*mix(.66,1.,skirt);
	float wet=shrine_weather.x;
	ALBEDO=mix(rock*(1.-.25*wet),vec3(.69,.76,.80),shrine_weather.y*smoothstep(.49,.86,up_normal.y));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(chips.x,0.,chips.y)*.39);
	ROUGHNESS=mix(.80, .42+.23*mossiness,wet);
	SPECULAR=.24;
	AO=.72+.28*skirt;
	AO_LIGHT_AFFECT=.50;
}
