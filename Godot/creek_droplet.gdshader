shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float surface_y=-1000.;
uniform bool mist=false;
uniform bool left_wing=false;
uniform bool breaker=false;
uniform sampler2D shape_tex : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
global uniform vec3 garden_sun;
global uniform vec4 shrine_weather;
#include "res://water_domain.gdshaderinc"
varying vec3 splash_position;
varying float backlight;
varying flat vec2 tile;
varying flat vec2 rotate_sheet;
void vertex(){
	vec3 world=MODEL_MATRIX[3].xyz;
	vec3 size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 forward=INV_VIEW_MATRIX[2].xyz,up=INV_VIEW_MATRIX[1].xyz;
	vec3 velocity_axis=MODEL_MATRIX[1].xyz-forward*dot(MODEL_MATRIX[1].xyz,forward);
	if(!mist && length(velocity_axis)>.001)up=normalize(velocity_axis);
	tile=vec2(float(INSTANCE_ID%2),float((INSTANCE_ID/2)%2));
	vec3 right=normalize(cross(up,forward));
	vec3 facing_up=normalize(cross(forward,right));
	if(!mist){
		// The photographed jets already lean. Match the root-to-tip axis to
		// the projected launch direction, rather than the edge of the quad.
		float lean=breaker?mix(.36,.58,tile.x):mix(.51,.75,tile.x);
		if(tile.y>.5 && tile.x<.5)lean=.12;
		lean*=left_wing?-1.:1.;
		right=right*cos(lean)+facing_up*sin(lean);
		facing_up=normalize(cross(forward,right));
	}
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(right*size.x,0.),vec4(facing_up*size.y,0.),vec4(forward*size.z,0.),vec4(world,1.));
	splash_position=world+right*size.x*VERTEX.x+facing_up*size.y*VERTEX.y;
	backlight=smoothstep(-.30,.94,dot(normalize(world-CAMERA_POSITION_WORLD),normalize(garden_sun)));
	float spin=fract(float(INSTANCE_ID)*.61803)*TAU;
	float angle=mist?spin+.23*sin(TIME*1.7+spin):0.;
	rotate_sheet=vec2(cos(angle),sin(angle));
}
void fragment(){
	float wet=open_water(splash_position.xz);
	if(wet<=.001)discard;
	vec2 q=UV-.5;
	if(mist){
		q=mat2(rotate_sheet,vec2(-rotate_sheet.y,rotate_sheet.x))*q;
	}
	// Columns have different native throw directions in the two photo sheets.
	bool native_left=breaker ? (tile.x<.5 && tile.y<.5) : (tile.x>.5 && tile.y<.5);
	if(!mist && native_left!=left_wing)q.x=-q.x;
	vec4 ink=texture(shape_tex,(clamp(q+.5,.002,.998)+tile)*.5);
	if(ink.a<.031)discard;
	float z=textureLod(scene_depth,SCREEN_UV,0.).r;
	vec4 rear=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float soft=smoothstep(.003,mist?.36:.095,-rear.z/rear.w+VERTEX.z)*smoothstep(.65,1.85,-VERTEX.z);
	float night=shrine_weather.w;
	float daylight=(1.-.83*night)*(1.-.20*shrine_weather.x);
	float edge=1.-smoothstep(.42,.50,max(abs(q.x),abs(q.y)));
	// The transparent river does not write scene depth. Soften the submerged
	// part of the photographed fan independently of the opaque riverbed.
	if(!mist)edge=min(edge,smoothstep(-.035,breaker?.21:.08,splash_position.y-surface_y));
	ALBEDO=ink.rgb*daylight*(.96+.32*backlight)+vec3(.06,.09,.10)*backlight*daylight;
	ALPHA=min(min(wet,soft),edge)*ink.a*(breaker?.92:(mist?.10:.96))*COLOR.a;
}
