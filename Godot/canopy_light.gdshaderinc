// The ellipse follows the crown in object space. The lobe perturbation is static
// and much wider than a leaf, so the illumination does not crawl with wind or TAA.
instance uniform vec4 crown_box : instance_index(8) = vec4(0.,5.,0.,.23);
instance uniform vec2 crown_xz : instance_index(9) = vec2(.23);
varying vec3 outward_vs;
varying vec3 crown_depth;
global uniform vec3 garden_sun;

void canopy_frame(vec3 p, mat3 basis, mat3 eye_matrix, float curl, out vec3 axis, out vec3 factors){
	vec3 q=(p-crown_box.xyz)*vec3(crown_xz.x,crown_box.w,crown_xz.y);
	vec3 lobes=sin(q.yzx*vec3(5.8,6.3,4.9)+q.zxy*2.3);
	vec3 n=normalize(basis*(q+curl*lobes+vec3(.001,.22,0.)));
	axis=eye_matrix*n;
	// Three weights: solar exposure, openness within the crown, sky visibility.
	factors=vec3(.5+.5*dot(n,garden_sun),smoothstep(.08,.99,length(q*vec3(1.,.69,1.))),
		smoothstep(-.76,.84,q.y+.10*lobes.y));
}
vec3 volume_tint(vec3 d,bool flowers){
	float e=.52*d.x+.31*d.z+.17*d.y;
	vec3 shade=flowers?vec3(.98,.80,1.03):vec3(.53,.80,1.02);
	vec3 mid=flowers?vec3(1.02,.90,.99):vec3(.96,1.02,.94);
	vec3 top=flowers?vec3(1.13,1.10,1.04):vec3(1.12,1.16,.93);
	return mix(mix(shade,mid,smoothstep(.11,.61,e)),top,smoothstep(.58,.95,e));
}
float volume_ao(vec3 d,bool flowers){
	return mix(flowers?.76:.53,1.,smoothstep(.07,.91,.54*d.y+.46*d.z));
}
// No negative bias on the cutout channel. Only the pigment integrates across the mip pair.
vec3 soft_pigment(sampler2D source,vec2 uv,vec4 sharp,float bias){
	vec4 soft=texture(source,uv,bias);
	return mix(sharp.rgb,soft.rgb,smoothstep(.03,.42,soft.a));
}
