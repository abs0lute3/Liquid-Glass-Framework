# Liquid Glass Framework

A Liquid Glass UI framework for Roblox scripts. It has two parts:

- **`LiquidGlassFramework.luau`** - a full window and tab framework: buttons, toggles, sliders, dropdowns, inputs, keybinds, labels, sections, notifications, and flags.
- **`LiquidGlassPro.luau`** - the glass component library under it. Windows and pages are made from its glass elements: frosted glass, edge refraction, a subtle white rim, and spring physics.

No images and no external assets.

## Files

| File | What it is |
| --- | --- |
| `LiquidGlassFramework.luau` | The window and tab UI framework. Loads `LiquidGlassPro.luau` by itself. |
| `FrameworkExample.luau` | A full example window: 3 tabs with every control type. Run it in an executor (or as an optional LocalScript). |
| `LiquidGlassPro.luau` | The glass component library under it. |
| `README.md` | This file. |

## Framework Quick Start

### Executors

```lua
local Framework = loadstring(game:HttpGet("https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassFramework.luau"))()

local window = Framework:CreateWindow({
	Title = "My Panel",
	Subtitle = "Built with Liquid Glass",
	Size = Vector2.new(720, 470),
	ToggleKey = Enum.KeyCode.RightShift, -- press to show or hide the window
})

local main = window:CreateTab("Main")

main:CreateSection("General")

main:CreateButton({
	Name = "Say hello",
	Callback = function()
		Framework:Notify({ Title = "Hello", Text = "This is a glass notification." })
	end,
})

main:CreateToggle({
	Name = "My toggle",
	Default = false,
	Flag = "MyToggle",
	Callback = function(value)
		print("MyToggle =", value)
	end,
})

main:CreateSlider({
	Name = "My slider",
	Min = 0,
	Max = 100,
	Default = 50,
	Step = 5,
	Suffix = "%",
	Flag = "MySlider",
})
```

`LiquidGlassFramework.luau` loads `LiquidGlassPro.luau` by itself: from `LiquidGlassPro.luau` on disk, then from this repository on GitHub. `FrameworkExample.luau` loads `LiquidGlassFramework.luau` the same way. As a LocalScript, the loaders use `ReplicatedStorage` or a sibling `ModuleScript` instead.

Or keep `LiquidGlassPro.luau`, `LiquidGlassFramework.luau`, and `FrameworkExample.luau` in one folder and run `FrameworkExample.luau`.

The loader checks the disk before GitHub. Remove old `LiquidGlassPro.luau` and `LiquidGlassFramework.luau` files from your executor folder so it loads the current versions.

### LocalScript (optional)

1. Put `LiquidGlassPro.luau` in `ReplicatedStorage` as a `ModuleScript` named `LiquidGlassPro`.
2. Put `LiquidGlassFramework.luau` in `ReplicatedStorage` as a `ModuleScript` named `LiquidGlassFramework`.
3. Use this script in a `LocalScript`:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Framework = require(ReplicatedStorage:WaitForChild("LiquidGlassFramework"))

