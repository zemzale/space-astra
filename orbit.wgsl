@group(0) @binding(0) var linear_sampler:sampler;
@group(0) @binding(1) var terrain:texture_2d<f32>;
@group(0) @binding(2) var weather:texture_2d<f32>;
@group(0) @binding(3) var scratches:texture_2d<f32>;
@group(0) @binding(4) var wear:texture_2d<f32>;

struct V {
    @builtin(position) pos: vec4f,
    @location(0) color: vec4f,
    @location(1) normal: vec3f,
    @location(2) ray: vec3f,
    @location(3) uv: vec2f,
}
@vertex fn vs_main(@location(0) p:vec4f, @location(1) c:vec4f,
                    @location(2) n:vec4f, @location(3) r:vec4f,
                    @builtin(instance_index) pose:u32)->V {
    // Match the projected dynamic geometry, including the idle tool depth bias.
    if pose!=0u {
        let model=lighting.poses[pose-1u];
        let ray=(model*p).xyz;
        // Orthogonal axes may have different lengths on fitted suit segments.
        let lengths=vec3f(dot(model[0].xyz,model[0].xyz),dot(model[1].xyz,model[1].xyz),dot(model[2].xyz,model[2].xyz));
        let normal=normalize((model*vec4f(n.xyz/lengths,0.)).xyz);
        let x=dot(ray,lighting.camera_x.xyz)*lighting.camera_x.w;
        let y=dot(ray,lighting.camera_y.xyz)*1.65;
        let z=dot(ray,lighting.beam.xyz);
        let held=pose==1u && lighting.camera_y.w>0.;
        let depth=select(z-.08,(z-.1)*.22,held);
        return V(vec4f(vec2f(x,y)+lighting.shake.xy*z,depth,z),c,normal,ray,vec2f(n.w,r.w));
    }
    // Visor text and the aim ray stay stable through tool and suit impacts.
    let offset=select(vec2f(0.),lighting.shake.xy*p.w,p.z>0. && c.w>0.);
    return V(p+vec4f(offset,0.,0.),c,n.xyz,r.xyz,vec2f(n.w,r.w));
}
@group(0) @binding(9) var city_map:texture_2d<f32>;
struct Reflector { center:vec4f, wing:vec4f, normal:vec4f }
struct Lighting {
    screen:vec4f, objects:array<Reflector,6>,
    solar:vec4f, equator_x:vec4f, equator_y:vec4f, pole:vec4f, beam:vec4f,
    camera_x:vec4f, camera_y:vec4f, poses:array<mat4x4f,195>, shake:vec4f,
}
@group(0) @binding(8) var<uniform> lighting:Lighting;
fn sunlight_factor()->f32 {return smoothstep(-.008,.014,lighting.solar.w);}
fn sun_color()->vec3f {
    return mix(vec3f(1.,.255,.064),vec3f(1.,.90,.79),smoothstep(.0,.075,lighting.solar.w));
}
const axis=normalize(vec3f(.16,-1,.27));
const north=normalize(vec3f(0,0,1)-axis*axis.z);
const east=cross(north,axis);
const pi=3.14159265;
fn hash(p:vec2f)->f32{
    var a=fract(p.xyx*vec3f(.1031,.103,.0973));
    a+=dot(a,a.yzx+33.33);
    return fract((a.x+a.y)*a.z);
}
fn noise(p:vec2f)->f32{
    let i=floor(p); let f=fract(p); let u=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2f(1,0)),u.x),mix(hash(i+vec2f(0,1)),hash(i+1.),u.x),u.y);
}
// Rotate the viewing direction from the flight deck into inertial axes.
// Only Earth-fixed samples include the planet's independent sidereal spin.
fn inertial(n:vec3f)->vec3f{
    return vec3f(dot(n,lighting.equator_x.xyz),dot(n,lighting.equator_y.xyz),dot(n,lighting.pole.xyz));
}
fn geographic(n:vec3f)->vec2f {
    let v=inertial(n);
    return vec2f(.5+(atan2(v.y,v.x)+lighting.equator_x.w)/(2.*pi),
                  .5-asin(clamp(v.z,-1.,1.))/pi);
}
fn ground(uv:vec2f,lod:f32)->vec3f{
    let rgb=textureSampleLevel(terrain,linear_sampler,uv,lod).rgb;
    let water=1.-smoothstep(.035,.22,max(rgb.r,rgb.g*.67));
    return mix(rgb*vec3f(1.05,1.08,1.08),vec3f(.008,.088,.18)+rgb*.43,water);
}
fn lights(uv:vec2f,lod:f32)->vec3f{
    let network=textureSampleLevel(city_map,linear_sampler,uv,lod).r;
    let halo=textureSampleLevel(city_map,linear_sampler,uv,lod+1.9).r;
    // Resolve sub-pixel variation close to nadir and fade it near the limb.
    let blocks=noise(fract(uv)*vec2f(65536.,32768.));
    let detail=mix(.57+.69*blocks,1.,smoothstep(.0,1.3,lod));
    let intensity=max(0.,network-.019)*detail;
    let lamp=mix(vec3f(1.,.49,.145),vec3f(1.,.87,.63),smoothstep(.52,1.02,intensity));
    return lamp*(1.28*intensity)+vec3f(.35,.176,.045)*max(0.,halo-.017);
}
fn cloud_uv(n:vec3f)->vec2f{
    let uv=geographic(n);
    return uv+vec2f(.031+lighting.pole.w,.0);
}
fn stars(d:vec3f)->vec3f{
    let v=inertial(d);
    let p=vec2f(atan2(v.y,v.x),asin(clamp(v.z,-1.,1.)))*(850./(2.*pi));
    let id=floor(p);
    let a=hash(id);
    let star=step(.966,a)*exp(-length(fract(p)-vec2f(hash(id+9.),hash(id+71.)))*17.)*(.45+hash(id+33.)*2.);
    let dust=exp(-abs(v.z+.43*v.x-.11)*5.)*noise(p*.035);
    return vec3f(.006,.009,.018)+vec3f(.035,.052,.095)*dust+star;
}
fn sky(d:vec3f)->vec3f{
    let sun=lighting.solar.xyz;
    let b=dot(axis,d);
    let horizon=lighting.equator_y.w;
    let h=b-horizon;
    let r=length(d-sun);
    let limbNormal=normalize(d*horizon-axis);
    let elevation=dot(limbNormal,sun);
    let lit=smoothstep(-.15,.18,elevation);
    let twilight=exp(-abs(elevation)*13.);
    let dawn=exp(-abs(lighting.solar.w)*14.);
    let forwardGlow=exp(-r*3.4);
    let amber=vec3f(1.,.315,.056)*twilight*(.21+.86*forwardGlow);
    let blue=vec3f(.089,.395,.89)*(.07+.93*lit);
    let airglow=vec3f(.015,.21,.157)*exp(-abs(h+.025)*420.)*(1.-lit);
    let rim=(blue+amber)*exp(-abs(h)*59.)+
            (vec3f(.74,.87,1.)*lit+amber*.46)*exp(-abs(h)*310.);
    if h<0. {
        let disc=1.-smoothstep(.006,.008,r);
        let corona=.00012/(r*r+.000053)+.052*exp(-r*6.)+disc*5.;
        let glare=sun_color()*corona*smoothstep(-.021,.001,lighting.solar.w);
        let scatter=vec3f(1.,.41,.108)*dawn*forwardGlow*
                    (.36*exp(h*12.)+.64*exp(h*95.));
        return stars(d)*(1.-lit*.28)+glare+rim+scatter+airglow;
    }
    // Analytic ray intersections with ground and a cloud layer at 9 km.
    let discriminant=b*b-horizon*horizon;
    let n=normalize(d*(b-sqrt(max(0.,discriminant)))-axis);
    let cn=normalize(d*(b-sqrt(max(0.,discriminant+.00249)))-axis);
    let uv=geographic(n);
    let lod=clamp(-log2(h+.00001)-3.65,0.,6.);
    let cuv=cloud_uv(cn);
    let solarAlt=dot(n,sun);
    let shadowUV=cloud_uv(normalize(n+sun*(.00141/max(.07,solarAlt))));
    let density=textureSampleLevel(weather,linear_sampler,cuv,lod).r;
    let shadow=textureSampleLevel(weather,linear_sampler,shadowUV,lod+.7).r;
    let detail=noise(fract(cuv)*vec2f(16384.,8192.))*.6+noise(fract(cuv)*vec2f(32768.,16384.))*.4;
    let cloud=smoothstep(.02,.85,density*(1.04+.43*detail));
    let edge=density-textureSampleLevel(weather,linear_sampler,cuv+vec2f(-.00016,-.0003),lod+.45).r;
    let day=smoothstep(-.085,.15,solarAlt);
    let base=ground(uv,lod);
    let water=smoothstep(.04,.16,base.b-base.r);
    let glint=pow(max(0.,dot(reflect(d,n),sun)),130.)*water*sunlight_factor();
    let ocean=base*(.73+.47*day)*(1.-min(.78,shadow*.63))+vec3f(1.,.85,.65)*glint*.79;
    let white=vec3f(1.,.98,.96)*(.53+.5*day+edge*.52+detail*.07);
    let sunset=exp(-abs(solarAlt)*14.)*(.26+.74*forwardGlow);
    let sunlight=mix(ocean,white,cloud)*mix(vec3f(1.4,.62,.3),vec3f(1.),smoothstep(-.04,.16,solarAlt));
    let night=vec3f(.007,.017,.041)+base*vec3f(.078,.105,.17)+vec3f(.049,.071,.105)*cloud;
    let cities=lights(uv,lod)*(1.-smoothstep(-.12,.025,solarAlt))*(1.-.84*cloud);
    let surface=mix(night,sunlight,day)+cities;
    let haze=exp(-h*6.2);
    let air=vec3f(.067,.24,.53)*haze*(.08+.92*day)+
            vec3f(.17,.34,.47)*lit*exp(-h*30.)+vec3f(.62,.174,.034)*sunset*haze;
    return surface*(1.-.72*haze)+air+rim+vec3f(1.,.38,.092)*dawn*forwardGlow*exp(-h*15.);
}

