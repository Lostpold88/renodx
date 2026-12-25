#include "./common.hlsli"

Texture2D<float4> tLinearImage : register(t0);

cbuffer HDRMapping : register(b0) {
  float whitePaperNits : packoffset(c000.x);
  float configImageAlphaScale : packoffset(c000.y);
  float displayMaxNits : packoffset(c000.z);
  float displayMinNits : packoffset(c000.w);
  float4 displayMaxNitsRect : packoffset(c001.x);
  float4 standardMaxNitsRect : packoffset(c002.x);
  float4 mdrOutRangeRect : packoffset(c003.x);
  uint drawMode : packoffset(c004.x);
  float gammaForHDR : packoffset(c004.y);
  float2 configDrawRectSize : packoffset(c004.z);
};

SamplerState PointBorder : register(s2, space32);

float4 main(
  noperspective float4 SV_Position : SV_Position,
  linear float2 TEXCOORD : TEXCOORD
) : SV_Target {
  float3 linear_bt709 = tLinearImage.SampleLevel(PointBorder, TEXCOORD, 0.0f).rgb;

  // Fallback to exact vanilla shader when unloaded or Vanilla tone mapper is selected.
  if (RENODX_PEAK_WHITE_NITS <= 0.f || RENODX_TONE_MAP_TYPE == 0.f) {
    float _32 = 4761.90478515625f / whitePaperNits;
    float _45 = exp2(log2(saturate(exp2(log2(mad(0.04331360012292862f, linear_bt709.z, mad(0.3292819857597351f, linear_bt709.y, (linear_bt709.x * 0.627403974533081f)))) * gammaForHDR) / _32)) * 0.17156982421875f);
    float _46 = exp2(log2(saturate(exp2(log2(mad(0.011361200362443924f, linear_bt709.z, mad(0.9195399880409241f, linear_bt709.y, (linear_bt709.x * 0.06909699738025665f)))) * gammaForHDR) / _32)) * 0.17156982421875f);
    float _47 = exp2(log2(saturate(exp2(log2(mad(0.8955950140953064f, linear_bt709.z, mad(0.08801320195198059f, linear_bt709.y, (linear_bt709.x * 0.01639159955084324f)))) * gammaForHDR) / _32)) * 0.17156982421875f);
    float3 pq = float3(
        saturate(exp2(log2(((_45 * 16.71875f) + 0.84375f) / ((_45 * 16.5625f) + 1.0f)) * 82.53125f)),
        saturate(exp2(log2(((_46 * 16.71875f) + 0.84375f) / ((_46 * 16.5625f) + 1.0f)) * 82.53125f)),
        saturate(exp2(log2(((_47 * 16.71875f) + 0.84375f) / ((_47 * 16.5625f) + 1.0f)) * 82.53125f)));
    if ((drawMode & 2) != 0) {
      float _85 = exp2(log2(saturate(displayMaxNits * 9.999999747378752e-05f)) * 0.1593017578125f);
      float _94 = saturate(exp2(log2(((_85 * 18.8515625f) + 0.8359375f) / ((_85 * 18.6875f) + 1.0f)) * 78.84375f));
      float _100 = exp2(log2(saturate(displayMinNits * 9.999999747378752e-05f)) * 0.1593017578125f);
      float _110 = _94 - saturate(exp2(log2(((_100 * 18.8515625f) + 0.8359375f) / ((_100 * 18.6875f) + 1.0f)) * 78.84375f));
      float3 t = saturate(pq / _94);
      pq = min(((((2.0f - (t + t)) * _110) + (t * _94)) * t), pq);
    }
    return float4(pq, 1.0f);
  }

  // Fixed HDR10 output: scene gamma correction is already applied before UI-white scaling in the tonemap shaders,
  // so this pass scales purely linearly by graphics_white_nits, converts to BT.2020, and encodes true ST 2084 PQ.
  float3 bt2020_nits = renodx::color::bt2020::from::BT709(linear_bt709) * RENODX_GRAPHICS_WHITE_NITS;
  float3 pq = renodx::color::pq::EncodeSafe(bt2020_nits, 1.f);
  return float4(saturate(pq), 1.0f);
}
