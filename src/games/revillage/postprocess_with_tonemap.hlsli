#ifndef SRC_GAMES_REVILLAGE_POSTPROCESS_WITH_TONEMAP_HLSLI_
#define SRC_GAMES_REVILLAGE_POSTPROCESS_WITH_TONEMAP_HLSLI_

#include "./common.hlsli"

#ifndef REVILLAGE_HAS_VIGNETTE
#define REVILLAGE_HAS_VIGNETTE 1
#endif

struct RadialBlurComputeResult {
  float computeAlpha;
};

Texture2D<float> ReadonlyDepth : register(t0);
Texture2D<float4> RE_POSTPROCESS_Color : register(t1);
Texture2D<float> tFilterTempMap1 : register(t2);
Texture3D<float> tVolumeMap : register(t3);
StructuredBuffer<RadialBlurComputeResult> ComputeResultSRV : register(t4);
Texture3D<float4> tTextureMap0 : register(t5);
Texture3D<float4> tTextureMap1 : register(t6);
Texture3D<float4> tTextureMap2 : register(t7);
Texture2D<float4> ImagePlameBase : register(t8);
Texture2D<float> ImagePlameAlpha : register(t9);

cbuffer SceneInfo : register(b0) {
  float4 viewProjMat[4] : packoffset(c000.x);
  float4 transposeViewMat[3] : packoffset(c004.x);
  float4 transposeViewInvMat[3] : packoffset(c007.x);
  float4 projElement[2] : packoffset(c010.x);
  float4 projInvElements[2] : packoffset(c012.x);
  float4 viewProjInvMat[4] : packoffset(c014.x);
  float4 prevViewProjMat[4] : packoffset(c018.x);
  float3 ZToLinear : packoffset(c022.x);
  float subdivisionLevel : packoffset(c022.w);
  float2 screenSize : packoffset(c023.x);
  float2 screenInverseSize : packoffset(c023.z);
  float2 cullingHelper : packoffset(c024.x);
  float cameraNearPlane : packoffset(c024.z);
  float cameraFarPlane : packoffset(c024.w);
  float4 viewFrustum[6] : packoffset(c025.x);
  float4 clipplane : packoffset(c031.x);
  float2 vrsVelocityThreshold : packoffset(c032.x);
  uint2 SceneInfo_Reserve : packoffset(c032.z);
};

#if REVILLAGE_HAS_VIGNETTE
cbuffer CameraKerare : register(b1) {
  float kerare_scale : packoffset(c000.x);
  float kerare_offset : packoffset(c000.y);
  float kerare_brightness : packoffset(c000.z);
};
#define REVILLAGE_CB_TONEMAP  b2
#define REVILLAGE_CB_HAZE     b3
#define REVILLAGE_CB_LENS     b4
#define REVILLAGE_CB_PANINI   b5
#define REVILLAGE_CB_RADIAL   b6
#define REVILLAGE_CB_GRAIN    b7
#define REVILLAGE_CB_LUT      b8
#define REVILLAGE_CB_CVD      b9
#define REVILLAGE_CB_IMGPLANE b10
#define REVILLAGE_CB_CTRL     b11
#else
#define REVILLAGE_CB_TONEMAP  b1
#define REVILLAGE_CB_HAZE     b2
#define REVILLAGE_CB_LENS     b3
#define REVILLAGE_CB_PANINI   b4
#define REVILLAGE_CB_RADIAL   b5
#define REVILLAGE_CB_GRAIN    b6
#define REVILLAGE_CB_LUT      b7
#define REVILLAGE_CB_CVD      b8
#define REVILLAGE_CB_IMGPLANE b9
#define REVILLAGE_CB_CTRL     b10
#endif

cbuffer TonemapParam : register(REVILLAGE_CB_TONEMAP) {
  float contrast : packoffset(c000.x);
  float linearBegin : packoffset(c000.y);
  float linearLength : packoffset(c000.z);
  float toe : packoffset(c000.w);
  float maxNit : packoffset(c001.x);
  float linearStart : packoffset(c001.y);
  float displayMaxNitSubContrastFactor : packoffset(c001.z);
  float contrastFactor : packoffset(c001.w);
  float mulLinearStartContrastFactor : packoffset(c002.x);
  float invLinearBegin : packoffset(c002.y);
  float madLinearStartContrastFactor : packoffset(c002.z);
};

