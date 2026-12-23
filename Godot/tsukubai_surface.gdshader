shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform vec4 shrine_weather;
uniform int kind = 0;
// 0=BasinStone, 1=RimWet, 2=GardenRock, 3=Pebble, 4=BedMud, 5=Moss,
// 6=BambooGreen, 7=BambooInner, 8=Twine, 9=LadleBamboo
uniform sampler2D granite_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_grain : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_p;
varying vec3 world_n;

float hash2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
	           mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

#include "res://cinema_cloud.gdshaderinc"

void vertex(){
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment(){
	vec3 wn = normalize(world_n);
	float up = clamp(wn.y, 0.0, 1.0);
	float wet = shrine_weather.x;
	float snow_w = shrine_weather.y;
	vec3 w_tri = pow(abs(wn), vec3(4.0));
	w_tri /= max(0.001, w_tri.x + w_tri.y + w_tri.z);
	vec2 p_uv = world_p.xz * 1.45 + world_p.y * vec2(0.45, -0.38);
	float n1 = vnoise(world_p.xz * 3.8 + world_p.y * 2.1);
	float n2 = vnoise(world_p.xz * 14.5 - world_p.y * 7.2);
	float grain = n1 * 0.62 + n2 * 0.38;

	vec3 col = vec3(0.3);
	float rough = 0.78;
	float spec = 0.28;
	float coat = 0.0;
	float snow_cap = 0.0;

	if(kind == 0 || kind == 1 || kind == 2){
		vec3 g_col = texture(granite_albedo, world_p.yz * 1.25).rgb * w_tri.x
		           + texture(granite_albedo, world_p.xz * 1.25).rgb * w_tri.y
		           + texture(granite_albedo, world_p.xy * 1.25).rgb * w_tri.z;
		vec3 g_nrm = texture(granite_normal, world_p.yz * 1.45).rgb * w_tri.x
		           + texture(granite_normal, world_p.xz * 1.45).rgb * w_tri.y
		           + texture(granite_normal, world_p.xy * 1.45).rgb * w_tri.z;
		float tone = kind == 0 ? 0.56 : (kind == 1 ? 0.34 : 0.44);
		col = g_col * vec3(tone * 1.02, tone * 1.01, tone * 0.96) * (0.86 + 0.28 * grain);
		// Subtle damp mineral darkening near lower base & natural moss flecks on stone shoulders
		float moss_spot = smoothstep(0.42, 0.84, up) * smoothstep(0.50, 0.80, n1 + (kind == 2 ? 0.14 : 0.04));
		if(kind == 1){
			// Wet glistening chiseled inner rim & splash zone around basin mouth
			float damp_moss = smoothstep(0.58, 0.88, n1) * (1.0 - smoothstep(0.0, 0.16, abs(world_p.y - 1.79)));
			col = mix(col, vec3(0.075, 0.135, 0.062), damp_moss * 0.48);
			rough = mix(0.24 + 0.14 * n2, 0.14, wet);
			spec = 0.62;
			coat = 0.42 + 0.28 * wet;
			// Keep liquid-spring rim lip damp, only light outer-rim frost in deep snow
			snow_cap = snow_w * smoothstep(0.72, 0.97, up) * smoothstep(0.58, 0.88, n1) * 0.55;
		}else{
			vec3 m_tex = texture(moss_albedo, p_uv * 1.1).rgb * vec3(0.56, 0.80, 0.42);
			col = mix(col, m_tex, moss_spot * (kind == 2 ? 0.58 : 0.34));
			col *= 1.0 - wet * (0.28 + 0.12 * n2);
			rough = mix(0.79 + 0.10 * n2, 0.28 + 0.16 * moss_spot, wet);
			spec = mix(0.26, 0.50, wet);
			snow_cap = snow_w * smoothstep(0.32, 0.82, up) * smoothstep(grain * 0.32, grain * 0.32 + 0.34, snow_w);
		}
		NORMAL_MAP = g_nrm;
		NORMAL_MAP_DEPTH = (kind == 1 ? 0.42 : 0.68) * (1.0 - 0.65 * snow_cap);
	}else if(kind == 3 || kind == 10){
		// Glossy wet Nachi-guro black river pebbles with per-stone mineral tint
		float lot = hash2(floor(world_p.xz * 24.0));
		vec3 dark_slate = mix(vec3(0.068, 0.076, 0.088), vec3(0.145, 0.152, 0.158), lot);
		dark_slate = mix(dark_slate, vec3(0.115, 0.105, 0.092), smoothstep(0.65, 0.95, n1) * 0.45);
		col = dark_slate * (0.86 + 0.26 * n2);
		rough = mix(0.16 + 0.08 * n2, 0.09, wet);
		spec = 0.78;
		coat = 0.68;
		if(kind==10){
			col*=vec3(.68,.79,.76);rough=.53;spec=.25;coat=.07;
		}
		// Keep pebbles near center damp from splash; dust outer edges gently in snow
		float r_ctr = length(world_p.xz - vec2(9.96, -37.86));
		snow_cap = snow_w * smoothstep(0.45, 0.82, r_ctr) * smoothstep(0.42, 0.88, up) * 0.72;
	}else if(kind == 4){
		// Damp dark granite-sand drainage pit bed
		col = vec3(0.085, 0.078, 0.066) * (0.82 + 0.34 * grain);
		rough = mix(0.34, 0.18, wet);
		spec = 0.48;
		float r_ctr = length(world_p.xz - vec2(9.96, -37.86));
		snow_cap = snow_w * smoothstep(0.50, 0.85, r_ctr) * smoothstep(0.45, 0.85, up) * 0.78;
	}else if(kind == 5){
		// Lush velvety emerald-olive sculpted moss cushions
		vec3 m_col = texture(moss_albedo, world_p.xz * 2.8 + world_p.y * 1.4).rgb;
		col = mix(vec3(0.068, 0.145, 0.042), vec3(0.165, 0.275, 0.078), clamp(dot(m_col, vec3(0.3, 0.6, 0.1)) * 1.8 + 0.28 * n2, 0.0, 1.0));
		col *= 1.0 - wet * 0.22;
		rough = mix(0.92, 0.62, wet);
		spec = 0.15;
		snow_cap = snow_w * smoothstep(0.28, 0.78, up) * smoothstep(grain * 0.28, grain * 0.28 + 0.32, snow_w) * 0.92;
	}else if(kind == 6 || kind == 9){
		// Fresh verdant green kakei bamboo (6) or warm honey seasoned hishaku ladle bamboo (9)
		vec4 wg = texture(wood_grain, vec2(UV.x * 7.0, UV.y * 1.75));
		float stripe = 0.88 + 0.22 * wg.r + 0.08 * (n2 - 0.5);
		vec3 green_bam = mix(vec3(0.107, 0.182, 0.056), vec3(0.241, 0.292, 0.114), smoothstep(0.25, 0.78, n1)) * stripe;
		vec3 honey_bam = mix(vec3(0.49, 0.38, 0.21), vec3(0.66, 0.53, 0.31), smoothstep(0.22, 0.80, n1)) * stripe;
		col = (kind == 6 ? green_bam : honey_bam) * (1.0 - wet * 0.18);
		rough = mix(kind == 6 ? 0.46 : 0.45, 0.23, wet);
		spec = 0.50;
		coat = 0.12 + 0.23 * wet;
		snow_cap = snow_w * smoothstep(0.52, 0.92, up) * 0.88;
	}else if(kind == 7){
		// Pale warm inner beveled hollow bamboo wood
		vec4 wg = texture(wood_grain, UV * vec2(2.5, 10.0));
		col = vec3(0.64, 0.55, 0.36) * (0.88 + 0.20 * wg.g) * (1.0 - wet * 0.24);
		rough = mix(0.56, 0.26, wet);
		spec = 0.32;
	}else{
		// Authentic braided dark shuro-nawa black-brown palm-fiber twine
		float fib = 0.84 + 0.26 * n2;
		col = vec3(0.126, 0.083, 0.046) * fib * (1.0 - wet * 0.20);
		rough = mix(0.90, 0.58, wet);
		spec = 0.16;
		snow_cap = snow_w * smoothstep(0.62, 0.94, up) * 0.65;
	}

	col *= cinema_cloud(world_p, TIME);
	vec3 snow_col = vec3(0.76, 0.84, 0.90) * (0.93 + 0.07 * n2);
	ALBEDO = mix(col, snow_col, snow_cap * 0.95);
	ROUGHNESS = mix(rough, 0.87, snow_cap);
	SPECULAR = mix(spec, 0.24, snow_cap);
	CLEARCOAT = coat * (1.0 - snow_cap);
	CLEARCOAT_ROUGHNESS = 0.12;
	AO = mix(0.84 + 0.16 * n2, 1.0, snow_cap * 0.7);
	AO_LIGHT_AFFECT = 0.35;
}
