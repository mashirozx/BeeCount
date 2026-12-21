#include <flutter/runtime_effect.glsl>

uniform vec2 resolution;
uniform float t;
uniform float glow;
uniform sampler2D paint;
uniform sampler2D wind;
uniform sampler2D lights;
uniform sampler2D brush;
out vec4 fragColor;

// Flow and light maps use normalized coordinates in the original painting.
const vec2 size=vec2(960.,760.);
vec2 flow(vec2 p){return (texture(wind,p).rg*255.-128.)*(1./127.)/size;}
// Midpoint integration follows the curls; crossfade two staggered streams to
// return the pigments to the original canvas without a reversal or hard cut.
vec3 advect(vec2 p,vec2 vel,float frame){
  float ds=frame*44.;
  vec2 v=flow(p-vel*(.5*ds));
  return texture(paint,p-ds*v).rgb;
}
void main(){
  vec2 p=FlutterFragCoord().xy / resolution;
  vec3 vel=texture(wind,p).rgb;
  vec3 c;
  if(vel.b>.001){
    vec2 v=(vel.rg*255.-128.)/127.;
    float a=fract(t*.3+.37+.176*sin(11.*p.x+5.*p.y)+.164*cos(23.*p.y-3.*p.x));
    float b=fract(a+.5);
    float f=smoothstep(0.,.5,abs(a-.5));
    c=mix(advect(p,v/size,a-.5),advect(p,v/size,b-.5),f);
    // A cool highlight moves along the thickest bands of light paint.
    float ridge=smoothstep(.28,.83,c.g);
    float flicker=.52+.48*sin(p.x*29.-p.y*15.-t*1.3+.8*sin(p.y*23.+t*.33));
    vec2 sweep=(texture(brush,p).rg*255.-128.)/126.;
    float phase=t*1.33;
    float shine=pow(max(0.,dot(sweep,vec2(cos(phase),sin(phase)))),3.);
    c+=vec3(.063,.105,.17)*ridge*length(v)*flicker;
    c+=vec3(.18,.20,.19)*shine*ridge*glow;
  }else{ c=texture(paint,p).rgb; }
  vec3 l=texture(lights,p).rgb;
  float id=l.b*6.2831853;
  float pulse=.52+.36*sin(1.59*t+id*4.)+.12*sin(2.8*t+id*7.);
  float sun=smoothstep(.775,.855,p.x)*(1.-smoothstep(.24,.32,p.y));
  float house=smoothstep(.74,.79,p.y);
  float wash=l.g*(.025+.177*pulse);
  float flame=l.r*(.085+.38*pulse);
  float gold=smoothstep(.0,.18,c.r-c.b);
  c*=vec3(.94,.985,1.08);
  // Preserve the ochre crescent even at maximum intensity.
  vec3 radiance=vec3(1.,.72,.19)*(wash+flame*.75)+vec3(.16,.116,.057)*gold*l.g+vec3(1.,.895,.55)*flame*flame;
  c+=glow*radiance*mix(vec3(1.),vec3(.5,.29,.42),sun);
  c+=vec3(.92,.42,.07)*house*l.g*(.18+.36*pulse)*glow;
  fragColor=vec4(c,1.);
}
