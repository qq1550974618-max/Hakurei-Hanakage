// Both passes receive identical custom data. No view noise, frame seed, or height scaling.
float last_flower_lod(float seed) { return 23.0+8.0*fract(seed*13.723); }
float last_grass_lod(float seed) { return 19.0+7.0*fract(seed*11.314); }
float end_of_field(float seed,float band) { return mix(116.,55.,band)+seed*10.+28.*fract(seed*7.317); }
