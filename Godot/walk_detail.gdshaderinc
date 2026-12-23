// Stable origin for world detail. Preview, free view and setup default to the eye.
global uniform vec4 walk_eye;
vec3 detail_origin(vec3 optical_center){
	return mix(optical_center,walk_eye.xyz,walk_eye.w);
}
