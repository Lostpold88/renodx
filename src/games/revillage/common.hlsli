#ifndef SRC_GAMES_REVILLAGE_COMMON_HLSLI_
#define SRC_GAMES_REVILLAGE_COMMON_HLSLI_

#include "./shared.h"

static const float MID_GRAY = 0.18f;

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

/// Identity through anchor to every derivative; then approaches peak
/// monotonically and concave down. Requires anchor < peak and compression_strength >= 1.
#define APPLYANCHORED_CINFINITY_SHOULDER_GENERATOR(T)                                                      \
  T ApplyAnchoredCInfinityShoulder(T color, T peak, T anchor = 0.18f, float compression_strength = 1.5f) { \
    T shoulder_range = peak - anchor;                                                                      \
    T distance_from_anchor = max(color - anchor, (T)0.f);                                                  \
    T flat_weight = exp2(-shoulder_range / (compression_strength * distance_from_anchor));                 \
    T response_denominator = mad(distance_from_anchor, flat_weight, shoulder_range);                       \
    return mad(shoulder_range, distance_from_anchor / response_denominator, color - distance_from_anchor); \
  }

APPLYANCHORED_CINFINITY_SHOULDER_GENERATOR(float)
APPLYANCHORED_CINFINITY_SHOULDER_GENERATOR(float3)
#undef APPLYANCHORED_CINFINITY_SHOULDER_GENERATOR

float ApplyAnchoredCInfinityShoulderMaxChannelScale(float3 color, float peak = 1.f, float anchor = 0.18f, float compression_strength = 1.5f) {
  float max_channel = renodx::math::Max(abs(color));
  if (max_channel <= anchor) return 1.f;
  float compressed_max = ApplyAnchoredCInfinityShoulder(max_channel, peak, anchor, compression_strength);
  return renodx::math::DivideSafe(compressed_max, max_channel, 1.f);
}

float3 RestoreAdaptiveWeightedLMSHue(float3 source_lms, float3 target_lms, float3 adaptive_state_lms) {
  source_lms = max(0.f, source_lms);
  target_lms = max(0.f, target_lms);

  float3 source_relative_weighted = renodx::tonemap::psychov::psycho17_ToAdaptiveRelativeWeightedLMS(source_lms, adaptive_state_lms);
  float3 display_scaled_relative_weighted = renodx::tonemap::psychov::psycho17_ToAdaptiveRelativeWeightedLMS(target_lms, adaptive_state_lms);

  float3 mb_source = renodx::color::macleod_boynton::from::WeightedLMS(source_relative_weighted);
  float3 mb_display_target = renodx::color::macleod_boynton::from::WeightedLMS(display_scaled_relative_weighted);
  float3 mb_adapted_bg = renodx::color::macleod_boynton::from::LMS(1.f);

  float2 source_offset = mb_source.xy - mb_adapted_bg.xy;
  float2 display_target_offset = mb_display_target.xy - mb_adapted_bg.xy;
  float src2 = dot(source_offset, source_offset);
  float display_tgt2 = dot(display_target_offset, display_target_offset);

  if (src2 > 1e-7f && display_tgt2 > 1e-7f) {
    float target_radius = sqrt(display_tgt2);
    float2 source_dir = source_offset * rsqrt(src2);
    float2 display_target_dir = display_target_offset * rsqrt(display_tgt2);
    float2 blended_dir = lerp(display_target_dir, source_dir, 0.5f);
    float blended_len2 = dot(blended_dir, blended_dir);
    blended_dir = (blended_len2 > 1e-7f) ? (blended_dir * rsqrt(blended_len2)) : display_target_dir;
    float3 mb_restored = float3(mb_adapted_bg.xy + blended_dir * target_radius, mb_display_target.z);
    display_scaled_relative_weighted = renodx::color::macleod_boynton::WeightedLMSFromMacleodBoynton(mb_restored);
  }

  return renodx::color::macleod_boynton::UnweighLMS(
      renodx::tonemap::psychov::psycho17_FromAdaptiveRelativeWeightedLMS(display_scaled_relative_weighted, adaptive_state_lms));
}

