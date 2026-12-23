global uniform vec4 hk_fx;
global uniform float cinema_strength;
global uniform sampler2D cloud_density_fbm : repeat_enable, filter_linear;
float sky_density(vec2 world_xz,float t){
    vec2 p=(world_xz+vec2(-.70,.31)*t)*.0038;
    vec2 rotated=mat2(vec2(.804,.595),vec2(-.595,.804))*p;
    return .74*textureLod(cloud_density_fbm,p,0.).r+.26*textureLod(cloud_density_fbm,rotated*1.731+vec2(.18,.47),0.).r;
}
float cinema_cloud(vec3 p,float t){
    float light=smoothstep(.31,.67,sky_density(p.xz,t));
    float lo=mix(.74,.60,cinema_strength);
    float hi=mix(1.03,1.12,cinema_strength);
    float base_light=mix(1.,mix(lo,hi,light),.24+.76*cinema_strength);
    if(hk_fx.y>.5){
        vec2 patch_uv=(p.xz+vec2(-1.14,.46)*t)*.0085;
        float rolling=textureLod(cloud_density_fbm,patch_uv+vec2(.49,.13),0.).r;
        float opening=smoothstep(.29,.66,.48*light+.52*rolling);
        base_light*=mix(.828,1.074,opening);
    }
    return base_light;
}
