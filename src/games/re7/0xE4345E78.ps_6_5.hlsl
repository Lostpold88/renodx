#include "./common.hlsli"

Texture2D<float4> HDRImage : register(t0);

cbuffer Tonemap : register(b0) {
  float exposureAdjustment : packoffset(c000.x);
  float tonemapRange : packoffset(c000.y);
  float sharpness : packoffset(c000.z);
  float preTonemapRange : packoffset(c000.w);
  int useAutoExposure : packoffset(c001.x);
  float echoBlend : packoffset(c001.y);
  float AABlend : packoffset(c001.z);
  float AASubPixel : packoffset(c001.w);
  float ResponsiveAARate : packoffset(c002.x);
};

cbuffer CameraKerare : register(b1) {
  float kerare_scale : packoffset(c000.x);
  float kerare_offset : packoffset(c000.y);
  float kerare_brightness : packoffset(c000.z);
};

float4 main(
  noperspective float4 SV_Position : SV_Position,
  linear float4 Kerare : Kerare,
  linear float Exposure : Exposure
) : SV_Target {
  float3 kerare_dir = Kerare.xyz / Kerare.w;
  float cos_theta = abs(rsqrt(dot(kerare_dir, kerare_dir)) * kerare_dir.z);
  float cos2 = cos_theta * cos_theta;
  float vignette = saturate(((cos2 * cos2) * (1.0f - saturate((kerare_scale * cos_theta) + kerare_offset))) + kerare_brightness);
  if (RENODX_PEAK_WHITE_NITS > 0.f && RENODX_TONE_MAP_TYPE != 0.f) {
    vignette = lerp(1.0f, vignette, CUSTOM_VIGNETTE);
  }

  float3 untonemapped = HDRImage.Load(int3(uint(SV_Position.x), uint(SV_Position.y), 0)).rgb * (Exposure * vignette);
  float3 neutral_sdr = VanillaReinhard(untonemapped, tonemapRange);

  return float4(ApplyPsychoV35(untonemapped, neutral_sdr, neutral_sdr, tonemapRange), 1.0f);
}
