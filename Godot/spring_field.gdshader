shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
#include "res://field_distance.gdshaderinc"
varying flat float far_hidden;
uniform bool botany_visible=false;
render_mode cull_disabled,diffuse_burley,alpha_to_coverage;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D flowers : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying flat vec2 tile;
varying float crown_height;
varying float shade;
varying vec3 sheet_axis;
varying vec2 impression;
varying vec3 cluster_normal;
varying vec3 cluster_side;
varying float view_distance;

void vertex(){
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float dist=distance(detail_origin(CAMERA_POSITION_WORLD),anchor);
	view_distance=dist;
	float seed=INSTANCE_CUSTOM.b;
	float scale=1.-smoothstep(mix(101.,42.,INSTANCE_CUSTOM.a)+12.*seed,mix(148.,73.,INSTANCE_CUSTOM.a)+10.*seed,dist);
	// Full-height matching pass for grass. Authored 3D petals cover flowers at every distance.
	far_hidden=(botany_visible && (dist<last_grass_lod(seed) || (hk_art.y>.5 && INSTANCE_CUSTOM.r>.5)))?1.:0.;
	VERTEX*=scale;
	tile=vec2(round(INSTANCE_CUSTOM.r),mod(2.*round(INSTANCE_CUSTOM.g)+step(.50,seed),4.));
	crown_height=clamp(1.-UV.y,0.,1.);
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 root=(MODEL_MATRIX*vec4(UV2.x*scale,0.,UV2.y*scale,1.)).xyz;
	vec4 trail=flower_furrow(root);impression=trail.zw;
	vec2 swing=cluster_breeze(anchor.xz,seed,TIME);
	vec4 body_push=skirt_push(wp);
	float tip_weight=pow(crown_height,1.18);
	wp=bend_plant(wp,root,(trail.xy*1.65+swing+body_push.xy*1.32)*tip_weight);
	float press=max(body_push.z,trail.z*.88);
	wp.y-=min(.28,max(0.,wp.y-root.y)*.60)*press*tip_weight;
	sheet_axis=normalize(MODEL_NORMAL_MATRIX*vec3(NORMAL.x,0.,NORMAL.z));
	VERTEX=(inverse(MODEL_MATRIX)*vec4(wp,1.)).xyz;
	vec3 local_axis=normalize(vec3(NORMAL.x,0.,NORMAL.z));
	cluster_side=normalize(MODEL_NORMAL_MATRIX*cross(local_axis,vec3(0.,1.,0.)));
	vec3 bowl=normalize(vec3(0.,.45+.33*crown_height,0.)+local_axis*(.39+.24*crown_height));
	cluster_normal=normalize(MODEL_NORMAL_MATRIX*bowl+vec3(trail.x,-trail.z*.32,trail.y)*.56);
	shade=hill_cloud(wp.xz,TIME)*(.94+.12*INSTANCE_CUSTOM.b);
}
void fragment(){
	if(far_hidden>.5) discard;
	vec2 atlas_uv=(tile+clamp(UV,.006,.994))/vec2(6.,4.);
	vec4 ink=texture(flowers,atlas_uv,mix(-.45,0.,smoothstep(16.,58.,view_distance)));
	float petal=smoothstep(.01,.16,max(ink.r,ink.b)-ink.g*.83);
	vec3 normal=normalize(cluster_normal+cluster_side*(UV.x-.5)*1.10);
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	float face=abs(dot(normalize(mat3(VIEW_MATRIX)*sheet_axis),VIEW));
	ALPHA=ink.a*mix(1.,smoothstep(.035,.18,face),petal*(1.-smoothstep(35.,65.,view_distance)));
	float footprint=max(fwidth(atlas_uv.x)*1024.,fwidth(atlas_uv.y)*1024.);
	float coverage=smoothstep(18.,70.,view_distance)*smoothstep(.8,4.,footprint);
	ALPHA_SCISSOR_THRESHOLD=mix(mix(.42,.30,smoothstep(12.,19.,view_distance)),.17,coverage);
	ALPHA_ANTIALIASING_EDGE=mix(.20,.095,coverage);
	ALPHA_TEXTURE_COORDINATE=atlas_uv*vec2(textureSize(flowers,0));
	vec3 c=ink.rgb*mix(.26,1.07,smoothstep(.02,.83,crown_height))*shade;
	if(tile.x<.5)c=mix(c,vec3(.076,.179,.049)+ink.g*vec3(.33,.51,.16),.60)*mix(.72,1.10,crown_height);
	vec3 velvet=mix(c,vec3(dot(c,vec3(.28,.57,.15))),.11);
	vec3 berry=c*vec3(.74,.59,.76);
	c=mix(c*vec3(.81,.96,.86),mix(berry,velvet,smoothstep(.63,1.04,shade)),petal)*hill_tint(shade);
	c=mix(c,c*vec3(.84,.91,.81),shrine_weather.x);
	// The tipped heads expose the calyx and shaded stems inside the wake.
	float folded=smoothstep(.28,.93,impression.x)*crown_height;
	vec3 underside=vec3(.037,.064,.029)+ink.rgb*vec3(.13,.17,.093);
	c=mix(c,underside*shade,petal*folded*.20);
	c*=1.-.18*impression.x+.12*impression.y;
	ALBEDO=mix(c,vec3(.74,.80,.81),shrine_weather.y*(.66+.27*crown_height));
	BACKLIGHT=mix(c*vec3(.23,.30,.18),mix(c,vec3(.98,.72,.57),.31)*.71,petal)*(1.-.22*impression.x);
	AO=mix(.17,1.,smoothstep(.12,.88,crown_height));AO_LIGHT_AFFECT=.65;
	ROUGHNESS=mix(.86,.71,petal)-shrine_weather.x*.095;SPECULAR=mix(.055,.11,petal);NORMAL_MAP_DEPTH=0.;
	BACKLIGHT*=1.-.83*shrine_weather.y;
}
