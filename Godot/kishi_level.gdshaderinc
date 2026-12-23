// Same longitudinal profile as the 624 sections of layout.stream, in metres.
// shrine_waterline belongs exclusively to the moving reflection plane here.
float kishi_stage(float x){
	float rise=max(x-7.,0.);
	return -11.03+.01*x+.00065*rise*rise;
}