local window = Framework:CreateWindow({ Title = "My Panel", Subtitle = "Demo" })
local main = window:CreateTab("Main")
main:CreateButton({ Name = "Click me", Callback = function() print("hi") end })
```

Or put `FrameworkExample.luau` in `StarterPlayerScripts` as a `LocalScript` to see every control.

## Framework API

### Framework

| Call | What it does |
| --- | --- |
| `Framework:CreateWindow(options)` | Create a window. Options: `Title`, `Subtitle`, `Size` (Vector2), `ToggleKey`, `Parent`, `OnClose`. |
| `Framework:Notify(options)` | Show a glass notification. Options: `Title`, `Text`, `Duration`, `Color`, `OnClose`. Returns an object with `:Close()`. |
| `Framework:GetFlag(name)` | Read a flag value. |
| `Framework:SetFlag(name, value)` | Write a flag value and update its control. |
| `Framework:GetFlags()` | Get a copy of all flags. |
| `Framework.LiquidGlass` | The `LiquidGlassPro` library table. |
| `Framework.Version` | Framework version string (currently `1.2.0`). |

### Window

| Call | What it does |
| --- | --- |
| `window:CreateTab(name)` | Add a tab and return it. The first tab is selected. |
| `window:SelectTab(tabOrName)` | Switch the visible tab with the slide animation. |
| `window:SetVisible(visible)` / `window:Toggle()` / `window:IsVisible()` | Animate the window in or out, or check its state. |
| `window:Destroy()` | Remove the window at once. |

The window can be dragged by its title bar. The `X` button plays a short close animation, then destroys the window. `ToggleKey` shows or hides it.

### Tab

| Call | What it does |
| --- | --- |
| `tab:CreateSection(title)` | Small gray section header. |
| `tab:CreateDivider()` | Thin divider line. |
| `tab:CreateLabel(text)` | Text label. Returns an object with `:SetText(text)`. |
| `tab:CreateParagraph({ Title, Content })` | Bold title with wrapped text. Returns an object with `:Set({ Title, Content })`. |
| `tab:CreateButton({ Name, ButtonText, Callback })` | Gray glass button row. |
| `tab:CreateToggle({ Name, Default, Flag, Callback })` | Switch row. `Callback(value)`. |
| `tab:CreateSlider({ Name, Min, Max, Default, Step, Suffix, Flag, Callback })` | Slider row. Drag it left and right. `Callback(value)`. |
| `tab:CreateDropdown({ Name, Options, Default, Multi, Flag, Callback })` | Dropdown row. Single choice gives a string. `Multi = true` gives a list of strings. `Callback(value)`. |
| `tab:CreateInput({ Name, Placeholder, Default, Flag, Callback })` | Text box. `Callback(text)` runs when the box loses focus. |
| `tab:CreateKeybind({ Name, Default, Flag, Callback })` | Key bind row. Click it, then press a key. Backspace or Delete clears it. Escape cancels. `Callback(keyCode)`. |
| `tab:Select()` | Switch to this tab. |

Every control has `:Destroy()`. Toggle, slider, dropdown, input, and keybind also have `:Get()` and `:Set(value, silent?)`. `Set` with `silent = true` does not call `Callback`.

A dropdown closes when you pick an option (single choice), click its header again, click anywhere outside it, scroll the page, or use the mouse wheel outside the list. The mouse wheel over the list scrolls its options.

### Flags

Add `Flag = "MyFlag"` to any control. The value is stored in the shared flag table. `Framework:GetFlag("MyFlag")` reads it, and `Framework:SetFlag("MyFlag", value)` updates the control and runs its callback. Keybind flags hold the key name (for example `"G"`) or `nil`. `Framework:SetFlag("MyKeybind", "K")` accepts a key name string or an `Enum.KeyCode`; `nil` clears it.

### Look

The framework uses a clean dark theme on a black window. The glass is neutral gray, and color shows only where it has a meaning:

- The whole window sits on a solid black rounded backdrop (`Color3.fromRGB(0, 0, 0)`) with a thin light outline. A 10 px edge of black shows around the glass pieces.
- The title bar is one dark glass toolbar built from the `Toolbar` preset, with the title, the subtitle, and a neutral round `×` button.
- Tabs are one dark glass track split into equal segments, like a segmented control. The active tab has a soft white thumb under it. When there are many tabs, the segments get narrower and the tab text is cut with `...`.
- Each tab page is one dark glass panel built from the `Panel` preset that holds its controls. Long pages scroll with a thin scroll bar.
- Buttons, dropdowns, inputs, and keybinds are gray glass elements. Text is light so it stays readable.
- Toggles are iOS-style switches: the track turns green when on, and the white knob slides across.
- Sliders are a bare track with a white fill and knob. The value shows at the right in gray.
- Dropdowns have a small chevron that turns over when the list opens. The list is a dark glass menu that fades in and slides down.
- Inputs are glass fields with a thin blue focus ring while you type.
- Section headers are small gray text. There are no colored underline lines or glow strips.
- Paragraph rows and notifications grow with their text, so text is not cut off. A drop-down list with many options scrolls inside its popup.
- Notifications are dark glass cards in the top right corner.

### Animations

Every animation is short and uses an ease-out curve, so it feels smooth and calm like the animations in Apple interfaces:

- **Window**: fades in from black while it scales up from 96% to 100% (the scale takes 0.42 s, quint ease-out; the fade takes 0.3 s). Hiding fades it back to black and scales it to 97% in 0.18 s. The `×` button fades the window out, then destroys it. If you show the window again during a hide or close, the new animation wins.
- **Tabs**: the white thumb slides and resizes to the new segment (0.34 s, quint ease-out). Unselected labels lighten on hover. The new page fades in over 0.24 s.
- **Switch**: the knob slides across with a 0.32 s quint ease-out. The track fades from gray to green in 0.24 s.
- **Slider**: the knob grows from 16 to 20 px while you drag, and shrinks back when you let go.
- **Dropdown**: the chevron turns 180 degrees in 0.26 s. The menu fades in and slides down 4 px. It fades out and lifts 4 px when it closes.
- **Input**: the blue focus ring fades in when the box gets focus and fades out when it loses focus.
- **Keybind**: the button text fades to blue while it waits for a key (0.16 s), then to white when a key is set or gray when the bind is empty.
- **Notifications**: slide in from the right (0.42 s) while they fade in (0.3 s). When they close, they slide right (0.22 s) and fade out (0.18 s).
- **Glass controls**: scale up a little on hover (1.02) and down on press (0.96) with spring physics.
- **Close button**: scales up on hover and down on press.

Visibility and hover fixes:

- The content of a control does not slide when the mouse moves over it. Content follow is off by default in `LiquidGlassPro` (`ElasticFollow = false`), and framework elements set `FollowIntensity = 0`.
- When content follow is turned on, the offset is clamped to 10% of the smallest side (at most 12 px). Framework controls also turn off elastic movement, so they only scale a little on hover (1.02) and do not move from their slot.
- Refraction layers clear when the mouse leaves an element.
- Large panels keep refraction with 2 layers. Controls skip refraction and chromatic split, so their text stays sharp.
- Hiding the window clears hover and press state on its elements, so no control stays lit.

No shadow boxes are used. Every framework element sets `Shadow = { Enabled = false }`, so LiquidGlassPro draws no shadow layer behind the glass. The framework needs `LiquidGlassPro.luau` version `2.0.1` or newer.

### Version 1.2.0 changes

- Added animations for the window, tabs, switches, sliders, dropdowns, inputs, keybinds, notifications, and the close button.
- New clean dark theme: neutral gray glass, segmented tab bar, iOS-style switch, bare slider, chevron dropdown, focus ring, and small gray section headers.
- Removed the old `Example.luau` demo screen. `FrameworkExample.luau` is the example.

## What the example shows

`FrameworkExample.luau` creates a window with three tabs:

- **Main**: a paragraph, a button that sends a notification, a switch, a slider, and a dropdown.
- **Controls**: a reset button, a switch, sliders, a multi-select dropdown, an input box, and a keybind.
- **About**: labels, a paragraph, a divider, and a button that prints all flag values.

## Component Library (LiquidGlassPro)

### Features

- **Edge refraction** - layered edge frames simulate light bending at the glass rim.
- **Chromatic aberration** - red, green, and blue edge layers split at the border.
- **Frosted glass** - stacked tint, noise, and gradient layers simulate blur.
- **Dynamic border** - a thin gradient rim follows the mouse.
- **Spring animation** - hover scale, press squash, and elastic follow use spring physics.
- **8 presets** - `Default`, `Button`, `Card`, `Pill`, `StatusBadge`, `Panel`, `Modal`, `Toolbar`.
- **6 factory methods** - `CreateButton`, `CreateCard`, `CreatePill`, `CreatePanel`, `CreateModal`, `CreateStatusBadge`.
- **Type annotations** for autocomplete.

### Minimal component script

Direct executor load:

```lua
local LiquidGlass = loadstring(game:HttpGet("https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassPro.luau"))()
```

Or, in a LocalScript, require the `ModuleScript`:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LiquidGlass = require(ReplicatedStorage:WaitForChild("LiquidGlassPro"))
```

