shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform bool dry_leaf=false;
uniform sampler2D mineral : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
global uniform vec4 shrine_weather;
varying float hue;
varying vec3 world_p;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hue=fract(dot(MODEL_MATRIX[3].xz,vec2(.63,.208)));
}
void fragment(){
	float t=clamp(.70*hue+COLOR.g,0.,1.);
	float wet=shrine_weather.x;
	float moon=shrine_weather.w;
	// Authentic V17A / V21E5 palette: warm golden-russet dry bamboo leaves & deep muted river-shale pebbles (NO glowing blue-white confetti!)
	vec3 blade=mix(vec3(.24,.12,.032),vec3(.48,.29,.082),t);
	blade=mix(blade,vec3(.32,.23,.075),smoothstep(.58,.96,hue)*.42);
	vec3 rock_tex=texture(mineral,world_p.xz*3.8+hue*4.1).rgb;
	float fleck=.72+.54*dot(rock_tex,vec3(.28,.58,.14));
	vec3 slate=mix(vec3(.058,.062,.064),vec3(.112,.118,.122),hue)*fleck;
	slate=mix(slate,vec3(.086,.070,.048),.34*(1.-hue));
	vec3 pigment=dry_leaf?blade:slate;
	ALBEDO=mix(pigment*(1.-wet*.28),vec3(.70,.79,.85),.93*shrine_weather.y);
	ROUGHNESS=(dry_leaf?.87:.82)-.32*wet;
	SPECULAR=(dry_leaf?.08:.16)+.16*wet;
	vec3 fill=mix(vec3(.38,.33,.23),vec3(.16,.18,.18),moon);
	IRRADIANCE=vec4(fill,dry_leaf?.36:.06);
}
