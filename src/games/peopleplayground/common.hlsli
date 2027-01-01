#ifndef SRC_GAMES_PEOPLEPLAYGROUND_COMMON_HLSLI_
#define SRC_GAMES_PEOPLEPLAYGROUND_COMMON_HLSLI_

#include "./shared.h"

static const float MID_GRAY = 0.18f;

// Unity Post-Processing v2 LogC encoding of the scene color that indexes the grading LUT
static const float LUT_LOG_SCALE = 5.55555582f;
static const float LUT_LOG_OFFSET = 0.0479959995f;
static const float LUT_LOG_MULTIPLIER = 0.0734997839f;
static const float LUT_LOG_BIAS = 0.386036009f;

// The LUT result is linear light, already tonemapped and graded. Returns the LUT result for a neutral gray input.
// lut_params: (scale, bias) that map the LogC coordinate onto the LUT texel centers.
float3 SampleLutGray(Texture3D<float4> lut, SamplerState lut_sampler, float2 lut_params, float gray) {
  float coord = saturate(log2(gray * LUT_LOG_SCALE + LUT_LOG_OFFSET) * LUT_LOG_MULTIPLIER + LUT_LOG_BIAS);
  coord = coord * lut_params.x + lut_params.y;
  return lut.SampleLevel(lut_sampler, float3(coord, coord, coord), 0).xyz;
}

float VanillaGrayCurve(Texture3D<float4> lut, SamplerState lut_sampler, float2 lut_params, float gray) {
  return renodx::color::y::from::BT709(SampleLutGray(lut, lut_sampler, lut_params, gray));
}

// untonemapped: linear scene color after exposure and bloom, input of the vanilla grading LUT.
// graded_sdr: vanilla LUT result (tonemap + grade), linear.
float3 ToneMapLut(float3 untonemapped, float3 graded_sdr, Texture3D<float4> lut, SamplerState lut_sampler, float2 lut_params) {
  // Neutral SDR is the vanilla tonemap without the color grade: the LUT gray curve at the pixel luminance.
  // The delta between graded and neutral then isolates the grade, and the HDR tonemapper replaces the vanilla curve.
  const float untonemapped_y = renodx::color::y::from::BT709(untonemapped);
  const float3 neutral_sdr = untonemapped
                             * renodx::math::DivideSafe(VanillaGrayCurve(lut, lut_sampler, lut_params, untonemapped_y), untonemapped_y, 1.f);

  // Anchor PsychoV to the vanilla curve level and local slope (x * V'(x) / V(x)) at mid gray
  const float vanilla_mid_gray_out = VanillaGrayCurve(lut, lut_sampler, lut_params, MID_GRAY);
  const float slope = (VanillaGrayCurve(lut, lut_sampler, lut_params, MID_GRAY * 1.1f)
                       - VanillaGrayCurve(lut, lut_sampler, lut_params, MID_GRAY * 0.9f))
                      / (MID_GRAY * 0.2f);
  const float vanilla_cone = max(0.01f, MID_GRAY * slope / max(vanilla_mid_gray_out, 1e-5f));

  float peak_value = max(1.f, RENODX_PEAK_WHITE_NITS / RENODX_DIFFUSE_WHITE_NITS);
  if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_2) {
    peak_value = renodx::color::correct::Gamma(peak_value, true, 2.2f);
  } else if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_4) {
    peak_value = renodx::color::correct::Gamma(peak_value, true, 2.4f);
  }

  const float3 graded_untonemapped = renodx::draw::ComputeUntonemappedGraded(untonemapped, graded_sdr, neutral_sdr);

  float3 tonemapped = 0.f.xxx;
  const bool input_finite = all((asuint(graded_untonemapped) & 0x7f800000u) != 0x7f800000u);
  const float3 input_lms = mul(renodx::tonemap::psychov::PSYCHO39_BT709_TO_LMS, graded_untonemapped);

  if (input_finite && (renodx::color::yf::from::LMS(input_lms) > 0.f)) {
    tonemapped = renodx::tonemap::psychov::PsychoV39(
        graded_untonemapped,
        peak_value,
        (int)RENODX_PSYCHOV_GAMUT_MODE,
        saturate(RENODX_PSYCHOV_GAMUT_COMPRESSION),
        vanilla_cone * max(0.01f, RENODX_PSYCHOV_CONE_RESPONSE),
        clamp(RENODX_PSYCHOV_COMPRESSION, 0.f, 2.f),
        RENODX_TONE_MAP_EXPOSURE,
        max(0.f, RENODX_PSYCHOV39_FLARE),
        max(RENODX_TONE_MAP_HIGHLIGHTS - 1.f, -0.99f),
        max(RENODX_TONE_MAP_SHADOWS - 1.f, -0.99f),
        max(RENODX_TONE_MAP_CONTRAST - 1.f, -0.99f),
        saturate(RENODX_PSYCHOV39_CONE_BLEACH),
        saturate(RENODX_PSYCHOV39_HUE_CLIP_STRENGTH),
        (int)RENODX_PSYCHOV39_HUE_CLIP_GAMUT,
        1.f,
        float3(MID_GRAY, MID_GRAY, MID_GRAY),
        float3(vanilla_mid_gray_out, vanilla_mid_gray_out, vanilla_mid_gray_out));

    if (any((asuint(tonemapped) & 0x7f800000u) == 0x7f800000u)) {
      tonemapped = 0.f.xxx;
    }

    tonemapped = renodx::color::grade::UserColorGrading(
        tonemapped, 1.f, 1.f, 1.f, 1.f, RENODX_TONE_MAP_SATURATION, RENODX_TONE_MAP_BLOWOUT, 0.f);
  }
  return renodx::draw::RenderIntermediatePass(tonemapped);
}

#endif  // SRC_GAMES_PEOPLEPLAYGROUND_COMMON_HLSLI_
