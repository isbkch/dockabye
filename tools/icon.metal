#include <metal_stdlib>
using namespace metal;
// The app icon: an app, asleep. Drawn once by tools/icon.swift.
static float h21(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float vn(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f); return mix(mix(h21(i), h21(i + float2(1, 0)), f.x), mix(h21(i + float2(0, 1)), h21(i + float2(1, 1)), f.x), f.y); }
static float fbm(float2 p) { return .5 * vn(p) + .25 * vn(p * 2.03 + 7.1) + .125 * vn(p * 4.1 + 3.7) + .0625 * vn(p * 8.3 + 1.3); }
static float fluff(float2 p) { return .6 * vn(float2(p.x * .8 - p.y * .6, p.x * .6 + p.y * .8) * 9) + .4 * vn(float2(p.x * .35 + p.y * .94, p.x * -.94 + p.y * .35) * 19 + 9); }
static float rbox(float2 p, float2 b, float r) { float2 q = abs(p) - b + r; return length(max(q, 0)) + min(max(q.x, q.y), 0.0) - r; }
static float3 lin(float3 c) { return pow(c, 2.2); }
static float cov(float d) { return clamp(.5 - d / max(fwidth(d), 1e-5), 0.0, 1.0); }
static float3 lit(float3 c, float3 n, float2 p) {
    float3 L = normalize(float3(-.55, -.75, .75)); float d = max(0.0, dot(normalize(n), L) * .66 + .34); d *= d;
    float3 key = lin(float3(1, .90, .72)) * 1.85 * d * (1.06 - .20 * length(p - float2(-.7, -.8)));
    return c * (key + lin(float3(.42, .47, .72)) * .55);
}
static float2 bez(float2 pos, float2 A, float2 B, float2 C, float r0, float r1) {
    float best = 1e9, bt = 0, h = 1.0 / 24;
    for (int i = 0; i <= 24; i++) { float t = i * h; float d = length(pos - mix(mix(A, B, t), mix(B, C, t), t)) - mix(r0, r1, t); if (d < best) { best = d; bt = t; } }
    for (int i = 0; i < 10; i++) { h *= .5; for (int k = -1; k <= 1; k += 2) { float t = clamp(bt + k * h, 0.0, 1.0); float d = length(pos - mix(mix(A, B, t), mix(B, C, t), t)) - mix(r0, r1, t); if (d < best) { best = d; bt = t; } } }
    return float2(best, bt);
}
static float squircle(float2 p) { // continuous corner
    float2 q = max(abs(p) - .46, 0.0) / .54; return (pow(pow(q.x, 2.55) + pow(q.y, 2.55), 1 / 2.55) - 1) * .54;
}
struct V { float4 pos [[position]]; float2 p; };
vertex V iconVertex(uint i [[vertex_id]]) { float2 c = float2(i & 1, i >> 1) * 2 - 1; V o; o.pos = float4(c.x, -c.y, 0, 1); o.p = c * 512.0 / 412.0; return o; }

