#include <metal_stdlib>
using namespace metal;
struct U { float2 size; float time; float lamp; float2 lampPos; float slot; float x0; float n; float yTop; float s; float stars; };
struct Inst { float4 rect,a,b,p,k; };
struct Vtx { packed_float3 pos; float _a; packed_float3 n; float _b; float2 uv; float2 _c; };
float h21(float2 p){ p=fract(p*float2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vn(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3-2*f); return mix(mix(h21(i),h21(i+float2(1,0)),f.x),mix(h21(i+float2(0,1)),h21(i+float2(1,1)),f.x),f.y); }
float fbm(float2 p){ return .5*vn(p)+.25*vn(p*2.03)+.125*vn(p*4.1)+.0625*vn(p*8.3); }
float rbox(float2 p,float2 b,float r){ float2 q=abs(p)-b+r; return length(max(q,0))+min(max(q.x,q.y),0.0)-r; }
float3 lin(float3 c){ return pow(c,2.2); }
float cov(float d){ return clamp(.5-d/max(fwidth(d),1e-4),0.0,1.0); }
float3 light(constant U&u,float3 pos,float3 n){ float3 L=float3(u.lampPos,190)-pos; float d=length(L); L/=d; float fall=1/(1+pow(d/(u.size.x*.42),2.0)); float dif=max(0.0,dot(n,L)*.62+.38); dif*=dif;
  float3 warm=lin(float3(1,.80,.52))*2.9*dif*fall*u.lamp; float3 M=normalize(float3(.55,-.5,.65)); float md=max(0.0,dot(n,M)*.7+.3); float3 moon=lin(float3(.60,.72,1))*.30*md*md*(1.25-u.lamp); float3 amb=mix(lin(float3(.27,.30,.50))*.55,lin(float3(.72,.60,.62))*.42,u.lamp); return warm+moon+amb; }
struct VO { float4 pos [[position]]; float2 p; };
vertex VO wallV(uint i [[vertex_id]], constant U&u [[buffer(0)]]){ float2 c=float2(i&1,i>>1); VO o; o.p=c*u.size; o.pos=float4(c.x*2-1,1-c.y*2,0,1); return o; }
float4 ndc(constant U&u,float2 p){ return float4(p.x/u.size.x*2-1,1-p.y/u.size.y*2,0,1); }
fragment float4 wallF(VO in [[stage_in]], constant U&u [[buffer(0)]]){ float2 p=in.p; float3 c=lin(float3(.36,.47,.53)); float g=fbm(p*.02); c*=.92+.16*g;
  float2 q=p/46; q.x+=fmod(floor(q.y),2.0)*.5; float2 id=floor(q); q=fract(q)-.5; float m=smoothstep(.10,.07,length(q*float2(1,1.15))); m*=1-smoothstep(.10,.07,length((q-float2(.045,-.02)))) ; c=mix(c,lin(float3(.56,.64,.64)),m*.55);
  float floorY=u.yTop+2.30*u.s; if(p.y>floorY){ float bx=floor(p.x/120); c=lin(float3(.40,.25,.17))*(.85+.3*h21(float2(bx,1)))*(.9+.2*fbm(float2(p.x*.05,p.y*.6))); }
  float3 col=c*light(u,float3(p,0),normalize(float3((fbm(p*.4)-.5)*.10,(fbm(p*.4+9)-.5)*.10,1)));
  return float4(col,1); }

struct SO { float4 pos [[position]]; float2 q; float2 w; float2 hs; float4 a [[flat]]; float4 b [[flat]]; float4 p [[flat]]; float4 k [[flat]]; };
vertex SO sprV(uint v [[vertex_id]], uint i [[instance_id]], constant U&u [[buffer(0)]], const device Inst*ins [[buffer(1)]]){ Inst I=ins[i]; float2 c=float2(v&1,v>>1)*2-1; float2 l=c*I.rect.zw*.5; float r=I.k.z,cs=cos(r),sn=sin(r); float2 w=I.rect.xy+float2(l.x*cs-l.y*sn,l.x*sn+l.y*cs); SO o; o.pos=ndc(u,w); o.q=l; o.w=w; o.hs=I.rect.zw*.5; o.a=I.a;o.b=I.b;o.p=I.p;o.k=I.k; return o; }
float4 over(float4 b,float4 a){ return a+b*(1-a.a); }
float4 pm(float3 c,float a){ return float4(c*a,a); }
float2 sdBez(float2 pos,float2 A,float2 B,float2 C,float r0,float r1){ float best=1e9,bt=0; for(int i=0;i<=28;i++){ float t=i/28.0; float2 q=mix(mix(A,B,t),mix(B,C,t),t); float d=length(pos-q)-mix(r0,r1,t); if(d<best){best=d;bt=t;} } return float2(best,bt); }
float3 domeN(float d,float w,float2 g){ float k=clamp(1+d/w,0.0,1.0); return normalize(float3(g*k*k*1.4,1)); }
fragment float4 sprF(SO in [[stage_in]], constant U&u [[buffer(0)]], texture2d_array<float> ic [[texture(0)]]){
  constexpr sampler sm(filter::linear,mip_filter::linear,address::clamp_to_zero); float s=u.s; float2 e=in.q/s; int kind=int(in.k.x+.5); float4 o=0;
  if(kind==1||kind==6){ // headboard / footboard, turned wood
    float2 b=in.hs/s; float d;
    if(kind==1){ float2 q=e; q.y+= -0.16*cos(clamp(q.x/b.x,-1.0,1.0)*3.14159)*.5+.08; d=rbox(q,b-float2(.12,.10),.16); float post=min(length(float2(abs(e.x)-b.x+.13,e.y+b.y-.13))-.13, rbox(float2(abs(e.x)-b.x+.13,e.y-.1),float2(.085,b.y-.12),.05)); d=min(d,post); float a=cov(d*s); float gr=fbm(float2(e.x*3,e.y*22)); float inner=rbox(q,b-float2(.34,.30),.12); float3 n=normalize(float3((fbm(e*9)-.5)*.2, smoothstep(.05,0.0,abs(inner))*sign(inner)*.8,1)); float3 c=lin(in.a.rgb)*(.75+.5*gr)*light(u,float3(in.w,10),n); return pm(c,a); }
    d=rbox(e,b-float2(.02,.02),.13); float a=cov(d*s); float gr=fbm(float2(e.x*3,e.y*26+7)); float3 n=normalize(float3(0,-smoothstep(-b.y*.3,-b.y,e.y)*1.4+smoothstep(b.y*.2,b.y,e.y)*.8,1)); return pm(lin(in.a.rgb)*(.75+.5*gr)*light(u,float3(in.w,60),n),a); }
  if(kind==2){ float d=rbox(e,in.hs/s,.1); float f=fbm(e*float2(5,2.4)); float f2=fbm(e*float2(5,2.4)+.05); float3 n=normalize(float3((f-f2)*7,(f-f2)*4,1)); return pm(lin(in.a.rgb)*light(u,float3(in.w,12),n)*.86,cov(d*s)); }
  if(kind==3){ // pillow
    float2 b=in.hs/s-.06; float2 q=e; float pin=1-.10*(q.x/b.x)*(q.x/b.x)*1.0; float2 qq=float2(q.x/(1-.07*(1-pow(abs(q.y/b.y),2.0))),q.y/(1-.10*(1-pow(abs(q.x/b.x),2.0)))); (void)pin; float d=rbox(qq,b,.13);
    float sh=smoothstep(.16,-.05,rbox(e-float2(0,.05),b,.16)); o=pm(float3(.02,.01,.03),sh*.45);
    float dent=exp(-dot(e*float2(2.2,2.6),e*float2(2.2,2.6)))*in.p.x; float2 g=q/b; g=g*g*g*1.1+ (-e*3.0)*dent; g+=float2(fbm(e*6+in.k.y*7)-.5,fbm(e*6+20+in.k.y*3)-.5)*.5; float3 n=normalize(float3(g,1)); float st=smoothstep(.40,.47,abs(fract(e.x*9)-.5)); float3 c=mix(lin(in.a.rgb),mix(lin(in.a.rgb),in.b.rgb*.7+.1,.55),st);
    float seam=smoothstep(.012,.004,abs(d+.035)); c*=1-.25*seam; return over(o,pm(c*light(u,float3(in.w,30),n),cov(d*s))); }
  if(kind==4){ // pyjama body
    float2 q=e; float w=.27+.05*smoothstep(-.4,.4,q.y); float d=rbox(q-float2(0,.1),float2(w,.55),.24); float wave=in.p.y; float2 ha=float2(-.40,-.05-.10*wave),hb=float2(.40,-.05+.10*wave);
    float2 A1=sdBez(q,float2(-.18,-.22),float2(-.38,-.12),ha,.10,.085),A2=sdBez(q,float2(.18,-.22),float2(.38,-.12),hb,.10,.085); d=min(d,min(A1.x,A2.x)); float hands=min(length(q-ha-float2(-.03,0))-.085,length(q-hb-float2(.03,0))-.085);
    float2 g=float2(clamp(q.x/w,-1.0,1.0),0); float3 n=normalize(float3(g*1.1,1)); float st=smoothstep(.0,.04,abs(fract(q.y*6.5)-.5)-.25); float3 c=mix(in.a.rgb*.9+.03,lin(float3(.97,.94,.88)),st); float btn=length(float2(q.x,fract(q.y*3.2)-.5)/float2(1,3.2))-.028; c=mix(c,lin(float3(.99,.97,.93)),cov(btn*s)); o=pm(c*light(u,float3(in.w,40),n),cov(d*s)); return over(o,pm((in.a.rgb*.55+.25)*light(u,float3(in.w,60),n),cov(hands*s))); }
  if(kind==5){ float t=in.k.w; float sh=smoothstep(.10,-.08,rbox(e-float2(.02,.05),float2(.47),.22)); o=pm(float3(.02,.01,.03),sh*.5);
    float4 tx=ic.sample(sm,e*.84+.5,uint(in.k.y+.5)); float2 g=e*2; float3 n=normalize(float3(g*g*g*.55,1)); float3 L=light(u,float3(in.w,70),n); o=over(o,float4(tx.rgb*(L*.80+.05),tx.a));
    float3 tint=in.a.rgb; for(int k=-1;k<=1;k+=2){ float2 c=float2(.185*k,-.02); float2 q=e-c; float r=.135; float d=length(q*float2(1,.92))-r; float open=in.p.x; 
      o=over(o,pm(float3(0),smoothstep(.045,-.02,length(q*float2(1,.92)-float2(0,.012))-r)*.35));
      float3 w=float3(.96,.95,.92)*(L*.7+.12); float2 pu=float2(in.p.z,in.p.w)*.045; float pd=length(q-pu)-.078; w=mix(w,float3(.035,.025,.05),cov(pd*s)); w=mix(w,float3(1)*(L*.5+.5),cov((length(q-pu-float2(-.028,-.030))-.022)*s)); 
      float lidY=mix(r*1.05,-r*1.1,open); float curve=lidY+ (open<.5 ? .05 : -.04)*(1-pow(q.x/r,2.0)); float lid=cov((q.y-curve)*s); float3 lc=(tint*.62+.10)*L*(1-.3*smoothstep(.0,-.12,q.y)); float line=cov((abs(q.y-curve)-.011)*s); float3 cc=mix(w,lc,lid); cc=mix(cc,float3(.03,.02,.04),line*(1-smoothstep(.9,1.0,open))); o=over(o,pm(cc,cov(d*s))); }
    float yw=in.p.y; float my=sin(clamp(yw,0.0,1.0)*3.14159); float2 m=e-float2(0,.215); float md=length(m/float2(.06+.05*my,.008+.11*my))-1; if(my>.02) o=over(o,pm(mix(float3(.05,.01,.03),float3(.55,.12,.15),smoothstep(.0,.6,m.y/.1)),cov(md*(.05)*s))); 
    if(t>.02){ float drop=(1-t)*.5; float2 q=e+float2(0,drop); float sw=sin(u.time*1.5+in.k.y)*.015; float2 cn=sdBez(q,float2(-.03,-.47),float2(.12,-1.02),float2(.56+sw,-.60),.33,.05); cn.x=max(cn.x,q.y+.40); float2 pomC=float2(.57+sw,-.55); float a=smoothstep(.02,.35,t); float3 cream=lin(float3(.98,.95,.89)); float st=smoothstep(-.03,.03,sin(cn.y*26)*.25); float3 c=mix(tint*.8+.03,cream,st*.9); float3 n2=normalize(float3((q.x-.12)*1.6,(q.y+.6)*1.6,1)); o=over(o,pm(c*light(u,float3(in.w,90),n2)*(1-.35*smoothstep(-.09,.0,cn.x)),cov(cn.x*s)*a));
      float bd=rbox(q-float2(0,-.425),float2(.40,.075),.075)+(vn(q*60)-.5)*.018; float3 n3=normalize(float3((vn(q*50)-.5)*.8,(q.y+.425)*9,1)); o=over(o,pm(float3(0),smoothstep(.05,-.02,rbox(q-float2(0,-.40),float2(.39,.075),.075))*.3*a*tx.a)); o=over(o,pm(cream*light(u,float3(in.w,95),n3),cov(bd*s)*a));
      float pd=length(q-pomC)-.095+(vn(q*55)-.5)*.03; float3 n4=normalize(float3((q-pomC)*9,1)); o=over(o,pm(cream*light(u,float3(in.w,100),n4),cov(pd*s)*a)); }
    return o; }
  return o; }
struct CO { float4 pos [[position]]; float3 w; float3 n; float2 uv; };
vertex CO cloV(uint i [[vertex_id]], constant U&u [[buffer(0)]], const device Vtx*v [[buffer(1)]]){ CO o; float3 p=v[i].pos; o.w=p; o.n=v[i].n; o.uv=v[i].uv; o.pos=ndc(u,float2(p.x,p.y-p.z*.30)); return o; }
fragment float4 cloF(CO in [[stage_in]], constant U&u [[buffer(0)]], constant float4*pal [[buffer(1)]]){ float s=u.slot; float2 uv=in.uv; float3 n=normalize(in.n); if(n.z<0)n=-n; float3 cream=lin(float3(.95,.91,.84));
  float hem=.26; float3 c; float2 g=0; float th=(fbm(uv*float2(180,40))-.5)*.10+(fbm(uv*float2(40,180))-.5)*.10;
  if(uv.y<hem){ c=cream*1.04; float2 q=uv*float2(2,1); float ed=smoothstep(.012,.0,abs(uv.y-hem+.03)); float dash=step(.35,fract(q.x*14)); c=mix(c,c*.62,ed*dash*.7); g.y=-smoothstep(hem-.05,hem,uv.y)*1.2; }
  else { float2 q=float2(uv.x*2,(uv.y-hem)*2); float2 id=floor(q),f=fract(q); int col=clamp(int(floor(uv.x)),0,int(u.n)-1); int sub=int(id.x+id.y+40)&1; float3 t1=pal[col*2].rgb,t2=pal[col*2+1].rgb; int kind=int(h21(id+3.7)*5); float3 base=sub==0 ? t1*.82+.05 : mix(cream,t2,.35); float3 alt=sub==0 ? mix(base,cream,.55) : mix(base,t1,.55); float2 z=f*8; float pr=0;
    if(kind==0) pr=1-smoothstep(.20,.26,length(fract(z*.75)-.5)); else if(kind==1) pr=.5*step(.5,fract(z.x*.5))+.5*step(.5,fract(z.y*.5)); else if(kind==2) pr=smoothstep(.1,.16,abs(fract((z.x+z.y)*.5)-.5)-.2); else if(kind==3){ float2 y=fract(z*.5)-.5; pr=1-smoothstep(.16,.2,abs(y.x)+abs(y.y)); }
    c=mix(base,alt,pr*.75); float2 dd=min(f,1-f); float2 sgn=sign(f-.5); g=sgn*exp(-dd*9)*1.5; float seam=exp(-min(dd.x,dd.y)*34); c*=1-.55*seam; float2 st=abs(dd-.075); float dx2=smoothstep(.016,.006,st.x)*step(.075,dd.y)*step(.4,fract(f.y*11)); float dy2=smoothstep(.016,.006,st.y)*step(.075,dd.x)*step(.4,fract(f.x*11)); c=mix(c,cream*1.1,max(dx2,dy2)*.75); }
  float3 nn=normalize(float3(n.xy+g*.42+th*.8,n.z)); float3 L=light(u,float3(in.w.xy,in.w.z+20),nn); float ao=mix(.62,1.0,smoothstep(.25,.95,n.z)); float sheen=pow(1-clamp(nn.z,0.0,1.0),3.0)*.25; return float4(c*(1+th)*L*ao+sheen*L*cream*.4,1); }
