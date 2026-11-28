#ifndef SRC_GAMES_EDITHFINCH_COMMON_HLSLI_
#define SRC_GAMES_EDITHFINCH_COMMON_HLSLI_

#include "./shared.h"

// UE4 CombineLUTs constants, shared by every LUT builder permutation
cbuffer cb0 : register(b0) {
  float4 cb0[41];
}

// 3Dmigoto declarations
#define cmp -

static const float MID_GRAY = 0.18f;

// Vanilla neutral tonemap (legacy or filmic, picked by the game). Returns BT.709 before the SDR clamp.
float3 VanillaToneMap(float3 untonemapped_bt709) {
  float4 r0, r1, r2, r3, r4, r5, r6, r7;
  r1.xyz = untonemapped_bt709;
  [branch]
  if (cb0[26].w == 0.f) {
    r0.x = dot(r1.xyz, cb0[19].xyz);
    r0.y = dot(r1.xyz, cb0[20].xyz);
    r0.z = dot(r1.xyz, cb0[21].xyz);
    r0.w = dot(r1.xyz, cb0[24].xyz);
    r0.w = 1 + r0.w;
    r0.w = rcp(r0.w);
    r2.xyz = cb0[26].xyz * r0.www + cb0[25].xyz;
    r0.xyz = r2.xyz * r0.xyz;
    r0.xyz = max(float3(0, 0, 0), r0.xyz);
    r2.xyz = cb0[22].xxx + -r0.xyz;
    r2.xyz = max(float3(0, 0, 0), r2.xyz);
    r3.xyz = max(cb0[22].zzz, r0.xyz);
    r0.xyz = max(cb0[22].xxx, r0.xyz);
    r0.xyz = min(cb0[22].zzz, r0.xyz);
    r4.xyz = r3.xyz * cb0[23].xxx + cb0[23].yyy;
    r3.xyz = cb0[22].www + r3.xyz;
    r3.xyz = rcp(r3.xyz);
    r5.xyz = cb0[19].www * r2.xyz;
    r2.xyz = cb0[22].yyy + r2.xyz;
    r2.xyz = rcp(r2.xyz);
    r2.xyz = r5.xyz * r2.xyz + cb0[20].www;
    r0.xyz = r0.xyz * cb0[21].www + r2.xyz;
    r0.xyz = r4.xyz * r3.xyz + r0.xyz;
    r0.xyz = float3(-0.00200000009, -0.00200000009, -0.00200000009) + r0.xyz;
    return r0.xyz;
  }
  r0.w = dot(float3(0.439700812, 0.382978052, 0.1773348), r1.xyz);
  r2.y = dot(float3(0.0897923037, 0.813423157, 0.096761629), r1.xyz);
  r2.z = dot(float3(0.0175439864, 0.111544058, 0.870704114), r1.xyz);
  r1.x = min(r2.y, r0.w);
  r1.x = min(r1.x, r2.z);
  r1.y = max(r2.y, r0.w);
  r1.y = max(r1.y, r2.z);
  r1.xyz = max(float3(1.00000001e-10, 1.00000001e-10, 0.00999999978), r1.xyy);
  r1.x = r1.y + -r1.x;
  r1.x = r1.x / r1.z;
  r1.y = cmp(r0.w == r2.y);
  r1.z = cmp(r2.y == r2.z);
  r1.y = r1.z ? r1.y : 0;
  r1.z = r2.y + -r2.z;
  r1.z = 1.73205078 * r1.z;
  r1.w = r0.w * 2 + -r2.y;
  r1.w = r1.w + -r2.z;
  r2.w = min(abs(r1.z), abs(r1.w));
  r3.x = max(abs(r1.z), abs(r1.w));
  r3.x = 1 / r3.x;
  r2.w = r3.x * r2.w;
  r3.x = r2.w * r2.w;
  r3.y = r3.x * 0.0208350997 + -0.0851330012;
  r3.y = r3.x * r3.y + 0.180141002;
  r3.y = r3.x * r3.y + -0.330299497;
  r3.x = r3.x * r3.y + 0.999866009;
  r3.y = r3.x * r2.w;
  r3.z = cmp(abs(r1.w) < abs(r1.z));
  r3.y = r3.y * -2 + 1.57079637;
  r3.y = r3.z ? r3.y : 0;
  r2.w = r2.w * r3.x + r3.y;
  r3.x = cmp(r1.w < -r1.w);
  r3.x = r3.x ? -3.141593 : 0;
  r2.w = r3.x + r2.w;
  r3.x = min(r1.z, r1.w);
  r1.z = max(r1.z, r1.w);
  r1.w = cmp(r3.x < -r3.x);
  r1.z = cmp(r1.z >= -r1.z);
  r1.z = r1.z ? r1.w : 0;
  r1.z = r1.z ? -r2.w : r2.w;
  r1.z = 57.2957802 * r1.z;
  r1.y = r1.y ? 0 : r1.z;
  r1.z = cmp(r1.y < 0);
  r1.w = 360 + r1.y;
  r1.y = r1.z ? r1.w : r1.y;
  r1.y = max(0, r1.y);
  r1.y = min(360, r1.y);
  r1.z = cmp(180 < r1.y);
  r1.w = -360 + r1.y;
  r1.y = r1.z ? r1.w : r1.y;
  r1.y = 0.0148148146 * r1.y;
  r1.y = 1 + -abs(r1.y);
  r1.y = max(0, r1.y);
  r1.z = r1.y * -2 + 3;
  r1.y = r1.y * r1.y;
  r1.y = r1.z * r1.y;
  r1.y = r1.y * r1.y;
  r1.x = r1.y * r1.x;
  r1.y = 0.0299999993 + -r0.w;
  r1.x = r1.x * r1.y;
  r2.x = r1.x * 0.180000007 + r0.w;
  r1.x = dot(float3(1.45143926, -0.236510754, -0.214928567), r2.xyz);
  r1.y = dot(float3(-0.0765537769, 1.17622972, -0.0996759236), r2.xyz);
  r1.z = dot(float3(0.00831614807, -0.00603244966, 0.997716308), r2.xyz);
  r1.xyz = max(float3(0, 0, 0), r1.xyz);
  r0.w = dot(r1.xyz, float3(0.272228718, 0.674081743, 0.0536895171));
  r1.xyz = r1.xyz + -r0.www;
  r1.xyz = r1.xyz * float3(0.959999979, 0.959999979, 0.959999979) + r0.www;
  r2.xy = float2(1, 0.180000007) + cb0[27].ww;
  r0.w = -cb0[27].y + r2.x;
  r1.w = 1 + cb0[28].x;
  r2.x = -cb0[27].z + r1.w;
  r2.z = cmp(0.800000012 < cb0[27].y);
  r3.xy = float2(0.819999993, 1) + -cb0[27].yy;
  r3.xy = r3.xy / cb0[27].xx;
  r2.w = -0.744727492 + r3.x;
  r2.y = r2.y / r0.w;
  r3.x = -1 + r2.y;
  r3.x = 1 + -r3.x;
  r2.y = r2.y / r3.x;
  r2.y = log2(r2.y);
  r2.y = 0.346573591 * r2.y;
  r3.x = r0.w / cb0[27].x;
  r2.y = -r2.y * r3.x + -0.744727492;
  r2.y = r2.z ? r2.w : r2.y;
  r2.z = r3.y + -r2.y;
  r2.w = cb0[27].z / cb0[27].x;
  r2.w = r2.w + -r2.z;
  r1.xyz = log2(r1.xyz);
  r3.xyz = float3(0.30103001, 0.30103001, 0.30103001) * r1.xyz;
  r4.xyz = r1.xyz * float3(0.30103001, 0.30103001, 0.30103001) + r2.zzz;
  r4.xyz = cb0[27].xxx * r4.xyz;
  r2.z = r0.w + r0.w;
  r3.w = -2 * cb0[27].x;
  r0.w = r3.w / r0.w;
  r5.xyz = r1.xyz * float3(0.30103001, 0.30103001, 0.30103001) + -r2.yyy;
  r6.xyz = r5.xyz * r0.www;
  r6.xyz = float3(1.44269502, 1.44269502, 1.44269502) * r6.xyz;
  r6.xyz = exp2(r6.xyz);
  r6.xyz = float3(1, 1, 1) + r6.xyz;
  r6.xyz = r2.zzz / r6.xyz;
  r6.xyz = -cb0[27].www + r6.xyz;
  r0.w = r2.x + r2.x;
  r2.z = cb0[27].x + cb0[27].x;
  r2.x = r2.z / r2.x;
  r1.xyz = r1.xyz * float3(0.30103001, 0.30103001, 0.30103001) + -r2.www;
  r1.xyz = r2.xxx * r1.xyz;
  r1.xyz = float3(1.44269502, 1.44269502, 1.44269502) * r1.xyz;
  r1.xyz = exp2(r1.xyz);
  r1.xyz = float3(1, 1, 1) + r1.xyz;
  r1.xyz = r0.www / r1.xyz;
  r1.xyz = r1.www + -r1.xyz;
  r7.xyz = cmp(r3.xyz < r2.yyy);
  r6.xyz = r7.xyz ? r6.xyz : r4.xyz;
  r3.xyz = cmp(r2.www < r3.xyz);
  r1.xyz = r3.xyz ? r1.xyz : r4.xyz;
  r0.w = r2.w + -r2.y;
  r3.xyz = saturate(r5.xyz / r0.www);
  r0.w = cmp(r2.w < r2.y);
  r2.xyz = float3(1, 1, 1) + -r3.xyz;
  r2.xyz = r0.www ? r2.xyz : r3.xyz;
  r3.xyz = -r2.xyz * float3(2, 2, 2) + float3(3, 3, 3);
  r2.xyz = r2.xyz * r2.xyz;
  r2.xyz = r2.xyz * r3.xyz;
  r1.xyz = r1.xyz + -r6.xyz;
  r1.xyz = r2.xyz * r1.xyz + r6.xyz;
  r0.w = dot(r1.xyz, float3(0.272228718, 0.674081743, 0.0536895171));
  r1.xyz = r1.xyz + -r0.www;
  r1.xyz = r1.xyz * float3(0.930000007, 0.930000007, 0.930000007) + r0.www;
  r2.x = dot(float3(1.70505154, -0.621790707, -0.0832583979), r1.xyz);
  r2.y = dot(float3(-0.130257145, 1.14080286, -0.0105485283), r1.xyz);
  r2.z = dot(float3(-0.0240032747, -0.128968775, 1.15297174), r1.xyz);
  return max(0.f, r2.xyz);
}

