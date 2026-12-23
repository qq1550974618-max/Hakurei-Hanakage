shader_type spatial;
global uniform vec4 hk_art;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
global uniform vec4 shrine_weather;
uniform bool raised_fold=false;
uniform bool baked_copper=false;
uniform sampler2D bloom : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D patina_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
uniform sampler2D patina_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D patina_rough : filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
varying vec3 point;
varying vec3 world_n;
varying float slope;
#include "res://cinema_cloud.gdshaderinc"
#include "res://roof_snow.gdshaderinc"
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    slope=world_n.y;
    if(shrine_weather.y>.05) {
        float lift=roof_snow_lift(point,slope,shrine_weather.y,raised_fold);
        VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,lift,0.);
    }
}
void fragment(){
    // Authentic antique Japanese rokusho (weathered verdigris copper) PBR: deep malachite patina,
    // slope-aligned rainwater oxidation streaks, standing-seam AO, aged bronze ribs & satin sheen.
    float roof_ao=baked_copper ? clamp(COLOR.r,0.,1.) : 1.;
    float warmth=baked_copper ? (COLOR.g*2.-1.) : 0.;
    vec3 wn=normalize(world_n);
    float side_w=smoothstep(.25,.75,abs(wn.x)/(abs(wn.x)+abs(wn.z)+.001));
    // Align V downward along each roof pitch so oxidation & rain streaks flow naturally toward eaves!
    vec2 uv_ns=vec2(point.x*.29,(point.z*.26-point.y*.38));
    vec2 uv_ew=vec2(point.z*.29,(point.x*.26-point.y*.38));
    vec2 ruv=mix(uv_ns,uv_ew,side_w);
    vec2 ruv_fine=mat2(vec2(.97,.24),vec2(-.24,.97))*ruv*2.25+vec2(.37,.61);
    vec3 p_lo=texture(patina_albedo,ruv).rgb;
    vec3 p_hi=texture(patina_albedo,ruv_fine).rgb;
    vec3 p_mix=mix(p_lo,p_hi,.38);
    float r_lo=texture(patina_rough,ruv).r;
    float r_hi=texture(patina_rough,ruv_fine).r;
    float rough_map=mix(r_lo,r_hi,.42);
    vec3 n_lo=texture(patina_normal,ruv).rgb;
    vec3 n_hi=texture(patina_normal,ruv_fine).rgb;
    vec3 n_mix=normalize(vec3((n_lo.rg+n_hi.rg-1.)*.82,1.))*.5+.5;

    // Broad weathering cloud + downward rain-streak oxidation channels
    vec2 wp=point.xz+point.y*vec2(.165,.19);
    float cloud=texture(bloom,mat2(vec2(.073,.038),vec2(-.038,.073))*wp).a;
    float drift=texture(bloom,wp*.142+vec2(.11,.69)).b;
    float streak=texture(patina_albedo,vec2(ruv.x*2.45,ruv.y*.42)).g;
    float mineral=smoothstep(.12,.88,.48*cloud+.24*drift+.28*streak);
    float p_luma=dot(p_mix,vec3(.2126,.7152,.0722));
    float bronze_patch=smoothstep(.02,.18,p_mix.r-p_mix.g*.78);

    // Rich deep peacock-malachite verdigris (resists AgX daylight washout!) + subtle aged bronze seams
    vec3 deep_patina=vec3(.014,.052,.041);
    vec3 rich_verdigris=vec3(.028,.098,.072);
    vec3 bright_oxide=vec3(.048,.138,.102);
    vec3 aged_bronze=vec3(.052,.042,.025);
    vec3 copper=mix(deep_patina,rich_verdigris,smoothstep(.15,.72,mineral*.65+p_luma*.65));
    copper=mix(copper,bright_oxide,smoothstep(.58,.94,p_mix.g*1.15+.22*streak)*.55);
    // Modulate directly with normalized patina chroma so authentic oxidation veins read up close
    vec3 chroma=p_mix/max(.08,p_luma);
    copper*=mix(vec3(1.),clamp(chroma*vec3(.78,1.12,.98),vec3(.62),vec3(1.38)),.52);
    copper=mix(copper,aged_bronze,clamp(bronze_patch*.62+(1.-roof_ao)*.32,0.,.68));
    // Subtle vertical height weathering: eaves hold darker damp patina, upper pitch slightly richer turquoise
    float eave_damp=1.-smoothstep(4.2,6.4,point.y);
    copper*=mix(1.,.78,eave_damp*.55);
    // Per-sheet non-repeating temperature variation
    copper*=1.+vec3(.065,.018,-.045)*warmth;
    // Standing seams / folded copper ribs show slightly warmer burnished bronze-green edge
    if(raised_fold){
        copper=mix(copper*vec3(1.06,1.02,.92),vec3(.068,.082,.056),.28);
    }

    float cast=hk_art.x*float(point.z< -9.65 && point.z> -23.2 && abs(point.x)<8.5);
    if(cast>.5){
        float ox=clamp(.54*mineral+.34*drift+.12*rough_map,0.,1.);
        vec3 verdigris=mix(vec3(.872,.945,1.003),vec3(.944,1.158,1.235),smoothstep(.22,.76,ox));
        copper*=verdigris*mix(.925,1.047,roof_ao);
        if(raised_fold)copper=mix(copper,vec3(.18,.116,.044),.19+.12*(1.-ox));
    }
    float rain=shrine_weather.x;
    float snow=smoothstep(.04,.82,shrine_weather.y)*smoothstep(.18,.72,slope);
    if(raised_fold) snow*=.84;
    vec3 snow_col=vec3(.78,.85,.91)*(.94+.06*drift);
    ALBEDO=mix(copper*(1.-.18*rain)*cinema_cloud(point,TIME),snow_col,snow);
    NORMAL_MAP=n_mix;
    NORMAL_MAP_DEPTH=(raised_fold?.16:.26)*(1.-snow*.85);
    float dry_rough=raised_fold ? mix(.25,.37,rough_map) : mix(.35,.54,clamp(.55*rough_map+.45*(1.-mineral),0.,1.));
    dry_rough=clamp(dry_rough-cast*(raised_fold?.050:.018),.207,.64);
    ROUGHNESS=mix(mix(dry_rough,.165,rain),.86,snow);
    METALLIC=(raised_fold ? .54 : mix(.22,.36,1.-rough_map))*(1.-snow);
    SPECULAR=mix(.54,.24,snow);
    AO=mix(mix(.36,1.0,roof_ao)*mix(.82,1.0,smoothstep(.12,.75,p_luma)),1.0,snow*.72);
    AO_LIGHT_AFFECT=.78;
}