fn environment(d:vec3f,rough:f32)->vec3f{
    let sun=lighting.solar.xyz;
    let b=dot(d,axis);
    let horizon=lighting.equator_y.w;
    let w=.012+rough*rough*.46;
    let edge=smoothstep(horizon-w,horizon+w,b);
    let n=normalize(d*(b-sqrt(max(b*b-horizon*horizon,0.)))-axis);
    let lod=clamp(rough*11.,1.,8.);
    let uv=geographic(n);
    let land=ground(uv,lod);
    let clouds=textureSampleLevel(weather,linear_sampler,cloud_uv(n),lod).r;
    let day=smoothstep(-.11,.16,dot(n,sun));
    let edgeLight=exp(-abs(b-horizon)/(w+.025));
    let waterGlint=pow(max(0.,dot(reflect(d,n),sun)),40.)*(1.-smoothstep(.05,.4,clouds))*sunlight_factor();
    let planet=mix(vec3f(.017,.065,.132)+land*land*1.3,vec3f(.68,.81,.94),
                   smoothstep(.02,.76,clouds))+vec3f(1.,.81,.54)*waterGlint*.65;
    let night=vec3f(.007,.014,.034)+lights(uv,lod)*.42*(1.-clouds);
    let spaceFill=vec3f(.023,.031,.053)+vec3f(.108,.151,.22)*pow(max(0.,d.y),8.)*sunlight_factor();
    let fire=exp(-abs(lighting.solar.w)*13.-length(d-sun)*3.);
    let rim=vec3f(.55,.78,1.04)*(.055+.945*day)+vec3f(2.,.57,.09)*fire;
    return mix(spaceFill,mix(night,planet,day),edge)+rim*edgeLight*(1.-rough*.68);
}
fn fresnel(f0:vec3f,cosine:f32)->vec3f{
    return f0+(1.-f0)*pow(clamp(1.-cosine,0.,1.),5.);
}
fn groove(q:vec2f,a:vec2f,b:vec2f)->f32{
    let v=b-a;
    return length(q-a-v*clamp(dot(q-a,v)/dot(v,v),0.,1.));
}
fn stamp(q:vec2f)->f32{
    let a=vec2f(-.75,.45);let b=vec2f(-.18,.45);
    let c=vec2f(-.18,.1);let d=vec2f(-.75,-.38);
    let two=min(min(groove(q,a,b),groove(q,b,c)),min(groove(q,c,d),groove(q,d,vec2f(-.14,-.38))));
    let four=min(groove(q,vec2f(.52,.45),vec2f(.52,-.4)),min(groove(q,vec2f(.12,-.1),vec2f(.52,.45)),groove(q,vec2f(.12,-.1),vec2f(.72,-.1))));
    return 1.-smoothstep(.043,.092,min(two,four));
}
fn shade(v:V,dx:vec2f,dy:vec2f,px:vec3f,py:vec3f)->vec3f{
    let sun=lighting.solar.xyz;
    let mat=i32(round(v.color.w));
    let eye=normalize(-v.ray);
    var n=normalize(v.normal);
    if dot(n,eye)<0. {n=-n;}
    let uv=v.uv;
    let area=dx.x*dy.y-dy.x*dx.y;
    let tangent=(px*dy.y-py*dx.y)*sign(area);
    let T=normalize(tangent+vec3f(1.e-10));
    let B=normalize(cross(n,T)+vec3f(1.e-10))*sign(dot(cross(n,T),py*dx.x-px*dy.x)*area);
    let scale=select(vec2f(.86,.61),vec2f(1.85),mat==5);
    let st=uv*scale+vec2f(.361,.127);
    let nm=textureSampleGrad(scratches,linear_sampler,st,dx*scale,dy*scale).rg*2.-1.;
    let mask=textureSampleGrad(wear,linear_sampler,st,dx*scale,dy*scale).r;
    var base=v.color.rgb*v.color.rgb;
    var metallic=.88;
    var rough=.18+.4*mask;
    var bump=nm*.48;
    var ao=1.;
    var emission=vec3f(0);
    let sunlight=sunlight_factor()*occlusion(v.ray,n);
    if mat==3 {
        // Wrinkled aluminized thermal blanket, with stitched strips.
        let q=uv*vec2f(70.,13.);
        let a=noise(q);let b=noise(q*3.1);
        let u=abs(fract(q.x*.16)-.5);
        let seam=smoothstep(.47,.49,u);
        let far=smoothstep(.005,.028,max(length(dx),length(dy)));
        bump+=vec2f(a-.5,b-.5)*(.46-.29*far)+vec2f(tanh(10.*(a-.48)),tanh(10.*(b-.48)))*.056;
        rough=.235+.16*b+.24*far;
        base=vec3f(.99,.33,.02)*(.78+.18*a-.34*seam);
    } else if mat==4 {
        // Photovoltaic glass with chamfered wafers and fine silver collectors.
        ao=.75+.25*sunlight;
        let grid=uv*vec2f(8,12);
        let f=abs(fract(grid)-.5);
        let width=clamp(max(length(dx),length(dy))*7.,.004,.32);
        let cut=max(max(f.x,f.y),f.x+f.y-.39);
        let gap=smoothstep(.49-width*.7,.49+width*.7,cut)*(.022/width);
        let bus=1.-smoothstep(.007,.009+width*.55,abs(f.x-.24));
        let wires=pow(.5+.5*cos(grid.y*2.*pi*16.),7.)*(1.-smoothstep(.01,.08,width));
        let tint=hash(floor(grid));
        let wafer=vec3f(.013,.055,.20)*(.76+.4*tint);
        base=mix(wafer,vec3f(.36,.39,.45),min(1.,gap*1.42+bus*.78*(.014/width)+wires*.105));
        let ribbon=(1.-smoothstep(.007,.012+width*.045,abs(uv.x-.5)))*.21;
        base=mix(base,vec3f(.43,.48,.56),ribbon);
        metallic=.18;
        rough=.24+.055*tint;
        bump=nm*.07;
    } else if mat==5 {
        let grain=noise(uv*vec2f(1750.,65.));
        let mark=stamp((uv-vec2f(0,.299))/.028);
        base=vec3f(.73,.77,.8)*(.78+.29*mask+.1*grain);
        rough=clamp(.115+.38*mask+.06*grain,.16,.58);
        bump=nm*.73+vec2f((grain-.5)*.034,0.);
        ao=1.-.82*mark;
        rough+=mark*.23;
        metallic=.97;
    } else if mat==6 || mat==9 {
        metallic=0.;
        rough=.73;
        let weave=sin(uv*vec2f(320.,1380.));
        base=select(vec3f(.014,.019,.027),vec3f(.75,.74,.66),mat==9)*(.93+.07*weave.x*weave.y);
        bump=weave*.083;
    } else if mat==7 {
        metallic=.14;
        rough=.42+.18*mask;
        base*=.62+.38*mask;
    } else if mat==8 {
        let q=uv/.235;
        let r=length(q);
        let glintOffset=q-.42*vec2f(dot(sun+eye,T),dot(sun+eye,B));
        let glint=exp(-dot(glintOffset,glintOffset)*38.);
        let ring=exp(-abs(r-.79)*56.)+.3*exp(-abs(r-.53)*64.);
        emission=vec3f(.025,.25,.49)*(glint*2.*sunlight+ring*.33)+vec3f(.03,.46,.39)*exp(-r*7.);
        metallic=.58;
        rough=.09;
        base=vec3f(.009,.058,.097);
        bump=q*.44;
        ao=1.-.78*smoothstep(.78,.97,r);
    }
    n=normalize(n+T*bump.x+B*bump.y);
    let l=sun;
    let h=normalize(eye+l);
    let nv=max(.001,dot(n,eye));
    let nl=max(0.,dot(n,l));
    let nh=max(0.,dot(n,h));
    let f0=mix(vec3f(.043),base,metallic);
    let F=fresnel(f0,dot(eye,h));
    // Cook-Torrance microfacet BRDF with GGX distribution and Smith masking.
    let a2=rough*rough*rough*rough;
    let denom=nh*nh*(a2-1.)+1.;
    let D=a2/(pi*denom*denom);
    let k=(rough+1.)*(rough+1.)*.125;
    let vis=.25/((nv*(1.-k)+k)*(nl*(1.-k)+k));
    let diffuse=(1.-F)*(1.-metallic)*base;
    let direct=sunlight*sun_color()*5.8*nl*(diffuse/pi+D*vis*F);
    let ambient=vec3f(.05,.075,.123)+vec3f(.126,.218,.44)*smoothstep(-.12,.42,lighting.solar.w)*max(0.,dot(n,axis));
    let R=reflect(-eye,n);
    var env=environment(R,rough);
    if rough<.64 && (metallic>.25 || mat==4) {
        env=local_reflection(v.ray+n*.012,R,rough,env);
    }
    // Include broad, low-energy solar scatter from surface microstructure.
    let scatter=pow(max(0.,dot(R,sun)),6.)*sunlight;
    let reflection=(env+vec3f(.24,.195,.13)*scatter)*fresnel(f0,nv)*(1.-rough*.46);
    // Cool near-field fill from the EVA suit keeps work readable in eclipse.
    let falloff=(1.-smoothstep(.0,.17,lighting.solar.w))/(1.+.037*dot(v.ray,v.ray));
    let suit=vec3f(.104,.158,.232)*falloff*nv*
             (diffuse+f0*(.33+.84*pow(nv,18.)));
    let lampLight=lighting.beam.w*smoothstep(.83,.98,dot(-eye,lighting.beam.xyz))*nv*diffuse*3.2/(1.+.21*dot(v.ray,v.ray));
    return min(vec3f(24.),(lampLight+direct+diffuse*ambient+reflection+suit)*ao+emission);
}
@fragment fn fs_main(v:V)->@location(0) vec4f{
    let dx=dpdx(v.uv);let dy=dpdy(v.uv);
    let px=dpdx(v.ray);let py=dpdy(v.ray);
    if v.color.w<0. {
        let c=sky(normalize(v.color.rgb));
        return vec4f(c*c,0.);
    }
    if v.color.w>1.5 {return vec4f(shade(v,dx,dy,px,py),1.);}
    if v.pos.z>0. {return vec4f(v.color.rgb*v.color.rgb*3.2,1.);}
    // Preserve display-referred HUD colors and exclude them from bloom.
    return vec4f(v.color.rgb,-1.);
}
@group(0) @binding(5) var far_depth:texture_depth_2d;
@group(0) @binding(6) var near_depth:texture_depth_2d;
@group(0) @binding(7) var compare_depth:sampler_comparison;