cbuffer CBHazeFilterParams : register(REVILLAGE_CB_HAZE) {
  float fHazeFilterStart : packoffset(c000.x);
  float fHazeFilterInverseRange : packoffset(c000.y);
  float fHazeFilterHeightStart : packoffset(c000.z);
  float fHazeFilterHeightInverseRange : packoffset(c000.w);
  float4 fHazeFilterUVWOffset : packoffset(c001.x);
  float fHazeFilterScale : packoffset(c002.x);
  float fHazeFilterBorder : packoffset(c002.y);
  float fHazeFilterBorderFade : packoffset(c002.z);
  float fHazeFilterDepthDiffBias : packoffset(c002.w);
  uint fHazeFilterAttribute : packoffset(c003.x);
  uint fHazeFilterReserved[3] : packoffset(c004.x);
};

cbuffer LensDistortionParam : register(REVILLAGE_CB_LENS) {
  float fDistortionCoef : packoffset(c000.x);
  float fRefraction : packoffset(c000.y);
  uint aberrationEnable : packoffset(c000.z);
  uint distortionType : packoffset(c000.w);
  float fCorrectCoef : packoffset(c001.x);
  uint reserve1 : packoffset(c001.y);
  uint reserve2 : packoffset(c001.z);
  uint reserve3 : packoffset(c001.w);
};

cbuffer PaniniProjectionParam : register(REVILLAGE_CB_PANINI) {
  float4 fOptimizedParam : packoffset(c000.x);
};

cbuffer RadialBlurRenderParam : register(REVILLAGE_CB_RADIAL) {
  float4 cbRadialColor : packoffset(c000.x);
  float2 cbRadialScreenPos : packoffset(c001.x);
  float2 cbRadialMaskSmoothstep : packoffset(c001.z);
  float2 cbRadialMaskRate : packoffset(c002.x);
  float cbRadialBlurPower : packoffset(c002.z);
  float cbRadialSharpRange : packoffset(c002.w);
  uint cbRadialBlurFlags : packoffset(c003.x);
  float cbRadialReserve0 : packoffset(c003.y);
  float cbRadialReserve1 : packoffset(c003.z);
  float cbRadialReserve2 : packoffset(c003.w);
};

cbuffer FilmGrainParam : register(REVILLAGE_CB_GRAIN) {
  float2 fNoisePower : packoffset(c000.x);
  float2 fNoiseUVOffset : packoffset(c000.z);
  float fNoiseDensity : packoffset(c001.x);
  float fNoiseContrast : packoffset(c001.y);
  float fBlendRate : packoffset(c001.z);
  float fReverseNoiseSize : packoffset(c001.w);
};

cbuffer ColorCorrectTexture : register(REVILLAGE_CB_LUT) {
  float fTextureSize : packoffset(c000.x);
  float fTextureBlendRate : packoffset(c000.y);
  float fTextureBlendRate2 : packoffset(c000.z);
  float fTextureInverseSize : packoffset(c000.w);
  float4 fColorMatrix[4] : packoffset(c001.x);
};

cbuffer ColorDeficientTable : register(REVILLAGE_CB_CVD) {
  float4 cvdR : packoffset(c000.x);
  float4 cvdG : packoffset(c001.x);
  float4 cvdB : packoffset(c002.x);
};

cbuffer ImagePlaneParam : register(REVILLAGE_CB_IMGPLANE) {
  float4 ColorParam : packoffset(c000.x);
  float Levels_Rate : packoffset(c001.x);
  float Levels_Range : packoffset(c001.y);
  uint Blend_Type : packoffset(c001.z);
};

cbuffer CBControl : register(REVILLAGE_CB_CTRL) {
  uint cPassEnabled : packoffset(c000.x);
};

SamplerState PointClamp : register(s0);
SamplerState BilinearWrap : register(s1);
SamplerState BilinearClamp : register(s2);
SamplerState BilinearBorder : register(s3);
SamplerState TrilinearClamp : register(s4);

