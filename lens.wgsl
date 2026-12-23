@group(0) @binding(0) var bilinear:sampler;
@group(0) @binding(1) var source:texture_2d<f32>;
@group(0) @binding(2) var half_res:texture_2d<f32>;
@group(0) @binding(3) var quarter:texture_2d<f32>;
@group(0) @binding(4) var eighth:texture_2d<f32>;
@group(0) @binding(5) var sixteenth:texture_2d<f32>;
@group(0) @binding(6) var<uniform> sun:vec4f;

struct Screen {
    @builtin(position) pos:vec4f,
    @location(0) uv:vec2f,
    @location(1) visible:f32,
}
fn triangle(i:u32)->Screen {
    let uv=vec2f(f32((i<<1u)&2u),f32(i&2u));
    return Screen(vec4f(uv*vec2f(2,-2)+vec2f(-1,1),0,1),uv,0.);
}
@vertex fn fullscreen(@builtin(vertex_index) i:u32)->Screen {return triangle(i);}
@vertex fn lens_vertex(@builtin(vertex_index) i:u32)->Screen {
    var v=triangle(i);
    // Test several rays over the solar disk against the resolved scene.
    // The test runs once per triangle vertex, not once per pixel.
    let margin=min(sun.xy,1.-sun.xy);
    if sun.z>0. && min(margin.x,margin.y)>0. {
        let dim=vec2f(textureDimensions(source));
        let offset=.0055*dim.y/dim/sun.z;
        var sum=0.;
        for(var y=-2;y<=2;y++){
            for(var x=-2;x<=2;x++){
                let q=vec2f(f32(x),f32(y))*.5;
                let sample=textureSampleLevel(source,bilinear,sun.xy+offset*q,0.);
                sum+=smoothstep(2.,16.,sample.r)*(1.-smoothstep(.01,.9,abs(sample.a)));
            }
        }
        v.visible=sum*.04*smoothstep(0.,.04,min(margin.x,margin.y));
    }
    return v;
}
fn fetch(uv:vec2f)->vec3f {return textureSampleLevel(source,bilinear,uv,0.).rgb;}
@fragment fn bright(v:Screen)->@location(0) vec4f {
    let color=textureSampleLevel(source,bilinear,v.uv,0.);
    let rgb=select(color.rgb,vec3f(0.),color.a<-.01);
    let peak=max(rgb.r,max(rgb.g,rgb.b));
    let knee=smoothstep(.42,1.28,peak);
    return vec4f(rgb*knee*max(0.,1.-.49/max(peak,.001)),1.);
}
fn tent(tex:texture_2d<f32>,uv:vec2f,radius:f32)->vec3f {
    let d=radius/vec2f(textureDimensions(tex));
    return .25*(textureSampleLevel(tex,bilinear,uv+d,0.).rgb+
                 textureSampleLevel(tex,bilinear,uv-d,0.).rgb+
                 textureSampleLevel(tex,bilinear,uv+vec2f(d.x,-d.y),0.).rgb+
                 textureSampleLevel(tex,bilinear,uv-vec2f(d.x,-d.y),0.).rgb);
}
@fragment fn downsample(v:Screen)->@location(0) vec4f {
    // A normalized 13-tap kernel suppresses hot pixels as bright objects move.
    let d=2./vec2f(textureDimensions(source));
    let axis=fetch(v.uv+vec2f(d.x,0))+fetch(v.uv-vec2f(d.x,0))+
             fetch(v.uv+vec2f(0,d.y))+fetch(v.uv-vec2f(0,d.y));
    return vec4f(.125*fetch(v.uv)+.0625*axis+.125*tent(source,v.uv,2.)+.5*tent(source,v.uv,1.),1.);
}
// Bilinear taps between texels approximate a 5x5 Gaussian.
fn blur(tex:texture_2d<f32>,uv:vec2f)->vec3f {
    let d=1.3/vec2f(textureDimensions(tex));
    let axis=textureSampleLevel(tex,bilinear,uv+vec2f(d.x,0),0.).rgb+
             textureSampleLevel(tex,bilinear,uv-vec2f(d.x,0),0.).rgb+
             textureSampleLevel(tex,bilinear,uv+vec2f(0,d.y),0.).rgb+
             textureSampleLevel(tex,bilinear,uv-vec2f(0,d.y),0.).rgb;
    return .16*textureSampleLevel(tex,bilinear,uv,0.).rgb+.12*axis+.36*tent(tex,uv,1.3);
}
fn ghost(p:vec2f,r:f32)->f32{
    let q=length(p)/r;
    return (1.-smoothstep(.75,1.12,q))*(.36+.64*q*q);
}
fn flare(p:vec2f,s:vec2f)->vec3f {
    let q=p-s;
    let dist=length(q);
    let streak=exp(-abs(q.y)*305.-abs(q.x)*6.8);
    let haze=exp(-dist*9.);
    let halo=exp(-abs(dist-.118)*145.);
    let warm=vec3f(1.,.68,.37)*(.155*haze+.023*halo);
    let blue=vec3f(.42,.64,1.)*streak*.135;
    let ghosts=vec3f(.038,.085,.097)*ghost(p+s*.64,.049)+
               vec3f(.081,.042,.024)*ghost(p+s*.98,.084)+
               vec3f(.029,.057,.086)*ghost(p-s*.48,.019);
    return warm+blue+ghosts*smoothstep(.04,.34,length(s));
}
fn film(x:vec3f)->vec3f{
    let y=x*(2.51*x+.03)/(x*(2.43*x+.59)+.14);
    return pow(max(vec3f(0),y),vec3f(.45455));
}
@fragment fn composite(v:Screen)->@location(0) vec4f{
    let pixel=textureSampleLevel(source,bilinear,v.uv,0.);
    if pixel.a<-.49 {return vec4f(pixel.rgb,1.);}
    let bloom=blur(half_res,v.uv)*.20+blur(quarter,v.uv)*.24+
              blur(eighth,v.uv)*.27+blur(sixteenth,v.uv)*.29;
    let size=vec2f(textureDimensions(source));
    let ratio=size/size.y;
    let p=(v.uv-.5)*ratio;
    let s=(sun.xy-.5)*ratio;
    let vignette=1.-.16*smoothstep(.19,1.04,length(p));
    let linear=max(pixel.rgb,vec3f(0.));
    let base=mix(sqrt(linear),film(linear),clamp(pixel.a,0.,1.));
    let sunrise=sun.w*v.visible;
    let glare=vec3f(1.,.69,.34)*sunrise*(.42*exp(-length(p-s)*5.)+
               .19*exp(-abs(p.y-s.y)*92.-abs(p.x-s.x)*2.8));
    let optics=glare+flare(p,s)*v.visible+.17*bloom/sqrt(bloom+.012);
    let noise=fract(52.982*fract(dot(v.pos.xy,vec2f(.06711,.005837))));
    let rim=length((v.uv-.5)*vec2f(1.43,1.67));
    let glass=smoothstep(.69,1.05,rim);
    let glint=exp(-abs(rim-.918)*155.)*.068+exp(-abs(rim-.934)*210.)*.032;
    let echo=textureSampleLevel(source,bilinear,vec2f(1.-v.uv.x,v.uv.y)*.88+.06,0.).rgb;
    let visor=vec3f(.46,.79,1.)*glint+glass*min(vec3f(.038),abs(echo)*.036);
    return vec4f(visor+(base+optics)*vignette*(1.-glass*.33)+(noise-.5)*.006,1.);
}