// Both maps share the sun's basis and range. The tighter map covers
// the tool and glove, including shadows cast by distant solar arrays.

fn sun_space(r:vec3f,size:f32)->vec3f{
    let sun=lighting.solar.xyz;
    let light_x=normalize(cross(lighting.pole.xyz,sun));
    let light_y=cross(sun,light_x);
    return vec3f(dot(r,light_x)/size,dot(r,light_y)/size,.5-dot(r,sun)/128.);
}
fn shadow_ray(p:vec4f,ray:vec4f,pose:u32)->vec3f {
    if pose==0u {return ray.xyz;}
    return (lighting.poses[pose-1u]*p).xyz;
}
@vertex fn shadow_far(@location(0) p:vec4f,@location(3) ray:vec4f,
                      @builtin(instance_index) pose:u32)->@builtin(position) vec4f{
    return vec4f(sun_space(shadow_ray(p,ray,pose),24.),1.);
}
@vertex fn shadow_near(@location(0) p:vec4f,@location(3) ray:vec4f,
                       @builtin(instance_index) pose:u32)->@builtin(position) vec4f{
    return vec4f(sun_space(shadow_ray(p,ray,pose),1.4),1.);
}
fn visibility(tex:texture_depth_2d,coord:vec3f)->f32{
    let uv=coord.xy*vec2f(.5,-.5)+.5;
    let stepUV=.68/vec2f(textureDimensions(tex));
    var total=0.;
    for(var y=-1;y<=1;y++){
        for(var x=-1;x<=1;x++){
            total+=textureSampleCompareLevel(tex,compare_depth,uv+vec2f(f32(x),f32(y))*stepUV,coord.z);
        }
    }
    return total/9.;
}
fn occlusion(ray:vec3f,n:vec3f)->f32{
    let sun=lighting.solar.xyz;
    let offset=n*(1.-.7*abs(dot(n,sun)))+sun*.28;
    let near=sun_space(ray+.0035*offset,1.4);
    let extent=max(abs(near.x),abs(near.y));
    if extent<.9 {return visibility(near_depth,near);}
    let far=sun_space(ray+.019*offset,24.);
    let edge=max(abs(far.x),abs(far.y));
    let large=mix(visibility(far_depth,far),1.,smoothstep(.94,1.,edge));
    if extent>=1. {return large;}
    return mix(visibility(near_depth,near),large,smoothstep(.9,1.,extent));
}

