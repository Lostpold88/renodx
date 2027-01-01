#include "./common.hlsli"

cbuffer cb0_cb : register(b0) {
  float4 cb0[433];
};

cbuffer cb1_cb : register(b1) {
  float4 cb1[1];
};

Texture2D<float4> t0 : register(t0);
Texture2D<float4> t1 : register(t1);

SamplerState s0 : register(s0);
SamplerState s1 : register(s1);

float4 main(float4 v_pos: SV_POSITION,
            float2 v_texcoord: TEXCOORD0) : SV_Target0 {
  float4 o0;
  float4 r0, r1, r2, r3, r4, r5;
  bool4 r3_b;

  r0 = t0.SampleLevel(s1, v_texcoord, cb0[427].x);
  if (asuint(cb1[0].x) != 0u) {
    r1.xy = mad(v_texcoord, cb0[432].zw, cb0[432].xy);
    r1 = t1.SampleBias(s0, r1.xy, cb0[17].x);
    r2.x = (r1.w == 0.0) ? 1.0 : r1.w;
    r1.xyz /= r2.x;
    r2.x = dot(float3(0.627402008, 0.329291999, 0.0433060005), r1.xyz);
    r2.y = dot(float3(0.0690950006, 0.919543982, 0.0113599999), r1.xyz);
    r2.z = dot(float3(0.0163940005, 0.0880279988, 0.895578027), r1.xyz);
    r3_b.xyz = asint(cb0[430].xxy) == int3(1, 2, 3);
    r1.xyz = r3_b.yyy ? float3(dot(float2(0.822462022, 0.177537993), r1.xy), dot(float2(0.0331940018, 0.966805995), r1.xy), dot(float3(0.0170830004, 0.0723970011, 0.910520017), r1.xyz)) : r1.xyz;
    r1.xyz = r3_b.xxx ? r2.xyz : r1.xyz;
    // CUSTOM: drive UI graphics white directly from injected setting
    // r1.xyz *= cb0[431].z;
    float custom_ui_nits = (RENODX_PEAK_WHITE_NITS > 0.f && RENODX_TONE_MAP_TYPE != 0.f)
                               ? RENODX_GRAPHICS_WHITE_NITS
                               : cb0[431].z;
    r1.xyz *= custom_ui_nits;
    r2.x = 1.0 - r1.w;
    r2.xyz = r0.xyz * r2.x;
    precise float3 _m0 = mad(r1.xyz, r1.w, r2.xyz);
    r1.xyz = _m0;
    if (r3_b.z) {
      r0.xyz = r1.xyz * 0.0125000002;
    } else {
      r2.xyz = r1.xyz * 9.99999975e-05;
      // CUSTOM: clamp negative signed RGBA16F values to 0 instead of mirroring positive with abs()
      // r2.xyz = pow(abs(r2.xyz), 0.159301758);
      r2.xyz = pow(max(r2.xyz, 0.0), 0.159301758);
      r3.xyz = mad(r2.xyz, 2.05784011, -0.101283997);
      r3.xyz = mad(r2.xyz, r3.xyz, 0.00102859002);
      r3.xyz = mad(r2.xyz, r3.xyz, 3.61971999e-08);
      r4.xyz = r2.xyz + 0.772669017;
      r4.xyz = mad(r2.xyz, r4.xyz, 0.135214001);
      r2.xyz = mad(r2.xyz, r4.xyz, 0.049524501);
      r2.xyz = r3.xyz / r2.xyz;
      r3_b.xy = asint(cb0[430].yy) == int2(2, 4);
      r4.xyz = r1.xyz / cb0[431].y;
      // CUSTOM: guard negative values before gamma encode
      // r5.xyz = pow(abs(r4.xyz), 0.454545468);
      r5.xyz = pow(max(r4.xyz, 0.0), 0.454545468);
      r1.xyz = (asuint(cb0[430].yyy) != 0u) ? r1.xyz : r4.xyz;
      r1.xyz = r3_b.yyy ? r5.xyz : r1.xyz;
      r0.xyz = r3_b.xxx ? r2.xyz : r1.xyz;
    }
  }
  o0 = r0;
  return o0;
}