float3 VanillaTonemap(float3 color, bool extended_original_mod) {
  const float active_toe = extended_original_mod ? 0.95f : toe;
  const float active_max_nit = extended_original_mod ? renodx::math::FLT16_MAX : maxNit;
  const float active_linear_start = extended_original_mod ? renodx::math::FLT16_MAX : linearStart;

  float3 t = max(0.0f, invLinearBegin * color);
  float3 w_toe = float3(
      (color.x >= linearBegin) ? 0.0f : (1.0f - ((t.x * t.x) * (3.0f - (t.x * 2.0f)))),
      (color.y >= linearBegin) ? 0.0f : (1.0f - ((t.y * t.y) * (3.0f - (t.y * 2.0f)))),
      (color.z >= linearBegin) ? 0.0f : (1.0f - ((t.z * t.z) * (3.0f - (t.z * 2.0f)))));
  float3 w_shoulder = float3(
      (color.x < active_linear_start) ? 0.0f : 1.0f,
      (color.y < active_linear_start) ? 0.0f : 1.0f,
      (color.z < active_linear_start) ? 0.0f : 1.0f);
  float3 linear_part = (contrast * color) + madLinearStartContrastFactor;
  // Select before multiplying so extreme out-of-range highlights cannot trigger Inf * 0 = NaN.
  float3 toe_part = float3(
      (color.x < linearBegin && t.x > 0.0f) ? (pow(t.x, active_toe) * linearBegin * w_toe.x) : 0.0f,
      (color.y < linearBegin && t.y > 0.0f) ? (pow(t.y, active_toe) * linearBegin * w_toe.y) : 0.0f,
      (color.z < linearBegin && t.z > 0.0f) ? (pow(t.z, active_toe) * linearBegin * w_toe.z) : 0.0f);
  float3 shoulder_part = float3(
      (color.x >= active_linear_start) ? (active_max_nit - (exp2((contrastFactor * color.x) + mulLinearStartContrastFactor) * displayMaxNitSubContrastFactor)) : 0.0f,
      (color.y >= active_linear_start) ? (active_max_nit - (exp2((contrastFactor * color.y) + mulLinearStartContrastFactor) * displayMaxNitSubContrastFactor)) : 0.0f,
      (color.z >= active_linear_start) ? (active_max_nit - (exp2((contrastFactor * color.z) + mulLinearStartContrastFactor) * displayMaxNitSubContrastFactor)) : 0.0f);
  return (linear_part * ((1.0f - w_shoulder) - w_toe)) + toe_part + shoulder_part;
}

void ComputeVanillaAnchor(out float anchor_out, out float vanilla_cone) {
  anchor_out = MID_GRAY;
  vanilla_cone = 1.0f;

  const float x = MID_GRAY;
  float v = 0.0f;
  float dv = 0.0f;

  if (x < linearBegin) {
    const float u = saturate(invLinearBegin * x);
    const float w = 1.0f - ((u * u) * (3.0f - (2.0f * u)));
    const float dw_dx = (-6.0f * u * (1.0f - u)) * invLinearBegin;
    const float u_safe = max(u, 1e-6f);
    const float toe_val = pow(u_safe, toe) * linearBegin;
    const float toe_dv = toe * pow(u_safe, toe - 1.0f);
    const float lin_val = (contrast * x) + madLinearStartContrastFactor;
    v = lerp(lin_val, toe_val, w);
    dv = lerp(contrast, toe_dv, w) + ((toe_val - lin_val) * dw_dx);
  } else if (x < linearStart) {
    v = (contrast * x) + madLinearStartContrastFactor;
    dv = contrast;
  } else {
    const float e = exp2((contrastFactor * x) + mulLinearStartContrastFactor) * displayMaxNitSubContrastFactor;
    v = maxNit - e;
    dv = -0.6931471805599453f * contrastFactor * e;
  }

  if (isfinite(v) && isfinite(dv) && v > 1e-4f && dv > 0.0f) {
    anchor_out = v;
    vanilla_cone = clamp(renodx::math::DivideSafe(x * dv, v, 1.0f), 0.1f, 4.0f);
  }
}