// Analytic intersections keep nearby satellites visible in curved
// reflections even as they leave the camera frustum.
fn local_reflection(origin:vec3f,d:vec3f,rough:f32,background:vec3f)->vec3f {
    var result=background;
    var limit=25.;
    for(var i=0u;i<6u;i++){
        let obj=lighting.objects[i];
        let to=obj.center.xyz-origin;
        let along=dot(to,d);
        if obj.center.w==0. || along< -4.9 || along>30. {continue;}
        let delta=to-along*d;
        let dist=length(delta);
        let cone=rough*rough*.39*max(.1,along);
        if dist>5.+cone {continue;}
        let normal=obj.normal.xyz;
        let axisX=obj.wing.xyz;
        let axisY=cross(normal,axisX);
        let denom=dot(d,normal);
        if abs(denom)>.001 {
            let hit=dot(to,normal)/denom;
            let p=d*hit-to;
            let x=dot(p,axisX);
            let y=dot(p,axisY);
            let width=clamp(.015+cone,.015,2.);
            let edge=max(abs(abs(x)-3.08)-1.84,abs(y)-.78);
            if hit>.06 && hit<limit && edge<width && (x<0. || obj.center.w>0.) {
                let frame=smoothstep(.38,.5,abs(fract((abs(x)-1.23)/1.23)-.5));
                let blue=vec3f(.012,.036,.097)+vec3f(.19,.22,.26)*frame*.5;
                let weight=(1.-smoothstep(-width,width,edge))/(1.+cone);
                result=mix(result,blue,weight);
                limit=hit;
            }
        }
        let radius=.91;
        let width=.012+cone;
        if along<1. || dist>=radius+width {continue;}
        let hit=along-sqrt(max(0.,radius*radius-dist*dist));
        if hit<.08 || hit>limit {continue;}
        let hitNormal=normalize(d*hit-to+normal*.0001);
        let facing=abs(dot(hitNormal,normal));
        let color=mix(vec3f(.95,.39,.066),vec3f(.34,.44,.55),smoothstep(.51,.81,facing));
        let illumination=.11+1.23*sunlight_factor()*max(0.,dot(hitNormal,lighting.solar.xyz));
        let weight=(1.-smoothstep(radius-width,radius+width,dist))/(1.+cone*cone);
        result=mix(result,color*illumination,weight);
        limit=hit;
    }
    return result;
}
