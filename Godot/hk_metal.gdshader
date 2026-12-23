shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://walk_detail.gdshaderinc"
uniform sampler2D hammer:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cuts:filter_linear_mipmap_anisotropic,repeat_enable;
uniform int metal_id=0;
global uniform vec4 shrine_weather;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float ao=texture(cuts,UV).r;
	vec3 key=vec3(.113,.065,.041);
	if(metal_id==1)key=vec3(.61,.343,.091);
	if(metal_id==2)key=vec3(.018,.073,.058);
	if(metal_id==3)key=vec3(.34,.024,.009);
	if(metal_id==4)key=vec3(.88,.594,.217);
	float brass=float(metal_id==1 || metal_id==4);
	// MSAA extrapolation near narrow brass seams can overshoot unity. Avoid NaN feedback in SSIL.
	float edge=clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.);
	float fr=edge*edge*edge;
	float fleck=.5+.5*sin(p.x*113.+p.y*13.+p.z*24.);
	ALBEDO=key*(.81+.19*ao)*(.96+.10*fleck);
	METALLIC=.43+.27*brass-.28*float(metal_id==3);
	SPECULAR=.43;
	ROUGHNESS=.45-.127*brass+.19*(1.-ao)-.033*fr;
	NORMAL_MAP=texture(hammer,UV).rgb;
	NORMAL_MAP_DEPTH=.30*(1.-smoothstep(3.4,11.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD))));
	AO=mix(.51,1.,ao);
	// The unshadowed sky reaches the edge of burnished raised ribs under the eaves.
	EMISSION=key*(.044+.13*brass+.073*fr)*(.93-.59*shrine_weather.w)*(.87+ao*.13);
}
