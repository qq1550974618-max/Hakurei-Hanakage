shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D scene_color : hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D filaments : filter_linear_mipmap,repeat_enable;
global uniform vec3 garden_sun;
global uniform vec4 shrine_weather;
#include "res://water_domain.gdshaderinc"
varying vec3 world;
uniform float row_time[21];
uniform float wave_age;
uniform float grade_mix;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float phase=row_time[(VERTEX_ID/9)%21];
	float t=clamp((wave_age-phase)/.48,0.,1.);
	UV=vec2(phase,float(VERTEX_ID%9)*.125);
	UV2=vec2(grade_mix,0.);
	COLOR=vec4(1.,1.,1.,smoothstep(0.,.12,t)*(1.-smoothstep(.64,1.,t)));
}
void fragment(){
	vec3 dp=normalize(cross(dFdx(world),dFdy(world))+vec3(.000001));
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
	if(dot(dp,eye)<0.)dp=-dp;
	float gain=1.+.35*UV2.x;
	float fresnel=(.025+.54*pow(1.-max(0.,dot(dp,eye)),3.))*gain;
	float depth=textureLod(scene_depth,SCREEN_UV,0.).r;
	vec4 behind=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float depth_fade=smoothstep(.005,.24,-behind.z/behind.w+VERTEX.z);
	float near_fade=smoothstep(.55,1.75,-VERTEX.z);
	float base=smoothstep(.015,.23,UV.y);
	float wet=open_water(world.xz);
	if(wet<=.001)discard;
	vec3 film=texture(filaments,world.xz*.87+vec2(.67,.39)*world.y-vec2(.42,.09)*TIME).rgb;
	vec2 micro=(film.gb-.5)*.43;
	vec2 bend=((mat3(VIEW_MATRIX)*dp).xy+micro)*7.4*gain*base/VIEWPORT_SIZE;
	vec3 scene=textureLod(scene_color,clamp(SCREEN_UV+bend,.002,.998),0.).rgb;
	float back=smoothstep(-.28,.96,dot(-eye,normalize(garden_sun)));
	float daylight=(1.-.82*shrine_weather.w)*(1.-.26*shrine_weather.x);
	vec3 sky=mix(vec3(.31,.49,.55),vec3(.92,.97,.97),back)*daylight;
	vec3 body=mix(scene*vec3(.73,.94,.94),vec3(.033,.255,.228)*daylight,.25);
	vec3 liquid=mix(body,sky,clamp(.06+.87*fresnel,0.,.85));
	float rim=smoothstep(.54,.91,UV.y)*smoothstep(.27,.79,film.r);
	ALBEDO=mix(liquid,sky,.22*rim);
	float edge=1.-smoothstep(.52+.13*film.r,1.,UV.y);
	ALPHA=(.56+.14*UV2.x)*min(wet,near_fade)*depth_fade*edge*COLOR.a*(.18+.82*base);
}
