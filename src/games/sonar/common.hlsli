#ifndef SRC_GAMES_SONAR_COMMON_HLSLI_
#define SRC_GAMES_SONAR_COMMON_HLSLI_

#include "./shared.h"

static const float MID_GRAY = 0.18f;

static const uint VANILLA_TONEMAP_ACES = 0u;
static const uint VANILLA_TONEMAP_NEUTRAL = 1u;

// PPv2 log LUT coordinate (0..1 per axis) to linear scene color, without the LUT builder's contrast.
float3 LutCoordToLinear(float3 coord) {
  return (exp2(13.6054821f * (coord - 0.386036009f)) - 0.0479959995f) * 0.18f;
}

// The vanilla tonemap curves of the two LUT builder variants on neutral gray, transcribed from their shaders.
float VanillaGrayCurve(float gray, uint tonemap) {
  if (tonemap == VANILLA_TONEMAP_ACES) {
    // Unity ACES fit of RRT + ODT. On gray the RRT glow, red modifier and desaturation are no-ops,
    // leaving the rational spline and the ODT dark-to-dim surround gamma.
    const float spline = gray * (278.508514f * gray + 10.7771997f) / (gray * (293.604492f * gray + 88.7121964f) + 80.6889038f);
    return pow(clamp(spline, 0.f, 65504.f), 0.981100023f);
  }
  const float scaled = 1.31338608f * gray;
  const float numerator = scaled * (0.262677222f * gray + 0.0695999935f) + 0.00543999998f;
  const float denominator = scaled * (0.262677222f * gray + 0.289999992f) + 0.0816000104f;
  return max(0.f, (numerator / denominator - 0.0666666627f) * 1.31338608f);
}

float3 ApplyPsychoV35(float3 untonemapped_color, float anchor_out = MID_GRAY, float vanilla_cone = 1.f) {
  float3 tonemapped = 0.f.xxx;

  const bool input_finite = all((asuint(untonemapped_color) & 0x7f800000u) != 0x7f800000u);
  const float3 input_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, untonemapped_color);
  const float3 anchor_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, float3(MID_GRAY, MID_GRAY, MID_GRAY));

  // PsychoV-35 conditioning requires finite input, positive physiological Yf, and positive unweighted LMS cone mean.
  if (input_finite
      && (renodx::color::yf::from::LMS(input_lms) > 0.f)
      && (renodx::tonemap::psychov::psycho35_Mean(input_lms / anchor_lms) > 0.f)) {
    float peak_value = max(1.f, RENODX_PEAK_WHITE_NITS / RENODX_DIFFUSE_WHITE_NITS);
    if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_2) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.2f);
    } else if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_4) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.4f);
    }

    tonemapped = renodx::tonemap::psychov::psychotm_test35(
        untonemapped_color,
        peak_value,
        RENODX_TONE_MAP_EXPOSURE,
        RENODX_TONE_MAP_HIGHLIGHTS,
        RENODX_TONE_MAP_SHADOWS,
        RENODX_TONE_MAP_CONTRAST,
        RENODX_TONE_MAP_SATURATION,
        0.f,
        100.f,
        1.f,
        1.f,
        1,
        vanilla_cone * (max(0.01f, RENODX_PSYCHOV_CONE_RESPONSE)),
        float3(MID_GRAY, MID_GRAY, MID_GRAY),
        float3(anchor_out, anchor_out, anchor_out),
        saturate(RENODX_PSYCHOV_GAMUT_COMPRESSION),
        (int)RENODX_PSYCHOV_GAMUT_MODE,
        1.f,
        clamp(RENODX_PSYCHOV_COMPRESSION, 0.f, 2.f),
        (int)RENODX_PSYCHOV_SOURCE_BOUNDARY,
        true);  // human_gamut_conditioning: the LUT grade delta can push cones negative, test35 conditions and floors them

    if (any((asuint(tonemapped) & 0x7f800000u) == 0x7f800000u)) {
      tonemapped = 0.f.xxx;
    }

    // psychotm_test35 has no blowout input (that slot is a placeholder), so apply it as the dechroma
    tonemapped = renodx::color::grade::UserColorGrading(tonemapped, 1.f, 1.f, 1.f, 1.f, 1.f, RENODX_TONE_MAP_BLOWOUT, 0.f);
  }

  return renodx::draw::RenderIntermediatePass(tonemapped);
}

// ungraded / graded: linear BT.709 scene color of one LUT texel before and after the game's grade.
// Replaces the vanilla tonemap curve with PsychoV-35 anchored to that curve's level and local slope
// (x * V'(x) / V(x)) at mid gray, so mid tones keep the vanilla contrast and highlights extend to peak.
float3 ToneMapGradedLut(float3 ungraded, float3 graded, uint tonemap) {
  const float vanilla_mid_gray_out = VanillaGrayCurve(MID_GRAY, tonemap);
  const float slope = (VanillaGrayCurve(MID_GRAY * 1.1f, tonemap) - VanillaGrayCurve(MID_GRAY * 0.9f, tonemap))
                      / (MID_GRAY * 0.2f);
  const float vanilla_cone = max(0.01f, MID_GRAY * slope / max(vanilla_mid_gray_out, 1e-5f));

  return ApplyPsychoV35(lerp(ungraded, graded, RENODX_COLOR_GRADE_STRENGTH), vanilla_mid_gray_out, vanilla_cone);
}

#endif  // SRC_GAMES_SONAR_COMMON_HLSLI_
