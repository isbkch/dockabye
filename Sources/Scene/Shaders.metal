#include <metal_stdlib>
using namespace metal;

// Everything in the room is lit by the same two lights: one lamp, one window.

struct Room {
    float2 size; float time; float lamp;
    float2 lampPos; float lampScale; float floorY;
    float4 window;
    float evening;      // 0 night (dark appearance), 1 early evening (light appearance)
    float morning;      // 0..1
    float stars;        // how many are out
    float moon;         // phase, 0 new .. 0.5 full .. 1
    float head; float calm; float chain; float out;   // out: 1 when the lamp is off for the night
};
struct Item { float4 rect, a, b, p, k, m; };             // k: kind, icon slice, rotation, extra; m: squash
struct Vert { packed_float3 pos; float pad0; packed_float3 n; float pad1; float2 uv; float2 pad2; };
struct Bunk { float2 origin; float k; float slot; float first; float count; float foot; float over; };
struct Strip { float4 a, b, k; };                      // k: breath, phase, glow, asleep

static float h21(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float vn(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f);
    return mix(mix(h21(i), h21(i + float2(1, 0)), f.x), mix(h21(i + float2(0, 1)), h21(i + float2(1, 1)), f.x), f.y); }
static float fbm(float2 p) { return .5 * vn(p) + .25 * vn(p * 2.03 + 7.1) + .125 * vn(p * 4.1 + 3.7) + .0625 * vn(p * 8.3 + 1.3); }
// Fluff: two turned layers of noise, so no grid shows.
static float fluff(float2 p) { return .6 * vn(float2(p.x * .8 - p.y * .6, p.x * .6 + p.y * .8) * 17) + .4 * vn(float2(p.x * .35 + p.y * .94, p.x * -.94 + p.y * .35) * 31 + 9); }
static float rbox(float2 p, float2 b, float r) { float2 q = abs(p) - b + r; return length(max(q, 0)) + min(max(q.x, q.y), 0.0) - r; }
static float3 lin(float3 c) { return pow(c, 2.2); }
static float cov(float d) { return clamp(.5 - d / max(fwidth(d), 1e-5), 0.0, 1.0); }
static float4 over(float4 b, float4 a) { return a + b * (1 - a.a); }
static float4 pm(float3 c, float a) { return float4(c * a, a); }
static float smin(float a, float b, float k) { float h = clamp(.5 + .5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1 - h); }
static float2 bez(float2 pos, float2 A, float2 B, float2 C, float r0, float r1) {
    // Coarse search, then bisect, so stripes that follow the curve stay smooth.
    float best = 1e9, bt = 0, h = 1.0 / 14;
    for (int i = 0; i <= 14; i++) { float t = i * h; float2 q = mix(mix(A, B, t), mix(B, C, t), t); float d = length(pos - q) - mix(r0, r1, t); if (d < best) { best = d; bt = t; } }
    for (int i = 0; i < 9; i++) {
        h *= .5;
        for (int k = -1; k <= 1; k += 2) { float t = clamp(bt + k * h, 0.0, 1.0); float2 q = mix(mix(A, B, t), mix(B, C, t), t); float d = length(pos - q) - mix(r0, r1, t); if (d < best) { best = d; bt = t; } }
    }
    return float2(best, bt);
}

static float paneMask(constant Room &u, float2 q) {   // q in window units, -1..1
    float2 a = abs(q);
    float soft = .10;
    float m = (1 - smoothstep(1 - soft, 1 + soft, a.x)) * (1 - smoothstep(1 - soft, 1 + soft, a.y));
    m *= smoothstep(.03, .13, a.x) * smoothstep(.03, .12, a.y);
    return m;
}

static float3 light(constant Room &u, float3 pos, float3 n) {
    float3 L = float3(u.lampPos, 190) - pos; float d = length(L); L /= d;
    float reach = max(u.size.x, u.size.y * 1.35) * .40;
    float fall = 1 / (1 + pow(d / reach, 2.0));
    float dif = max(0.0, dot(n, L) * .62 + .38); dif *= dif;
    float3 warm = lin(float3(1, .79, .50)) * 2.9 * dif * fall * u.lamp;

    float3 M = normalize(float3(.55, -.5, .65));
    float md = max(0.0, dot(n, M) * .7 + .3); md *= md;
    float2 half2 = u.window.zw * .5, c = u.window.xy + half2;
    // The window throws its shape across the bed once the lamp is low.
    float2 fallTo = float2(-u.size.x * .30, u.size.y * .50);
    float2 q = (pos.xy - c - fallTo); q.x += q.y * .35; q /= half2 * float2(1.9, 1.35);
    float patch = paneMask(u, q);
    float full = .35 + .65 * (1 - abs(u.moon * 2 - 1));
    float dark = 1 - u.lamp;
    float3 moon = lin(float3(.58, .72, 1)) * md * (.34 * (.45 + .8 * dark) + patch * .95 * dark * dark * full);

    float3 night = lin(float3(.27, .30, .50)) * mix(.60, .50, u.lamp);
    float3 eve = mix(lin(float3(.52, .47, .62)) * .72, lin(float3(.88, .76, .72)) * .72, u.lamp);
    float3 amb = mix(night, eve, u.evening) * (1 - .42 * u.out);
    float3 sunN = normalize(float3(.45, -.45, .75));
    float sd = max(0.0, dot(n, sunN) * .7 + .3);
    float3 day = lin(float3(.80, .85, .92)) * .62 + lin(float3(1, .93, .78)) * sd * sd * (.62 + patch * .75);
    // A soft shoulder on brightness alone, so linen by the lamp goes golden instead of clipping to lemon.
    float3 all = mix(warm + moon + amb, day, u.morning); float m = max(all.r, max(all.g, all.b));
    return m > .72 ? all * ((.72 + (1 - exp(-(m - .72) / .55)) * .36) / m) : all;
}

