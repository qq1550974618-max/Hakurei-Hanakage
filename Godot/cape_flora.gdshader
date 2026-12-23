shader_type spatial;
render_mode cull_disabled,diffuse_burley;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
global uniform vec3 garden_sun;
#include "res://bamboo_light.gdshaderinc"
varying vec3 plant_world;
varying float drift;
uniform int form=0;
uniform bool on_ground=false;
uniform sampler2D fibre: filter_linear_mipmap_anisotropic,repeat_enable;
varying float t;
varying float age_t;
varying float shoulder;
varying float shade;
varying float camera_fade;
varying float canopy_light;
#include "res://plant_snow.gdshaderinc"
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	age_t=fract(sin(dot(root.xz,vec2(17.38,41.13)))*4371.17);
	t=clamp(UV.y,0.,1.);
	shoulder=0.;
	camera_fade=1.;canopy_light=0.;
	if(form<=2){
		float crown=clamp(VERTEX.y,0.,1.);
		bool apical_blade=form==2 && UV2.x<-.5;
		vec2 breeze=cluster_breeze(root.xz,age_t,TIME)*pow(crown,2.4);
		wp.xz+=breeze*(form==2 && !apical_blade?2.1:1.37);
		if(apical_blade){
			float flutter=foliage_wind*sin(TIME*2.8+age_t*6.28+UV2.y*3.3);
			wp.y+=flutter*.026*t*t;
		}
		if(form==2){
            canopy_light=clamp(smoothstep(.40,.94,crown)*.73+.27*UV2.y,0.,1.);
            camera_fade=smoothstep(.50,2.20,distance(CAMERA_POSITION_WORLD,wp));
        }
        float side=sign(root.x+6.4*smoothstep(43.,68.,root.z));
        float phase=root.x*.97+root.z*.59+.81*sin(root.z*.19);
        float reach=.37+1.97*(.5+.5*sin(phase));
        // The same offset is used by stem_point() for trunk colliders and perched birds.
        float aisle=abs(root.x+6.4*smoothstep(43.,68.,root.z));
        reach-=(1.35+.14*sin(phase*1.6))*(1.-smoothstep(5.6,8.2,aisle));
        // Displace the whole upper crown together. The upper leaves never encounter a cutting plane.
        float crown_blend=pow(crown,2.18);
        float authored=MODEL_MATRIX[0].x*.202;
        wp.x+=(-side*reach-authored)*crown_blend;
        float height=wp.y-root.y;
        float passage=1.-smoothstep(4.5,6.5,height);
        float road=-6.4*smoothstep(43.,68.,wp.z);
        float clearance=side*(wp.x-road);
        if(clearance<2.50) wp.x+=passage*side*(2.50-clearance);

	}else{
		vec3 anchor=(MODEL_MATRIX*vec4(UV2.x,0.,UV2.y,1.)).xyz;
		vec4 wake=flower_furrow(anchor);shoulder=wake.z;
		float h=clamp(VERTEX.y/(form==4?.95:.49),0.,1.);
		wp=bend_plant(wp,anchor,(wake.xy*1.38+cluster_breeze(root.xz,age_t,TIME)*2.2)*pow(h,1.35));
	}
	VERTEX=(inverse(MODEL_MATRIX)*vec4(wp,1.)).xyz;
	shade=hill_cloud(wp.xz,TIME);
	plant_world=wp;
	drift=branch_load(wp,(MODEL_NORMAL_MATRIX*NORMAL).y,shrine_weather.y);
}
void fragment(){
	float wet=shrine_weather.x;
	if(form<=1){
		vec4 f=texture(fibre,vec2(UV.x*2.5,UV.y*.63));
		float phase=abs(fract(UV.y+.5)-.5);
        float width=max(fwidth(UV.y),.004);
        float ring=(1.-smoothstep(.009,.030+width,phase))*float(form==0);
        float powder=(1.-smoothstep(.025,.095+width,phase))*float(form==0);
        vec3 cane=mix(vec3(.085,.195,.075),vec3(.215,.285,.115),smoothstep(.06,.88,age_t));
        cane=mix(cane,vec3(.245,.238,.095),smoothstep(.88,.99,age_t)*.68);
        cane*=.89+.14*f.b+.035*sin(UV.x*17.);
        cane=mix(cane,vec3(.56,.63,.44),ring*.56+powder*.14);
        vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
        float rim=pow(1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.),3.0);
        float side_light=.22+.78*max(0.,dot(-ray,garden_sun));
        float facing=max(0.,dot(normalize(mat3(INV_VIEW_MATRIX)*NORMAL),garden_sun));
        vec3 sunlit=mix(vec3(.114,.327,.061),vec3(.264,.468,.089),age_t);
        cane=mix(cane,sunlit,facing*.78*nte_noon_mix);
        cane*=1.+(f.b-.5)*.095*nte_noon_mix;
        ALBEDO=cane*shade*(1.-.17*wet);
        EMISSION=vec3(.015,.036,.010)*rim*side_light*(1.-shrine_weather.w)*(.45+.55*shade);
        NORMAL_MAP=vec3(f.rg,1.);NORMAL_MAP_DEPTH=.095;
        EMISSION+=cane*vec3(.078,.128,.111)*(1.-facing)*(1.-.94*shrine_weather.w);
        ROUGHNESS=mix(mix(.30,.44,clamp(.68*f.b+.32*powder,0.,1.)),.26+.10*f.b,wet);
        SPECULAR=.30;
	}else{
		float rib=1.-smoothstep(.005,.085,abs(UV.x-.5));
		vec3 col;
		if(form==2){
			if(camera_fade<.38){discard;}
			vec3 look=-normalize(mat3(INV_VIEW_MATRIX)*VIEW);
            float back=pow(max(0.,dot(look,garden_sun)),3.2)*(1.-shrine_weather.w);
            float crown=canopy_light;
            vec3 green=mix(vec3(.078,.182,.056),vec3(.168,.275,.088),age_t);
            col=mix(vec3(.068,.148,.084),green,smoothstep(.08,.89,crown))*(.93+.10*rib);
            col+=vec3(.006,.014,.014)*(1.-crown);
            float clear_noon=smoothstep(.60,.98,nte_noon_mix)*(1.-shrine_weather.x);
            col*=mix(vec3(1.),vec3(.79,1.035,1.27),clear_noon);
            BACKLIGHT=mix(vec3(.64,.72,.42),vec3(.49,.75,.53),clear_noon)*(.71+.62*crown)*(.58+.74*back);
            EMISSION=vec3(.065,.092,.022)*back*(.15+.85*crown)*(.45+.55*t)*shade+col*vec3(.068,.138,.131)*(1.-.92*shrine_weather.w);
		}else if(form==4){
			col=mix(vec3(.21,.203,.081),vec3(.63,.535,.245),.24+.60*t+.14*age_t);
			BACKLIGHT=col*vec3(1.08,.96,.59)*.83;
		}else{
			col=mix(vec3(.029,.072,.031),mix(vec3(.144,.279,.066),vec3(.276,.392,.102),age_t),smoothstep(.015,.92,t))*(.95+.11*rib);
			BACKLIGHT=col*vec3(.91,.90,.43)*(.26+.54*t);
		}
		ALBEDO=col*(form==2?max(shade,.77):shade)*(1.-.26*shoulder-.083*wet);
		AO=mix(form==3?.32:.68,1.,smoothstep(.01,.83,t));if(form==2){AO=mix(.77,1.,canopy_light);}
        if(form>=3){
			float crown_fade=smoothstep(.035,.56,t);
			AO=min(AO,mix(.32,1.,crown_fade));
			BACKLIGHT+=col*vec3(.19,.26,.108)*crown_fade;
		}
		AO_LIGHT_AFFECT=.62;
		ROUGHNESS=(form==2?.49:.81)-wet*.13;SPECULAR=.14;
		if(form==2){CLEARCOAT=wet*.38;CLEARCOAT_ROUGHNESS=.29;}
	}
	if(form>=2 && drift>.001){
		float ice=drift*(form==2?1.:.86+.14*t);
		ALBEDO=branch_snow(ALBEDO,ice);EMISSION*=1.-ice;
		BACKLIGHT=mix(BACKLIGHT,ALBEDO*.15,ice);
		ROUGHNESS=mix(ROUGHNESS,.91,ice);CLEARCOAT*=1.-ice;
	}
}
