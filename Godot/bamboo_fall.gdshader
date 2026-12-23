shader_type spatial;
render_mode cull_disabled,diffuse_burley;
global uniform vec3 garden_sun;
global uniform vec4 shrine_weather;
varying float hue;
void vertex(){
    float phase=INSTANCE_CUSTOM.y*12.0+INSTANCE_CUSTOM.x;
    float s=sin(phase)*.62;
    VERTEX.yz=mat2(vec2(cos(s),sin(s)),vec2(-sin(s),cos(s)))*VERTEX.yz;
    NORMAL.yz=mat2(vec2(cos(s),sin(s)),vec2(-sin(s),cos(s)))*NORMAL.yz;
    hue=COLOR.r;
}
void fragment(){
    vec3 c=mix(vec3(.073,.174,.032),vec3(.36,.36,.082),hue);
    float back=pow(max(0.,dot(-normalize(mat3(INV_VIEW_MATRIX)*VIEW),garden_sun)),3.2)*(1.-shrine_weather.w);
    ALBEDO=c*(.82+.19*UV.y);BACKLIGHT=vec3(.61,.73,.17);
    EMISSION=vec3(.055,.073,.018)*back;ROUGHNESS=.78;SPECULAR=.13;
}
