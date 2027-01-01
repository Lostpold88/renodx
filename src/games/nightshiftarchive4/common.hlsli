#ifndef SRC_NIGHTSHIFTARCHIVE4_COMMON_HLSLI_
#define SRC_NIGHTSHIFTARCHIVE4_COMMON_HLSLI_

#include "./shared.h"

namespace nsa4 {

// Unity URP HDR output color space codes (cb0[430].x in LutBuilderHdr, cb0[0].x in UberPost):
//   0 = BT.709 / sRGB primaries (D65)
//   1 = BT.2020 primaries (D65)
//   2 = Display P3 primaries (D65)
float GetRelativeLuminance(float3 color, int color_space) {
  if (color_space == 1) {
    return dot(color, renodx::color::BT2020_TO_XYZ_MAT[1]);
  }
  if (color_space == 2) {
    return dot(color, float3(0.2289746f, 0.6917385f, 0.0792869f));
  }
  return dot(color, renodx::color::BT709_TO_XYZ_MAT[1]);
}

float3 ToBT709(float3 color, int color_space) {
  if (color_space == 1) {
    return renodx::color::bt709::from::BT2020(color);
  }
  if (color_space == 2) {
    return float3(
        dot(color, float3(1.2249401f, -0.2249404f, 0.0f)),
        dot(color, float3(-0.0420569f, 1.0420571f, 0.0f)),
        dot(color, float3(-0.0196376f, -0.0786361f, 1.0982735f)));
  }
  return color;
}

float3 FromBT709(float3 color, int color_space) {
  if (color_space == 1) {
    return renodx::color::bt2020::from::BT709(color);
  }
  if (color_space == 2) {
    return float3(
        dot(color, float3(0.8224621f, 0.1775380f, 0.0f)),
        dot(color, float3(0.0331941f, 0.9668058f, 0.0f)),
        dot(color, float3(0.0170827f, 0.0723974f, 0.9105199f)));
  }
  return color;
}

// Smoothly repairs the severe blue highlight skew and non-monotonic R/G drop baked into
// Unity's HDR LUT when strong cool/blue grading precedes HDR tonemapping.
// Leaves shadows and midtones (luminance <= 1.25x diffuse white) untouched.
float3 FixHighlightSkew(float3 color, int color_space, float strength) {
  if (strength <= 0.f) {
    return color;
  }
  float y = max(GetRelativeLuminance(color, color_space), 0.f);
  float excess = max(y - 1.25f, 0.f);
  float blend = (excess / (excess + 4.f)) * saturate(strength);
  return lerp(color, y.xxx, blend);
}

// Custom HDR display mapping for LutBuilderHdr (0x45BD96E3).
// Input: linear scene-graded RGB in target display primaries (1.0 = diffuse white).
// Output: linear display-referred RGB in target display primaries, scaled to nits.
float3 MapHdrLutOutput(float3 color_relative, int color_space) {
  float diffuse_nits = max(RENODX_DIFFUSE_WHITE_NITS, 48.f);
  float peak_nits = max(RENODX_PEAK_WHITE_NITS, diffuse_nits);

  if (RENODX_TONE_MAP_TYPE == 1.f) {
    return max(color_relative, 0.f) * diffuse_nits;
  }

  float3 working = FixHighlightSkew(color_relative, color_space, shader_injection.custom_highlight_fix);

  float3 bt709 = ToBT709(working, color_space);
  bt709 = renodx::color::grade::UserColorGrading(
      bt709,
      RENODX_TONE_MAP_EXPOSURE,
      RENODX_TONE_MAP_HIGHLIGHTS,
      RENODX_TONE_MAP_SHADOWS,
      RENODX_TONE_MAP_CONTRAST,
      RENODX_TONE_MAP_SATURATION,
      0.f,
      0.f,
      bt709);

  if (RENODX_TONE_MAP_FLARE > 0.f) {
    float y = max(renodx::color::y::from::BT709(bt709), 0.f);
    bt709 = renodx::color::correct::Luminance(bt709, y, renodx::color::grade::Contrast(y, 1.f + RENODX_TONE_MAP_FLARE));
  }

  float3 mapped_in_target = FromBT709(bt709, color_space);
  mapped_in_target = max(mapped_in_target, 0.f);

  float peak_ratio = peak_nits / diffuse_nits;
  mapped_in_target = renodx::tonemap::neutwo::MaxChannel(mapped_in_target, peak_ratio);

  if (RENODX_TONE_MAP_HIGHLIGHT_SATURATION != 1.f) {
    float y = max(GetRelativeLuminance(mapped_in_target, color_space), 0.f);
    float hi = saturate((y - 1.f) / max(peak_ratio - 1.f, 0.5f));
    float sat_scale = lerp(1.f, RENODX_TONE_MAP_HIGHLIGHT_SATURATION, hi);
    mapped_in_target = max(lerp(y.xxx, mapped_in_target, sat_scale), 0.f);
  }

  return clamp(mapped_in_target * diffuse_nits, 0.f, peak_nits);
}

// Perceptual PQ-domain posterization + ordered dither replacement for RetroVHS (0x27C4DEB0).
// Preserves dark horror near-black gradations instead of jumping straight from 0.0 to ~0.1045 nits.
float3 ApplyRetroPosterizePq(float3 linear_nits, float vanilla_levels, float dither_offset) {
  float levels = max(vanilla_levels * 4.f, 128.f);
  float3 pq = renodx::color::pq::EncodeSafe(max(linear_nits, 0.f), 10000.f);
  pq = max(floor(pq * levels + dither_offset + 0.5f), 0.f) / levels;
  return renodx::color::pq::DecodeSafe(pq, 10000.f);
}

}  // namespace nsa4

#endif  // SRC_NIGHTSHIFTARCHIVE4_COMMON_HLSLI_