// Reproduces the removed re7-2r-3r-village mod's exact default look (LMS working space,
// Shadows = 1.6 v4, anchored C-infinity shoulder, AP1 clamp) for A/B comparison.
float3 ApplyOriginalModToneMap(float3 color_bt709) {
  const float3 color_input_bt709 = color_bt709;
  const float peak_ratio = max(1.f, RENODX_PEAK_WHITE_NITS / RENODX_DIFFUSE_WHITE_NITS);

  float3 target_lms;
  if (RENODX_GAMMA_CORRECTION != 0.f) {
    const float3 bt709_white_lms = renodx::color::lms::from::BT709(1.f);
    float3 color_lms_normalized = renodx::color::lms::from::BT709(color_bt709) / bt709_white_lms;
    color_lms_normalized = ApplyGammaCorrection(color_lms_normalized);
    target_lms = color_lms_normalized * bt709_white_lms;
    target_lms = RestoreAdaptiveWeightedLMSHue(
        renodx::color::lms::from::BT709(color_input_bt709),
        target_lms,
        renodx::color::lms::from::BT709(MID_GRAY));
  } else {
    target_lms = renodx::color::lms::from::BT709(color_bt709);
  }

  const float3 bt2020_white_lms = renodx::color::lms::from::BT2020(1.f);
  float3 color_lms_normalized = target_lms / bt2020_white_lms;
  float3 purity_and_hue_source_lms_normalized = ApplyAnchoredCInfinityShoulder(color_lms_normalized, peak_ratio);
  color_lms_normalized = renodx::color::correct::Luminance(
      purity_and_hue_source_lms_normalized,
      renodx::color::yf::from::LMS(purity_and_hue_source_lms_normalized),
      renodx::color::yf::from::LMS(color_lms_normalized));
  float3 color_bt2020 = renodx::color::bt2020::from::LMS(color_lms_normalized * bt2020_white_lms);

  const float y = max(0.f, renodx::color::yf::from::BT2020(color_bt2020));
  const float y_adjusted = renodx::color::grade::Shadows(y, 1.6f, MID_GRAY);
  color_bt2020 *= renodx::math::DivideSafe(y_adjusted, y, 1.f);

  color_bt2020 *= ApplyAnchoredCInfinityShoulderMaxChannelScale(color_bt2020, peak_ratio);
  color_bt709 = renodx::color::bt709::from::BT2020(color_bt2020);
  // Matches GenerateOutput()'s AP1 clamp without the cancelled GammaSafe(true)->GammaSafe(false) round-trip.
  color_bt709 = renodx::color::bt709::clamp::AP1(color_bt709);

  return color_bt709 * (RENODX_DIFFUSE_WHITE_NITS / RENODX_GRAPHICS_WHITE_NITS);
}

// Maps linear scene HDR into display-referred linear light (diffuse white = 1.0, before gamma correction
// and UI-white scaling) so the game's 3D LUTs can run directly on the PsychoV-35 output via a reversible bridge.
float3 ApplyPsychoV35Core(float3 untonemapped, float anchor_out, float vanilla_cone) {
  float3 tonemapped = 0.f.xxx;

  const bool input_finite = all((asuint(untonemapped) & 0x7f800000u) != 0x7f800000u);
  const float3 input_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, untonemapped);
  const float3 anchor_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, MID_GRAY.xxx);

  if (input_finite
      && (renodx::color::yf::from::LMS(input_lms) > 0.f)
      && (renodx::tonemap::psychov::psycho35_Mean(input_lms / anchor_lms) > 0.f)) {
    // Match the peak target to the inverse of ApplyGammaCorrection, which runs after the LUT bridge.
    float peak_value = max(1.f, RENODX_PEAK_WHITE_NITS / RENODX_DIFFUSE_WHITE_NITS);
    if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_2) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.2f);
    } else if (RENODX_GAMMA_CORRECTION == renodx::draw::GAMMA_CORRECTION_GAMMA_2_4) {
      peak_value = renodx::color::correct::Gamma(peak_value, true, 2.4f);
    }

    tonemapped = renodx::tonemap::psychov::psychotm_test35(
        untonemapped,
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
  }

  return tonemapped;
}

#endif  // SRC_GAMES_REVILLAGE_COMMON_HLSLI_
