shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,depth_test_disabled,fog_disabled;
uniform sampler2D depth : hint_depth_texture,repeat_disable,filter_nearest;
uniform sampler2D normals : hint_normal_roughness_texture,repeat_disable,filter_linear;
uniform sampler2D opaque_color : hint_screen_texture,repeat_disable,filter_linear;
void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}
float view_z(vec2 uv,mat4 inv){float d=textureLod(depth,uv,0.).r;return -1./(inv[2][3]*d+inv[3][3]);}
void fragment(){
	vec2 uv=SCREEN_UV,px=.84/VIEWPORT_SIZE;
	vec3 color=textureLod(opaque_color,uv,0.).rgb;
	vec3 n=textureLod(normals,uv,0.).rgb;
	float z=abs(view_z(uv,INV_PROJECTION_MATRIX));
	float gate=1.-smoothstep(42.,82.,z);
	float foliage=max(smoothstep(.002,.035,color.g-max(color.r*.97,color.b)),smoothstep(.010,.07,color.r-color.g)*smoothstep(.0,.04,color.b-color.g));
	float edge=0.;
	for(int i=0;i<4;i++){
		vec2 o=i==0?vec2(px.x,0.):i==1?vec2(-px.x,0.):i==2?vec2(0.,px.y):vec2(0.,-px.y);
		float far_z=abs(view_z(uv+o,INV_PROJECTION_MATRIX));
		float jump=smoothstep(.015,.11,(far_z-z)/max(1.,z));
		float crease=smoothstep(.28,.62,length(textureLod(normals,uv+o,0.).rgb-n));
		edge=max(edge,max(jump,crease*.49));
	}
	float line=edge*gate*(1.-.98*foliage)*.48;
	float d=textureLod(depth,uv,0.).r;
	vec4 local=INV_PROJECTION_MATRIX*vec4(uv*2.-1.,d,1.);
	vec3 at=(INV_VIEW_MATRIX*vec4(local.xyz/max(local.w,.00001),1.)).xyz;
	vec3 upright=mat3(INV_VIEW_MATRIX)*(n*2.-1.);
	float paving=(1.-smoothstep(1.76,2.06,abs(at.x)))*smoothstep(-10.,-8.8,at.z)*(1.-smoothstep(13.,15.,at.z))*(1.-smoothstep(.10,.28,abs(at.y)))*smoothstep(.8,.96,upright.y);
	float grey=dot(color,vec3(.22,.68,.10));
	vec3 stone=grey*vec3(.90,1.02,1.075)+vec3(.010,.016,.022);
	float tint=paving*.54;
	ALPHA=line+(1.-line)*tint;
	ALBEDO=(vec3(.090,.054,.042)*line+stone*(1.-line)*tint)/max(.0001,ALPHA);
}
