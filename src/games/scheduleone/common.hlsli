#ifndef SRC_GAMES_SCHEDULEONE_COMMON_HLSLI_
#define SRC_GAMES_SCHEDULEONE_COMMON_HLSLI_

#include "./shared.h"

static const float MID_GRAY = 0.18f;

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
        vanilla_cone * max(0.01f, RENODX_PSYCHOV_CONE_RESPONSE),
        float3(MID_GRAY, MID_GRAY, MID_GRAY),
        float3(anchor_out, anchor_out, anchor_out),
        saturate(RENODX_PSYCHOV_GAMUT_COMPRESSION),
        (int)RENODX_PSYCHOV_GAMUT_MODE,
        1.f,
        clamp(RENODX_PSYCHOV_COMPRESSION, 0.f, 2.f),
        (int)RENODX_PSYCHOV_SOURCE_BOUNDARY,
        true);

    if (any((asuint(tonemapped) & 0x7f800000u) == 0x7f800000u)) {
      tonemapped = 0.f.xxx;
    }

    // psychotm_test35 has no blowout input, so apply it as dechroma.
    tonemapped = renodx::color::grade::UserColorGrading(tonemapped, 1.f, 1.f, 1.f, 1.f, 1.f, RENODX_TONE_MAP_BLOWOUT, 0.f);
  }

  return renodx::draw::RenderIntermediatePass(tonemapped);
}

#endif  // SRC_GAMES_SCHEDULEONE_COMMON_HLSLI_