static float3 wood(float2 p, float3 base) {
    float g = fbm(float2(p.x * 1.6, p.y * 22)); float r = fbm(float2(p.x * .7, p.y * 5 + 4));
    return lin(base) * (.70 + .42 * g + .22 * r);
}
static float2 woodN(float2 p) { float a = fbm(float2(p.x * 1.6, p.y * 22)), b = fbm(float2(p.x * 1.6, p.y * 22 + .5)); return float2(0, (a - b) * .5); }

// MARK: Wall, window, floor

struct WallOut { float4 pos [[position]]; float2 p; };
static float4 ndc(constant Room &u, float2 p) { return float4(p.x / u.size.x * 2 - 1, 1 - p.y / u.size.y * 2, 0, 1); }

vertex WallOut wallVertex(uint i [[vertex_id]], constant Room &u [[buffer(0)]]) {
    float2 c = float2(i & 1, i >> 1); WallOut o; o.p = c * u.size; o.pos = ndc(u, o.p); return o;
}

static float3 sky(constant Room &u, float2 q, float unit) {     // q: 0..1 in the window
    float3 nTop = lin(float3(.055, .075, .19)), nLow = lin(float3(.17, .20, .40));
    float3 eTop = lin(float3(.33, .40, .64)), eLow = lin(float3(.98, .66, .55));
    float3 mTop = lin(float3(.52, .76, .95)), mLow = lin(float3(1, .91, .76));
    float t = smoothstep(0.0, .95, q.y);
    float dusk = u.evening * (.35 + .65 * u.lamp);
    float3 c = mix(mix(nTop, nLow, t), mix(eTop, eLow, t), dusk);
    c = mix(c, mix(mTop, mLow, t), u.morning);
    float aspect = u.window.z / u.window.w; float2 e = float2(q.x * aspect, q.y);
    float px = 1 / (u.window.w * unit);
    // One star for every app that is asleep, and a few faint ones for company.
    for (int i = 0; i < 46; i++) {
        float2 s = float2(fract(.37 + i * .7548777), fract(.11 + i * .5698403) * .60 + .05) + (float2(h21(float2(i, 3.1)), h21(float2(i, 8.7))) - .5) * .05;
        if (abs(s.x - .5) < .07) s.x += s.x < .5 ? -.09 : .09;           // not behind the glazing bars
        if (length((s - float2(.70, .24)) * float2(aspect, 1)) < .19) s = float2(s.x * .5 + .02, s.y + .06);   // or the moon
        if (abs(s.y - .46) < .05) s.y -= .10;
        s.x *= aspect;
        float tw = .75 + .25 * sin(u.time * (1 + h21(float2(i, 1.9))) + i * 2.4) * (1 - u.calm);
        bool faint = i >= 34;
        float on = faint ? .28 * (1 - dusk) : clamp(u.stars - i, 0.0, 1.0);
        float2 d = abs(e - s); float r = length(d);
        float size = faint ? .004 : .0085;
        float core = smoothstep(size, size * .4, r);
        float ray = faint ? 0 : (smoothstep(.0035, 0.0, min(d.x, d.y)) * smoothstep(.042, 0.0, max(d.x, d.y)));
        float flare = faint ? 0 : exp(-r * 55) * .35;
        c += lin(float3(1, .95, .82)) * (core + ray * .8 + flare) * on * tw * (1 - u.morning) * 1.3;
    }
    // Tonight's real moon.
    float2 mc = float2(aspect * .70, .24); float R = .105; float2 md = (e - mc) / R; float r = length(md);
    float disc = smoothstep(1 + 3 * px / R, 1 - 1 * px / R, r);
    float x = md.x / sqrt(max(1 - md.y * md.y, 1e-3)); float phase = u.moon;
    float term = cos(phase * 6.28318);
    float lit = phase < .5 ? smoothstep(term - .06, term + .06, x) : smoothstep(term - .06, term + .06, -x);
    float crater = 1 - .16 * smoothstep(.30, .26, length(md - float2(-.25, .2))) - .12 * smoothstep(.2, .16, length(md - float2(.35, -.3))) - .10 * smoothstep(.16, .12, length(md - float2(.1, .55)));
    float3 moonC = lin(float3(1, .96, .84)) * crater * .86;
    float nightness = (1 - u.morning) * (1 - dusk * .35);
    c = mix(c, mix(c * 1.5 + lin(float3(.10, .11, .18)), moonC, lit), disc * nightness);
    c += lin(float3(.75, .80, 1)) * exp(-max(r - 1, 0.0) * 1.9) * .10 * nightness * (.25 + .75 * (1 - abs(phase * 2 - 1)));
    // Hills, with one other house still up.
    for (int k = 0; k < 2; k++) {
        float hy = (k == 0 ? .80 : .88) - .055 * sin(q.x * (k == 0 ? 5.2 : 3.6) + k * 2.1 + .6);
        float3 hc = mix(mix(lin(float3(.13, .16, .31)), lin(float3(.08, .10, .22)), float(k)), mix(lin(float3(.45, .42, .58)), lin(float3(.31, .32, .48)), float(k)), dusk);
        hc = mix(hc, mix(lin(float3(.55, .74, .56)), lin(float3(.38, .62, .42)), float(k)), u.morning);
        c = mix(c, hc, smoothstep(hy - px * 1.5, hy + px * 1.5, q.y));
    }
    float2 ho = e - float2(aspect * .27, .815); float house = max(abs(ho.x) - .030, abs(ho.y) - .026); house = min(house, max(abs(ho.x) * .75 - (ho.y + .058), ho.y + .022)); house = min(house, max(abs(ho.x - .018) - .005, abs(ho.y + .050) - .014));
    c = mix(c, mix(lin(float3(.05, .06, .13)), lin(float3(.75, .42, .36)), u.morning), smoothstep(px, -px, house) * .9);
    float lamp2 = max(abs(ho.x - .006) - .008, abs(ho.y - .004) - .009);
    c = mix(c, lin(float3(1, .78, .40)) * 1.3, smoothstep(px, -px, lamp2) * (1 - u.morning) * (1 - u.out));
    return c;
}