// Replaces the vanilla tonemap with PsychoV-35 and keeps the vanilla grade as the delta to its neutral tonemap.
// untonemapped: BT.709 scene input of the vanilla tonemap. graded_sdr / neutral_sdr: vanilla display-linear output with / without the grade.
float4 ToneMapLutOutput(float3 untonemapped, float3 graded_sdr, float3 neutral_sdr) {
  float3 tonemapped = 0.f.xxx;
  const float3 graded_untonemapped = renodx::draw::ComputeUntonemappedGraded(untonemapped, graded_sdr, neutral_sdr);

  // Vanilla tonemap of mid gray +-10%: anchors PsychoV to the game's own mid gray level and local contrast
  const float3 vanilla_gray = VanillaToneMap(MID_GRAY * float3(0.9f, 1.f, 1.1f));
  const float vanilla_cone = max(0.01f, (vanilla_gray.z - vanilla_gray.x) / max(0.2f * vanilla_gray.y, 1e-5f));

  const bool input_finite = all((asuint(graded_untonemapped) & 0x7f800000u) != 0x7f800000u);
  const float3 input_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, graded_untonemapped);
  const float3 anchor_lms = mul(renodx::tonemap::psychov::PSYCHO35_BT709_TO_LMS_MAT, MID_GRAY.xxx);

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
        vanilla_gray.yyy,
        saturate(RENODX_PSYCHOV_GAMUT_COMPRESSION),
        (int)RENODX_PSYCHOV_GAMUT_MODE,
        1.f,
        clamp(RENODX_PSYCHOV_COMPRESSION, 0.f, 2.f),
        (int)RENODX_PSYCHOV_SOURCE_BOUNDARY,
        true);  // human_gamut_conditioning: the grade delta can push cones negative, test35 conditions and floors them

    if (any((asuint(tonemapped) & 0x7f800000u) == 0x7f800000u)) {
      tonemapped = 0.f.xxx;
    }

    // psychotm_test35 has no blowout input (that slot is a placeholder), so apply it as the dechroma
    tonemapped = renodx::color::grade::UserColorGrading(tonemapped, 1.f, 1.f, 1.f, 1.f, 1.f, RENODX_TONE_MAP_BLOWOUT, 0.f);

    // The game renders BT.709 only (no negative scene channels), so saturated colors are pushed toward BT.2020
    // at constant luminance. Components below zero are BT.709 coordinates outside sRGB.
    if (CUSTOM_GAMUT_EXPANSION > 0.f) {
      const float3 bt2020 = renodx::color::bt2020::from::BT709(tonemapped);
      const float luminance_bt2020 = dot(bt2020, float3(0.2627002120112671f, 0.6779980715188708f, 0.0593017164698620f));
      const float source_saturation = saturate(1.f - (renodx::math::Min(tonemapped) / max(renodx::math::Max(tonemapped), 1e-6f)));
      tonemapped = renodx::color::bt709::from::BT2020(
          luminance_bt2020 + ((bt2020 - luminance_bt2020) * (1.f + (CUSTOM_GAMUT_EXPANSION * source_saturation))));
    }
  }

  // The final tonemap pass multiplies the LUT by 1.05

  // The final tonemap pass multiplies the LUT by 1.05
  return float4(renodx::draw::RenderIntermediatePass(tonemapped) / 1.05f, 0.f);
}

#endif  // SRC_GAMES_EDITHFINCH_COMMON_HLSLI_
