vec3 filtered_puddle(sampler2D image, vec2 uv){
    vec2 h=.58/vec2(textureSize(image,0));
    return .25*(texture(image,uv+h).rgb+texture(image,uv-h).rgb
               +texture(image,uv+vec2(h.x,-h.y)).rgb+texture(image,uv+vec2(-h.x,h.y)).rgb);
}