fragment float4 wallFragment(WallOut in [[stage_in]], constant Room &u [[buffer(0)]]) {
    float2 p = in.p; float unit = 2;
    float3 base = mix(lin(float3(.345, .455, .515)), lin(float3(.70, .775, .745)), max(u.evening, u.morning));
    float3 ink = mix(lin(float3(.56, .65, .66)), lin(float3(.86, .89, .85)), max(u.evening, u.morning));
    float3 c = base * (.93 + .14 * fbm(p * .02));
    // Wallpaper: little crescents, half-dropped.
    float2 q = p / 46; q.y += fmod(floor(q.x), 2.0) * .5; float2 f = fract(q) - .5;
    float tilt = (h21(floor(q)) - .5) * .5; float2 f2 = float2(f.x * cos(tilt) - f.y * sin(tilt), f.x * sin(tilt) + f.y * cos(tilt));
    float cres = max(length(f2) - .098, .082 - length(f2 - float2(.046, -.018)));
    c = mix(c, ink, cov(cres * 46) * .55);
    float3 n = normalize(float3((fbm(p * .4) - .5) * .07, (fbm(p * .4 + 9) - .5) * .07, 1));
    float3 pos = float3(p, 0);
    // Skirting board and floorboards.
    float sk = max(14.0, u.lampScale * .13);
    if (p.y > u.floorY - sk) {
        c = lin(float3(.90, .87, .80)) * (.94 + .06 * vn(p * float2(.03, .8)));
        float yy = (p.y - (u.floorY - sk)) / sk; n = normalize(float3(0, yy < .22 ? -1.2 * (1 - yy / .22) : (yy < .34 ? .7 : 0), 1));
        if (p.y > u.floorY) {
            float w = 128; float row = floor((p.y - u.floorY) / 26); float bx = p.x + row * 71; float board = floor(bx / w / 2.2);
            float2 cell = float2(fract(bx / w / 2.2) * w * 2.2, fmod(p.y - u.floorY, 26.0));
            float gap = min(min(cell.x, w * 2.2 - cell.x), min(cell.y, 26 - cell.y));
            c = wood(float2(bx * .006, (p.y + row * 13) * .02 + board), float3(.50, .33, .23)) * (.82 + .30 * h21(float2(board, row)));
            c *= mix(.45, 1.0, smoothstep(.2, 1.6, gap));
            n = normalize(float3(0, -.35, 1));
            float sh = smoothstep(0.0, 26.0, p.y - u.floorY); c *= mix(.6, 1.0, sh);
        }
    }
    float3 col = c * light(u, pos, n);
    // The window.
    float2 half2 = u.window.zw * .5, wc = u.window.xy + half2; float2 e = p - wc;
    float fw = max(7.0, u.window.z * .055);
    float outer = rbox(e, half2 + fw, 3); float inner = rbox(e, half2, 1.5);
    float sh = smoothstep(16.0, -6.0, rbox(e - float2(5, 9), half2 + fw, 4));
    if (u.window.z > 1) {
        col *= 1 - .35 * sh * (1 - cov(outer));
        float3 s = sky(u, (e + half2) / u.window.zw, unit);
        float mull = min(abs(e.x), abs(e.y + half2.y * .08)) - fw * .28;
        float isFrame = max(cov(-inner), cov(mull));
        float3 fc = lin(float3(.93, .90, .83)) * (.95 + .05 * vn(p * .5));
        float bev = clamp(-outer / fw, 0.0, 1.0); float2 dir = abs(e.x) / (half2.x + fw) > abs(e.y) / (half2.y + fw) ? float2(sign(e.x), 0) : float2(0, sign(e.y));
        float3 fn = normalize(float3(dir * (bev < .35 ? 1.0 : (bev > .75 ? -.8 : 0.0)) * step(0.0, inner), 1));
        float3 w = mix(s, fc * light(u, float3(p, 14), fn), isFrame);
        float innerShade = smoothstep(9.0, 0.0, min(-inner, mull)) * (1 - isFrame); w *= 1 - .35 * innerShade;
        col = mix(col, w, cov(outer));
        float sill = rbox(e - float2(0, half2.y + fw + 5), float2(half2.x + fw * 2.1, 6), 3);
        float sillSh = smoothstep(14.0, -2.0, rbox(e - float2(2, half2.y + fw + 14), float2(half2.x + fw * 1.8, 6), 4));
        col *= 1 - .35 * sillSh * (1 - cov(sill));
        col = mix(col, fc * light(u, float3(p, 24), normalize(float3(0, (e.y - half2.y - fw - 5) * .12 - .2, 1))), cov(sill));
    }
    return float4(col, 1);
}

// MARK: Furniture and people

struct ItemOut { float4 pos [[position]]; float2 q; float2 w; float2 hs [[flat]]; float4 a [[flat]]; float4 b [[flat]]; float4 p [[flat]]; float4 k [[flat]]; };