Then create an element:

```lua
local screenGui = Instance.new("ScreenGui")
screenGui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local button = LiquidGlass.CreateButton("Click me", function()
	print("Clicked!")
end, {
	Parent = screenGui,
	Position = UDim2.fromScale(0.5, 0.5),
})
```

### Component API

```lua
LiquidGlass.new(config)
LiquidGlass.CreateButton(text, onClick, customConfig?)
LiquidGlass.CreateCard(customConfig?)
LiquidGlass.CreatePill(text, customConfig?)
LiquidGlass.CreatePanel(customConfig?)
LiquidGlass.CreateModal(customConfig?)
LiquidGlass.CreateStatusBadge(text, color?, customConfig?)
```

| Method | Description |
| --- | --- |
| `element:SetContent(guiObject)` | Set (replace) the content shown inside the glass. |
| `element:SetProperty(key, value)` | Change `Size`, `Position`, `CornerRadius`, or `Shadow`. |
| `element:GetFrame()` | The root `Frame`. |
| `element:GetContentFrame()` | The `Frame` that holds the content. |
| `element:IsHovered()` / `element:IsPressed()` | Current pointer state. |
| `element:SetEnabled(enabled)` | Turn the input handler and the main glass layers on or off. |
| `element:SetVisible(visible)` | Show or hide the element. Hiding clears hover and press state. |
| `element:ClearInteractionState()` | Clear hover and press state. Use it when a parent hides the element. |
| `element:TweenProperty(property, value, duration?)` | Tween a property on the root frame. The hover spring only drives `Position` while it moves. |
| `element:GetConfig()` | The merged configuration table. |
| `element:Destroy()` | Disconnect events and destroy the UI. |

