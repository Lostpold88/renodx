#ifndef SRC_GAMES_REVILLAGE_SHARED_H_
#define SRC_GAMES_REVILLAGE_SHARED_H_

#define RENODX_TONE_MAP_TYPE_PSYCHOV35    8.f
#define RENODX_TONE_MAP_TYPE_ORIGINAL_MOD 9.f

#define RENODX_COLOR_GRADE_HIGHLIGHTS_VERSION 4
#define RENODX_COLOR_GRADE_SHADOWS_VERSION    4

// Must be 32bit aligned
// Should be 4x32
struct ShaderInjectData {
  float peak_white_nits;
  float diffuse_white_nits;
  float graphics_white_nits;
  float color_grade_strength;
  float tone_map_type;
  float tone_map_exposure;
  float tone_map_highlights;
  float tone_map_shadows;
  float tone_map_contrast;
  float tone_map_saturation;
  float tone_map_blowout;
  float gamma_correction;
  float psychov_gamut_compression;
  float psychov_compression;
  float psychov_cone_response;
  float psychov_source_boundary;
  float psychov_gamut_mode;
  float custom_film_grain;
  float custom_vignette;
  float color_grade_lut_scaling;
};

#ifndef __cplusplus
#if ((__SHADER_TARGET_MAJOR == 5 && __SHADER_TARGET_MINOR >= 1) || __SHADER_TARGET_MAJOR >= 6)
cbuffer shader_injection : register(b13, space50) {
#elif (__SHADER_TARGET_MAJOR < 5) || ((__SHADER_TARGET_MAJOR == 5) && (__SHADER_TARGET_MINOR < 1))
cbuffer shader_injection : register(b13) {
#endif
  ShaderInjectData shader_injection : packoffset(c0);
}

#define RENODX_TONE_MAP_TYPE             shader_injection.tone_map_type
#define RENODX_PEAK_WHITE_NITS           shader_injection.peak_white_nits
#define RENODX_DIFFUSE_WHITE_NITS        shader_injection.diffuse_white_nits
#define RENODX_GRAPHICS_WHITE_NITS       shader_injection.graphics_white_nits
#define RENODX_GAMMA_CORRECTION          shader_injection.gamma_correction
#define RENODX_TONE_MAP_EXPOSURE         shader_injection.tone_map_exposure
#define RENODX_TONE_MAP_HIGHLIGHTS       shader_injection.tone_map_highlights
#define RENODX_TONE_MAP_SHADOWS          shader_injection.tone_map_shadows
#define RENODX_TONE_MAP_CONTRAST         shader_injection.tone_map_contrast
#define RENODX_TONE_MAP_SATURATION       shader_injection.tone_map_saturation
#define RENODX_TONE_MAP_BLOWOUT          shader_injection.tone_map_blowout
#define RENODX_COLOR_GRADE_STRENGTH      shader_injection.color_grade_strength
#define RENODX_INTERMEDIATE_ENCODING     renodx::draw::ENCODING_NONE
#define RENODX_SWAP_CHAIN_DECODING       renodx::draw::ENCODING_NONE
#define RENODX_PSYCHOV_GAMUT_COMPRESSION shader_injection.psychov_gamut_compression
#define RENODX_PSYCHOV_COMPRESSION       shader_injection.psychov_compression
#define RENODX_PSYCHOV_CONE_RESPONSE     shader_injection.psychov_cone_response
#define RENODX_PSYCHOV_SOURCE_BOUNDARY   shader_injection.psychov_source_boundary
#define RENODX_PSYCHOV_GAMUT_MODE        shader_injection.psychov_gamut_mode
#define CUSTOM_FILM_GRAIN                shader_injection.custom_film_grain
#define CUSTOM_VIGNETTE                  shader_injection.custom_vignette
#define COLOR_GRADE_LUT_SCALING          shader_injection.color_grade_lut_scaling

#include "../../shaders/renodx.hlsl"

#endif

#endif  // SRC_GAMES_REVILLAGE_SHARED_H_