vertex ItemOut itemVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Room &u [[buffer(0)]], const device Item *items [[buffer(1)]]) {
    Item I = items[i]; float2 c = float2(v & 1, v >> 1) * 2 - 1; float2 l = c * I.rect.zw * .5; float cs = cos(I.k.z), sn = sin(I.k.z);
    float2 z = l * I.m.xy;
    float2 w = I.rect.xy + float2(z.x * cs - z.y * sn, z.x * sn + z.y * cs);
    ItemOut o; o.pos = ndc(u, w); o.q = l; o.w = w; o.hs = I.rect.zw * .5; o.a = I.a; o.b = I.b; o.p = I.p; o.k = I.k; return o;
}

static float4 headboard(ItemOut in, constant Room &u) {
    float s = u.head; float2 e = in.q / s; float2 b = in.hs / s; float2 q = e; float bx = b.x - .15, top = -b.y + .52;     // room above for the arch
    float arch = in.p.x * .30 * exp(-pow(q.x / (bx * .42), 2.0));
    float d = max(max(abs(q.x) - bx + .06, top - arch - q.y), q.y - b.y);
    float post = min(rbox(float2(abs(e.x) - bx, e.y - (top - .10 + b.y) * .5), float2(.075, (b.y - top + .10) * .5), .03), length(float2(abs(e.x) - bx, e.y - top + .19)) - .115);
    float3 c = wood(e * 1.0, in.a.rgb); float3 n = float3(woodN(e), 1);
    // Tongue-and-groove boards inside a rail.
    float in1 = q.y - (top - arch + .20); float groove = abs(fract(q.x * 1.55) - .5) / 1.55; float g = smoothstep(.022, .0, .5 / 1.55 - groove) * step(0.0, in1);
    c *= 1 - .55 * g; n.x += (fract(q.x * 1.55) > .5 ? 1.0 : -1.0) * g * .9;
    float lip = smoothstep(.035, .0, abs(in1)); n.y += lip * 1.1; c *= 1 - .25 * lip;
    float edge = smoothstep(-.06, .0, top - arch - q.y); n.y -= edge * 1.2;
    float a = cov(d * s), ap = cov(post * s);
    float4 o = pm(c * light(u, float3(in.w, 10), normalize(n)), a);
    float2 pq = float2(abs(e.x) - bx, e.y - top + .19); bool ball = pq.y < .11;
    float3 pn = ball ? normalize(float3((e.x > 0 ? 1.0 : 1.0) * (e.x - sign(e.x) * bx) * 9, pq.y * 9, 1)) : normalize(float3((e.x - sign(e.x) * bx) * 12, 0, 1));
    float3 pc = wood(e.yx * float2(1, .4) + 3, in.a.rgb) * 1.05;
    o = over(o, pm(pc * light(u, float3(in.w, 26), pn), ap));
    return o;
}

static float4 rail(ItemOut in, constant Room &u) {
    float s = u.head; float2 e = in.q / s, b = in.hs / s; float by = b.y - .10;
    float d = rbox(e, float2(b.x - .04, by), .07);
    float sh = smoothstep(.12, -.06, rbox(e + float2(0, .05), float2(b.x - .06, by), .1));
    float3 c = wood(e * float2(1, .9) + 11, in.a.rgb) * 1.04; float3 n = float3(woodN(e), 1);
    n.y += -smoothstep(-by * .35, -by, e.y) * 1.6 + smoothstep(by * .3, by, e.y) * 1.0;
    float line = smoothstep(.022, .0, abs(e.y - by * .42)); c *= 1 - .35 * line; n.y += line * .6;
    float4 o = pm(float3(.015, .01, .03), sh * .45);
    return over(o, pm(c * light(u, float3(in.w, 60), normalize(n)), cov(d * s)));
}

static float4 pillow(ItemOut in, constant Room &u) {
    float s = u.head; float2 e = in.q / s; float2 b = float2(.60, .47);
    float2 qq = float2(e.x / (1 - .07 * (1 - pow(min(abs(e.y / b.y), 1.0), 2.0))), e.y / (1 - .11 * (1 - pow(min(abs(e.x / b.x), 1.0), 2.0))));
    float d = rbox(qq, b, .13);
    float sh = smoothstep(.16, -.06, rbox(e - float2(.0, .05), b, .16)); float4 o = pm(float3(.02, .01, .03), sh * .42);
    float dent = exp(-dot(e * float2(2.2, 2.6), e * float2(2.2, 2.6))) * in.p.x; float2 g = e / b; g = g * g * g * 1.1 - e * 3.0 * dent;
    float seed = in.k.y * 7.3; g += float2(fbm(e * 5 + seed) - .47, fbm(e * 5 + 20 + seed) - .47) * .55;
    float stripe = smoothstep(.38, .44, abs(fract(e.x * 8.5) - .5)); float3 linen = lin(float3(.955, .93, .88));
    float3 c = mix(linen, mix(linen, in.b.rgb * .75 + .08, .60), stripe);
    float seam = smoothstep(.014, .004, abs(d + .035)); c *= 1 - .28 * seam;
    return over(o, pm(c * light(u, float3(in.w, 30), normalize(float3(g, 1))), cov(d * s)));
}

