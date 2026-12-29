# Liquid Glass Framework

A Liquid Glass UI framework for Roblox. It builds Apple-style frosted glass controls in pure Luau: edge refraction, chromatic edge colors, a gradient border and glow that follow the mouse, and spring physics for hover and press. No images and no external assets.

## Files

| File | What it is |
| --- | --- |
| `LiquidGlassPro.luau` | The library (ModuleScript). |
| `Example.luau` | A full demo screen that uses the library, its presets, and every factory method. |
| `README.md` | This file. |

## Features

- **Edge refraction** - layered edge frames simulate light bending at the glass rim.
- **Chromatic aberration** - red, green, and blue edge layers split at the border.
- **Frosted glass** - stacked tint, noise, and gradient layers simulate blur.
- **Dynamic border and glow** - the border gradient and hover glow follow the mouse.
- **Spring animation** - hover scale, press squash, and elastic follow use spring physics.
- **8 presets** - `Default`, `Button`, `Card`, `Pill`, `StatusBadge`, `Panel`, `Modal`, `Toolbar`.
- **6 factory methods** - `CreateButton`, `CreateCard`, `CreatePill`, `CreatePanel`, `CreateModal`, `CreateStatusBadge`.
- **Type annotations** for autocomplete.

## Quick Start

### Roblox Studio

1. Put `LiquidGlassPro.luau` in `ReplicatedStorage` as a `ModuleScript` named `LiquidGlassPro`.
2. Put `Example.luau` in `StarterPlayerScripts` as a `LocalScript`.
3. Press **Play**.

### Minimal script

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LiquidGlass = require(ReplicatedStorage:WaitForChild("LiquidGlassPro"))

local screenGui = Instance.new("ScreenGui")
screenGui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local button = LiquidGlass.CreateButton("Click me", function()
	print("Clicked!")
end, {
	Parent = screenGui,
	Position = UDim2.fromScale(0.5, 0.5),
})
```

### Executors

```lua
local LiquidGlass = loadstring(game:HttpGet("https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassPro.luau"))()
```

Or put `LiquidGlassPro.luau` and `Example.luau` in the same folder and run `Example.luau`.

## What the example shows

`Example.luau` builds a complete demo screen over a dark gradient backdrop with floating color blobs:

- a glass **toolbar** from `LiquidGlass.Presets.Toolbar` and `LiquidGlass.new`
- an info **panel** from `CreatePanel`
- a **playground card** from `CreateCard` with live labels
- three **buttons**: a click counter, a `SetProperty("CornerRadius", ...)` shape toggle, and a modal opener
- four tinted **pills** from `CreatePill`, each reporting a feature
- two **status badges** from `CreateStatusBadge`
- a click-to-close **modal** from `CreateModal`

## API

### Create elements

```lua
LiquidGlass.new(config)
LiquidGlass.CreateButton(text, onClick, customConfig?)
LiquidGlass.CreateCard(customConfig?)
LiquidGlass.CreatePill(text, customConfig?)
LiquidGlass.CreatePanel(customConfig?)
LiquidGlass.CreateModal(customConfig?)
LiquidGlass.CreateStatusBadge(text, color?, customConfig?)
```

### Instance methods

| Method | Description |
| --- | --- |
| `element:SetContent(guiObject)` | Set (replace) the content shown inside the glass. |
| `element:SetProperty(key, value)` | Change `Size`, `Position`, `CornerRadius`, or `Shadow`. |
| `element:GetFrame()` | The root `Frame`. |
| `element:GetContentFrame()` | The `Frame` that holds the content. |
| `element:IsHovered()` / `element:IsPressed()` | Current pointer state. |
| `element:SetEnabled(enabled)` | Turn the input handler and the main glass layers on or off. |
| `element:SetVisible(visible)` | Show or hide the element. |
| `element:TweenProperty(property, value, duration?)` | Tween a property on the root frame. The hover spring only drives `Position` while it moves. |
| `element:GetConfig()` | The merged configuration table. |
| `element:Destroy()` | Disconnect events and destroy the UI. |

### Main config keys

```lua
LiquidGlass.new({
	Parent = screenGui,             -- any Instance
	Size = UDim2.fromOffset(240, 64),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	CornerRadius = 18,              -- pixels (number) or UDim
	ZIndex = 1,

	Frost = { Intensity = 0.6, Tint = Color3.fromRGB(255, 255, 255), TintOpacity = 0.1, NoiseOpacity = 0.08 },
	Chromatic = { Enabled = true, Intensity = 3, Opacity = 0.15 },
	Refraction = { Enabled = true, Intensity = 8, EdgeWidth = 20, Layers = 4 },
	BorderGradient = { Enabled = true, Thickness = 1.5 },
	Depth = { Enabled = true },
	Background = { Transparency = 0.85 },
	Shadow = { Enabled = true, Blur = 30, Offset = Vector2.new(0, 8), Transparency = 0.7 },
	Interaction = { HoverScale = 1.02, PressScale = 0.98, ElasticEnabled = true, ElasticIntensity = 8 },

	onClick = function() end,
	onHover = function() end,
	onHoverEnd = function() end,
	onPress = function() end,
	onRelease = function() end,
})
```

## Notes

- The invisible `InputHandler` of each glass element sits on top of its content, so a click anywhere on the element calls its `onClick`. For a row of separate controls, create separate glass elements as `Example.luau` does.
- Glass elements connect to `RunService.Heartbeat` for spring updates. Call `Destroy()` when you remove the screen.
- Presets live in `LiquidGlass.Presets`. Merge them with your own overrides.
- Version: `LiquidGlass.VERSION` (`2.0.0`).
- This build fixes broken calls in the original file: the spring animator, hover and press tween helpers, config key aliases, corner radius handling, global mouse position, and the per-frame update loop. Both the preset key names (for example `Frost.TintColor`, `BorderGradient.Width`) and the default key names (`Frost.Tint`, `BorderGradient.Thickness`) work.

## Credits

`LiquidGlassPro.luau` is based on the Liquid Glass UI library by [alexkkork](https://github.com/alexkkork/liquid-glass-luau). This repository ships a fixed build and a new runnable example.