### Main component config keys

```lua
LiquidGlass.new({
	Parent = screenGui,             -- any Instance
	Size = UDim2.fromOffset(240, 64),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	CornerRadius = 18,              -- pixels (number) or UDim
	ZIndex = 1,
	ContentPadding = { Left = 12, Right = 12, Top = 8, Bottom = 8 }, -- space from the glass edge to the content

	Frost = { Intensity = 0.6, Tint = Color3.fromRGB(255, 255, 255), TintOpacity = 0.1, NoiseOpacity = 0.08 },
	Chromatic = { Enabled = true, Intensity = 3, Opacity = 0.15 },
	Refraction = { Enabled = true, Intensity = 8, EdgeWidth = 20, Layers = 4 },
	BorderGradient = { Enabled = true, Thickness = 1.5 },
	Depth = { Enabled = true },
	Background = { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.85, GradientEnabled = true },
	Shadow = { Enabled = true, Blur = 30, Offset = Vector2.new(0, 8), Transparency = 0.7 },
	Interaction = { HoverScale = 1.02, PressScale = 0.98, ElasticEnabled = true, ElasticIntensity = 8, ElasticFollow = false, FollowIntensity = 8 },

	onClick = function() end,
	onHover = function() end,
	onHoverEnd = function() end,
	onPress = function() end,
	onRelease = function() end,
})
```

### Component notes

- The invisible `InputHandler` of each glass element sits on top of its content, so a click anywhere on the element calls its `onClick`. For a row of separate controls, create separate glass elements as the framework does. The framework handles this for you.
- Glass elements connect to `RunService.Heartbeat` for spring updates. Call `Destroy()` when you remove the screen.
- Presets live in `LiquidGlass.Presets`. Merge them with your own overrides.
- `ContentPadding` sets the inner padding of the content frame. The default is 12 left and right, 8 top and bottom. Use a smaller padding for full-width content.
- `Background` sets the base layer behind the glass: `Color`, `Transparency`, and `GradientEnabled`.
- `Interaction.ElasticFollow` is `false` by default, so content stays still when the mouse moves over an element. Set it to `true` (or set `FollowIntensity > 0`) to turn content follow on. The offset is clamped to 10% of the smallest side (at most 12 px).
- Set `Interaction.ElasticEnabled = false` to stop the element itself from moving with the mouse.
- Refraction layers reset when the mouse leaves an element.
- `element:SetVisible(false)` and `element:ClearInteractionState()` clear the hover and press state. The framework calls it for its elements when the window is hidden.
- Library version: `LiquidGlass.VERSION` (`2.0.1`).
- This build fixes broken calls in the original file: the spring animator, hover and press tween helpers, config key aliases, corner radius handling, global mouse position, and the per-frame update loop. Both the preset key names (for example `Frost.TintColor`, `BorderGradient.Width`) and the default key names (`Frost.Tint`, `BorderGradient.Thickness`) work. Version `2.0.1` also merges `Background` (it was ignored before), turns content follow off by default, clamps the parallax offset, resets refraction on mouse leave, adds `ContentPadding`, and adds `ClearInteractionState`.

## Credits

`LiquidGlassPro.luau` is based on the Liquid Glass UI library by [alexkkork](https://github.com/alexkkork/liquid-glass-luau). This repository ships a fixed build, a full window and tab framework, and a runnable example.
