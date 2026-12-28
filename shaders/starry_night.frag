#include <flutter/runtime_effect.glsl>

precision highp float;
uniform vec2 resolution;
uniform vec4 sourceRect; // logical pixel window (not UV)
uniform vec3 times; // brush, stars/moon, master/village (seconds)
uniform vec3 brightness; // stars, moon (incl. halo), village lamps
uniform float motion;
uniform vec2 treeSway; // main and delayed tip offsets in 960 x 1076 units
uniform sampler2D paint;
uniform sampler2D wind;
uniform sampler2D lights;
uniform sampler2D brush;
uniform sampler2D moonMask;
uniform sampler2D treePaint;
out vec4 fragColor;

const float tau = 6.28318530718;
const vec2 size = vec2(960.,1076.);

// Port of the approved V8. Maps share the complete V8 atlas; there is no
// seam, separate sky surface or crop compensation.
vec2 velocity(vec2 p) {
  return (texture(wind,p).rg*255.-128.)/127.;
}
vec3 pigment(vec2 p) {
  return texture(paint,p).rgb;
}
vec3 advect(vec2 p, vec2 v, float age) {
  float ds=age*44.*motion;
  vec2 mid=velocity(p-v*(ds*.5)/size);
  return pigment(p-ds*mid/size);
}
float pulseAt(float seconds, float id) {
  float phase=tau*seconds/20.;
  return .52+.36*sin(5.*phase+id*4.)+.12*sin(9.*phase+id*7.);
}
// Inverse bend from V8 render.js (960 x 1076 units).
const float cypressRoot=960.,cypressAxis=190.,cypressEase=68.,cypressTilt=.72;
const float cypressReach=cypressRoot-352.,cypressBranchFlex=.46;
const float cypressRatio=cypressReach/(cypressReach+cypressEase);
const float cypressLever=cypressReach*cypressRatio*cypressRatio;
float cypressGroundWeight(vec2 p) {
  if(p.y<=752.) return 1.;
  float trunk=smoothstep(96.,150.,p.x)*(1.-smoothstep(270.,350.,p.x));
  return 1.-smoothstep(752.,885.,p.y)*(1.-trunk);
}
vec2 cypressSource(vec2 p) {
  float bend=treeSway.x/cypressLever;
  float row=p.y;
  for(int i=0;i<3;i++){
    float depth=max(0.,cypressRoot-row),span=depth+cypressEase,q=depth/span;
    float shift=bend*depth*q*q,slope=-bend*q*q*(3.-2.*q),tilt=cypressTilt*slope;
    float curvature=bend*6.*q*(1.-q)*(1.-q)/span,across=p.x-cypressAxis-shift;
    row-=(row-p.y-tilt*across)/(1.+tilt*slope-cypressTilt*curvature*across);
  }
  float depth=max(0.,cypressRoot-row),q=depth/(depth+cypressEase);
  float lever=depth*q*q,tilt=-cypressTilt*bend*q*q*(3.-2.*q);
  float sourceX=cypressAxis+(p.x-cypressAxis-bend*lever)*sqrt(1.+tilt*tilt);
  if(row>531.&&row<657.&&sourceX<183.){
    float side=(1.-smoothstep(137.,183.,sourceX))*smoothstep(531.,558.,row)*(1.-smoothstep(578.,657.,row));
    sourceX-=cypressBranchFlex*(treeSway.y-treeSway.x)/cypressLever*lever*side;
  }
  return vec2(sourceX,row);
}
void main() {
  // Scale in atlas pixels so coincident full/compact draws sample the same
  // texel, even on engines using nearest sampling at exact texel boundaries.
  vec2 position=sourceRect.xy+FlutterFragCoord().xy*(sourceRect.zw/resolution);
  vec2 p=position/size;
  // Retain the original spatial wavelength, not the original source crop.
  vec2 q=p*vec2(1.,1076./760.)-vec2(0.,316./760.);
  vec3 field=texture(wind,p).rgb;
  float cycle=times.x/20.;
  float theta=tau*cycle;
  vec3 c;
  if (field.b>.001) {
    vec2 v=(field.rg*255.-128.)/127.;
    float a=fract(cycle*6.+.37+.176*sin(11.*q.x+5.*q.y)+.164*cos(23.*q.y-3.*q.x));
    float b=fract(a+.5);
    float f=smoothstep(0.,.5,abs(a-.5));
    c=motion>0.?mix(advect(p,v,a-.5),advect(p,v,b-.5),f):pigment(p);
    float ridge=smoothstep(.28,.83,c.g);
    float flicker=.52+.48*sin(q.x*29.-q.y*15.-theta*4.+.8*sin(q.y*23.+theta));
    vec2 sweep=(texture(brush,p).rg*255.-128.)/126.;
    float shine=max(0.,dot(sweep,vec2(cos(theta*4.),sin(theta*4.))));
    c+=vec3(.063,.105,.17)*ridge*length(v)*flicker;
    c+=vec3(.18,.20,.19)*shine*shine*shine*ridge;
  } else {
    c=pigment(p);
  }
  // Integer harmonics keep every effect continuous across the 20 s loop.
  vec2 crescent=texture(moonMask,p).rg;
  float gold=smoothstep(0.,.18,c.r-c.b);
  c*=vec3(.94,.985,1.08);
  // Adjust painted halo and crescent, in addition to the shader's radiance.
  // At 100% the base stroke colors are unaffected by this control.
  float lift=(brightness.y-1.)*crescent.g;
  c+=c*(.28*min(0.,lift)+.45*max(0.,lift)*max(vec3(0.),1.-c));
  vec3 l=texture(lights,p).rgb;
  if(l.r>0.||l.g>0.) {
    float id=l.b*tau;
    float moonTint=1.-smoothstep(.70,1.25,length((p*size-vec2(861.,445.))/vec2(110.,115.)));
    float house=smoothstep(.74,.79,q.y);
    float skyBrightness=mix(brightness.x,brightness.y,crescent.r);
    float localBrightness=mix(skyBrightness,brightness.z,house);
    float pulse=house>=1.?pulseAt(times.z,id):pulseAt(times.y,id);
    if(house>0.&&house<1.) pulse=mix(pulse,pulseAt(times.z,id),house);
    float wash=l.g*(.025+.177*pulse);
    float flame=l.r*(.085+.38*pulse);
    vec3 radiance=vec3(1.,.72,.19)*(wash+flame*.75)+vec3(.16,.116,.057)*gold*l.g+vec3(1.,.895,.55)*flame*flame;
    c+=localBrightness*radiance*mix(vec3(1.),vec3(.5,.29,.42),moonTint);
    c+=vec3(.92,.42,.07)*house*l.g*(.18+.36*pulse)*brightness.z;
  }

  // Broad guard beyond the entire alpha footprint at 150% wind. The actual
  // tree texture trims transparent storage only, not the displayed artwork.
  if(position.x<580.&&position.y>300.) {
    vec2 source=position;
    if(position.y<cypressRoot&&(treeSway.x!=0.||treeSway.y!=0.)) {
      float weight=cypressGroundWeight(position);
      if(weight>0.) source=mix(position,cypressSource(position),weight);
    }
    // tree.webp is the (220,700)-(900,2152) pixel window of the 2x V8 plate.
    vec2 treeUV=(source-vec2(110.,350.))/vec2(340.,726.);
    if(all(greaterThanEqual(treeUV,vec2(0.)))&&all(lessThanEqual(treeUV,vec2(1.)))) {
      vec4 leaf=texture(treePaint,treeUV);
      // Flutter image samplers deliver premultiplied RGBA. Never multiply twice.
      c=leaf.rgb*vec3(.94,.985,1.08)+c*(1.-leaf.a);
    }
  }
  fragColor=vec4(c,1.);
}