static float4 pyjamas(ItemOut in, constant Room &u) {
    float s = u.head; float2 q = in.q / s; float wave = in.p.y;
    float w = .255 + .05 * smoothstep(-.4, .4, q.y); float d = rbox(q - float2(0, .14), float2(w, .54), .22);
    float2 ha = float2(-.41, .00 - .12 * wave), hb = float2(.41, .00 + .12 * wave);
    float2 A1 = bez(q, float2(-.15, -.20), float2(-.36, -.20), ha, .105, .088), A2 = bez(q, float2(.15, -.20), float2(.36, -.20), hb, .105, .088);
    float arms = min(A1.x, A2.x); d = smin(d, arms, .008);
    float hands = min(length(q - ha - float2(-.012, .035)) - .075, length(q - hb - float2(.012, .035)) - .075);
    float gx = clamp(q.x / w, -1.0, 1.0); float3 n = normalize(float3(gx * gx * gx * 1.2, 0, 1));
    float st = smoothstep(-.035, .035, abs(fract(q.y * 6.2) - .5) - .25); float3 linen = lin(float3(.97, .945, .89));
    float3 c = mix(in.a.rgb, linen, st);
    float placket = smoothstep(.052, .046, abs(q.x)); c = mix(c, mix(in.a.rgb, linen, .55), placket * .8);
    float btn = length(float2(q.x, (fract(q.y * 3.1) - .5) / 3.1)) - .022; c = mix(c, linen * 1.05, cov(btn * s));
    float crease = smoothstep(.03, .0, abs(arms)) * step(rbox(q - float2(0, .14), float2(w, .54), .22), -.02); c *= 1 - .22 * crease;
    float collar = max(length(q - float2(0, -.36)) - .17, -(length(q - float2(0, -.42)) - .12)); c = mix(c, linen, cov(collar * s));
    float4 o = pm(c * light(u, float3(in.w, 42), n), cov(d * s));
    float2 hc = q.x < 0 ? q - ha : q - hb;
    float3 hn = normalize(float3(hc * 7, 1));
    return over(o, pm((in.a.rgb * .55 + lin(float3(.98, .86, .74)) * .45) * light(u, float3(in.w, 60), hn), cov(hands * s)));
}

static float4 face(ItemOut in, constant Room &u, texture2d_array<float> icons) {
    constexpr sampler sm(filter::linear, mip_filter::linear, address::clamp_to_zero, max_anisotropy(4));
    float s = u.head; float2 e = in.q / s; float t = in.k.w; float glow = in.a.a; uint slice = uint(in.k.y + .5); float alpha = in.b.a;
    float sh = smoothstep(.11, -.09, rbox(e - float2(-.01, .055), float2(.47), .22));
    float4 o = pm(float3(.02, .01, .03), sh * .5);
    float2 uv = e * .84 + .5;
    float4 tx = icons.sample(sm, uv, slice);
    float2 g = e * 2; float3 n = normalize(float3(g * g * g * .55, 1)); float3 L = light(u, float3(in.w, 70), n);
    // Torchlight from under the covers.
    float3 torch = lin(float3(1, .80, .46)) * glow * smoothstep(-.55, .45, e.y) * 1.5; L += torch;
    o = over(o, float4(tx.rgb * (L * .82 + .035), tx.a));

    // Eyelids are the icon's own colour, a shade paler, so they read on any icon.
    float4 whole = icons.sample(sm, float2(.5), slice, level(8)); float3 skin = mix(whole.rgb / max(whole.a, .05), float3(.80, .72, .66), .20);
    bool paleLid = dot(skin, float3(.3, .6, .1)) > .085; float3 lash = paleLid ? float3(.025, .018, .035) : float3(.80, .74, .66) * (L * .7 + .1);
    for (int k = -1; k <= 1; k += 2) {
        float2 c = float2(.185 * k, -.03); float2 q = e - c; float r = .135; float2 qe = q * float2(1, .92); float d = length(qe) - r; float open = in.p.x;
        o = over(o, pm(float3(0), smoothstep(.045, -.03, length(qe - float2(0, .013)) - r) * .34));
        float3 w = lin(float3(.985, .98, .96)) * (L * .74 + .10) * (1 - .22 * smoothstep(.02, -.13, q.y));
        float2 look = in.p.zw * .052; float pr = .079; float pd = length(q - look) - pr;
        w = mix(w, float3(.022, .016, .035), cov(pd * s));
        w = mix(w, float3(1) * (L * .4 + .55), cov((length(q - look - float2(-.027, -.030)) - .023) * s));
        w = mix(w, float3(.6) * (L * .4 + .3), cov((length(q - look - float2(.026, .028)) - .010) * s));
        float lidY = mix(r * .12, -r * 1.12, open); float bow = mix(.055, -.045, smoothstep(.15, .7, open)); float curve = lidY + bow * (1 - pow(q.x / r, 2.0));
        float lid = cov((q.y - curve) * s); float3 lidN = normalize(float3(q / r * .8, 1)); float3 lc = (skin * .92 + .02) * (light(u, float3(in.w, 80), lidN) + torch);
        float3 cc = mix(w, lc, lid);
        // Fully shut: the ball becomes a lid and only the lash line is left.
        float shut = 1 - smoothstep(.0, .22, open); cc = mix(cc, lc, shut);
        float line = cov((abs(q.y - curve) - mix(.0165, .0115, open)) * s) * smoothstep(r * .97, r * .80, length(qe)); cc = mix(cc, lash, line * (1 - smoothstep(.93, 1.0, open)));
        o = over(o, pm(cc, cov(d * s)));
        if (shut > .01) for (int j = -1; j <= 1; j++) {   // lashes
            float2 b0 = float2(j * .058, lidY + bow * (1 - pow(j * .058 / r, 2.0))); float2 b1 = b0 + float2(j * .018, .034); float2 pa = q - b0, ba = b1 - b0; float ld = length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - .0085;
            o = over(o, pm(lash, cov(ld * s) * shut * cov(d * s)));
        }
    }
    float blush = smoothstep(.10, .0, length((float2(abs(e.x) - .325, e.y - .145)) * float2(1, 1.35))); o.rgb = mix(o.rgb, lin(float3(.95, .45, .42)) * L * o.a, blush * .38 * tx.a * (.55 + .45 * t));
    // Mouth: a yawn, or a tiny sleeping "o".
    float yw = sin(clamp(in.p.y, 0.0, 1.0) * 3.14159); if (yw > .02) {
        float2 m = e - float2(0, .225); float2 r = float2(.048 + .062 * yw, .012 + .118 * yw); float md = (length(m / r) - 1) * min(r.x, r.y);
        o = over(o, pm(mix(float3(.06, .012, .03), lin(float3(.86, .42, .44)) * L, smoothstep(.015, .06, m.y - r.y * .25)), cov(md * s) * smoothstep(.02, .12, yw)));
    }
    // Nightcap.
    if (t > .01) {
        float land = t; float drop = (1 - land) * .75; float2 q = e + float2(0, drop); float a = smoothstep(.02, .30, land) * alpha;
        float3 tint = in.a.rgb, linen = lin(float3(.97, .945, .89)); float side = in.b.y;
        q.x *= side; float sway = in.b.x;
        float2 tip = float2(.55 + sway, -.60 + abs(sway) * .4);
        float2 cn = bez(q, float2(-.02, -.47), float2(.10, -1.00), tip, .325, .045); cn.x = max(cn.x, q.y + .40);
        // Stripes fan out from the fold and run on down the tail.
        float2 fold = float2(.335 + sway * .6, -.505); float2 fv = q - fold; float fa = atan2(fv.y, fv.x); if (fa > 1.2) fa -= 6.28318;
        float sf = fa * 1.62 + .30; float aa = max(fwidth(fa) * 1.62, 1e-4); if (aa > 1) aa = .05; float st = smoothstep(-aa, aa, abs(fract(sf) - .5) - .25); float3 c = mix(tint, linen, st);
        c *= .72 + .28 * smoothstep(.0, .16, length(fv));
        float3 n2 = normalize(float3((q.x - .10) * 1.7 * side, (q.y + .60) * 1.7, 1));
        float csh = smoothstep(.07, -.05, cn.x) * .25; o = over(o, pm(float3(0), csh * a * (1 - cov(cn.x * s))));
        o = over(o, pm(c * light(u, float3(in.w, 92), n2) * (1 - .30 * smoothstep(-.10, .0, cn.x)), cov(cn.x * s) * a));
        float fz = fluff(q); float fuzz = (fz - .5) * .045; float2 fg = float2(fluff(q + float2(.012, 0)) - fz, fluff(q + float2(0, .012)) - fz) * -4.5;
        float bd = rbox(q - float2(0, -.425), float2(.405, .078), .078) + fuzz;
        o = over(o, pm(float3(0), smoothstep(.055, -.02, rbox(q - float2(0, -.395), float2(.39, .078), .078)) * .32 * a * tx.a));
        float3 n3 = normalize(float3(fg.x, (q.y + .425) * 9 + fg.y, 1));
        o = over(o, pm(linen * light(u, float3(in.w, 96), n3), cov(bd * s) * a));
        float2 pc = tip + float2(.015, .045); float pd = length(q - pc) - .098 + fuzz * 1.2; float3 n4 = normalize(float3((q.x - pc.x) * 9 * side + fg.x, (q.y - pc.y) * 9 + fg.y, 1));
        o = over(o, pm(linen * light(u, float3(in.w, 104), n4), cov(pd * s) * a));
    }
    return o * alpha;
}