fragment float4 iconFragment(V in [[stage_in]]) {
    float2 p = in.p; float sq = squircle(p); float3 linen = lin(float3(.985, .95, .87));
    // Face: butter-yellow felt.
    float felt = fbm(p * 26) - .47; float3 yellow = lin(float3(.965, .735, .29));
    float2 g = p * p * p * .5; float3 c = lit(yellow * (1 + felt * .10), float3(g + float2(felt * .10), 1), p);
    // Shadow the cap throws on the forehead.
    float2 rp = float2(p.x * .990 + p.y * .139, p.y * .990 - p.x * .139);
    float bend = .10 * rp.x * rp.x; float brimY = -.425 + bend;
    c *= 1 - .42 * smoothstep(.30, .02, rp.y - brimY - .10);
    // Eyes, shut.
    for (int k = -1; k <= 1; k += 2) {
        float2 q = p - float2(.375 * k + .0, .115); float r = .262; float d = length(q * float2(1, .97)) - r;
        c *= 1 - .34 * smoothstep(.10, -.05, length(q - float2(.015, .035)) - r);
        float3 lid = lit(mix(yellow, linen, .30), float3(q / r * .85, 1), p); c = mix(c, lid, cov(d));
        float curve = .02 + .088 * (1 - pow(q.x / r, 2.0)); float3 ink = lin(float3(.13, .11, .22));
        float lx = clamp(q.x, -r * .74, r * .74); float line = length(q - float2(lx, .02 + .088 * (1 - pow(lx / r, 2.0)))) - .026; c = mix(c, ink, cov(line));
        for (int j = -1; j <= 1; j++) { float2 b0 = float2(j * .118, .02 + .088 * (1 - pow(j * .118 / r, 2.0))); float2 ba = float2(j * .040, .078); float2 pa = q - b0; float ld = length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - .021; c = mix(c, ink, cov(ld) * cov(d + .004)); }
        float bl = smoothstep(.20, .0, length((p - float2(.675 * k, .375)) * float2(1, 1.25))); c = mix(c, lin(float3(.93, .38, .30)) * 1.0, bl * .55);
    }
    // Quilt, pulled up to the chin.
    float hemY = .515 + .030 * sin(p.x * 5.2 + .6) + .02 * sin(p.x * 9 + 2);
    c *= 1 - .42 * smoothstep(-.17, .0, p.y - hemY);
    float qd = hemY - p.y; float y = p.y - hemY; float hem = .165;
    float fold = fbm(p * float2(3.2, 1.6) + 4) - .47; float weave = (fbm(p * float2(150, 40)) - .47) * .16 + (fbm(p * float2(40, 150)) - .47) * .16;
    float3 cloth; float3 n = float3(fold * .9 + .16 * cos(p.x * 5.2 + .6), -.10, 1);
    if (y < hem) {
        cloth = linen * (1 + weave * .5); n.y += -.9 * smoothstep(.05, .0, y) + .8 * smoothstep(hem - .05, hem, y);
        float dash = smoothstep(.30, .38, abs(fract(p.x * 7.0) - .5) * 2); cloth = mix(cloth, lin(float3(.76, .25, .20)), smoothstep(.017, .009, abs(y - hem + .045)) * dash);
    } else {
        float2 z = float2(p.x * 2.0 + .0, (y - hem) * 2.0); float2 id = floor(z), f = fract(z); int w = int(id.x) + 2;
        float3 red = lin(float3(.76, .25, .20)), navy = lin(float3(.17, .24, .42)), sky = lin(float3(.50, .69, .78)), sage = lin(float3(.52, .66, .48));
        float3 base, alt; float pr = 0; float2 t = f * 6;
        if (w == 0) { base = lin(float3(.80, .27, .21)); alt = linen; pr = 1 - smoothstep(.19, .21, length(fract(t * .75) - .5)); }
        else if (w == 1) { base = mix(linen, red, .10); alt = red; pr = .5 * step(.25, abs(fract(t.x * .5) - .5)) + .5 * step(.25, abs(fract(t.y * .5) - .5)); }
        else if (w == 2) { base = sky; alt = linen; pr = smoothstep(.29, .31, abs(fract((t.x + t.y) * .5) - .5)); }
        else { base = navy; alt = linen; pr = 1 - smoothstep(.17, .19, length(fract(t * .75) - .5)); }
        cloth = mix(base, alt, pr * .85) * (1 + weave);
        float2 dd = min(f, 1 - f); n.xy += sign(f - .5) * exp(-dd * 10) * .9; cloth *= 1 - .55 * exp(-dd.x * 30);
        float st = smoothstep(.020, .012, abs(dd.x - .085)) * smoothstep(.30, .38, abs(fract(f.y * 7) - .5) * 2); cloth = mix(cloth, linen, st * .85);
        cloth *= 1 - .45 * smoothstep(.10, .0, y - hem);
    }
    c = mix(c, lit(cloth, n, p), cov(qd));
    // Nightcap: it fills the top, folds over at `pivot` and hangs down on the right. Stripes fan around the fold.
    float2 pivot = float2(.545, -.300); float2 v = p - pivot; float ang = atan2(v.y, v.x); if (ang > 1.9) ang -= 6.28318;      // -pi at the left .. 0 at the right, then down
    float down = smoothstep(-.42, .0, p.y);                         // how far along the tail
    float mid = mix(.79, .800, down), half2 = mix(.25, .105, down);
    float tail = max(abs(p.x - mid) - half2, p.y + .06); tail = max(tail, -(p.y + .62));
    float along = ang < -.02 ? ang * .92 : v.y * 2.6; along = mix(ang * .92, (p.y - pivot.y) * 3.0 + .10, smoothstep(-.42, -.22, p.y) * step(.0, v.x));
    float sf = along * 1.72 + .12; float aa = fwidth(sf); float stripe = smoothstep(-aa, aa, abs(fract(sf) - .5) - .25);
    float rad = length(v); float rib = sin(rad * 88) * .5 + .5;
    float3 knit = mix(lin(float3(.185, .265, .475)), linen, stripe) * (.94 + .06 * rib + weave * .4);
    float3 cn = float3(p.x * .50 + .0, (p.y + .62) * .9 - .10, 1); cn.xy += normalize(v + 1e-4) * smoothstep(.34, .0, rad) * -.75;
    float body = rp.y - brimY + .02; c = mix(c, lit(knit, cn, p), cov(body));
    c = mix(c, lin(float3(.07, .09, .20)), smoothstep(.16, .0, rad) * .35 * cov(body));
    // Fluffy brim.
    float fz = fluff(p * 1.9); float fuzz = (fz - .5) * .060; float2 fg = float2(fluff((p + float2(.012, 0)) * 1.9) - fz, fluff((p + float2(0, .012)) * 1.9) - fz) * -2.6;
    float bd = rbox(float2(rp.x + .10, rp.y - brimY), float2(1.30, .128), .125) + fuzz;
    c = mix(c, lit(linen, float3(fg.x, (rp.y - brimY) * 6.0 + fg.y, 1), p), cov(bd));
    // Tail over the brim, then the bobble.
    c *= 1 - .45 * smoothstep(.10, -.03, max(abs(p.x - mid + .035) - half2, p.y + .02)) * smoothstep(-.40, -.24, p.y) * (1 - cov(tail));
    float tx = (p.x - mid) / half2; c = mix(c, lit(knit, float3(tx * tx * tx * 1.1 + .1, .0, 1), p), cov(tail) * smoothstep(-.60, -.47, p.y));
    float2 pc = float2(.795, -.030); float pd = length(p - pc) - .162 + fuzz * .9;
    c *= 1 - .42 * smoothstep(.11, -.04, length(p - pc - float2(.0, .055)) - .160) * (1 - cov(pd));
    c = mix(c, lit(linen, float3((p - pc) * 5.2 + fg, 1), p), cov(pd));
    // A thin moulded edge.
    float rim = smoothstep(-.035, .0, sq); c *= 1 + rim * .22 * (dot(normalize(p + 1e-4), normalize(float2(-.5, -.85)))); 
    float a = cov(sq);
    float sh = smoothstep(.17, -.06, squircle((p - float2(0, .035)) * .99)) * .34;
    float4 o = float4(c * a, a); o += float4(0, 0, 0, sh) * (1 - a);
    return o;
}
