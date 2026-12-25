/// Compiled when the app starts, so Xcode needs no separate Metal download.
let artShaders = """
#include <metal_stdlib>
using namespace metal;

constant int kind [[function_constant(0)]]; /* 0 copies, 1 disk, 2 whirl, 3 loose pieces of line */
struct Corner { float2 from, to, push; float end, isOutline; };
struct Stamp { float2 a, b, c; float width, extra; uint color, order; };
struct Screen { float2 toClip, center, middle, pan; float turn, radius, unit, reach, zoom; uint ground, isTall, usesGradient; };
struct Out { float4 position [[position]]; float2 place; float4 color [[flat]]; float usesGradient [[flat]]; };

static float2 times(float2 p, float2 q) { return float2(p.x * q.x - p.y * q.y, p.x * q.y + p.y * q.x); }
/* later things sit closer, so they cover earlier ones, and nothing paints the same pixel twice */
static float depth(uint order, bool isTop) { return 1.0 - float(order * 2 + (isTop ? 2 : 1)) * exp2(-18.0); }

/* the same as Space.place in the engine */
static float2 place(float2 p, const device Stamp &s, constant Screen &v) {
    if (kind == 0) return times(float2(p.x * s.extra, p.y), s.b) + s.a;
    if (kind == 1) {
        float2 q = times(p, s.c), top = times(s.a, q) + s.b, low = float2(s.b.x * q.x + s.b.y * q.y + s.a.x, s.b.x * q.y - s.b.y * q.x - s.a.y);
        return float2(dot(top, low), top.y * low.x - top.x * low.y) / dot(low, low) * v.radius;
    }
    float2 q = p - v.middle;
    if (v.isTall) q = float2(q.y, -q.x);
    float angle = s.a.y + q.y * s.b.x;
    float2 e = exp(s.a.x + q.x * s.b.x) * float2(cos(angle), sin(angle));
    float2 r = float2(dot(e, e) - 1.0, 2.0 * e.y) / max((e.x + 1.0) * (e.x + 1.0) + e.y * e.y, 1e-9) * v.radius;
    if (v.isTall) r = float2(-r.y, r.x);
    return s.b.y < 1.0 ? mix(p * v.unit, r, s.b.y) : r;
}

/* the camera comes last, so the gradient stays with the art */
static Out finish(float2 p, float4 color, bool gradient, float z, constant Screen &v) {
    Out o; o.position = float4((p * v.zoom + v.pan) * v.toClip, z, 1); o.place = p; o.color = color; o.usesGradient = gradient; return o;
}

vertex Out stampCorner(uint id [[vertex_id]], uint which [[instance_id]], const device Stamp *stamps [[buffer(0)]], constant Screen &v [[buffer(1)]], const device Corner *corners [[buffer(2)]]) {
    const device Stamp &s = stamps[which]; const device Corner &c = corners[id];
    float2 from = kind == 3 ? s.a : place(c.from, s, v), to = kind == 3 ? s.b : place(c.to, s, v), along = to - from, push = c.push;
    float l = length(along);
    along = l > 1e-6 ? along / l : float2(1, 0);
    if (kind == 0) push.y *= s.extra;
    float2 p = (c.end > 0.5 ? to : from) + (along * push.x + float2(-along.y, along.x) * push.y) * s.width * 0.5;
    if (kind == 3) p = times(p - v.center, float2(cos(v.turn), sin(v.turn))) + v.center;
    bool isOutline = c.isOutline > 0.5;
    float4 color = unpack_unorm4x8_to_float(s.color);
    if (isOutline) color.rgb = unpack_unorm4x8_to_float(v.ground).rgb;
    return finish(p, color, v.usesGradient && !isOutline, depth(s.order, isOutline), v);
}

/* A fan over one long outline, given as loose pieces. Counting crossings in the stencil finds its inside. */
vertex Out fanCorner(uint id [[vertex_id]], const device Stamp *stamps [[buffer(0)]], constant Screen &v [[buffer(1)]]) {
    const device Stamp &s = stamps[id / 3];
    float2 p = id % 3 == 0 ? stamps[0].a : id % 3 == 1 ? s.a : s.b;
    return finish(times(p - v.center, float2(cos(v.turn), sin(v.turn))) + v.center, 0, false, 0.5, v);
}
vertex Out coverCorner(uint id [[vertex_id]], constant Screen &v [[buffer(1)]], constant uint &color [[buffer(0)]]) {
    return finish(((float2(id & 1, id >> 1) * 4.0 - 1.0) / v.toClip - v.pan) / v.zoom, unpack_unorm4x8_to_float(color), v.usesGradient, depth(0, false), v);
}

fragment float4 paint(Out in [[stage_in]], constant Screen &v [[buffer(1)]], constant uint *gradient [[buffer(2)]]) {
    if (in.usesGradient < 0.5) return in.color;
    float at = clamp(length(in.place) / v.reach, 0.0, 1.0) * 48.0; uint i = min(uint(at), 47u);
    return float4(mix(unpack_unorm4x8_to_float(gradient[i]).rgb, unpack_unorm4x8_to_float(gradient[i + 1]).rgb, at - float(i)), in.color.a);
}

/* One finished picture as a tile with round corners. box is x, y, width, height; screen is width, height, pixels per point, corner radius */
struct Tile { float4 position [[position]]; float2 at; float2 size [[flat]]; };
vertex Tile tileCorner(uint id [[vertex_id]], constant float4 &box [[buffer(0)]], constant float4 &screen [[buffer(1)]]) {
    Tile o; o.size = box.zw; o.at = float2(id & 1, id >> 1) * box.zw;
    float2 p = (box.xy + o.at) / screen.xy * 2.0 - 1.0;
    o.position = float4(p.x, -p.y, 0, 1); return o;
}
fragment float4 tile(Tile in [[stage_in]], constant float4 &screen [[buffer(1)]], texture2d<float> art [[texture(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    float2 q = abs(in.at - in.size * 0.5) - in.size * 0.5 + screen.w;
    float outside = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - screen.w;
    return float4(art.sample(smooth, in.at / in.size).rgb, clamp(0.5 - outside * screen.z, 0.0, 1.0));
}
"""
