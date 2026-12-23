shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
global uniform vec4 shrine_weather;
uniform int kind=0;
uniform sampler2D husk_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D husk_ao : hint_default_white,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D husk_emit : hint_default_black,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D mineral:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D scan_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec3 garden_sun;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float snow=shrine_weather.y;
	if(snow>.60 || (kind==1 && !FRONT_FACING))discard;
	vec3 grain=texture(mineral,world.xz*2.10).rgb;
	float patch=.5+.5*sin(dot(world.xz,vec2(.86,1.13))+1.38*sin(world.z*.47));
	vec3 shale=mix(vec3(.066,.077,.086),vec3(.120,.136,.150),patch);
	vec3 grit=mix(vec3(.054,.055,.047),vec3(.102,.108,.091),patch);
	vec3 straw=mix(vec3(.121,.111,.050),vec3(.198,.185,.087),patch);
	vec3 pigment=(kind==1?straw:(kind==2?shale:grit))*(.86+.28*clamp(dot(grain,vec3(.25,.62,.13))*3.,0.,1.));
	vec3 world_normal=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float up=clamp(world_normal.y,0.,1.);
	float side=dot(world_normal.xz,normalize(garden_sun.xz+vec2(.00001)));
	float sky_view=.77+.23*up+.13*side;
	if(kind==0){
		vec3 scan=texture(scan_color,UV).rgb;
		float patina=dot(scan,vec3(.25,.62,.13));
		pigment*=clamp(.57+1.32*sqrt(patina),.76,1.40);
		pigment=mix(pigment,vec3(.132,.118,.089),.20+.08*(1.-up));
		NORMAL_MAP=texture(scan_normal,UV).rgb;
		NORMAL_MAP_DEPTH=.48;
	}
	float leaf_occlusion=1.;
	if(kind==1){
		vec3 fiber=texture(husk_emit,UV).rgb;
		leaf_occlusion=texture(husk_ao,UV).r;
		float rim=smoothstep(.31,.5,abs(UV.x-.5));
		pigment*=.92+.32*fiber.r+.19*fiber.g+.14*rim;
		pigment*=mix(vec3(.88,.87,.73),vec3(1.16,1.08,.90),.64*patch+.36*UV.y);
		NORMAL_MAP=texture(husk_normal,UV).rgb;
		NORMAL_MAP_DEPTH=.48;
	}
	pigment*=sky_view;
	AO=(.80+.20*up)*leaf_occlusion;AO_LIGHT_AFFECT=.30;
	float night=clamp(shrine_weather.w,0.,1.);
	float wet=shrine_weather.x;
	float daylight_gain=kind==0?1.60:(kind==1?1.12:1.06);
	float moon_gain=kind==0?.49:(kind==1?.36:.60);
	vec3 noon=vec3(.101,.100,.097)*daylight_gain;
	vec3 energy=mix(mix(noon,vec3(.45,.48,.49),wet),vec3(1.51,1.43,1.36)*moon_gain,night);
	ALBEDO=mix(pigment*energy,vec3(.69,.77,.82),smoothstep(.03,.54,snow));
	ROUGHNESS=mix(kind==1?.92:.87,.68,wet);
	SPECULAR=kind==1?.07:.12;
	vec3 sky=mix(vec3(.92,1.,1.06)*4.68,vec3(.78,.84,.88),night);
	IRRADIANCE=vec4(sky,mix(.90-.28*wet,.78,night));
}