static float4 lampAndTable(ItemOut in, constant Room &u) {
    float L = u.lampScale; float2 e = (in.w - u.lampPos) / L; float4 o = 0; float on = u.lamp;   // origin at the shade's centre
    // Stool.
    float topY = .86; float legs = min(rbox(float2(abs(e.x + (e.y - topY) * 0.0) - .27 - (e.y - topY) * .10, e.y - 1.26), float2(.040, .37), .03), rbox(e - float2(0, 1.25), float2(.30, .022), .02));
    o = over(o, pm(wood(e.yx * float2(1.2, .5), float3(.60, .33, .21)) * light(u, float3(in.w, 20), normalize(float3(fract(e.x * 9) - .5, 0, 1))) * .85, cov(legs * L)));
    float tt = rbox(e - float2(0, topY + .035), float2(.45, .045), .04);
    o = over(o, pm(wood(e * float2(1, 1.4) + 5, float3(.64, .36, .22)) * light(u, float3(in.w, 45), normalize(float3(0, -1.2 + (e.y - topY) * 18, 1))), cov(tt * L)));
    // Ceramic base, like a big glazed onion.
    float body = smin(length((e - float2(0, .68)) * float2(1, 1.05)) - .175, rbox(e - float2(0, .43), float2(.032, .16), .02), .07); body = min(body, rbox(e - float2(0, .845), float2(.11, .018), .015));
    float2 bn = (e - float2(0, .68)) / .19; float3 glaze = lin(float3(.86, .55, .40)); float band = smoothstep(.02, .012, abs(e.y - .66)) + smoothstep(.012, .006, abs(e.y - .72)); glaze = mix(glaze, lin(float3(.96, .92, .84)), min(band, 1.0));
    float3 bN = normalize(float3(bn * 1.2, 1)); float spec = pow(max(0.0, dot(normalize(float3(-.45, -.75, .6)), bN)), 24.0);
    o = over(o, pm(glaze * light(u, float3(in.w, 60), bN) + spec * (.5 * on + .10), cov(body * L)));
    // Chain.
    float cx = .20, len = .36 + u.chain * .16; float link = max(abs(e.x - cx) - .007, max(.30 - e.y, e.y - .30 - len)); link = max(link, .004 - abs(fract(e.y * 26) - .5) * .02);
    float bead = length(e - float2(cx, .32 + len)) - .034; float3 brass = lin(float3(.95, .76, .42));
    o = over(o, pm(brass * (light(u, float3(in.w, 70), normalize(float3((e - float2(cx, .32 + len)) * 24, 1))) + .06), cov(min(link, bead) * L)));
    // Shade: pleated linen, lit from inside.
    float hw = mix(.235, .50, (e.y + .40) / .78); float shade = max(abs(e.x) - hw, abs(e.y + .01) - .39); shade = max(shade, -9.0) - .012;
    float pleat = sin(e.x / hw * 34) * .5 + .5; float3 cloth = lin(float3(.97, .90, .76)); float in2 = exp(-pow((e.y - .06) / .34, 2.0)) * exp(-pow(e.x / .42, 2.0));
    float3 sc = cloth * light(u, float3(in.w, 80), normalize(float3(e.x / hw * 1.1 + (pleat - .5) * .5, -.2, 1))) * (.75 + .25 * pleat) * .55 + lin(float3(1, .74, .40)) * on * (.55 + 1.35 * in2) * (.86 + .14 * pleat);
    float trim = max(smoothstep(.018, .012, abs(e.y - .355)), smoothstep(.018, .012, abs(e.y + .385))); sc = mix(sc, sc * .55 + lin(float3(.80, .35, .25)) * .25 * (on + .35), trim);
    o = over(o, pm(sc, cov(shade * L)));
    return o;
}