float2 ComputeHazeUV(float2 uv, float2 center_offset) {
  bool use_depth = (fHazeFilterAttribute & 2) != 0;
  float mask_sample = tFilterTempMap1.Sample(BilinearWrap, uv);
  float haze_mask = 0.0f;
  float center_depth = 0.0f;

  if (use_depth) {
    center_depth = ReadonlyDepth.SampleLevel(PointClamp, uv, 0.0f);
    float ndc_x = (uv.x * 2.0f) - 1.0f;
    float ndc_y = 1.0f - (uv.y * 2.0f);
    float inv_w = 1.0f / (mad(center_depth, viewProjInvMat[2].w, mad(ndc_y, viewProjInvMat[1].w, ndc_x * viewProjInvMat[0].w)) + viewProjInvMat[3].w);
    float world_y = inv_w * (mad(center_depth, viewProjInvMat[2].y, mad(ndc_y, viewProjInvMat[1].y, ndc_x * viewProjInvMat[0].y)) + viewProjInvMat[3].y);
    float dx = (inv_w * (mad(center_depth, viewProjInvMat[2].x, mad(ndc_y, viewProjInvMat[1].x, ndc_x * viewProjInvMat[0].x)) + viewProjInvMat[3].x)) - transposeViewInvMat[0].w;
    float dy = world_y - transposeViewInvMat[1].w;
    float dz = (inv_w * (mad(center_depth, viewProjInvMat[2].z, mad(ndc_y, viewProjInvMat[1].z, ndc_x * viewProjInvMat[0].z)) + viewProjInvMat[3].z)) - transposeViewInvMat[2].w;
    float dist = sqrt((dy * dy) + (dx * dx) + (dz * dz));
    haze_mask = saturate(mask_sample * max((dist - fHazeFilterStart) * fHazeFilterInverseRange, (world_y - fHazeFilterHeightStart) * fHazeFilterHeightInverseRange));
  } else {
    haze_mask = ((fHazeFilterAttribute & 1) != 0) ? (1.0f - mask_sample) : mask_sample;
  }

  float neg_v = -uv.y;
  float3 uvw = fHazeFilterUVWOffset.w * float3(
      mad(-1.0f, transposeViewInvMat[0].z, mad(neg_v, transposeViewInvMat[0].y, transposeViewInvMat[0].x * uv.x)),
      mad(-1.0f, transposeViewInvMat[1].z, mad(neg_v, transposeViewInvMat[1].y, transposeViewInvMat[1].x * uv.x)),
      mad(-1.0f, transposeViewInvMat[2].z, mad(neg_v, transposeViewInvMat[2].y, transposeViewInvMat[2].x * uv.x)));

  float n0 = tVolumeMap.Sample(BilinearWrap, uvw + fHazeFilterUVWOffset.xyz);
  float n1 = tVolumeMap.Sample(BilinearWrap, (uvw * 2.0f) + fHazeFilterUVWOffset.xyz);
  float n2 = tVolumeMap.Sample(BilinearWrap, (uvw * 4.0f) + fHazeFilterUVWOffset.xyz);
  float n3 = tVolumeMap.Sample(BilinearWrap, (uvw * 8.0f) + fHazeFilterUVWOffset.xyz);
  float3 uvw_offset_b = fHazeFilterUVWOffset.xyz + 0.5f;
  float m0 = tVolumeMap.Sample(BilinearWrap, uvw + uvw_offset_b);
  float m1 = tVolumeMap.Sample(BilinearWrap, (uvw * 2.0f) + uvw_offset_b);
  float m2 = tVolumeMap.Sample(BilinearWrap, (uvw * 4.0f) + uvw_offset_b);
  float m3 = tVolumeMap.Sample(BilinearWrap, (uvw * 8.0f) + uvw_offset_b);

  float2 offset = float2(
      ((((((n1 * 0.25f) + (n0 * 0.5f)) + (n2 * 0.125f)) + (n3 * 0.0625f)) * 2.0f) - 1.0f),
      ((((((m1 * 0.25f) + (m0 * 0.5f)) + (m2 * 0.125f)) + (m3 * 0.0625f)) * 2.0f) - 1.0f)) * (haze_mask * fHazeFilterScale);

  if ((fHazeFilterAttribute & 4) != 0) {
    float inv_border = 0.5f / fHazeFilterBorder;
    float fade = saturate(max(
        (inv_border * min(max(abs(center_offset.x) - fHazeFilterBorder, 0.0f), 1.0f)) * fHazeFilterBorderFade,
        (inv_border * min(max(abs(center_offset.y) - fHazeFilterBorder, 0.0f), 1.0f)) * fHazeFilterBorderFade));
    offset -= fade * offset;
  }

  if (use_depth) {
    float offset_depth = ReadonlyDepth.Sample(BilinearWrap, uv + offset);
    if ((offset_depth - center_depth) < fHazeFilterDepthDiffBias) {
      offset = 0.0f.xx;
    }
  }

  return uv + offset;
}

float3 SampleREVillageLUTs(float3 color_input) {
  float3 lut_uv = (renodx::color::srgb::EncodeSafe(color_input) * (1.0f - fTextureInverseSize)) + (fTextureInverseSize * 0.5f);
  float3 lut_rgb = tTextureMap0.SampleLevel(TrilinearClamp, lut_uv, 0.0f).rgb;
  [branch]
  if (fTextureBlendRate > 0.0f) {
    float3 lut1_rgb = tTextureMap1.SampleLevel(TrilinearClamp, lut_uv, 0.0f).rgb;
    lut_rgb = lerp(lut_rgb, lut1_rgb, fTextureBlendRate);
  }
  if (fTextureBlendRate2 > 0.0f) {
    float3 lut2_uv = renodx::color::srgb::EncodeSafe(lut_rgb);
    float3 lut2_rgb = tTextureMap2.SampleLevel(TrilinearClamp, lut2_uv, 0.0f).rgb;
    lut_rgb = lerp(lut_rgb, lut2_rgb, fTextureBlendRate2);
  }
  return lut_rgb;
}

