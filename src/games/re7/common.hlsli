#ifndef SRC_GAMES_RE7_COMMON_HLSLI_
#define SRC_GAMES_RE7_COMMON_HLSLI_

#include "./shared.h"

static const float MID_GRAY = 0.18f;

float3 VanillaReinhard(float3 color, float tonemap_range) {
  float max_channel = max(max(color.r, color.g), color.b);
  if (isfinite(max_channel)) {
    return color / ((tonemap_range * max_channel) + 1.f);
  }
  return 1.f.xxx;
}

float3 CompensateGradingZeroInputOffset(
    float3 graded,
    float3 source,
    float3 grading_zero_output,
    float half_weight_stops) {
  const float common_offset = max(renodx::math::Min(grading_zero_output), 0.f);
  const float3 channel_residual = grading_zero_output - common_offset;

  const float source_magnitude = sqrt(dot(source, source) / 3.f);
  const float source_to_common_offset = renodx::math::DivideSafe(source_magnitude, common_offset, 0.f);
  const float source_half_weight_units = source_to_common_offset * exp2(half_weight_stops);
  const float source_release_denominator = 1.f + 0.5f * source_half_weight_units * (1.f + source_half_weight_units);

  const float common_offset_squared_magnitude = 3.f * common_offset * common_offset;
  const float compensation_weight = renodx::math::DivideSafe(
      common_offset_squared_magnitude,
      source_release_denominator
          * (common_offset_squared_magnitude + dot(channel_residual, channel_residual)),
      0.f);

  const float removable_common_offset = max(renodx::math::Min(graded - source), 0.f);
  const float offset_compensation = min(common_offset * compensation_weight, removable_common_offset);

  return graded - offset_compensation;
}

float3 ApplyGammaCorrection(float3 color) {
  if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_2) {
    return renodx::color::correct::GammaSafe(color, false, 2.2f);
  }
  if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_4) {
    return renodx::color::correct::GammaSafe(color, false, 2.4f);
  }
  return color;
}

float3 ApplyPsychoV35(float3 untonemapped, float3 graded_sdr, float3 neutral_sdr, float tonemap_range) {
  if (RENODX_PEAK_WHITE_NITS <= 0.f || RENODX_TONE_MAP_TYPE == 0.f) {
    return graded_sdr;
  }

  float3 tonemapped = 0.f.xxx;
  const float3 graded_untonemapped = renodx::draw::ComputeUntonemappedGraded(untonemapped, graded_sdr, neutral_sdr);

  // Analytic mid-gray anchor and cone slope for RE7's max-channel Reinhard: V(x) = x / (1 + r * x).
  const float r = max(0.f, tonemap_range);
  const float anchor_denom = 1.f + (r * MID_GRAY);
  const float anchor_out = MID_GRAY / anchor_denom;
  const float vanilla_cone = 1.f / anchor_denom;

  const bool input_finite = all((asuint(graded_untonemapped) & 0x7f800000u) != 0x7f800000u);
  const float3 input_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, graded_untonemapped);
  const float3 anchor_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, MID_GRAY.xxx);

  if (input_finite
      && (renodx::color::yf::from::LMS(input_lms) > 0.f)
      && (renodx::tonemap::psychov::psycho35_Mean(input_lms / anchor_lms) > 0.f)) {
    // ApplyGammaCorrection runs below before scaling by diffuse/graphics so UI Brightness never leaks into the scene.
    float peak_value = max(1.f, RENODX_PEAK_WHITE_NITS / RENODX_DIFFUSE_WHITE_NITS);
    if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_2) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.2f);
    } else if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_4) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.4f);
    }

    tonemapped = renodx::tonemap::psychov::psychotm_test35(
        graded_untonemapped,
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
        MID_GRAY.xxx,
        anchor_out.xxx,
        saturate(RENODX_PSYCHOV_GAMUT_COMPRESSION),
        (int)RENODX_PSYCHOV_GAMUT_MODE,
        1.f,
        clamp(RENODX_PSYCHOV_COMPRESSION, 0.f, 2.f),
        (int)RENODX_PSYCHOV_SOURCE_BOUNDARY,
        true);

    if (any((asuint(tonemapped) & 0x7f800000u) == 0x7f800000u)) {
      tonemapped = 0.f.xxx;
    }

    // psychotm_test35 has no blowout slot, so apply it as dechroma.
    tonemapped = renodx::color::grade::UserColorGrading(tonemapped, 1.f, 1.f, 1.f, 1.f, 1.f, RENODX_TONE_MAP_BLOWOUT, 0.f);

    // RE7 renders BT.709 only (no negative scene channels), so expand saturated colors toward BT.2020 at constant luminance.
    if (CUSTOM_GAMUT_EXPANSION > 0.f) {
      const float3 bt2020 = renodx::color::bt2020::from::BT709(tonemapped);
      const float luminance_bt2020 = dot(bt2020, float3(0.2627002120112671f, 0.6779980715188708f, 0.0593017164698620f));
      const float source_saturation = saturate(1.f - (renodx::math::Min(tonemapped) / max(renodx::math::Max(tonemapped), 1e-6f)));
      tonemapped = renodx::color::bt709::from::BT2020(
          luminance_bt2020 + ((bt2020 - luminance_bt2020) * (1.f + (CUSTOM_GAMUT_EXPANSION * source_saturation))));
    }

    tonemapped = ApplyGammaCorrection(tonemapped);
  }

  return tonemapped * (RENODX_DIFFUSE_WHITE_NITS / RENODX_GRAPHICS_WHITE_NITS);
}

#endif  // SRC_GAMES_RE7_COMMON_HLSLI_
