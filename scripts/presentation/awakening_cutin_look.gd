class_name AwakeningCutInLook
extends RefCounted

## Runtime defaults, shared with the cut-in preview scene.
## New heroes only need a portrait, skill icon and optional voice; presentation uses these defaults.

const PANEL_SCALE := Vector2(1.0, 1.0)
const DARKEN_ALPHA := 0.0
## Author awakening portrait art on this canvas ratio; runtime cut-in panels preserve it.
const PORTRAIT_ASPECT_RATIO := 308.0 / 560.0

## Portrait framing shared by all profiles unless a row overrides it.
const PORTRAIT_SCALE := 1.0
const PORTRAIT_OFFSET := Vector2.ZERO
const SLANT := -0.17
const FEATHER := 0.015

const GLOBAL_ALPHA := 1.0
const EDGE_FADE := 0.0
const GRADIENT_ALPHA_START := 1.0
const GRADIENT_ALPHA_END := 1.0
const GRADIENT_MODE := 0
const FILTER_MODE := 1 # cinematic
const FILTER_STRENGTH := 0.12
const VIGNETTE_STRENGTH := 0.32
const SATURATION := 1.05
const CONTRAST := 1.01
const BRIGHTNESS := 0.01
const THEME_MIX := 0.045
const STRIPE_AMOUNT := 0.0
const EDGE_GLOW_AMOUNT := 0.6


static func shader_params() -> Dictionary:
	return {
		"global_alpha": GLOBAL_ALPHA,
		"edge_fade": EDGE_FADE,
		"gradient_alpha_start": GRADIENT_ALPHA_START,
		"gradient_alpha_end": GRADIENT_ALPHA_END,
		"gradient_mode": GRADIENT_MODE,
		"filter_mode": FILTER_MODE,
		"filter_strength": FILTER_STRENGTH,
		"vignette_strength": VIGNETTE_STRENGTH,
		"saturation": SATURATION,
		"contrast": CONTRAST,
		"brightness": BRIGHTNESS,
		"theme_mix": THEME_MIX,
		"stripe_amount": STRIPE_AMOUNT,
		"edge_glow_amount": EDGE_GLOW_AMOUNT,
	}
