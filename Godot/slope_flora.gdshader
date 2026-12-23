shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
render_mode cull_disabled, diffuse_burley;
global uniform vec2 kozue_art;

instance uniform float hk_batch:instance_index(7)=0.;
uniform sampler2D hk_ribs : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D hk_occlusion : filter_linear_mipmap_anisotropic,repeat_disable;
global uniform vec4 shrine_weather;
uniform sampler2D roof_cover:filter_linear,repeat_disable;
uniform int species=0;
#include "res://meadow_wind.gdshaderinc"
varying vec3 world_p;
varying vec3 unit_n;
varying flat float shade;
varying flat float tint;
#include "res://plant_snow.gdshaderinc"
void vertex(){
    vec3 base=MODEL_MATRIX[3].xyz;
    vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    shade=INSTANCE_CUSTOM.x;tint=INSTANCE_CUSTOM.y;
    float h=COLOR.g;
    float d=length(CAMERA_POSITION_WORLD-base);
    float strength=species==3?.18:(species==5?.32:1.);
    vec2 breeze=cluster_breeze(base.xz,tint,TIME)+foliage_wind*vec2(.028,.014)*sin(dot(base.xz,vec2(.80,.56))+TIME*1.08);
    if(hk_fx.w>.5 && hk_batch>.5 && foliage_wind>0.){
        float gust=smoothstep(-.76,.93,sin(dot(base.xz,vec2(.695,.537))-TIME*1.83+.46*sin(dot(base.xz,vec2(.22,-.51))+.68*TIME)));
        breeze+=vec2(.79,.61)*(.102*gust-.015)*foliage_wind;
    }
    vec4 w=flower_furrow(p);
    float height=max(.0,MODEL_MATRIX[1].y*VERTEX.y);
    vec2 push=(breeze+w.xy*.58)*strength;
    float fade=1.-smoothstep(INSTANCE_CUSTOM.z*.80,INSTANCE_CUSTOM.z,d);
    vec2 delta=push*height*h;
    p.xz+=delta*min(1.,INSTANCE_CUSTOM.w/max(.0001,length(delta)));
    p.y-=height*((1.-fade)+.54*w.z*strength*fade*h);
    VERTEX=(inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
    world_p=p;
    unit_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
    float h=clamp(COLOR.g,0.,1.);
    float macro=.5+.5*sin(world_p.x*.23+world_p.z*.17+.6*cos(world_p.z*.13-world_p.x*.19));
    float variation=smoothstep(.08,.94,.46+.22*sin(world_p.x*.85+world_p.z*.42)+.16*cos(world_p.z*1.65-world_p.x*.52)+.28*(COLOR.r-.5)+.22*(tint-.5));
    // NTE (03_异环 / 05_异环) luminous spring chartreuse tips over cool forest-emerald roots.
    vec3 root_col=mix(vec3(.062,.145,.046),vec3(.036,.072,.040),shade);
    vec3 leaf_cool=vec3(.17,.31,.082);
    vec3 leaf_warm=vec3(.34,.47,.102);
    vec3 leaf=mix(leaf_cool,leaf_warm,clamp(.58*variation+.42*macro,0.,1.));
    leaf=mix(leaf,leaf*vec3(.44,.64,.56),shade);
    vec3 pigment=mix(root_col,leaf*(.72+.36*h),smoothstep(.0,.44,h));
    float is_fluff=0.;
    if(species==1 && COLOR.b>.62){
        // Airy tiny white daisy/gypsophila & cool periwinkle-violet wildflower mist.
        vec3 white_fl=mix(vec3(.88,.91,.86),vec3(.99,.98,.94),COLOR.r);
        vec3 violet_fl=mix(vec3(.42,.41,.78),vec3(.62,.58,.92),COLOR.r);
        pigment=mix(white_fl,violet_fl,step(.48,tint));
        if(COLOR.b>.91)pigment=mix(vec3(.92,.82,.42),vec3(.78,.72,.96),step(.48,tint));
        is_fluff=.65;
    }
    if(species==2 && COLOR.b>.68){
        // Silky warm oatmeal-wheat / pale champagne bottlebrush foxtail plume (natural organic tone, never chalk-white).
        float tip_g=smoothstep(.72,.98,COLOR.b);
        float stem_ao=.74+.26*clamp(unit_n.y*.5+.5,0.,1.);
        pigment=mix(vec3(.34,.31,.16),vec3(.68,.60,.36),tip_g)*(.76+.28*variation)*stem_ao;
        is_fluff=.42;
    }
    if(species==3){
        float top=clamp(.32*variation+.52*h+.22*unit_n.y,.0,1.);
        pigment=COLOR.b<.18?vec3(.078,.042,.024):mix(vec3(.048,.118,.048),vec3(.21,.34,.095),top)*mix(1.,.72,shade);
    }
    if(species==5){
        // Vivid sunny bright-green low road-edge clover / broadleaf mat (05_异环 bottom-right).
        vec3 cl_lo=vec3(.11,.24,.055);
        vec3 cl_hi=vec3(.28,.47,.088);
        pigment=mix(cl_lo,cl_hi,clamp(.55*h+.45*variation,0.,1.))*mix(1.,.65,shade);
    }
    float rain=shrine_weather.x;
    float night=shrine_weather.w;
    ALBEDO=pigment*(1.-.10*rain);
    float layer=0.;
    if(shrine_weather.y>.05){
        vec2 rg=texture(roof_cover,(world_p.xz*vec2(1.,-1.)+vec2(54.,84.))/vec2(108.,166.)).rg;
        float sky=smoothstep(-.44,-.025,world_p.y-(dot(rg,vec2(65280.,255.)/65535.)*54.-16.));
        layer=sky*branch_load(world_p,unit_n.y,shrine_weather.y)*(.84+.16*h);
        ALBEDO=branch_snow(ALBEDO,layer);
    }
    // Overcast sky fill cures the VoxelGI south-edge blackout on z=12..25 stair-flank grass during rain.
    float stair_band=(1.-smoothstep(16.,24.,abs(world_p.x)))*smoothstep(10.,14.,world_p.z)*(1.-smoothstep(22.5,27.,world_p.z));
    float open_slope=(1.-smoothstep(20.,28.,abs(world_p.x)))*smoothstep(10.,15.,world_p.z)*(1.-smoothstep(41.,45.,world_p.z));
    float damp_sky=rain*max(stair_band*1.0,open_slope*.42)*(1.-.85*night);
    // Subtle velvety shadow lift for tiny white/violet wildflower mist & silky plumes even under tree shade.
    vec3 irr_col=mix(vec3(.44,.52,.60),vec3(.74,.82,.90),damp_sky);
    float irr_w=clamp(.58*damp_sky*smoothstep(.08,.70,unit_n.y)+(species==1?is_fluff*.15:is_fluff*.07)*(1.-.78*night),0.,.72);
    if(irr_w>.005)IRRADIANCE=vec4(irr_col,irr_w);
    ALBEDO*=cinema_cloud(world_p,TIME);
    NORMAL=normalize((VIEW_MATRIX*vec4(unit_n,0.)).xyz);
    AO=mix(mix(.52,.70,is_fluff),1.,smoothstep(.0,.58,h));
    AO_LIGHT_AFFECT=mix(.46,.30,is_fluff);
    ROUGHNESS=species==3?mix(.62,.52,rain):(is_fluff>.3?.88:mix(.78,.66,rain));
    SPECULAR=is_fluff>.3?.05:(species==3?.11:.09);
    float cine_glow=1.+.65*cinema_strength*(1.-rain*.65)*(1.-night);
    vec3 bl_tint=species==2&&is_fluff>.3?vec3(.96,.82,.42):(is_fluff>.5?vec3(1.02,.96,.78):vec3(.88,.98,.42));
    BACKLIGHT=ALBEDO*bl_tint*smoothstep(.10,1.,h)*cine_glow;
	if(hk_batch>.5 && hk_art.y>.5){
        float close=1.-smoothstep(2.,12.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
        float vein=texture(hk_occlusion,UV).r;
        float mid=1.-smoothstep(.038,.135,abs(fract(2.*UV.x)-.5));
        ALBEDO*=mix(vec3(.832,.892,.911),vec3(1.029,1.038,.989),clamp(COLOR.g*1.53,0.,1.));
        ALBEDO*=1.-(1.-vein)*.32*close+.07*mid*close;
        NORMAL_MAP=texture(hk_ribs,UV).rgb;
        float ko_close=kozue_art.y*close*(1.-clamp(shrine_weather.y,0.,1.));
		vec2 herb=fract(2.*UV);
		float taper=smoothstep(.08,.73,herb.y);
		float keel=(1.-smoothstep(.015,.085,abs(herb.x-.5)))*taper;
		ALBEDO*=1.+ko_close*(.049*keel-.064*(1.-vein)+.029*(taper-.5));
		NORMAL_MAP_DEPTH=.427*close+.115*ko_close;
        BACKLIGHT*=1.+.07*mid;
        ROUGHNESS=clamp(ROUGHNESS-.061*close*COLOR.g,.41,.92);
        AO*=.82+.18*vein;
    }
    if(hk_art.y>.5 && hk_batch>.5 && species==1 && COLOR.b>.62){
        float cupping=fract(2.*UV.y);
        ALBEDO*=mix(vec3(.758,.797,.83),vec3(.514,.476,.441),cupping);
        BACKLIGHT*=.56;
    }
    BACKLIGHT=mix(BACKLIGHT,ALBEDO*.165,layer);ROUGHNESS=mix(ROUGHNESS,.89,layer);
}
