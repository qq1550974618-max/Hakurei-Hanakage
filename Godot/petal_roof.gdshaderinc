uniform sampler2D petal_roof : filter_linear, repeat_disable;
float sheltered_petal(vec3 w){
    vec2 uv=(vec2(w.x,-w.z)+vec2(54.,84.))/vec2(108.,166.);
    if(any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.))))return 0.;
    float roof=dot(textureLod(petal_roof,uv,0.).rg,vec2(65280.,255.)/65535.)*54.-16.;
    return step(w.y+.15,roof);
}
