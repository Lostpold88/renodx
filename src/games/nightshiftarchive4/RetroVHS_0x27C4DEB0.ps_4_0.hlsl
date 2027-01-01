#include "./common.hlsli"

cbuffer cb0_cb : register(b0) {
  float4 cb0[432];
};

static const float4 icb[16] = {
  float4(0.0, 0.0, 0.0, 0.0),
  float4(8.0, 0.0, 0.0, 0.0),
  float4(2.0, 0.0, 0.0, 0.0),
  float4(10.0, 0.0, 0.0, 0.0),
  float4(12.0, 0.0, 0.0, 0.0),
  float4(4.0, 0.0, 0.0, 0.0),
  float4(14.0, 0.0, 0.0, 0.0),
  float4(6.0, 0.0, 0.0, 0.0),
  float4(3.0, 0.0, 0.0, 0.0),
  float4(11.0, 0.0, 0.0, 0.0),
  float4(1.0, 0.0, 0.0, 0.0),
  float4(9.0, 0.0, 0.0, 0.0),
  float4(15.0, 0.0, 0.0, 0.0),
  float4(7.0, 0.0, 0.0, 0.0),
  float4(13.0, 0.0, 0.0, 0.0),
  float4(5.0, 0.0, 0.0, 0.0),
};

Texture2D<float4> t0 : register(t0);

SamplerState s0 : register(s0);

float4 main(noperspective float4 v_pos: SV_POSITION,
            float2 v_texcoord: TEXCOORD0) : SV_Target0 {
  float4 o0;
  float4 r0, r1, r2, r3, r4, r5, r6;
  uint4 r0_u;
  int4 r1_i;
  bool4 r0_b;

  r0.xy = ddx(v_texcoord);
  r0.zw = ddy(v_texcoord);
  r0.xy = abs(r0.zw) + abs(r0.xy);
  r0.xy = max(r0.xy, 9.99999997e-07);
  r0.xy = 1.0 / r0.xy;
  r1 = t0.SampleBias(s0, v_texcoord, cb0[17].x);
  r0_b.z = cb0[430].y > 0.0;
  r2.y = (r0.x * cb0[430].y) / r0.y;
  r2.z = cb0[430].y;
  r2.xw = r2.yz * v_texcoord;
  r2.xw = floor(r2.xw);
  r2.xw += 0.5;
  r2.xy = r2.xw / r2.yz;
  r2.yz = r0_b.zz ? r2.xy : v_texcoord;
  r0.w = cb0[430].x * cb0[430].w;
  r3.xy = cb0[0].y * float2(24.0, 0.0370000005);
  r4.y = floor(r3.x);
  r4.x = floor(r2.z * 270.0);
  r1.w = sin(dot(r4.xy, float2(12.9898005, 78.2330017)));
  r1.w = frac(r1.w * 43758.5469) - 0.5;
  r1.w *= r0.w;
  r1.w = mad(r1.w, 0.00039999999, r2.y);
  r2.y = mad(frac(r3.y), 2.20000005, -0.600000024);
  r2.y = r2.z - r2.y;
  r2.y = mad(-abs(r2.y), 55.5555573, 1.0);
  r2.w = sin(dot(float2(r4.x, r4.y + 7.0), float2(12.9898005, 78.2330017)));
  r2.w = frac(r2.w * 43758.5469) - 0.5;
  r2.y = r2.w * max(r2.y, 0.0);
  r2.y *= r0.w;
  precise float _m0 = mad(r2.y, 0.00800000038, r1.w);
  r2.x = _m0;
  r3 = t0.SampleBias(s0, r2.xz, cb0[17].x);
  if (r0.w > 0.0) {
    r1.w = max(r0.y * 0.00185185182, 1.0) * 0.899999976;
    r0.x = r1.w / r0.x;
    r4.y = 0.0;
    r5.xyz = 0.0;
    [loop]
    for (r1_i.w = 0; r1_i.w < 5; r1_i.w++) {
      r4.x = r0.x * (float)r1_i.w;
      r2.yw = r2.xz - r4.xy;
      r6 = t0.SampleBias(s0, r2.yw, cb0[17].x);
      r5.xyz += r6.xyz;
    }
    r2.xyz = r5.xyz * 0.200000003;
    // CUSTOM: use linear-light BT.2020 relative luminance instead of BT.601 coefficients
    // r0.x = dot(r3.xyz, float3(0.298999995, 0.587000012, 0.114));
    // r1.w = dot(r2.xyz, float3(0.298999995, 0.587000012, 0.114));
    float3 custom_luma_w = (RENODX_PEAK_WHITE_NITS > 0.f && shader_injection.custom_color_space_fix != 0.f)
                               ? float3(0.2627, 0.6780, 0.0593)
                               : float3(0.298999995, 0.587000012, 0.114);
    r0.x = dot(r3.xyz, custom_luma_w);
    r1.w = dot(r2.xyz, custom_luma_w);
    r2.xyz = mad(r5.xyz, 0.200000003, -r1.w);
    r2.xyz += r0.x;
    r2.xyz = max(r2.xyz, 0.0);
    r0.w = saturate(r0.w);
    r0.x = r0.w * 0.699999988;
    r2.xyz -= r3.xyz;
    r3.xyz = mad(r0.x, r2.xyz, r3.xyz);
  }
  r0.x = r0.y / cb0[430].y;
  r0.y = max(floor(r0.y * 0.00185185182), 1.0);
  r0.x = r0_b.z ? r0.x : r0.y;
  r0.xy = v_pos.xy / r0.x;
  r0_u.xy = (uint2)r0.xy;
  r0_u.xy = uint2(r0_u.x, r0_u.y << 2u) & uint2(3u, 12u);
  r0_u.x += r0_u.y;
  r0.x = 0.5 + icb[r0_u.x].x;
  r0.x = mad(r0.x, 0.0625, -0.5);
  // CUSTOM: preserve Bayer 4x4 dither offset before r0.x is overwritten with blend weight
  float custom_dither = r0.x;
  r0.y = max(cb0[431].x, 0.00100000005);
  r2.xyz = max(r3.xyz, 0.0);
  r2.xyz /= r0.y;
  r2.xyz = sqrt(r2.xyz);
  precise float3 _m1 = mad(r2.xyz, cb0[430].z, r0.x);
  r2.xyz = _m1;
  r2.xyz += 0.5;
  r2.xyz = floor(r2.xyz);
  r2.xyz = max(r2.xyz, 0.0);
  r2.xyz /= cb0[430].z;
  r2.xyz *= r2.xyz;
  r0.x = saturate(cb0[430].x);
  r0.x = r0_b.z ? 1.0 : r0.x;
  // CUSTOM: bypass destructive 5-bit sqrt() posterization or run perceptual PQ-domain dithering
  if (RENODX_PEAK_WHITE_NITS > 0.f && shader_injection.custom_retro_posterize < 1.5f) {
    float3 custom_post = (shader_injection.custom_retro_posterize >= 0.5f)
                             ? nsa4::ApplyRetroPosterizePq(r3.xyz, cb0[430].z, custom_dither)
                             : r3.xyz;
    o0.xyz = mad(r0.x, custom_post - r1.xyz, r1.xyz);
    o0.w = 1.0;
    return o0;
  }
  r0.yzw = mad(r2.xyz, r0.y, -r1.xyz);
  o0.xyz = mad(r0.x, r0.yzw, r1.xyz);
  o0.w = 1.0;
  return o0;
}
