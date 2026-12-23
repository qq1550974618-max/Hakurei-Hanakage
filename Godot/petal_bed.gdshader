shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
uniform bool flowering=false;
global uniform vec4 shrine_weather;
global uniform vec3 garden_sun;
varying float light_wrap;
void vertex(){
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(flowering){VERTEX.x+=sin(TIME*1.4+w.x*.5+w.z*.3)*.013;}
	light_wrap=clamp(.48+.52*dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),garden_sun),0.,1.);
}
void fragment(){
	vec3 flower=mix(vec3(.54,.235,.275),vec3(.96,.735,.72),COLOR.r*.39+UV.y*.39+.19);
	ALBEDO=mix(flower*(1.-.21*shrine_weather.x),vec3(.88,.90,.92),.895*shrine_weather.y);
	BACKLIGHT=flower*(flowering?.65:.22);
	EMISSION=flower*(flowering?.20:.036)*light_wrap*(1.-shrine_weather.w);
	ROUGHNESS=.86;
	EMISSION*=1.-shrine_weather.y;BACKLIGHT*=1.-.83*shrine_weather.y;
}
