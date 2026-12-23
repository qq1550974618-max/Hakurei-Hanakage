shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
global uniform vec3 garden_sun;
global uniform vec4 shrine_weather;
varying float lens_clear;
void vertex(){
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float tip=UV.y*UV.y;
	VERTEX.z+=tip*(.10*sin(anchor.x*.49+anchor.z*.37+TIME*3.)-.055);
	NORMAL=normalize(NORMAL+vec3(.035*tip,.12*tip,0.));
	lens_clear=smoothstep(.55,1.45,length(anchor-CAMERA_POSITION_WORLD));
	VERTEX*=mix(.20,1.,lens_clear);
}
void fragment(){
	float u=UV.x*2.-1.;
	float v=UV.y;
	float petal=1.-smoothstep(-.02,.09,COLOR.g-COLOR.r);
	float contour=mix(pow(max(.001,sin(3.141593*v)),.83),pow(max(.001,sin(3.141593*pow(v,1.48))),.52),petal);
	float split=smoothstep(.84,.99,v)*(1.-smoothstep(.04,.33,abs(u)))*petal;
	float silhouette=contour-abs(u)-split*.55;
	ALPHA=COLOR.a*lens_clear*smoothstep(-.055,.055,silhouette);
	ALPHA_SCISSOR_THRESHOLD=.18;
	ALBEDO=COLOR.rgb*(.86+.21*v+.075*exp(-abs(u)*16.))*(FRONT_FACING?1.:.72);
	float sunward=.5+.5*dot(normalize(VIEW),normalize((VIEW_MATRIX*vec4(garden_sun,0.)).xyz));
	EMISSION=COLOR.rgb*vec3(1.,.85,.81)*(.072+.19*sunward)*(1.-shrine_weather.w*.92);
	float edge=1.-smoothstep(.025,.27,silhouette);
	EMISSION+=vec3(1.,.81,.65)*edge*sunward*.49*(1.-shrine_weather.w)*(1.-.72*shrine_weather.x);
	BACKLIGHT=mix(COLOR.rgb,vec3(.98,.83,.65),.28)*.74;
	ROUGHNESS=.88;
}
