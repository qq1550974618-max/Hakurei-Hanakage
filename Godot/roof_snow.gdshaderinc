// Both sides of a standing joint sample the same world-space cushion.
// Feather the last few centimetres at the eaves, ridge and hip flashings.
float roof_snow_lift(vec3 p,float facing,float pack_depth,bool fold) {
    float grain=.5+.25*sin(1.21*p.x+.57*p.z)+.25*cos(1.51*p.z-.38*p.x);
    float edge=1.;
    vec2 flank=abs(p.xz-vec2(0.,-18.35));
    if(p.y>4.9 && flank.x<8.05 && flank.y<5.7){
        edge=smoothstep(.025,.42,min(7.89-flank.x,5.37-flank.y));
        edge*=smoothstep(.08,.55,flank.y+max(0.,flank.x-3.75));
        float hip=abs(flank.x-3.75-.77*flank.y);
        edge*=.37+.63*smoothstep(.035,.36,hip);
    } else if(p.y>3. && p.y<4.82 && abs(p.x)<3.90 && p.z>-13.45 && p.z< -10.) {
        edge=smoothstep(.025,.36,-10.21-p.z);
    }
    float cover=smoothstep(.18,.72,facing)*smoothstep(.05,.92,pack_depth);
    return mix(.045,.085,grain)*edge*cover*(fold?.37:1.);
}
