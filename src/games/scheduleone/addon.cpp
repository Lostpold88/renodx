/*
 * Copyright (C) 2024 Carlos Lopez
 * SPDX-License-Identifier: MIT
 */

#define ImTextureID ImU64

#define DEBUG_LEVEL_0

#include <deps/imgui/imgui.h>
#include <include/reshade.hpp>

#include <embed/shaders.h>

#include "../../mods/shader.hpp"
#include "../../mods/swapchain.hpp"
#include "../../utils/settings.hpp"
#include "./shared.h"

namespace {

renodx::mods::shader::CustomShaders custom_shaders = {
    CustomShaderEntry(0x5A9A3BCA),  // URP UberPost
};

ShaderInjectData shader_injection;

renodx::utils::settings::Settings settings = {
    new renodx::utils::settings::Setting{
        .key = "ToneMapType",
        .binding = &shader_injection.tone_map_type,
        .value_type = renodx::utils::settings::SettingValueType::INTEGER,
        .default_value = 1.f,
        .can_reset = true,
        .label = "Tone Mapper",
        .section = "Tone Mapping",
        .tooltip = "Sets the tone mapper type",
        .labels = {"Vanilla", "PsychoV-39"},
        .parse = [](float value) {
          if (value == 1.f) return RENODX_TONE_MAP_TYPE_PSYCHOV39;
          return 0.f;
        },
    },
    new renodx::utils::settings::Setting{
        .key = "ToneMapPeakNits",
        .binding = &shader_injection.peak_white_nits,
        .default_value = 1500.f,
        .can_reset = false,
        .label = "Peak Brightness",
        .section = "Tone Mapping",
        .tooltip = "Sets the value of peak white in nits",
        .min = 48.f,
        .max = 4000.f,
    },
    new renodx::utils::settings::Setting{
        .key = "ToneMapGameNits",
        .binding = &shader_injection.diffuse_white_nits,
        .default_value = 203.f,
        .label = "Game Brightness",
        .section = "Tone Mapping",
        .tooltip = "Sets the value of 100% white in nits",
        .min = 48.f,
        .max = 500.f,
    },
    new renodx::utils::settings::Setting{
        .key = "ToneMapUINits",
        .binding = &shader_injection.graphics_white_nits,
        .default_value = 203.f,
        .label = "UI Brightness",
        .section = "Tone Mapping",
        .tooltip = "Sets the brightness of UI and HUD elements in nits",
        .min = 48.f,
        .max = 500.f,
    },
    new renodx::utils::settings::Setting{
        .key = "GammaCorrection",
        .binding = &shader_injection.gamma_correction,
        .value_type = renodx::utils::settings::SettingValueType::INTEGER,
        .default_value = 1.f,
        .label = "Gamma Correction",
        .section = "Tone Mapping",
        .tooltip = "Emulates a display EOTF.",
        .labels = {"Off", "2.2", "BT.1886"},
    },
    new renodx::utils::settings::Setting{
        .key = "PsychoVConeResponse",
        .binding = &shader_injection.psychov_cone_response,
        .default_value = 60.f,
        .label = "Cone Response",
        .section = "Tone Mapping",
        .tooltip = "PsychoV cone response. Higher is more contrast, 50 is neutral.",
        .min = 0.f,
        .max = 100.f,
        .is_enabled = []() { return shader_injection.tone_map_type == RENODX_TONE_MAP_TYPE_PSYCHOV39; },
        .parse = [](float value) { return value * 0.02f; },
    },
    new renodx::utils::settings::Setting{
        .key = "PsychoVGamutHull",
        .binding = &shader_injection.psychov_gamut_mode,
        .value_type = renodx::utils::settings::SettingValueType::INTEGER,
        .default_value = 1.f,
        .label = "Gamut Hull",
        .section = "Tone Mapping",
        .tooltip = "Target gamut for PsychoV-39 compression. BT.709 keeps the game's colors, BT.2020 allows wider colors.",
        .labels = {"BT.709", "BT.2020"},
        .is_enabled = []() { return shader_injection.tone_map_type == RENODX_TONE_MAP_TYPE_PSYCHOV39; },
    },
    new renodx::utils::settings::Setting{
        .key = "PsychoV39ConeBleach",
        .binding = &shader_injection.psychov39_cone_bleach,
        .default_value = 0.f,
        .label = "Cone Bleach",
        .section = "Tone Mapping",
        .tooltip = "Blends per-cone Naka-Rushton bleaching in PsychoV-39.",
        .min = 0.f,
        .max = 100.f,
        .is_enabled = []() { return shader_injection.tone_map_type == RENODX_TONE_MAP_TYPE_PSYCHOV39; },
        .parse = [](float value) { return value * 0.01f; },
    },
    new renodx::utils::settings::Setting{
        .key = "PsychoV39Flare",
        .binding = &shader_injection.psychov39_flare,
        .default_value = 0.f,
        .label = "Flare",
        .section = "Tone Mapping",
        .tooltip = "Viewing-flare black cutout in PsychoV-39.",
        .min = 0.f,
        .max = 100.f,
        .is_enabled = []() { return shader_injection.tone_map_type == RENODX_TONE_MAP_TYPE_PSYCHOV39; },
        .parse = [](float value) { return value * 0.0005f; },
    },
    new renodx::utils::settings::Setting{
        .key = "PsychoV39HueClipStrength",
        .binding = &shader_injection.psychov39_hue_clip_strength,
        .default_value = 0.f,
        .label = "Hue Clip Emulation",
        .section = "Tone Mapping",
        .tooltip = "Luminance-preserving hue-clip emulation strength in PsychoV-39.",
        .min = 0.f,
        .max = 100.f,
        .is_enabled = []() { return shader_injection.tone_map_type == RENODX_TONE_MAP_TYPE_PSYCHOV39; },
        .parse = [](float value) { return value * 0.01f; },
    },
    new renodx::utils::settings::Setting{
        .key = "PsychoV39HueClipGamut",
        .binding = &shader_injection.psychov39_hue_clip_gamut,
        .value_type = renodx::utils::settings::SettingValueType::INTEGER,
        .default_value = 0.f,
        .label = "Hue Clip Gamut",
        .section = "Tone Mapping",
        .tooltip = "Gamut used for hue-clip emulation in PsychoV-39.",
        .labels = {"AP1", "BT.709", "BT.2020"},
        .is_enabled = []() { return shader_injection.tone_map_type == RENODX_TONE_MAP_TYPE_PSYCHOV39; },
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeExposure",
        .binding = &shader_injection.tone_map_exposure,
        .default_value = 1.f,
        .label = "Exposure",
        .section = "Color Grading",
        .max = 2.f,
        .format = "%.2f",
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeHighlights",
        .binding = &shader_injection.tone_map_highlights,
        .default_value = 50.f,
        .label = "Highlights",
        .section = "Color Grading",
        .max = 100.f,
        .parse = [](float value) { return value * 0.02f; },
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeShadows",
        .binding = &shader_injection.tone_map_shadows,
        .default_value = 50.f,
        .label = "Shadows",
        .section = "Color Grading",
        .max = 100.f,
        .parse = [](float value) { return value * 0.02f; },
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeContrast",
        .binding = &shader_injection.tone_map_contrast,
        .default_value = 50.f,
        .label = "Contrast",
        .section = "Color Grading",
        .max = 100.f,
        .parse = [](float value) { return value * 0.02f; },
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeSaturation",
        .binding = &shader_injection.tone_map_saturation,
        .default_value = 50.f,
        .label = "Saturation",
        .section = "Color Grading",
        .max = 100.f,
        .parse = [](float value) { return value * 0.02f; },
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeBlowout",
        .binding = &shader_injection.tone_map_blowout,
        .default_value = 0.f,
        .label = "Blowout",
        .section = "Color Grading",
        .tooltip = "Controls highlight desaturation due to overexposure.",
        .max = 100.f,
        .parse = [](float value) { return value * 0.01f; },
    },
    new renodx::utils::settings::Setting{
        .key = "ColorGradeScene",
        .binding = &shader_injection.color_grade_strength,
        .default_value = 100.f,
        .label = "Scene Grading",
        .section = "Color Grading",
        .tooltip = "Scene grading as applied by the game",
        .max = 100.f,
        .is_enabled = []() { return shader_injection.tone_map_type > 0; },
        .parse = [](float value) { return value * 0.01f; },
    },
    new renodx::utils::settings::Setting{
        .value_type = renodx::utils::settings::SettingValueType::BUTTON,
        .label = "Reset All",
        .section = "Options",
        .on_change = []() {
          for (auto* setting : settings) {
            if (setting->key.empty()) continue;
            if (!setting->can_reset) continue;
            renodx::utils::settings::UpdateSetting(setting->key, setting->default_value);
          }
        },
    },
};

struct FormatUpgradeSpec {
  reshade::api::format old_format;
  reshade::api::format new_format;
  reshade::api::resource_usage usage_include;
  bool use_resource_view_cloning;
};

constexpr FormatUpgradeSpec FORMAT_UPGRADES[] = {
    {.old_format = reshade::api::format::r8g8b8a8_typeless,
     .new_format = reshade::api::format::r16g16b16a16_typeless,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = false},
    {.old_format = reshade::api::format::r8g8b8a8_unorm,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = true},
    {.old_format = reshade::api::format::r8g8b8a8_unorm_srgb,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = true},
    {.old_format = reshade::api::format::r8g8b8a8_snorm,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = true},
    {.old_format = reshade::api::format::b8g8r8a8_typeless,
     .new_format = reshade::api::format::r16g16b16a16_typeless,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = false},
    {.old_format = reshade::api::format::b8g8r8a8_unorm,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = true},
    {.old_format = reshade::api::format::b8g8r8a8_unorm_srgb,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = true},
    {.old_format = reshade::api::format::r10g10b10a2_typeless,
     .new_format = reshade::api::format::r16g16b16a16_typeless,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = false},
    {.old_format = reshade::api::format::r10g10b10a2_unorm,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target,
     .use_resource_view_cloning = true},
    {.old_format = reshade::api::format::r11g11b10_float,
     .new_format = reshade::api::format::r16g16b16a16_float,
     .usage_include = reshade::api::resource_usage::render_target | reshade::api::resource_usage::unordered_access,
     .use_resource_view_cloning = true},
};

void OnPresetOff() {
  renodx::utils::settings::UpdateSettings({
      {"ToneMapType", 0.f},
      {"ToneMapPeakNits", 203.f},
      {"ToneMapGameNits", 203.f},
      {"ToneMapUINits", 203.f},
      {"GammaCorrection", 0.f},
      {"PsychoVConeResponse", 50.f},
      {"PsychoVGamutHull", 1.f},
      {"PsychoV39ConeBleach", 0.f},
      {"PsychoV39Flare", 0.f},
      {"PsychoV39HueClipStrength", 0.f},
      {"PsychoV39HueClipGamut", 0.f},
      {"ColorGradeExposure", 1.f},
      {"ColorGradeHighlights", 50.f},
      {"ColorGradeShadows", 50.f},
      {"ColorGradeContrast", 50.f},
      {"ColorGradeSaturation", 50.f},
      {"ColorGradeBlowout", 0.f},
      {"ColorGradeScene", 100.f},
  });
}

bool fired_on_init_swapchain = false;

void OnInitSwapchain(reshade::api::swapchain* swapchain, bool resize) {
  if (fired_on_init_swapchain) return;
  fired_on_init_swapchain = true;
  auto peak = renodx::utils::swapchain::GetPeakNits(swapchain);
  if (peak.has_value()) {
    settings[1]->default_value = peak.value();
    settings[1]->can_reset = true;
  }
}

bool initialized = false;

}  // namespace

