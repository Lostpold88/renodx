#include "./common.hlsli"

cbuffer cb0_cb : register(b0) {
  float4 cb0[447];
};

Texture2D<float4> t0 : register(t0);
Texture2D<float4> t1 : register(t1);
Texture2D<float4> t2 : register(t2);
Texture2D<float4> t3 : register(t3);
Texture2D<float4> t4 : register(t4);

SamplerState s0 : register(s0);
SamplerState s1 : register(s1);

float4 main(float4 v_pos: SV_POSITION,
            float2 v_texcoord: TEXCOORD0) : SV_Target0 {
  float4 o0;
  float4 r0, r1, r2, r3, r4, r5, r6;
  bool4 r2_b, r3_b;

  r0 = mad(-cb0[427].xyxy, 0.5, cb0[10].xyxy);
  r1.xy = min(r0.zw, v_texcoord);
  r1 = t0.SampleBias(s0, r1.xy, cb0[18].x);
  r2 = mad(v_texcoord.xyxy, 2.0, -1.0);
  r1.y = dot(r2.zw, r2.zw);
  r2 *= r1.y;
  r2 *= cb0[439].x;
  r2 = mad(r2, float4(-0.333333343, -0.333333343, -0.666666687, -0.666666687), v_texcoord.xyxy);
  r0 = min(r0, r2);
  r2 = t0.SampleBias(s0, r0.xy, cb0[18].x);
  r0 = t0.SampleBias(s0, r0.zw, cb0[18].x);
  r1.yz = mad(-cb0[431].xy, 0.5, cb0[10].xy);
  r1.yz = min(r1.yz, v_texcoord);
  r1.yz = mad(r1.yz, cb0[444].zw, 0.5);
  r2.xz = floor(r1.yz);
  r1.yz = frac(r1.yz);
  r3 = mad(-r1.yzyz, float4(0.5, 0.5, 0.166666672, 0.166666672), 0.5);
  r3 = mad(r1.yzyz, r3, float4(0.5, 0.5, -0.5, -0.5));
  r4.xy = mad(r1.yz, 0.5, -1.0);
  r4.zw = r1.yz * r1.yz;
  r4.xy = mad(r4.zw, r4.xy, 0.666666687);
  r3 = mad(r1.yzyz, r3, 0.166666672);
  r1.yz = 1.0 - r4.xy;
  r1.yz -= r3.xy;
  r1.yz -= r3.zw;
  r3.zw += r4.xy;
  r3.xy += r1.yz;
  r4.zw = 1.0 / r3.zw;
  r4.zw = mad(r4.xy, r4.zw, -1.0);
  r5.xy = 1.0 / r3.xy;
  r4.xy = mad(r1.yz, r5.xy, 1.0);
  r5 = r2.xzxz + r4.zwxw;
  r5 -= 0.5;
  r5 *= cb0[444].xyxy;
  r5 = min(r5, 1.0);
  r6 = t1.SampleLevel(s0, r5.xy, 0.0);
  r5 = t1.SampleLevel(s0, r5.zw, 0.0);
  r1.yzw = r3.x * r5.xyz;
  precise float3 _m0 = mad(r3.z, r6.xyz, r1.yzw);
  r1.yzw = _m0;
  r4 = r2.xzxz + r4.zyxy;
  r4 -= 0.5;
  r4 *= cb0[444].xyxy;
  r4 = min(r4, 1.0);
  r5 = t1.SampleLevel(s0, r4.xy, 0.0);
  r4 = t1.SampleLevel(s0, r4.zw, 0.0);
  r2.xzw = r3.x * r4.xyz;
  precise float3 _m1 = mad(r3.z, r5.xyz, r2.xzw);
  r2.xzw = _m1;
  r2.xzw *= r3.y;
  precise float3 _m2 = mad(r3.w, r1.yzw, r2.xzw);
  r1.yzw = _m2;
  r1.yzw *= cb0[434].x;
  r0.x = r1.x;
  r0.y = r2.y;
  r0.xyz = mad(r1.yzw, cb0[434].yzw, r0.xyz);
  if (cb0[441].z > 0.0) {
    r1.xy = v_texcoord - cb0[441].xy;
    r1.yz = abs(r1.xy) * cb0[441].z;
    r1.x = r1.y * cb0[440].w;
    r0.w = max(1.0 - dot(r1.xz, r1.xz), 0.0);
    r0.w = pow(r0.w, cb0[441].w);
    r1.xyz = 1.0 - cb0[440].xyz;
    r1.xyz = mad(r0.w, r1.xyz, cb0[440].xyz);
    r0.xyz *= r1.xyz;
  }
  r0.xyz = r0.zxy * cb0[432].w;
  r0.xyz = mad(r0.xyz, 5.55555582, 0.0479959995);
  r0.xyz = max(r0.xyz, 0.0);
  r0.xyz = log2(r0.xyz);
  r0.xyz = saturate(mad(r0.xyz, 0.0734997839, 0.386036009));
  r0.yzw = r0.xyz * cb0[432].z;
  r0.y = floor(r0.y);
  r1.xy = cb0[432].xy * 0.5;
  precise float2 _m3 = mad(r0.zw, cb0[432].xy, r1.xy);
  r1.yz = _m3;
  precise float _m4 = mad(r0.y, cb0[432].y, r1.y);
  r1.x = _m4;
  r2 = t3.SampleLevel(s0, r1.xz, 0.0);
  r3.x = cb0[432].y;
  r3.y = 0.0;
  r0.zw = r1.xz + r3.xy;
  r1 = t3.SampleLevel(s0, r0.zw, 0.0);
  r0.x = mad(r0.x, cb0[432].z, -r0.y);
  r0.yzw = r1.xyz - r2.xyz;
  r0.xyz = mad(r0.x, r0.yzw, r2.xyz);
  if (cb0[433].w > 0.0) {
    r1.xyz = r0.xyz * cb0[446].w;
    r2.x = dot(float3(1.660496, -0.587656021, -0.0728399977), r1.xyz);
    r2.y = dot(float3(-0.124546997, 1.13289499, -0.00834800024), r1.xyz);
    r2.z = dot(float3(-0.0181540009, -0.100597002, 1.11875105), r1.xyz);
    r3_b.xy = asint(cb0[0].xx) == int2(1, 2);
    r1.xyz = r3_b.yyy ? float3(dot(float2(1.22493994, -0.224940002), r1.xy), dot(float2(-0.0420570001, 1.04205704), r1.xy), dot(float3(-0.0196380001, -0.0786349997, 1.09827399), r1.xyz)) : r1.xyz;
    r1.xyz = saturate(r3_b.xxx ? r2.xyz : r1.xyz);
    r2_b.xyz = r1.xyz <= 0.00313080009;
    r4.xyz = r1.xyz * 12.9232101;
    r1.xyz = pow(r1.xyz, 0.416666657);
    r1.xyz = mad(r1.xyz, 1.05499995, -0.0549999997);
    r1.xyz = r2_b.xyz ? r4.xyz : r1.xyz;
    r2.xyz = r1.zxy * cb0[433].z;
    r0.w = floor(r2.x);
    r2.xw = cb0[433].xy * 0.5;
    precise float2 _m5 = mad(r2.yz, cb0[433].xy, r2.xw);
    r2.yz = _m5;
    precise float _m6 = mad(r0.w, cb0[433].y, r2.y);
    r2.x = _m6;
    r4 = t4.SampleLevel(s0, r2.xz, 0.0);
    r5.x = cb0[433].y;
    r5.y = 0.0;
    r2.xy = r2.xz + r5.xy;
    r2 = t4.SampleLevel(s0, r2.xy, 0.0);
    r0.w = mad(r1.z, cb0[433].z, -r0.w);
    r2.xyz -= r4.xyz;
    r2.xyz = mad(r0.w, r2.xyz, r4.xyz);
    r2.xyz -= r1.xyz;
    r1.xyz = mad(cb0[433].w, r2.xyz, r1.xyz);
    r2.xyz = r1.xyz * 0.0773993805;
    r4.xyz = r1.xyz + 0.0549999997;
    r4.xyz *= 0.947867334;
    r4.xyz = pow(abs(r4.xyz), 2.4000001);
    r1.xyz = (r1.xyz <= 0.0404499993) ? r2.xyz : r4.xyz;
    r2.x = dot(float3(0.627402008, 0.329291999, 0.0433060005), r1.xyz);
    r2.y = dot(float3(0.0690950006, 0.919543982, 0.0113599999), r1.xyz);
    r2.z = dot(float3(0.0163940005, 0.0880279988, 0.895578027), r1.xyz);
    r1.xyz = r3_b.yyy ? float3(dot(float2(0.822462022, 0.177537993), r1.xy), dot(float2(0.0331940018, 0.966805995), r1.xy), dot(float3(0.0170830004, 0.0723970011, 0.910520017), r1.xyz)) : r1.xyz;
    r1.xyz = r3_b.xxx ? r2.xyz : r1.xyz;
    r0.xyz = r1.xyz * cb0[446].z;
  }
  r1.xy = mad(v_texcoord, cb0[443].xy, cb0[443].zw);
  r1 = t2.SampleBias(s1, r1.xy, cb0[18].x);
  r0.w = r1.w - 0.5;
  r0.w += r0.w;
  // CUSTOM: use active gamut relative luminance for film grain and prevent NaN on signed RGBA16F
  // r1.x = sqrt(dot(r0.xyz, float3(0.212672904, 0.715152204, 0.0721750036)) * cb0[446].w);
  float custom_grain_y = (RENODX_PEAK_WHITE_NITS > 0.f && shader_injection.custom_color_space_fix != 0.f)
                             ? nsa4::GetRelativeLuminance(r0.xyz, asint(cb0[0].x))
                             : dot(r0.xyz, float3(0.212672904, 0.715152204, 0.0721750036));
  r1.x = sqrt(max(custom_grain_y * cb0[446].w, 0.0));
  r1.x = mad(cb0[442].y, -r1.x, 1.0);
  r1.yzw = r0.w * r0.xyz;
  r1.yzw *= cb0[442].x;
  precise float3 _m7 = mad(r1.yzw, r1.x, r0.xyz);
  o0.xyz = _m7;
  o0.w = 1.0;
  return o0;
}