float4 main(
  noperspective float4 SV_Position : SV_Position,
  linear float4 Kerare : Kerare,
  linear float Exposure : Exposure
) : SV_Target {
  bool lens_enabled = (cPassEnabled & 1) != 0;
  bool use_barrel = lens_enabled && (distortionType == 0);
  bool use_panini = lens_enabled && (distortionType == 1);
  bool use_haze = (cPassEnabled & 64) != 0;
  bool use_psychov35 = (RENODX_PEAK_WHITE_NITS > 0.f) && (RENODX_TONE_MAP_TYPE == RENODX_TONE_MAP_TYPE_PSYCHOV35);
  bool use_original_mod = (RENODX_PEAK_WHITE_NITS > 0.f) && (RENODX_TONE_MAP_TYPE == RENODX_TONE_MAP_TYPE_ORIGINAL_MOD);

#if REVILLAGE_HAS_VIGNETTE
  float3 kerare_dir = Kerare.xyz / Kerare.w;
  float cos_theta = abs(rsqrt(dot(kerare_dir, kerare_dir)) * kerare_dir.z);
  float cos2 = cos_theta * cos_theta;
  float vignette = saturate(((cos2 * cos2) * (1.0f - saturate((kerare_scale * cos_theta) + kerare_offset))) + kerare_brightness);
  if (use_psychov35) {
    vignette = lerp(1.0f, vignette, CUSTOM_VIGNETTE);
  }
  float exposure_vignette = vignette * Exposure;
#else
  float exposure_vignette = Exposure;
#endif

  float3 untonemapped = 1.0f.xxx;
  float dist_coef = 0.0f;
  float4 panini_param = 0.0f.xxxx;
  float correct_coef = 1.0f;

  if (use_barrel) {
    float2 centered = (SV_Position.xy * screenInverseSize) - 0.5f;
    float r2 = dot(centered, centered);
    float warp = ((r2 * fDistortionCoef) + 1.0f) * fCorrectCoef;
    float2 warped = warp * centered;
    float2 uv = warped + 0.5f;
    if (aberrationEnable == 0) {
      if (use_haze) {
        uv = ComputeHazeUV(uv, warped);
      }
      untonemapped = RE_POSTPROCESS_Color.Sample(BilinearClamp, uv).rgb * exposure_vignette;
    } else {
      float r2_g = r2 + fRefraction;
      float warp_g = (r2_g * fDistortionCoef) + 1.0f;
      float warp_b = ((r2_g + fRefraction) * fDistortionCoef) + 1.0f;
      float2 scaled = centered * fCorrectCoef;
      float3 sample_r = RE_POSTPROCESS_Color.Sample(BilinearClamp, uv).rgb * exposure_vignette;
      float3 sample_g = RE_POSTPROCESS_Color.Sample(BilinearClamp, (scaled * warp_g) + 0.5f).rgb * exposure_vignette;
      float3 sample_b = RE_POSTPROCESS_Color.Sample(BilinearClamp, (scaled * warp_b) + 0.5f).rgb * exposure_vignette;
      untonemapped = float3(sample_r.r, sample_g.g, sample_b.b);
    }
    dist_coef = fDistortionCoef;
    correct_coef = fCorrectCoef;
  } else if (use_panini) {
    float x = (SV_Position.x * 2.0f * screenInverseSize.x) - 1.0f;
    float y = (SV_Position.y * 2.0f * screenInverseSize.y) - 1.0f;
    float h = sqrt((x * x) + 1.0f);
    float inv_h = 1.0f / h;
    float s = (h * fOptimizedParam.z) * (inv_h + fOptimizedParam.x);
    float half_w = fOptimizedParam.w * 0.5f;
    float2 warped = float2(
        half_w * x * s,
        half_w * y * (((inv_h - 1.0f) * fOptimizedParam.y) + 1.0f) * s);
    float2 uv = warped + 0.5f;
    if (use_haze) {
      uv = ComputeHazeUV(uv, warped);
    }
    untonemapped = RE_POSTPROCESS_Color.Sample(BilinearBorder, uv).rgb * exposure_vignette;
    panini_param = fOptimizedParam;
  } else {
    if (use_haze) {
      float2 uv = screenInverseSize * SV_Position.xy;
      uv = ComputeHazeUV(uv, uv - 0.5f);
      untonemapped = RE_POSTPROCESS_Color.Sample(BilinearClamp, uv).rgb * exposure_vignette;
    } else {
      untonemapped = RE_POSTPROCESS_Color.Load(int3(uint(SV_Position.x), uint(SV_Position.y), 0)).rgb * exposure_vignette;
    }
  }

  float3 neutral_sdr = VanillaTonemap(untonemapped, use_original_mod);

  if ((cPassEnabled & 32) != 0) {
    float use_compute_alpha = ((cbRadialBlurFlags & 2) != 0) ? 1.0f : 0.0f;
    float blur_alpha = ((1.0f - use_compute_alpha) + (ComputeResultSRV[0].computeAlpha * use_compute_alpha)) * cbRadialColor.w;
    if (blur_alpha != 0.0f) {
      float2 uv = screenInverseSize * SV_Position.xy;
      float2 dir = (-0.5f - cbRadialScreenPos) + uv;
      float2 edge_dist = float2(
          (dir.x < 0.0f) ? (1.0f - uv.x) : uv.x,
          (dir.y < 0.0f) ? (1.0f - uv.y) : uv.y);
      float sharp_scale = rsqrt(dot(dir, dir)) * cbRadialSharpRange;
      uint h = uint(abs(sharp_scale * dir.y)) + uint(abs(sharp_scale * dir.x));
      h = ((h ^ 61u) ^ (h >> 16)) * 9u;
      h = ((h >> 4) ^ h) * 668265261u;
      float jitter = ((cbRadialBlurFlags & 1) != 0) ? (float((h >> 15) ^ h) * 2.3283064365386963e-10f) : 1.0f;
      float inv_len = 1.0f / max(1.0f, length(dir));
      float step_base = cbRadialBlurPower * -0.0011111111380159855f;

      float3 blur_sum = 0.0f.xxx;
      [unroll]
      for (int i = 1; i <= 9; ++i) {
        float2 offset = (((step_base * float(i)) * edge_dist * jitter) * inv_len + 1.0f) * dir;
        float2 sample_uv;
        if (use_barrel) {
          float2 p = offset + cbRadialScreenPos;
          float warp = ((dot(p, p) * dist_coef) + 1.0f) * correct_coef;
          sample_uv = (warp * p) + 0.5f;
          blur_sum += RE_POSTPROCESS_Color.SampleLevel(BilinearClamp, sample_uv, 0.0f).rgb;
        } else if (use_panini) {
          float2 p = offset + cbRadialScreenPos + 0.5f;
          float px = (p.x * 2.0f) - 1.0f;
          float py = (p.y * 2.0f) - 1.0f;
          float ph = sqrt((px * px) + 1.0f);
          float pinv_h = 1.0f / ph;
          float ps = (ph * panini_param.z) * (pinv_h + panini_param.x);
          float phalf_w = panini_param.w * 0.5f;
          sample_uv = float2(
              (phalf_w * px * ps) + 0.5f,
              (phalf_w * py * (((pinv_h - 1.0f) * panini_param.y) + 1.0f) * ps) + 0.5f);
          blur_sum += RE_POSTPROCESS_Color.SampleLevel(BilinearBorder, sample_uv, 0.0f).rgb;
        } else {
          sample_uv = offset + cbRadialScreenPos + 0.5f;
          blur_sum += RE_POSTPROCESS_Color.SampleLevel(BilinearClamp, sample_uv, 0.0f).rgb;
        }
      }

      float3 blur_raw = blur_sum * (exposure_vignette * 0.1f) * cbRadialColor.rgb;
      float3 blur_sdr = VanillaTonemap(blur_raw, use_original_mod) + (neutral_sdr * 0.1f * cbRadialColor.rgb);
      float3 blur_hdr = blur_raw + (untonemapped * 0.1f * cbRadialColor.rgb);
      float mask = blur_alpha;
      if (cbRadialMaskRate.x > 0.0f) {
        float t = saturate((length(dir) * cbRadialMaskSmoothstep.x) + cbRadialMaskSmoothstep.y);
        mask *= (((t * t * cbRadialMaskRate.x) * (3.0f - (2.0f * t))) + cbRadialMaskRate.y);
      }
      neutral_sdr = lerp(neutral_sdr, blur_sdr, mask);
      untonemapped = lerp(untonemapped, blur_hdr, mask);
    }
  }

  float3 graded_sdr = neutral_sdr;

  // CUSTOM: In PsychoV-35 mode, run PsychoV-35 before the post-tonemap grading stages so the 3D LUTs
  // operate directly on the PsychoV-35 HDR signal through a reversible max-channel shoulder bridge.
  if (use_psychov35) {
    float anchor_out;
    float vanilla_cone;
    ComputeVanillaAnchor(anchor_out, vanilla_cone);
    graded_sdr = ApplyPsychoV35Core(untonemapped, anchor_out, vanilla_cone);
  }

  if ((cPassEnabled & 2) != 0) {
    float2 grain_coord = floor(((screenSize * fNoiseUVOffset) + SV_Position.xy) * fReverseNoiseSize);
    float n0_seed = frac(frac(dot(grain_coord, float2(0.0671105608344078f, 0.005837149918079376f))) * 52.98291778564453f);
    float n0 = 0.0f;
    if (n0_seed < fNoiseDensity) {
      int s0 = int(uint(grain_coord.y * grain_coord.x)) ^ 12345391;
      uint h0 = uint(s0) * 3635641u;
      n0 = float(((h0 >> 26) | (uint(s0) * 232681024u)) ^ h0) * 2.3283064365386963e-10f;
    }
    float n1_seed = frac(n0_seed * 757.4846801757812f);
    float n1 = 0.0f;
    if (n1_seed < fNoiseDensity) {
      int s1 = asint(n1_seed) ^ 12345391;
      uint h1 = uint(s1) * 3635641u;
      n1 = (float(((h1 >> 26) | (uint(s1) * 232681024u)) ^ h1) * 2.3283064365386963e-10f) - 0.5f;
    }
    float n2_seed = frac(n1_seed * 757.4846801757812f);
    float n2 = 0.0f;
    if (n2_seed < fNoiseDensity) {
      int s2 = asint(n2_seed) ^ 12345391;
      uint h2 = uint(s2) * 3635641u;
      n2 = (float(((h2 >> 26) | (uint(s2) * 232681024u)) ^ h2) * 2.3283064365386963e-10f) - 0.5f;
    }
    float luma_noise = n0 * fNoisePower.x;
    float cb_noise = n2 * fNoisePower.y;
    float cr_noise = n1 * fNoisePower.y;
    float grain_weight = exp2(log2(1.0f - saturate(dot(graded_sdr, float3(0.29899999499320984f, -0.16899999976158142f, 0.5f)))) * fNoiseContrast) * fBlendRate;
    if (RENODX_PEAK_WHITE_NITS > 0.f) {
      if (use_original_mod) {
        // Original re7-2r-3r-village mod defaulted FxNoise to 0.
        grain_weight = 0.0f;
      } else if (RENODX_TONE_MAP_TYPE != 0.f) {
        grain_weight *= CUSTOM_FILM_GRAIN;
      }
    }
    float3 noise_rgb = float3(
        mad(cr_noise, 1.4019999504089355f, luma_noise),
        mad(cr_noise, -0.7139999866485596f, mad(cb_noise, -0.3440000116825104f, luma_noise)),
        mad(cb_noise, 1.7719999551773071f, luma_noise));
    graded_sdr = lerp(graded_sdr, noise_rgb, grain_weight);
  }

  if ((cPassEnabled & 4) != 0) {
    if (use_original_mod || use_psychov35) {
      float compression_scale = ApplyAnchoredCInfinityShoulderMaxChannelScale(graded_sdr);
      float3 norm_rgb = graded_sdr * compression_scale;
      float3 lut_rgb = SampleREVillageLUTs(norm_rgb);
      float lut_scaling = use_original_mod ? 1.0f : COLOR_GRADE_LUT_SCALING;
      if (lut_scaling > 0.f) {
        float3 lut_zero = SampleREVillageLUTs(0.f.xxx);
        if (renodx::math::Min(lut_zero) > 0.f) {
          lut_rgb = lerp(lut_rgb, CompensateGradingZeroInputOffset(lut_rgb, norm_rgb, lut_zero, 4.f), lut_scaling);
        }
      }
      if (use_original_mod) {
        lut_rgb = max(0.f, lut_rgb);
      }
      float3 matrix_rgb = float3(
          mad(lut_rgb.z, fColorMatrix[2].x, mad(lut_rgb.y, fColorMatrix[1].x, lut_rgb.x * fColorMatrix[0].x)) + fColorMatrix[3].x,
          mad(lut_rgb.z, fColorMatrix[2].y, mad(lut_rgb.y, fColorMatrix[1].y, lut_rgb.x * fColorMatrix[0].y)) + fColorMatrix[3].y,
          mad(lut_rgb.z, fColorMatrix[2].z, mad(lut_rgb.y, fColorMatrix[1].z, lut_rgb.x * fColorMatrix[0].z)) + fColorMatrix[3].z);
      float3 lut_out = matrix_rgb / compression_scale;
      graded_sdr = use_psychov35 ? lerp(graded_sdr, lut_out, RENODX_COLOR_GRADE_STRENGTH) : lut_out;
    } else {
      float max_c = max(max(graded_sdr.r, graded_sdr.g), graded_sdr.b);
      bool above_one = max_c > 1.0f;
      float3 norm_rgb = above_one ? (graded_sdr / max_c) : graded_sdr;
      float3 lut_rgb = SampleREVillageLUTs(norm_rgb);
      float3 matrix_rgb = float3(
          mad(lut_rgb.z, fColorMatrix[2].x, mad(lut_rgb.y, fColorMatrix[1].x, lut_rgb.x * fColorMatrix[0].x)) + fColorMatrix[3].x,
          mad(lut_rgb.z, fColorMatrix[2].y, mad(lut_rgb.y, fColorMatrix[1].y, lut_rgb.x * fColorMatrix[0].y)) + fColorMatrix[3].y,
          mad(lut_rgb.z, fColorMatrix[2].z, mad(lut_rgb.y, fColorMatrix[1].z, lut_rgb.x * fColorMatrix[0].z)) + fColorMatrix[3].z);
      graded_sdr = above_one ? (matrix_rgb * max_c) : matrix_rgb;
    }
  }

  if ((cPassEnabled & 8) != 0) {
    float3 cvd_rgb = float3(
        dot(cvdR.xyz, graded_sdr),
        dot(cvdG.xyz, graded_sdr),
        dot(cvdB.xyz, graded_sdr));
    graded_sdr = use_psychov35 ? max(0.f, cvd_rgb) : saturate(cvd_rgb);
  }

  if ((cPassEnabled & 16) != 0) {
    float2 uv = screenInverseSize * SV_Position.xy;
    float4 overlay_tex = ImagePlameBase.SampleLevel(BilinearClamp, uv, 0.0f);
    float3 overlay_rgb = overlay_tex.rgb * ColorParam.rgb;
    float overlay_alpha = (overlay_tex.a * ColorParam.a) * saturate((ImagePlameAlpha.SampleLevel(BilinearClamp, uv, 0.0f).x * Levels_Rate) + Levels_Range);
    if (use_psychov35) {
      float max_c = max(1.0f, max(max(graded_sdr.r, graded_sdr.g), graded_sdr.b));
      float3 base_rgb = graded_sdr / max_c;
      float3 blended = float3(
          (overlay_rgb.r < 0.5f) ? (base_rgb.r * 2.0f * overlay_rgb.r) : (1.0f - (2.0f * (1.0f - base_rgb.r) * (1.0f - overlay_rgb.r))),
          (overlay_rgb.g < 0.5f) ? (base_rgb.g * 2.0f * overlay_rgb.g) : (1.0f - (2.0f * (1.0f - base_rgb.g) * (1.0f - overlay_rgb.g))),
          (overlay_rgb.b < 0.5f) ? (base_rgb.b * 2.0f * overlay_rgb.b) : (1.0f - (2.0f * (1.0f - base_rgb.b) * (1.0f - overlay_rgb.b))));
      graded_sdr = lerp(base_rgb, blended, overlay_alpha) * max_c;
    } else {
      float3 blended = float3(
          (overlay_rgb.r < 0.5f) ? (graded_sdr.r * 2.0f * overlay_rgb.r) : (1.0f - (2.0f * (1.0f - graded_sdr.r) * (1.0f - overlay_rgb.r))),
          (overlay_rgb.g < 0.5f) ? (graded_sdr.g * 2.0f * overlay_rgb.g) : (1.0f - (2.0f * (1.0f - graded_sdr.g) * (1.0f - overlay_rgb.g))),
          (overlay_rgb.b < 0.5f) ? (graded_sdr.b * 2.0f * overlay_rgb.b) : (1.0f - (2.0f * (1.0f - graded_sdr.b) * (1.0f - overlay_rgb.b))));
      graded_sdr = lerp(graded_sdr, blended, overlay_alpha);
    }
  }

  if (use_original_mod) {
    return float4(ApplyOriginalModToneMap(graded_sdr), 0.0f);
  }
  if (use_psychov35) {
    // ApplyGammaCorrection runs before UI-white scaling so UI Brightness never leaks into the scene.
    return float4(ApplyGammaCorrection(graded_sdr) * (RENODX_DIFFUSE_WHITE_NITS / RENODX_GRAPHICS_WHITE_NITS), 0.0f);
  }

  return float4(graded_sdr, 0.0f);
}

#endif  // SRC_GAMES_REVILLAGE_POSTPROCESS_WITH_TONEMAP_HLSLI_
