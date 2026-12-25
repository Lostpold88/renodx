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

float4 main(
  noperspective float4 SV_Position : SV_Position,
  linear float4 Kerare : Kerare,
  linear float Exposure : Exposure
) : SV_Target {
  float3 untonemapped = HDRImage.Load(int3(uint(SV_Position.x), uint(SV_Position.y), 0)).rgb * Exposure;
  float3 neutral_sdr = VanillaReinhard(untonemapped, tonemapRange);

  return float4(ApplyPsychoV35(untonemapped, neutral_sdr, neutral_sdr, tonemapRange), 1.0f);
}
