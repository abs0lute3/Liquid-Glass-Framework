--[[
    Liquid Glass Framework - Framework Example

    A complete window built with LiquidGlassFramework.luau:
      - 3 tabs: Main, Controls, About
      - buttons, toggles, sliders, dropdowns (single and multi), input, keybind
      - sections, labels, paragraphs, divider
      - notifications and flags

    How to run in an executor:
      Keep LiquidGlassPro.luau, LiquidGlassFramework.luau, and this file in the same folder, then run this file.
      If the files are not on disk, this script loads LiquidGlassFramework.luau from GitHub.
      Press Right Shift to show or hide the window.

    How to run as a LocalScript (optional):
      1. Put LiquidGlassPro.luau and LiquidGlassFramework.luau in ReplicatedStorage as ModuleScripts.
      2. Put this file in StarterPlayerScripts as a LocalScript.
]]

local Framework = (function()
	-- Executor: load LiquidGlassFramework.luau from disk, then from GitHub.
	local compile = loadstring or load
	if compile then
		local readOk, read = pcall(function()
			return readfile
		end)
		if readOk and type(read) == "function" then
			local fileOk, source = pcall(read, "LiquidGlassFramework.luau")
			if fileOk and type(source) == "string" then
				local loaded, result = pcall(function()
					return compile(source)()
				end)
				if loaded and type(result) == "table" then
					return result
				end
			end
		end

		local fetchOk, source = pcall(function()
			return game:HttpGet("https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassFramework.luau")
		end)
		if fetchOk and type(source) == "string" then
			local loaded, result = pcall(function()
				return compile(source)()
			end)
			if loaded and type(result) == "table" then
				return result
			end
		end
	end

	-- LocalScript use: a ModuleScript in ReplicatedStorage.
	local replicatedStorage = game:GetService("ReplicatedStorage")
	local module = replicatedStorage:FindFirstChild("LiquidGlassFramework")
	if module and module:IsA("ModuleScript") then
		return require(module)
	end

	error("LiquidGlassFramework not found. In an executor, keep LiquidGlassFramework.luau and LiquidGlassPro.luau in the same folder as this script, or allow readfile or HttpGet to GitHub. In a LocalScript, put both in ReplicatedStorage as ModuleScripts.")
end)()

local window = Framework:CreateWindow({
	Title = "Liquid Glass",
	Subtitle = "Press Right Shift to hide",
	Size = Vector2.new(720, 470),
	ToggleKey = Enum.KeyCode.RightShift,
})

--// Main tab --------------------------------------------------------------------

local main = window:CreateTab("Main")

main:CreateSection("Overview")
main:CreateParagraph({
	Title = "A glass UI kit for Roblox",
	Content = "Windows, tabs, and controls drawn with Liquid Glass Pro. Drag the title bar to move the window.",
})

local clicks = 0
local clickLabel = main:CreateLabel("Button clicks: 0")

main:CreateButton({
	Name = "Send a notification",
	ButtonText = "Notify",
	Callback = function()
		clicks += 1
		clickLabel:SetText("Button clicks: " .. clicks)
		Framework:Notify({
			Title = "Notification",
			Text = "Sent from the Main tab.",
			Duration = 3,
		})
	end,
})

main:CreateSection("Quick settings")

main:CreateToggle({
	Name = "Glass glow",
	Default = true,
	Flag = "Glow",
	Callback = function(on)
		Framework:Notify({
			Title = "Glass glow",
			Text = if on then "On" else "Off",
			Duration = 2,
		})
	end,
})

main:CreateSlider({
	Name = "Glass strength",
	Min = 0,
	Max = 100,
	Default = 60,
	Step = 5,
	Suffix = "%",
	Flag = "Strength",
})

main:CreateDropdown({
	Name = "Preset",
	Options = { "Default", "Crystal", "Frosted", "Deep" },
	Default = "Default",
	Flag = "Preset",
})

--// Controls tab ----------------------------------------------------------------

local controls = window:CreateTab("Controls")

controls:CreateSection("Buttons and toggles")

controls:CreateButton({
	Name = "Reset demo values",
	ButtonText = "Reset",
	Callback = function()
		Framework:SetFlag("Glow", true)
		Framework:SetFlag("Strength", 60)
		Framework:SetFlag("Preset", "Default")
		Framework:SetFlag("Features", { "Frost", "Refraction" })
		Framework:Notify({
			Title = "Reset",
			Text = "Default values restored.",
			Duration = 2,
		})
	end,
})

controls:CreateToggle({
	Name = "Edge refraction",
	Default = true,
	Flag = "Refraction",
})

controls:CreateSection("Sliders")

controls:CreateSlider({
	Name = "Corner radius",
	Min = 8,
	Max = 32,
	Default = 16,
	Step = 2,
	Flag = "Radius",
})

controls:CreateSlider({
	Name = "Chromatic strength",
	Min = 0,
	Max = 2,
	Default = 1,
	Step = 0.1,
	Flag = "Chromatic",
})

controls:CreateSection("Dropdowns")

controls:CreateDropdown({
	Name = "Features",
	Options = { "Frost", "Refraction", "Chromatic", "Spring" },
	Default = { "Frost", "Refraction" },
	Multi = true,
	Flag = "Features",
	Callback = function(values)
		Framework:Notify({
			Title = "Features",
			Text = if #values > 0 then table.concat(values, ", ") else "None",
			Duration = 2,
		})
	end,
})

controls:CreateSection("Text and keys")

controls:CreateInput({
	Name = "Player name",
	Placeholder = "Your name",
	Default = "",
	Flag = "Name",
	Callback = function(text)
		if text ~= "" then
			Framework:Notify({ Title = "Hello", Text = text, Duration = 2 })
		end
	end,
})

controls:CreateKeybind({
	Name = "Demo keybind",
	Default = Enum.KeyCode.G,
	Flag = "DemoKeybind",
	Callback = function(key)
		Framework:Notify({
			Title = "Keybind",
			Text = if key then "Bound to " .. key.Name else "Cleared",
			Duration = 2,
		})
	end,
})

--// About tab -------------------------------------------------------------------

local about = window:CreateTab("About")

about:CreateSection("About")
about:CreateParagraph({
	Title = "Liquid Glass Framework v" .. Framework.Version,
	Content = "Built on Liquid Glass Pro v" .. Framework.LiquidGlass.VERSION .. ".",
})
about:CreateDivider()
about:CreateLabel("Right Shift: show or hide")
about:CreateLabel("Drag the title bar to move")
about:CreateLabel("Click × to close")

about:CreateButton({
	Name = "Print current flags",
	ButtonText = "Print",
	Callback = function()
		local values = Framework:GetFlags()
		local keys = {}
		for key in pairs(values) do
			keys[#keys + 1] = key
		end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local value = values[key]
			if type(value) == "table" then
				value = table.concat(value, ", ")
			end
			print("[Liquid Glass] " .. key .. " = " .. tostring(value))
		end
		Framework:Notify({ Title = "Flags", Text = "Printed " .. #keys .. " values.", Duration = 2 })
	end,
})

--// Welcome ---------------------------------------------------------------------

Framework:Notify({
	Title = "Welcome",
	Text = "Press Right Shift to hide the window.",
	Duration = 5,
})

print("[Liquid Glass Framework] Window created")