fragment float4 itemFragment(ItemOut in [[stage_in]], constant Room &u [[buffer(0)]], texture2d_array<float> icons [[texture(0)]]) {
    float s = u.head; float2 e = in.q / s;
    switch (int(in.k.x + .5)) {
        case 1: return headboard(in, u);
        case 2: {
            float2 b = in.hs / s; float d = rbox(e, b, .08); float2 f = e * float2(1.1, .8) + in.k.y; float a = fbm(f * 2), bb = fbm(f * 2 + float2(.06, 0)), c = fbm(f * 2 + float2(0, .06));
            float3 n = normalize(float3((a - bb) * 1.1, (a - c) * 1.1, 1)); float side = smoothstep(.22, .0, b.x - abs(e.x));
            return pm(lin(float3(.93, .90, .85)) * light(u, float3(in.w, 12), n) * (.88 - .30 * side), cov(d * s));
        }
        case 3: return pillow(in, u);
        case 4: return pyjamas(in, u) * in.b.a;
        case 5: return face(in, u, icons);
        case 6: return rail(in, u);
        case 7: return lampAndTable(in, u);
        case 8: {   // keyboard focus: a stitched ring, not a system glow
            float d = abs(rbox(e, float2(.60), .30)) - .016; float ang = atan2(e.y, e.x); float dash = smoothstep(.12, .2, abs(fract(ang * 5.1 + u.time * .25 * (1 - u.calm)) - .5));
            return pm(lin(float3(1, .90, .62)) * 1.2, cov(d * s) * mix(.45, 1.0, dash));
        }
        case 9: {   // soft shadow the bed throws on wall and floor
            float2 b = in.hs / s - .55; float d = rbox(e, b, .3); return pm(float3(.01, .008, .03), smoothstep(.5, -.25, d) * in.p.x);
        }
        default: return 0;
    }
}

// MARK: Quilt

struct QuiltOut { float4 pos [[position]]; float3 w; float3 n; float2 uv; };

static float bump(float2 p, constant Bunk &b, float who) { // mirrors SceneRenderer.ground
    float u = ((p.x / b.slot) - who - .5) / .44; float a = max(0.0, 1 - u * u); float vy = p.y / 100;
    return sqrt(a) * a * 30 * smoothstep(.1, .5, vy) * (1 - smoothstep(b.foot * .78, b.foot * 1.16, vy) * .75);
}

vertex QuiltOut quiltVertex(uint i [[vertex_id]], constant Room &u [[buffer(0)]], const device Vert *v [[buffer(1)]], constant Bunk &b [[buffer(2)]], constant Strip *strips [[buffer(3)]]) {
    float3 p = v[i].pos; float3 n = v[i].n; float who = clamp(floor(p.x / b.slot), 0.0, b.count - 1);
    float4 k = strips[int(b.first + who)].k; float breath = k.x * (.5 + .5 * sin(u.time * 1.45 + k.y)) * .16;
    float h = bump(p.xy, b, who); float hx = bump(p.xy + float2(2, 0), b, who), hy = bump(p.xy + float2(0, 2), b, who);
    p.z += h * breath; n = normalize(n - float3((hx - h) * .5, (hy - h) * .5, 0) * breath);
    QuiltOut o; o.w = float3(b.origin + p.xy * b.k, p.z * b.k); o.n = n; o.uv = v[i].uv; o.pos = ndc(u, float2(o.w.x, o.w.y - o.w.z * .30)); return o;
}
vertex QuiltOut quiltShadowVertex(uint i [[vertex_id]], constant Room &u [[buffer(0)]], const device Vert *v [[buffer(1)]], constant Bunk &b [[buffer(2)]]) {
    float3 p = v[i].pos; QuiltOut o; o.w = float3(b.origin + p.xy * b.k, 0); o.w.z = 0; o.n = float3(0, 0, 1); o.uv = v[i].uv; o.pos = ndc(u, o.w.xy + float2(.02, -.105) * 100 * b.k); return o;
}
fragment float4 quiltShadowFragment(QuiltOut in [[stage_in]], constant Bunk &b [[buffer(2)]]) { if (in.w.y > b.origin.y + (b.foot + .12) * 100 * b.k) discard_fragment(); return pm(float3(.012, .008, .03), smoothstep(.0, .11, in.uv.y) * .42); }

