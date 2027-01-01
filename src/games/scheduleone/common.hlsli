#ifndef SRC_GAMES_SCHEDULEONE_COMMON_HLSLI_
#define SRC_GAMES_SCHEDULEONE_COMMON_HLSLI_

#include "./shared.h"

static const float MID_GRAY = 0.18f;

float3 ApplyPsychoV39(float3 untonemapped_color, float anchor_out = MID_GRAY, float vanilla_cone = 1.f) {
  float3 tonemapped = 0.f.xxx;

  const bool input_finite = all((asuint(untonemapped_color) & 0x7f800000u) != 0x7f800000u);
  const float3 input_lms = mul(renodx::tonemap::psychov::PSYCHO39_BT709_TO_LMS, untonemapped_color);

  if (input_finite && (renodx::color::yf::from::LMS(input_lms) > 0.f)) {
    float peak_value = max(1.f, RENODX_PEAK_WHITE_NITS / RENODX_DIFFUSE_WHITE_NITS);
    if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_2) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.2f);
    } else if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_4) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.4f);
    }

    tonemapped = renodx::tonemap::psychov::PsychoV39(
        untonemapped_color,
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
        float3(anchor_out, anchor_out, anchor_out));

    if (any((asuint(tonemapped) & 0x7f800000u) == 0x7f800000u)) {
      tonemapped = 0.f.xxx;
    }

    tonemapped = renodx::color::grade::UserColorGrading(
        tonemapped, 1.f, 1.f, 1.f, 1.f, RENODX_TONE_MAP_SATURATION, RENODX_TONE_MAP_BLOWOUT, 0.f);
  }

  return renodx::draw::RenderIntermediatePass(tonemapped);
}

#endif  // SRC_GAMES_SCHEDULEONE_COMMON_HLSLI_