extern "C" __declspec(dllexport) constexpr const char* NAME = "RenoDX";
extern "C" __declspec(dllexport) constexpr const char* DESCRIPTION = "RenoDX for Schedule I";

BOOL APIENTRY DllMain(HMODULE h_module, DWORD fdw_reason, LPVOID lpv_reserved) {
  switch (fdw_reason) {
    case DLL_PROCESS_ATTACH:
      if (!reshade::register_addon(h_module)) return FALSE;

      if (!initialized) {
        renodx::mods::shader::force_pipeline_cloning = true;
        renodx::mods::shader::expected_constant_buffer_space = 50;
        renodx::mods::shader::expected_constant_buffer_index = 13;
        renodx::mods::shader::allow_multiple_push_constants = true;

        renodx::mods::swapchain::expected_constant_buffer_index = 13;
        renodx::mods::swapchain::expected_constant_buffer_space = 50;
        renodx::mods::swapchain::use_resource_cloning = true;
        renodx::mods::swapchain::swap_chain_proxy_shaders = {
            {
                reshade::api::device_api::d3d11,
                {
                    .vertex_shader = __swap_chain_proxy_vertex_shader_dx11,
                    .pixel_shader = __swap_chain_proxy_pixel_shader_dx11,
                },
            },
        };

        // HDR10 output needs a borderless window
        renodx::mods::swapchain::force_borderless = true;
        renodx::mods::swapchain::prevent_full_screen = true;
        renodx::mods::swapchain::SetUseHDR10(true);
        renodx::mods::swapchain::use_resize_buffer = false;

        for (const auto& spec : FORMAT_UPGRADES) {
          renodx::mods::swapchain::swap_chain_upgrade_targets.push_back({
              .old_format = spec.old_format,
              .new_format = spec.new_format,
              .ignore_size = true,
              .use_resource_view_cloning = spec.use_resource_view_cloning,
              .aspect_ratio = static_cast<float>(renodx::mods::swapchain::SwapChainUpgradeTarget::ANY),
              .usage_include = spec.usage_include,
          });
        }

        // Values for settings that are not exposed in the GUI
        shader_injection.swap_chain_clamp_color_space = 1.f;
        shader_injection.swap_chain_encoding = 4.f;
        shader_injection.swap_chain_encoding_color_space = 1.f;
        // Fixed BT.2020 hull at full strength
        shader_injection.psychov_gamut_compression = 1.f;
        shader_injection.psychov_compression = 1.f;
        shader_injection.psychov_cone_response = 1.2f;
        shader_injection.psychov39_cone_bleach = 0.f;
        shader_injection.psychov39_flare = 0.f;
        shader_injection.psychov39_hue_clip_strength = 0.f;
        shader_injection.psychov39_hue_clip_gamut = 0.f;

        initialized = true;
      }

      reshade::register_event<reshade::addon_event::init_swapchain>(OnInitSwapchain);
      break;
    case DLL_PROCESS_DETACH:
      reshade::unregister_event<reshade::addon_event::init_swapchain>(OnInitSwapchain);
      reshade::unregister_addon(h_module);
      break;
  }

  renodx::utils::settings::Use(fdw_reason, &settings, &OnPresetOff);
  renodx::mods::swapchain::Use(fdw_reason, &shader_injection);
  renodx::mods::shader::Use(fdw_reason, custom_shaders, &shader_injection);

  return TRUE;
}