fragment float4 quiltFragment(QuiltOut in [[stage_in]], constant Room &u [[buffer(0)]], constant Bunk &b [[buffer(2)]], constant Strip *strips [[buffer(3)]]) {
    if (in.w.y > b.origin.y + (b.foot + .15) * 100 * b.k) discard_fragment();   // slack slides down behind the footboard
    float2 uv = in.uv; float3 n = normalize(in.n); if (n.z < 0) n = -n;
    float3 linen = lin(float3(.95, .92, .86)); constexpr float hem = .20; float2 g = 0; float3 c;
    float px = max(fwidth(uv.x), 1e-5); float detail = clamp(.006 / px, 0.0, 1.0);
    float weave = ((fbm(uv * float2(170, 45)) - .47) * .12 + (fbm(uv * float2(45, 170)) - .47) * .12) * detail;
    int col = clamp(int(floor(uv.x)), 0, int(b.count) - 1); int at = int(b.first) + col;
    if (uv.y < hem) {
        c = linen * 1.02; float2 q = uv * float2(2, 1); float ed = smoothstep(.010, .004, abs(uv.y - hem + .030)); float dash = smoothstep(.30, .36, abs(fract(q.x * 9) - .5) * 2);
        c = mix(c, strips[at].a.rgb * .9, ed * dash * .85); g.y = -smoothstep(hem - .05, hem, uv.y) * 1.2 + smoothstep(.04, .0, uv.y) * -1.0;
    } else {
        float2 q = float2(uv.x * 2, (uv.y - hem) * 2); float2 id = floor(q), f = fract(q); int sub = (int(id.x) + int(id.y) + 40) & 1;
        float3 t1 = strips[at].a.rgb, t2 = strips[at].b.rgb; int kind = int(h21(id + 3.7 + float2(b.first * 1.31, 0)) * 5);
        float3 base = sub == 0 ? t1 : mix(linen, t2, .42), alt = sub == 0 ? mix(base, linen, .60) : mix(base, t1, .60);
        float2 z = f * 8; float pr = 0; float aa = max(fwidth(z.x), fwidth(z.y)); float fade = 1 - smoothstep(.35, 1.1, aa);
        if (kind == 0) pr = 1 - smoothstep(.20 - aa, .22 + aa, length(fract(z * .75) - .5));
        else if (kind == 1) pr = .5 * smoothstep(-aa, aa, abs(fract(z.x * .5) - .5) - .25) + .5 * smoothstep(-aa, aa, abs(fract(z.y * .5) - .5) - .25);
        else if (kind == 2) pr = smoothstep(-aa, aa, abs(fract((z.x + z.y) * .5) - .5) - .3);
        else if (kind == 3) { float2 y = fract(z * .5) - .5; pr = 1 - smoothstep(.16 - aa * .5, .18 + aa * .5, abs(y.x) + abs(y.y)); }
        c = mix(base, alt, mix(.25, pr, fade) * .75);
        float2 dd = min(f, 1 - f); float2 sg = sign(f - .5); g = sg * exp(-dd * 9) * 1.5; float seam = exp(-min(dd.x, dd.y) * 34); c *= 1 - .55 * seam;
        float2 st = abs(dd - .075); float ap = px * 1.4; float a1 = smoothstep(.013 + ap, .008, st.x) * step(.075, dd.y) * smoothstep(.36, .42, abs(fract(f.y * 10) - .5) * 2);
        float a2 = smoothstep(.013 + ap, .008, st.y) * step(.075, dd.x) * smoothstep(.36, .42, abs(fract(f.x * 10) - .5) * 2);
        c = mix(c, linen * 1.05, max(a1, a2) * .75 * detail);
    }
    // Bound edges at either side, turned over so the quilt ends instead of being cut.
    float end = min(uv.x + b.over, b.count + b.over - uv.x); float dir = uv.x < b.count * .5 ? -1.0 : 1.0; float binding = smoothstep(.052, .046, end);
    float2 corner = float2(.07 - min(end, .07), .07 - min(uv.y, .07)); if (length(corner) > .07) discard_fragment();
    if (uv.y >= hem) c = mix(c, strips[at].a.rgb * .80, binding);
    g.x += dir * (binding * (1 - end / .026) * -1.2 + smoothstep(.12, .0, end) * 1.6); c *= 1 - .35 * smoothstep(.012, .0, abs(end - .052));
    float3 nn = normalize(float3(n.xy + g * .42 + weave * .8, n.z)); float3 L = light(u, float3(in.w.xy, in.w.z + 20), nn);
    float ao = mix(.58, 1.0, smoothstep(.25, .95, n.z)); float sheen = pow(1 - clamp(nn.z, 0.0, 1.0), 3.0) * .22;
    float3 col3 = c * (1 + weave) * L * ao + sheen * L * linen * .4;
    // A torch under the covers.
    for (int k = -1; k <= 1; k++) { int j = col + k; if (j < 0 || j >= int(b.count)) continue; float gl = strips[int(b.first) + j].k.z; if (gl < .01) continue;
        float2 r = float2(uv.x - j - .5, (uv.y - .42) * .9); col3 += (c * .85 + .10) * lin(float3(1, .74, .36)) * exp(-dot(r, r) * 9) * gl * 2.6; }
    return float4(col3, 1);
}
