shader_type spatial;
render_mode cull_back, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;

global uniform vec4 shrine_weather;
global uniform vec4 omote_art;

uniform vec2 basin_center = vec2(-9.0, 0.82);
uniform vec2 spout_xz = vec2(-9.80, 0.776);
uniform vec2 basin_half = vec2(0.99, 0.386);
uniform bool round_basin = false;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex(){
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float is_fall = 1.0 - smoothstep(0.35, 0.72, abs(wn.y));
	// Gentle live flow shimmer on the vertical pouring column and subtle concentric heave on the basin.
	float r_v = length(wp.xz - spout_xz);
	VERTEX.x += sin(wp.y * 34.0 + TIME * 18.0) * 0.0014 * is_fall;
	VERTEX.z += cos(wp.y * 29.0 + TIME * 15.5) * 0.0014 * is_fall;
	VERTEX.y += 0.0020 * sin(46.0 * r_v - 7.8 * TIME) * exp(-4.2 * r_v) * (1.0 - is_fall);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = wn;
}

void fragment(){
	vec3 wn = normalize(world_nrm);
	float is_fall = 1.0 - smoothstep(0.35, 0.72, abs(wn.y));
	vec2 p = world_pos.xz - basin_center;
	vec2 d = world_pos.xz - spout_xz;
	float r = length(d);

	// 1. Horizontal basin: lively continuous expanding ripples + sparkling splash froth under the spout.
	float cadence = 0.80 + 0.20 * sin(TIME * 2.2);
	float w1 = sin(46.0 * r - 7.8 * TIME) * exp(-3.2 * r);
	float w2 = 0.45 * sin(82.0 * r - 13.0 * TIME + 0.9) * exp(-5.0 * r);
	float ring = (w1 + w2) * cadence;
	vec2 flow = vec2(
		0.016 * cos(6.4 * p.x + 2.8 * p.y + TIME * 1.45),
		0.016 * sin(8.2 * p.y - 3.4 * p.x + TIME * 1.15)
	);
	flow += (d / max(0.012, r)) * ring * 0.14;
	float ripple = sin(15.0 * p.x - 6.2 * p.y + TIME * 2.4);
	flow += shrine_weather.x * 0.012 * vec2(ripple, cos(19.0 * p.y + TIME * 1.6));

	// Splash collar and aerated micro-bubbles right where the pouring water meets the basin.
	float ang = atan(d.y, d.x);
	float shimmer = 0.5 + 0.5 * sin(ang * 7.0 + TIME * 9.5) * cos(r * 92.0 - TIME * 14.5);
	float impact = exp(-(r * r) / 0.0016) * (0.62 + 0.38 * shimmer);
	float collar = smoothstep(0.014, 0.030, r) * (1.0 - smoothstep(0.036, 0.095, r)) * max(0.0, w1) * 0.55;
	float crest = max(0.0, w1) * exp(-2.4 * r) * 0.22;
	float basin_foam = clamp(impact + collar + crest, 0.0, 1.0);

	// 2. Vertical falling water jet: fast downward scrolling glossy filaments and bright aeration.
	float y_phase1 = world_pos.y * 34.0 + TIME * 17.5;
	float y_phase2 = world_pos.y * 62.0 + TIME * 25.0 + ang * 2.0;
	float streak = 0.5 + 0.5 * sin(y_phase1) * (0.65 + 0.35 * sin(y_phase2));
	float fine_bubble = pow(0.5 + 0.5 * sin(world_pos.y * 85.0 + TIME * 31.0 + ang * 3.0), 3.0);
	vec2 fall_flow = vec2(cos(y_phase2) * 0.16, sin(y_phase1) * 0.26);

	// Perturb normal directly in world space so concentric ripples & vertical flow streaks are UV-independent.
	vec3 w_pert = mix(
		normalize(wn + vec3(flow.x * 1.45, 0.0, flow.y * 1.45)),
		normalize(wn + vec3(fall_flow.x * 0.65, fall_flow.y * 0.55, fall_flow.x * 0.65)),
		is_fall
	);
	NORMAL = normalize((VIEW_MATRIX * vec4(w_pert, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float rim_metric = round_basin ? length(p / basin_half) : max(abs(p.x) / basin_half.x, abs(p.y) / basin_half.y);
	float meniscus = smoothstep(0.84, 0.98, rim_metric);

	vec3 basin_col = mix(vec3(0.082, 0.182, 0.175), vec3(0.22, 0.33, 0.31), fresnel + 0.14 * meniscus);
	basin_col = mix(basin_col, vec3(0.80, 0.90, 0.91), basin_foam * 0.62);

	vec3 fall_col = mix(vec3(0.32, 0.52, 0.54), vec3(0.88, 0.95, 0.96), clamp(streak * 0.52 + fine_bubble * 0.45 + fresnel * 0.35, 0.0, 1.0));

	ALBEDO = mix(basin_col, fall_col, is_fall);
	ROUGHNESS = mix(mix(0.11 + 0.03 * ripple, 0.28, basin_foam * 0.5), 0.06, is_fall);
	SPECULAR = mix(0.68, 0.88, is_fall);
	METALLIC = 0.0;
	float basin_alpha = clamp(0.26 + 0.54 * fresnel + 0.10 * meniscus + basin_foam * 0.42, 0.22, 0.92);
	float fall_alpha = clamp(0.48 + 0.34 * fresnel + streak * 0.18 + fine_bubble * 0.20, 0.40, 0.92);
	ALPHA = mix(basin_alpha, fall_alpha, is_fall);
	if(omote_art.x>.5 && abs(basin_center.x+9.)<.04 && abs(basin_center.y-.82)<.04){
		// Local caustic net and glancing reflections. The waterline and existing fall stay in place.
		vec2 om_q=p*vec2(27.,29.)+flow*.69;
		vec2 om_fold=vec2(sin(dot(om_q,vec2(.61,.84))+TIME*.87),cos(dot(om_q,vec2(-.41,.48))-TIME*.50));
		vec2 om_nets=vec2(sin(om_q.x*.95+1.42*om_fold.y+TIME*.59),sin(om_q.y*.78+1.21*om_fold.x-TIME*.47));
		float om_bright=pow(max(.0,1.-abs(om_nets.x+om_nets.y)*.68),6.);
		float om_touch=smoothstep(.64,.98,rim_metric);
		float om_bounce=clamp(.41+.39*fresnel+.20*flow.x,.18,.98);
		vec3 om_pool=mix(vec3(.039,.163,.136),vec3(.234,.406,.406),om_bounce);
		om_pool*=1.-om_touch*.20;
		om_pool+=vec3(.175,.216,.184)*om_bright*(.38+.62*abs(om_fold.x))*(1.-shrine_weather.w*.73);
		float om_pulse=pow(max(.0,cos(55.*r-7.8*TIME)),13.)*exp(-4.8*r);
		om_pool+=vec3(.452,.623,.684)*om_pulse;
		ALBEDO=mix(mix(om_pool,vec3(.83,.978,1.),basin_foam*.69),fall_col,is_fall);
		ALPHA=mix(clamp(basin_alpha+.16,.19,.92),fall_alpha,is_fall);
		ROUGHNESS=mix(.10+.12*basin_foam,.054,is_fall);
	}
}
