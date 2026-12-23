shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#define REIMU_PORTRAIT
#include "res://character_appearance.gdshaderinc"
uniform bool miko_cloth=false;
uniform bool miko_grip=false;
uniform bool miko_locks=false;
uniform vec3 miko_hips;
uniform vec3 thigh_top[2];
uniform vec3 thigh_knee[2];
uniform vec3 thigh_ankle[2];
#include "res://reimu_drape.gdshaderinc"
void vertex(){
	// Project the down-growing local direction onto each lock; the alternate
	// vector remains well defined at the top of the scalp.
	vec3 strand=vec3(.12,-1.,.11)-NORMAL*dot(NORMAL,vec3(.12,-1.,.11));
	strand_axis=normalize(MODELVIEW_NORMAL_MATRIX*normalize(strand+vec3(.0001)));

	if(miko_cloth && UV2.x>.5 && UV2.y>.30)
		VERTEX=miko_sleeve_panel(VERTEX,UV2,COLOR.a);
	else if(miko_cloth && UV2.x>.1 && UV2.y>.002)
		VERTEX=miko_clearance(VERTEX,UV2.x,miko_hips,thigh_top,thigh_knee,thigh_ankle);
	if(miko_grip && UV2.y<.002 && UV2.x>.55)VERTEX=miko_fingers(VERTEX,UV2.x,UV2.y>.00035);
	if(miko_locks && UV2.y>.015 && UV2.y<.035 && abs(UV2.x-.40)<.025)VERTEX=miko_over_collar(VERTEX);
	if(hair_fiber && UV2.y<.002)VERTEX=miko_behind_collar(VERTEX);
	if(portrait || head_complexion){
		vec3 radial=VERTEX-skull_center;
		vec3 dome=normalize(radial*vec3(1.,.91,1.04)+vec3(.00001));
		float head_mask=projected_face ? (UV2.y>.002 ? 1. : 0.) : (portrait?1.:1.-smoothstep(.124,.176,length(radial)));
		NORMAL=normalize(mix(NORMAL,dome,.86*head_mask));
	}
	reflected_h=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
	reflection_pass=(CAMERA_VISIBLE_LAYERS & 131072u)==0u && (CAMERA_VISIBLE_LAYERS & 524288u)!=0u ? 1. : 0.;
}
