shader_type spatial;
render_mode cull_disabled,diffuse_burley;
#include "res://petal_roof.gdshaderinc"
global uniform vec4 shrine_weather;
instance uniform float root_height=0.;
instance uniform float crown_seed=0.;
global uniform vec3 garden_sun;
varying float back_sun;
varying float dye;
varying float rim;
#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	float seed=fract(float(INSTANCE_ID)*.61803399+crown_seed);
	float beat=TIME*(2.7+seed*1.9)+seed*39.;
	float pitch=.47+1.15*sin(beat+.34*sin(beat*.61));
	vec3 p=VERTEX, n=NORMAL;
	p.yz=mat2(vec2(cos(pitch),sin(pitch)),vec2(-sin(pitch),cos(pitch)))*p.yz;
	n.yz=mat2(vec2(cos(pitch),sin(pitch)),vec2(-sin(pitch),cos(pitch)))*n.yz;
	vec3 center=MODEL_MATRIX[3].xyz;
	float settle=smoothstep(.025,.40,center.y-root_height);
	float life=clamp(INSTANCE_CUSTOM.y,0.,1.);
	float fade=smoothstep(.0,.06,life)*(1.-smoothstep(.88,1.,life));
	float joined=step(.81,seed);
	p*=settle*fade*mix(joined,1.,step(.5,COLOR.r));
	// Long gusts carry neighboring petals together; each petal tumbles independently.
	float gust=sin(TIME*.88+center.x*.29+center.z*.18);
	vec3 drift=vec3(.78*gust+.21*sin(beat*.70),.13*cos(beat),.35*gust+.17*sin(beat*1.08));
	drift*=settle*(1.-.34*shrine_weather.x);
	p*=1.-sheltered_petal(center+drift);
	if(in_haiden(center+drift))p*=0.;
	VERTEX=p+inverse(mat3(MODEL_MATRIX))*drift;
	NORMAL=n;rim=UV.y;dye=seed;
	back_sun=smoothstep(-.34,.90,dot(normalize(center-CAMERA_POSITION_WORLD),normalize(garden_sun)));
}
void fragment(){
	float edge=smoothstep(.48,.98,abs(UV.x*2.-1.));
	vec3 petal=mix(vec3(.95,.72,.79),vec3(1.,.92,.95),.23+.50*rim+.16*dye+.10*edge);
	ALBEDO=petal*(1.-.17*shrine_weather.x);
	BACKLIGHT=petal*vec3(.85,.60,.49)*(.83+.17*edge);
	EMISSION=petal*vec3(1.,.77,.76)*(.12+.25*back_sun)*(1.-.89*shrine_weather.w);
	ROUGHNESS=mix(.78,.66,shrine_weather.x);SPECULAR=.15;
}
