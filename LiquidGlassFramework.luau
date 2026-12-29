--[[
    Liquid Glass Framework
    A window and tab UI framework for Roblox scripts, built on LiquidGlassPro.luau.

    Usage (Roblox Studio):
      1. Put LiquidGlassPro.luau and LiquidGlassFramework.luau in ReplicatedStorage as ModuleScripts.
      2. In a LocalScript:
           local Framework = require(game:GetService("ReplicatedStorage"):WaitForChild("LiquidGlassFramework"))
           local Window = Framework:CreateWindow({ Title = "My Panel", Subtitle = "Demo" })
           local Tab = Window:CreateTab("Main")
           Tab:CreateButton({ Name = "Click me", Callback = function() print("hi") end })

    Usage (executor):
      local Framework = loadstring(game:HttpGet("https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassFramework.luau"))()

    Framework API:
      Framework:CreateWindow({ Title, Subtitle, Size, ToggleKey, Parent, OnClose }) -> Window
      Framework:Notify({ Title, Text, Duration, Color }) -> Notification
      Framework:GetFlag(name), Framework:SetFlag(name, value), Framework:GetFlags()
      Framework.LiquidGlass -> the LiquidGlassPro library table
      Framework.Version  -> "1.1.0"

    Window methods:
      Window:CreateTab(name) -> Tab
      Window:SelectTab(tabOrName)
      Window:SetVisible(visible), Window:Toggle(), Window:IsVisible()
      Window:Destroy()

    Tab methods:
      Tab:CreateSection(title), Tab:CreateDivider()
      Tab:CreateLabel(text), Tab:CreateParagraph({ Title, Content })
      Tab:CreateButton({ Name, ButtonText, Callback })
      Tab:CreateToggle({ Name, Default, Flag, Callback })
      Tab:CreateSlider({ Name, Min, Max, Default, Step, Suffix, Flag, Callback })
      Tab:CreateDropdown({ Name, Options, Default, Multi, Flag, Callback })
      Tab:CreateInput({ Name, Placeholder, Default, Flag, Callback })
      Tab:CreateKeybind({ Name, Default, Flag, Callback })
      Tab:Select()

    Controls return an object with :Destroy(). Toggle, slider, dropdown, input and
    keybind also have :Get() and :Set(value, silent?). Labels use :SetText, paragraphs use :Set.
]]

--// 1. Load LiquidGlassPro ------------------------------------------------------

local LIBRARY_URL = "https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassPro.luau"

local LiquidGlass = (function()
	-- Roblox Studio: a ModuleScript in ReplicatedStorage.
	local ok, replicatedStorage = pcall(function()
		return game:GetService("ReplicatedStorage")
	end)
	if ok and replicatedStorage then
		local module = replicatedStorage:FindFirstChild("LiquidGlassPro")
		if module and module:IsA("ModuleScript") then
			local loaded, result = pcall(require, module)
			if loaded and type(result) == "table" then
				return result
			end
		end
	end

	-- Roblox Studio: a ModuleScript next to this one.
	local siblingOk, sibling = pcall(function()
		return script.Parent:FindFirstChild("LiquidGlassPro")
	end)
	if siblingOk and sibling and sibling:IsA("ModuleScript") then
		local loaded, result = pcall(require, sibling)
		if loaded and type(result) == "table" then
			return result
		end
	end

	-- Executor: load LiquidGlassPro.luau from disk or from GitHub.
	local compile = loadstring or load
	if compile then
		local readOk, read = pcall(function()
			return readfile
		end)
		if readOk and type(read) == "function" then
			local fileOk, source = pcall(read, "LiquidGlassPro.luau")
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
			return game:HttpGet(LIBRARY_URL)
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

	error("[LiquidGlassFramework] LiquidGlassPro not found. In Studio, add LiquidGlassPro.luau to ReplicatedStorage as a ModuleScript. In an executor, run LiquidGlassFramework.luau from the folder that holds LiquidGlassPro.luau.")
end)()

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--// 2. Shared state and helpers -------------------------------------------------

local Framework = {}
Framework.Version = "1.1.0"
Framework.LiquidGlass = LiquidGlass

local COLORS = {
	Text = Color3.fromRGB(246, 249, 255),
	Label = Color3.fromRGB(226, 234, 246),
	TextSoft = Color3.fromRGB(190, 202, 224),
	TextMuted = Color3.fromRGB(138, 152, 178),
	TabIdle = Color3.fromRGB(184, 196, 220),
	AccentBlue = Color3.fromRGB(126, 186, 255),
	AccentPurple = Color3.fromRGB(180, 158, 255),
	AccentPink = Color3.fromRGB(255, 140, 186),
	AccentGreen = Color3.fromRGB(104, 230, 176),
	Selected = Color3.fromRGB(116, 236, 172),
	Backdrop = Color3.fromRGB(2, 3, 5),
	GlassDeep = Color3.fromRGB(8, 10, 15),
}

local NO_SHADOW = { Enabled = false }

-- Controls keep their content still on hover: no elastic move and no mouse
-- parallax. The zeros also keep this behavior on older LiquidGlassPro builds.
local function interaction(hoverScale, pressScale)
	return {
		HoverScale = hoverScale,
		PressScale = pressScale,
		ElasticEnabled = false,
		ElasticFollow = false,
		ElasticIntensity = 0,
		FollowIntensity = 0,
		ContentFollowIntensity = 0,
	}
end

local STATIC_INTERACTION = {
	Enabled = false,
	HoverScale = 1,
	PressScale = 1,
	ElasticEnabled = false,
	ElasticFollow = false,
	ElasticIntensity = 0,
	FollowIntensity = 0,
	ContentFollowIntensity = 0,
}
local CONTROL_INTERACTION = interaction(1.02, 0.97)
local TUNED_INTERACTION = interaction(1.02, 0.98)

--// Dark glass theme ------------------------------------------------------------

local function merge(base, overrides)
	local result = table.clone(base)
	for key, value in pairs(overrides or {}) do
		if type(value) == "table" and type(result[key]) == "table" then
			local nested = table.clone(result[key])
			for nestedKey, nestedValue in pairs(value) do
				nested[nestedKey] = nestedValue
			end
			result[key] = nested
		else
			result[key] = value
		end
	end
	return result
end

local function accentTint(accent, mix)
	return COLORS.GlassDeep:Lerp(accent, mix)
end

local function borderStops(accent)
	return {
		{ Position = 0, Color = accent, Transparency = 0.92 },
		{ Position = 0.3, Color = accent, Transparency = 0.62 },
		{ Position = 0.5, Color = accent, Transparency = 0.32 },
		{ Position = 0.7, Color = accent, Transparency = 0.62 },
		{ Position = 1, Color = accent, Transparency = 0.92 },
	}
end

-- Dark glass: a near-black base, a dark colored tint, and an accent rim.
local function darkGlass(accent, options)
	options = options or {}
	accent = accent or COLORS.AccentBlue
	local panel = options.Panel == true
	return {
		Frost = {
			Intensity = 0.8,
			Tint = accentTint(accent, options.Mix or (if panel then 0.08 else 0.2)),
			TintOpacity = options.TintOpacity or (if panel then 0.84 else 0.6),
			NoiseOpacity = 0.015,
			Layers = 2,
		},
		Background = {
			Color = COLORS.GlassDeep,
			Transparency = options.Behind or (if panel then 0.12 else 0.42),
			GradientEnabled = false,
		},
		Depth = {
			TopGlowOpacity = if panel then 0.06 else 0.09,
			BottomShadowOpacity = 0.24,
			InnerGlowOpacity = 0.05,
		},
		BorderGradient = {
			Enabled = true,
			Thickness = 1,
			Colors = borderStops(accent),
		},
		Chromatic = if panel
			then { Enabled = true, Intensity = 0.6, Opacity = 0.08 }
			else { Enabled = false },
		Refraction = if panel
			then { Enabled = true, Intensity = 6, EdgeWidth = 18, Layers = 2 }
			else { Enabled = false },
	}
end

local PANEL_THEME = darkGlass(COLORS.AccentBlue, { Panel = true, Mix = 0.07 })
local BUTTON_THEME = darkGlass(COLORS.AccentBlue, { Mix = 0.2 })
local TAB_THEME = darkGlass(COLORS.AccentBlue, { Mix = 0.14 })
local CONTROL_THEME = darkGlass(COLORS.AccentBlue, { Mix = 0.1 })
local SLIDER_THEME = darkGlass(COLORS.AccentBlue, { Mix = 0.16 })
local PURPLE_THEME = darkGlass(COLORS.AccentPurple, { Mix = 0.24 })
local PINK_THEME = darkGlass(COLORS.AccentPink, { Mix = 0.26 })

local TAB_PADDING = { Left = 8, Right = 8, Top = 3, Bottom = 3 }
local POPUP_PADDING = { Left = 8, Right = 8, Top = 8, Bottom = 8 }
local OPTION_PADDING = { Left = 10, Right = 10, Top = 0, Bottom = 0 }
local CARD_PADDING = { Left = 14, Right = 14, Top = 10, Bottom = 10 }

local flags = {}
local flagControls = {}
local windows = {}
local activeDropdown = nil
local listeningKeybind = nil
local globalInputConnected = false
local frameworkScreen = nil
local notificationArea = nil
local notificationOrder = 0

local function create(className, properties)
	local instance = Instance.new(className)
	for key, value in pairs(properties or {}) do
		instance[key] = value
	end
	return instance
end

local function getScreenGui()
	if frameworkScreen and frameworkScreen.Parent then
		return frameworkScreen
	end
	local screenGui = create("ScreenGui", {
		Name = "LiquidGlassFramework",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
		Parent = playerGui,
	})
	frameworkScreen = screenGui
	return screenGui
end

-- The library puts a click handler above the content of every glass element.
-- Static glass (windows, popups, notifications) does not need clicks, so its
-- handler is moved below the content and turned off. That lets real controls
-- live inside the glass without being blocked.
local function disableElementInput(element)
	local frame = element:GetFrame()
	local handler = frame:FindFirstChild("InputHandler")
	if handler then
		handler.Active = false
		handler.ZIndex = 1
	end
end

local function createStaticPanel(config)
	config.Interaction = STATIC_INTERACTION
	local element = LiquidGlass.new(config)
	disableElementInput(element)
	return element
end

-- Build a static glass piece from a LiquidGlassPro preset (Toolbar, Panel, ...)
-- with layout overrides, so the framework uses the same pieces as the Pro demo.
local function createPresetPanel(preset, overrides)
	local config = table.clone(preset)
	for key, value in pairs(overrides) do
		config[key] = value
	end
	return createStaticPanel(config)
end

local function trimNumber(value, decimals)
	local mult = 10 ^ decimals
	return math.floor(value * mult + 0.5) / mult
end

-- Height of wrapped text at a given width, so paragraphs and notifications fit their text.
local function measureWrappedHeight(text, font, textSize, maxWidth)
	text = tostring(text or "")
	if text == "" then
		return math.ceil(textSize * 1.3)
	end
	local width = math.max(40, maxWidth)
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, textSize, font, Vector2.new(width, 100000))
	end)
	if ok and typeof(bounds) == "Vector2" and bounds.Y > 0 then
		return math.ceil(bounds.Y)
	end
	return math.ceil(textSize * 1.3)
end

local function findLabel(element, labelName)
	return element:GetContentFrame():FindFirstChild(labelName)
end

local function pointerFromInput(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	return UserInputService:GetMouseLocation()
end

local function pointInFrame(frame, point)
	local position = frame.AbsolutePosition
	local size = frame.AbsoluteSize
	return point.X >= position.X and point.X <= position.X + size.X and point.Y >= position.Y and point.Y <= position.Y + size.Y
end

-- One global input connection for the whole framework: keybind capture, closing
-- an open dropdown on an outside press, and window toggle keys.
local function ensureGlobalInput()
	if globalInputConnected then
		return
	end
	globalInputConnected = true
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if listeningKeybind then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if listeningKeybind.HandleKey then
					listeningKeybind.HandleKey(input.KeyCode)
				end
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
				if listeningKeybind.Cancel then
					listeningKeybind.Cancel()
				end
			end
			return
		end
		if activeDropdown and activeDropdown.onPress then
			local inputType = input.UserInputType
			if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
				activeDropdown.onPress(input)
			elseif inputType == Enum.UserInputType.MouseWheel and activeDropdown.onWheel then
				activeDropdown.onWheel(input)
			end
		end
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			for _, window in ipairs(windows) do
				if not window._destroyed and window.ToggleKey and input.KeyCode == window.ToggleKey then
					window:Toggle()
				end
			end
		end
	end)
end

--// 3. Notifications ------------------------------------------------------------

function Framework.Notify(self, options)
	if self ~= Framework then
		options = self
	end
	options = options or {}

	local screenGui = getScreenGui()
	if not notificationArea or not notificationArea.Parent then
		notificationArea = create("Frame", {
			Name = "Notifications",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, 16),
			Size = UDim2.fromOffset(320, 10),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			ZIndex = 100,
			Parent = screenGui,
		})
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}).Parent = notificationArea
	end

	local title = tostring(options.Title or "Notification")
	local text = tostring(options.Text or options.Content or "")
	local duration = tonumber(options.Duration) or 4

	local cardWidth = 320
	local padLeft, padRight, padTop, padBottom = 14, 14, 10, 10
	local titleHeight = 20
	local textHeight = measureWrappedHeight(text, Enum.Font.Gotham, 13, cardWidth - padLeft - padRight)
	local cardHeight = math.max(64, padTop + titleHeight + 2 + textHeight + padBottom)

	notificationOrder += 1
	local card = createStaticPanel(merge(darkGlass(options.Color or COLORS.AccentBlue, { Mix = 0.24 }), {
		Name = "Notification",
		Parent = notificationArea,
		Size = UDim2.fromOffset(cardWidth, cardHeight),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = Vector2.zero,
		ZIndex = 100,
		CornerRadius = 16,
		ContentPadding = CARD_PADDING,
		Shadow = NO_SHADOW,
	}))
	card:GetFrame().LayoutOrder = notificationOrder

	local content = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	create("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, titleHeight),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = COLORS.Text,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = content,
	})
	create("TextLabel", {
		Name = "Text",
		Position = UDim2.fromOffset(0, titleHeight + 2),
		Size = UDim2.new(1, 0, 0, textHeight),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = text,
		TextColor3 = COLORS.TextSoft,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = content,
	})
	card:SetContent(content)

	local notification = { Element = card, Closed = false }
	function notification:Close()
		if self.Closed then
			return
		end
		self.Closed = true
		card:Destroy()
		if options.OnClose then
			pcall(options.OnClose)
		end
	end

	if duration > 0 then
		task.delay(duration, function()
			if not notification.Closed then
				notification:Close()
			end
		end)
	end

	return notification
end

--// 4. Flags --------------------------------------------------------------------

function Framework.GetFlag(self, name)
	if self ~= Framework then
		name = self
	end
	return flags[name]
end

function Framework.SetFlag(self, name, value)
	if self ~= Framework then
		value = name
		name = self
	end
	local control = flagControls[name]
	if control and control.Set then
		control:Set(value, false)
	else
		flags[name] = value
	end
end

function Framework.GetFlags(self)
	local copy = {}
	for key, value in pairs(flags) do
		copy[key] = value
	end
	return copy
end

--// 5. Windows ------------------------------------------------------------------

function Framework.CreateWindow(self, options)
	if self ~= Framework then
		options = self
	end
	options = options or {}
	ensureGlobalInput()

	local title = tostring(options.Title or "Liquid Glass")
	local subtitle = if options.Subtitle ~= nil then tostring(options.Subtitle) else ""

	local width, height = 720, 470
	local size = options.Size
	if size ~= nil and typeof(size) == "Vector2" then
		if size.X >= 400 and size.Y >= 300 then
			width, height = size.X, size.Y
		end
	end

	local toggleKey = Enum.KeyCode.RightShift
	if options.ToggleKey ~= nil then
		toggleKey = options.ToggleKey
	end

	local parentGui = options.Parent or getScreenGui()

	-- The scaler keeps the window at a fixed design size and scales it to fit any screen.
	local scaler = create("Frame", {
		Name = "Window_" .. title,
		Size = UDim2.fromOffset(width, height),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 1,
		Parent = parentGui,
	})
	local scalerScale = create("UIScale", { Scale = 1 })
	scalerScale.Parent = scaler

	local scale = 1
	local function updateScale()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local fit = math.min(viewport.X / (width + 48), viewport.Y / (height + 48))
		scale = math.clamp(fit, 0.35, 1.15)
		scalerScale.Scale = scale
	end
	updateScale()

	-- Backdrop: a solid black plate behind every glass piece. It gives the window
	-- one clear shape and keeps the text readable over bright game scenes.
	local backdrop = create("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = Vector2.zero,
		BackgroundColor3 = COLORS.Backdrop,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = scaler,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 26) }).Parent = backdrop
	create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromRGB(255, 255, 255),
		Thickness = 1,
		Transparency = 0.88,
	}).Parent = backdrop

	local window = {}
	window.Name = title
	window.Title = title
	window.ToggleKey = toggleKey
	window._visible = true
	window._destroyed = false
	window._tabs = {}
	window._currentTab = nil
	window._elements = {}
	window._controls = {}
	window._connections = {}
	table.insert(windows, window)

	local function trackElement(element)
		table.insert(window._elements, element)
		return element
	end

	local function trackControl(control)
		table.insert(window._controls, control)
		return control
	end

	local function addConnection(connection)
		table.insert(window._connections, connection)
		return connection
	end

	local camera = workspace.CurrentCamera
	if camera then
		addConnection(camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
	end

	-- Header: a dark glass toolbar built from the Pro Toolbar preset. It holds
	-- the title, the subtitle, and the close button. The drag handle sits over
	-- the whole header, including the glass rim.
	local EDGE = 10
	local HEADER_HEIGHT = 56
	local TAB_HEIGHT = 34
	local TAB_EDGE = EDGE + 8
	local PAGES_TOP = EDGE + HEADER_HEIGHT + 8 + TAB_HEIGHT + 8
	local headerElement = createPresetPanel(LiquidGlass.Presets.Toolbar, merge(PANEL_THEME, {
		Name = "WindowHeader",
		Parent = scaler,
		Size = UDim2.new(1, -EDGE * 2, 0, HEADER_HEIGHT),
		Position = UDim2.fromOffset(EDGE, EDGE),
		AnchorPoint = Vector2.zero,
		ZIndex = 1,
		CornerRadius = 18,
		ContentPadding = { Left = 16, Right = 10, Top = 6, Bottom = 6 },
		Shadow = NO_SHADOW,
	}))
	trackElement(headerElement)
	local headerShell = create("Frame", {
		Name = "HeaderShell",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 90,
		Parent = headerElement:GetFrame(),
	})
	local dragHandle = create("TextButton", {
		Name = "DragHandle",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 90,
		Parent = headerShell,
	})
	local header = create("Frame", {
		Name = "Header",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = headerElement:GetContentFrame(),
	})
	local titleLabel = create("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -48, 0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = COLORS.Text,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
		Parent = header,
	})
	if subtitle ~= "" then
		create("TextLabel", {
			Name = "Subtitle",
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, -48, 0, 18),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = subtitle,
			TextColor3 = COLORS.TextSoft,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
			Parent = header,
		})
	else
		-- No subtitle: center the title vertically in the header.
		titleLabel.Size = UDim2.new(1, -48, 1, 0)
		titleLabel.TextYAlignment = Enum.TextYAlignment.Center
	end

	local closeButton
	closeButton = LiquidGlass.CreateButton("X", function()
		window:Destroy()
	end, merge(PINK_THEME, {
		Name = "CloseButton",
		Parent = header,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		CornerRadius = 20,
		ZIndex = 5,
		Shadow = NO_SHADOW,
		Interaction = interaction(1.06, 0.94),
	}))
	trackElement(closeButton)
	local closeLabel = findLabel(closeButton, "ButtonLabel")
	if closeLabel then
		closeLabel.TextSize = 15
		closeLabel.Font = Enum.Font.GothamBold
	end

	-- Tab bar: one glass pill per tab, like the pills in the Pro demo.
	local tabBar = create("Frame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(TAB_EDGE, EDGE + HEADER_HEIGHT + 8),
		Size = UDim2.new(1, -TAB_EDGE * 2, 0, TAB_HEIGHT),
		BackgroundTransparency = 1,
		Parent = scaler,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}).Parent = tabBar

	-- Pages: each tab page is a glass panel that holds its glass controls.
	local pages = create("Frame", {
		Name = "Pages",
		Position = UDim2.fromOffset(EDGE, PAGES_TOP),
		Size = UDim2.new(1, -EDGE * 2, 1, -(PAGES_TOP + EDGE)),
		BackgroundTransparency = 1,
		Parent = scaler,
	})

	-- Window dragging ------------------------------------------------------------
	local dragging = false
	local dragTouch = false
	local dragStartMouse = Vector2.zero
	local dragStartOffset = Vector2.zero
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragTouch = input.UserInputType == Enum.UserInputType.Touch
			dragStartMouse = pointerFromInput(input)
			local current = scaler.Position
			dragStartOffset = Vector2.new(current.X.Offset, current.Y.Offset)
		end
	end)
	dragHandle.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	-- End the drag on release anywhere, not only over the title bar.
	addConnection(UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			dragTouch = false
		end
	end))
	local function moveDrag(mousePosition)
		if not dragging or scale <= 0 then
			return
		end
		local delta = (mousePosition - dragStartMouse) / scale
		scaler.Position = UDim2.new(0.5, dragStartOffset.X + delta.X, 0.5, dragStartOffset.Y + delta.Y)
	end
	addConnection(UserInputService.InputChanged:Connect(function(input)
		if dragTouch then
			return
		end
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			moveDrag(UserInputService:GetMouseLocation())
		end
	end))
	addConnection(UserInputService.TouchMoved:Connect(function(touch)
		if dragging and dragTouch then
			moveDrag(Vector2.new(touch.Position.X, touch.Position.Y))
		end
	end))

	-- Tab selection ----------------------------------------------------------------
	function window:SelectTab(target)
		if type(target) == "string" then
			for _, tab in ipairs(self._tabs) do
				if tab.Name == target then
					target = tab
					break
				end
			end
		end
		if type(target) ~= "table" or not target._page then
			return
		end
		for _, tab in ipairs(self._tabs) do
			local active = tab == target
			tab._page.Visible = active
			tab._panel:SetVisible(active)
			tab._indicator.BackgroundTransparency = if active then 0 else 1
			tab._highlight.BackgroundTransparency = if active then 0.86 else 1
			tab._label.TextColor3 = if active then COLORS.Text else COLORS.TabIdle
			tab._label.Font = if active then Enum.Font.GothamBold else Enum.Font.GothamMedium
		end
		self._currentTab = target
		if activeDropdown and activeDropdown.window == self then
			activeDropdown.close()
		end
	end

	-- Keep the tab pills inside the window. Pills use their natural width when the
	-- row fits, and shrink with truncated text when it does not.
	local function layoutTabBar()
		local count = #window._tabs
		if count == 0 then
			return
		end
		local total = 0
		for _, entry in ipairs(window._tabs) do
			total += entry._pillWidth
		end
		local available = (width - TAB_EDGE * 2) - 8 * (count - 1)
		local fitAll = total > available
		local equalWidth = math.max(20, math.floor(available / count))
		for _, entry in ipairs(window._tabs) do
			local targetWidth = if fitAll then math.min(entry._pillWidth, equalWidth) else entry._pillWidth
			entry._pill:SetProperty("Size", UDim2.fromOffset(targetWidth, TAB_HEIGHT))
			if entry._padding then
				-- Narrow pills drop most of the side padding so the label keeps room.
				local side = if targetWidth >= 72 then TAB_PADDING.Left else math.max(2, math.floor(targetWidth * 0.12))
				entry._padding.PaddingLeft = UDim.new(0, side)
				entry._padding.PaddingRight = UDim.new(0, side)
			end
		end
	end

	-- Tab creation -------------------------------------------------------------------
	function window:CreateTab(tabName)
		tabName = tostring(tabName or "Tab")
		local tab = {
			Name = tabName,
			Window = window,
		}

		-- Tab pill in the tab bar
		local pillWidth = math.clamp(46 + #tabName * 8, 92, 220)
		local tabButton = LiquidGlass.CreatePill(tabName, merge(TAB_THEME, {
			Name = "Tab_" .. tabName,
			Parent = tabBar,
			AnchorPoint = Vector2.zero,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(pillWidth, TAB_HEIGHT),
			CornerRadius = TAB_HEIGHT / 2,
			ContentPadding = TAB_PADDING,
			Shadow = NO_SHADOW,
			Interaction = TUNED_INTERACTION,
			onClick = function()
				window:SelectTab(tab)
			end,
		}))
		trackElement(tabButton)
		tabButton:GetFrame().LayoutOrder = #self._tabs + 1
		tab._pill = tabButton
		tab._pillWidth = pillWidth
		local pillContent = tabButton:GetFrame():FindFirstChild("ContentContainer")
		tab._padding = if pillContent then pillContent:FindFirstChildOfClass("UIPadding") else nil

		local tabContent = create("Frame", { Name = "TabContent", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
		local highlight = create("Frame", {
			Name = "Highlight",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = COLORS.AccentBlue,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 1,
			Parent = tabContent,
		})
		create("UICorner", { CornerRadius = UDim.new(0, 12) }).Parent = highlight
		local indicator = create("Frame", {
			Name = "Indicator",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 3),
			Size = UDim2.fromOffset(24, 3),
			BackgroundColor3 = COLORS.Text,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = tabContent,
		})
		create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = indicator

		local tabLabel = create("TextLabel", {
			Name = "TabLabel",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			Text = tabName,
			TextColor3 = COLORS.TabIdle,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
			Parent = tabContent,
		})
		tabButton:SetContent(tabContent)

		-- Page panel built from the Pro Panel preset, dark like the window.
		local pagePanel = createPresetPanel(LiquidGlass.Presets.Panel, merge(PANEL_THEME, {
			Name = "PagePanel_" .. tabName,
			Parent = pages,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 0),
			AnchorPoint = Vector2.zero,
			ZIndex = 1,
			CornerRadius = 20,
			ContentPadding = { Left = 6, Right = 6, Top = 8, Bottom = 8 },
			Shadow = NO_SHADOW,
		}))
		trackElement(pagePanel)
		pagePanel:GetFrame().Visible = false

		-- Scrollable page for the tab content
		local page = create("ScrollingFrame", {
			Name = "Page_" .. tabName,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = COLORS.Text,
			ScrollBarImageTransparency = 0.6,
			ClipsDescendants = true,
			Visible = false,
			Parent = pagePanel:GetContentFrame(),
		})
		addConnection(page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if activeDropdown and activeDropdown.window == window then
				activeDropdown.close()
			end
		end))
		local pageContent = create("Frame", {
			Name = "Content",
			Size = UDim2.new(1, -4, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = page,
		})
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}).Parent = pageContent
		create("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 14),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}).Parent = pageContent

		tab._page = page
		tab._panel = pagePanel
		tab._pageContent = pageContent
		tab._indicator = indicator
		tab._highlight = highlight
		tab._label = tabLabel
		tab._rowIndex = 0

		local function nextOrder()
			tab._rowIndex += 1
			return tab._rowIndex
		end

		local function addRow(height, rowName)
			return create("Frame", {
				Name = rowName or "Row",
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, 0, 0, height),
				BackgroundTransparency = 1,
				Parent = pageContent,
			})
		end

		local function addRowLabel(row, text, reserve)
			return create("TextLabel", {
				Name = "Label",
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.new(1, -(reserve or 244), 1, 0),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				Text = text,
				TextColor3 = COLORS.Label,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
		end

		local RIGHT_ANCHOR = Vector2.new(1, 0.5)
		local RIGHT_POSITION = UDim2.new(1, 0, 0.5, 0)

		function tab:Select()
			window:SelectTab(tab)
		end

		-- Section / Divider / Label / Paragraph ----------------------------------------
		function tab:CreateSection(sectionTitle)
			local row = addRow(32, "SectionRow")
			create("TextLabel", {
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.new(1, 0, 1, -4),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = tostring(sectionTitle or "Section"),
				TextColor3 = COLORS.Text,
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Bottom,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
			local line = create("Frame", {
				Position = UDim2.new(0, 0, 1, -1),
				Size = UDim2.new(1, 0, 0, 1),
				BackgroundColor3 = COLORS.AccentBlue,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Parent = row,
			})
			create("UIGradient", {
				Color = ColorSequence.new(COLORS.AccentBlue),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.3),
					NumberSequenceKeypoint.new(0.55, 0.75),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}).Parent = line
			local control = {}
			function control:Destroy()
				row:Destroy()
			end
			return trackControl(control)
		end

		function tab:CreateDivider()
			local row = addRow(9, "DividerRow")
			create("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				Size = UDim2.new(1, 0, 0, 1),
				BackgroundColor3 = COLORS.Text,
				BackgroundTransparency = 0.75,
				BorderSizePixel = 0,
				Parent = row,
			})
			local control = {}
			function control:Destroy()
				row:Destroy()
			end
			return trackControl(control)
		end

		function tab:CreateLabel(text)
			local row = addRow(24, "LabelRow")
			local label = create("TextLabel", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Font = Enum.Font.Gotham,
				Text = tostring(text or ""),
				TextColor3 = COLORS.Label,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
			local control = {}
			function control:SetText(newText)
				label.Text = tostring(newText or "")
			end
			function control:Destroy()
				row:Destroy()
			end
			return trackControl(control)
		end

		function tab:CreateParagraph(config)
			config = config or {}
			-- Row width inside a page: window width minus the panel, page, and row padding.
			local textWidth = math.max(120, width - 52)
			local titleHeight = 20
			local gap = 2
			local row = addRow(titleHeight + gap + 18, "ParagraphRow")
			local titleLabel = create("TextLabel", {
				Name = "Title",
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.new(1, 0, 0, titleHeight),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = tostring(config.Title or ""),
				TextColor3 = COLORS.Text,
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
			local contentLabel = create("TextLabel", {
				Name = "Content",
				Position = UDim2.fromOffset(0, titleHeight + gap),
				Size = UDim2.new(1, 0, 0, 18),
				BackgroundTransparency = 1,
				Font = Enum.Font.Gotham,
				Text = tostring(config.Content or ""),
				TextColor3 = COLORS.TextSoft,
				TextSize = 13,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				Parent = row,
			})
			local function resize()
				local textHeight = measureWrappedHeight(contentLabel.Text, Enum.Font.Gotham, 13, textWidth)
				local top = if titleLabel.Text ~= "" then titleHeight + gap else 0
				contentLabel.Position = UDim2.fromOffset(0, top)
				contentLabel.Size = UDim2.new(1, 0, 0, textHeight)
				row.Size = UDim2.new(1, 0, 0, top + textHeight + 2)
			end
			resize()
			local control = {}
			function control:Set(newConfig)
				newConfig = newConfig or {}
				if newConfig.Title ~= nil then
					titleLabel.Text = tostring(newConfig.Title)
				end
				if newConfig.Content ~= nil then
					contentLabel.Text = tostring(newConfig.Content)
				end
				resize()
			end
			function control:Destroy()
				row:Destroy()
			end
			return trackControl(control)
		end

		-- Button ----------------------------------------------------------------------
		function tab:CreateButton(config)
			config = config or {}
			local name = tostring(config.Name or "Button")
			local row = addRow(44, "ButtonRow")
			addRowLabel(row, name, 132)
			local element = LiquidGlass.CreateButton(tostring(config.ButtonText or "Run"), function()
				if config.Callback then
					config.Callback()
				end
			end, merge(BUTTON_THEME, {
				Name = "Button_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(112, 36),
				CornerRadius = 14,
				Shadow = NO_SHADOW,
				Interaction = CONTROL_INTERACTION,
			}))
			trackElement(element)
			local label = findLabel(element, "ButtonLabel")
			if label then
				label.TextSize = 14
				label.TextTruncate = Enum.TextTruncate.AtEnd
			end
			local control = {}
			function control:Destroy()
				element:Destroy()
				row:Destroy()
			end
			return trackControl(control)
		end

		-- Toggle ----------------------------------------------------------------------
		function tab:CreateToggle(config)
			config = config or {}
			local name = tostring(config.Name or "Toggle")
			local flag = config.Flag
			local state = config.Default == true
			local row = addRow(44, "ToggleRow")
			addRowLabel(row, name, 100)

			local control
			local toggle = LiquidGlass.new(merge(CONTROL_THEME, {
				Name = "Toggle_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(76, 36),
				CornerRadius = 18,
				Shadow = NO_SHADOW,
				Interaction = interaction(1.03, 0.97),
				onClick = function()
					control:Set(not state, false)
				end,
			}))
			trackElement(toggle)

			local toggleContent = create("Frame", { Name = "ToggleContent", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
			local track = create("Frame", {
				Name = "Track",
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0, 0),
				BackgroundColor3 = COLORS.AccentGreen,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Parent = toggleContent,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = track
			local knob = create("Frame", {
				Name = "Knob",
				Position = UDim2.fromOffset(2, 2),
				Size = UDim2.fromOffset(16, 16),
				BackgroundColor3 = Color3.fromRGB(206, 216, 232),
				BorderSizePixel = 0,
				Parent = toggleContent,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = knob
			local stateLabel = create("TextLabel", {
				Name = "State",
				Position = UDim2.fromOffset(22, 2),
				Size = UDim2.fromOffset(28, 16),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = "Off",
				TextColor3 = COLORS.Label,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Parent = toggleContent,
			})
			toggle:SetContent(toggleContent)

			local function applyVisual(animate)
				local targetPosition = if state then UDim2.fromOffset(34, 2) else UDim2.fromOffset(2, 2)
				local targetColor = if state then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(206, 216, 232)
				local targetTrack = if state then 0.78 else 1
				stateLabel.Text = if state then "On" else "Off"
				stateLabel.Position = if state then UDim2.fromOffset(4, 2) else UDim2.fromOffset(22, 2)
				if animate then
					local tweenInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					TweenService:Create(knob, tweenInfo, {
						Position = targetPosition,
						BackgroundColor3 = targetColor,
					}):Play()
					TweenService:Create(track, tweenInfo, {
						BackgroundTransparency = targetTrack,
					}):Play()
				else
					knob.Position = targetPosition
					knob.BackgroundColor3 = targetColor
					track.BackgroundTransparency = targetTrack
				end
			end

			control = {}
			function control:Set(value, silent)
				local newState = value == true
				state = newState
				applyVisual(true)
				if flag then
					flags[flag] = state
				end
				if not silent and config.Callback then
					config.Callback(state)
				end
			end
			function control:Get()
				return state
			end
			function control:Destroy()
				if flag and flagControls[flag] == control then
					flagControls[flag] = nil
				end
				toggle:Destroy()
				row:Destroy()
			end

			applyVisual(false)
			if flag then
				flags[flag] = state
				flagControls[flag] = control
			end
			return trackControl(control)
		end

		-- Slider ----------------------------------------------------------------------
		function tab:CreateSlider(config)
			config = config or {}
			local name = tostring(config.Name or "Slider")
			local flag = config.Flag
			local minValue = tonumber(config.Min) or 0
			local maxValue = tonumber(config.Max) or 100
			if maxValue <= minValue then
				maxValue = minValue + 1
			end
			local step = tonumber(config.Step) or 1
			if step <= 0 then
				step = 1
			end
			local suffix = tostring(config.Suffix or "")
			local decimals = 0
			if step < 1 then
				decimals = 1
				if step < 0.1 then
					decimals = 2
				end
			end

			local function snap(input)
				local clamped = math.clamp(tonumber(input) or minValue, minValue, maxValue)
				local steps = math.floor((clamped - minValue) / step + 0.5)
				return math.clamp(trimNumber(minValue + steps * step, decimals), minValue, maxValue)
			end

			local value = snap(config.Default or minValue)
			local row = addRow(46, "SliderRow")
			create("TextLabel", {
				Name = "Label",
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.new(1, -304, 1, 0),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				Text = name,
				TextColor3 = COLORS.Label,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
			local valueLabel = create("TextLabel", {
				Name = "Value",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -232, 0.5, 0),
				Size = UDim2.fromOffset(60, 20),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				Text = "",
				TextColor3 = COLORS.AccentBlue,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})

			local control
			local slider = LiquidGlass.new(merge(SLIDER_THEME, {
				Name = "Slider_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(220, 28),
				CornerRadius = 14,
				Shadow = NO_SHADOW,
				Interaction = interaction(1, 1),
			}))
			trackElement(slider)

			local sliderContent = create("Frame", { Name = "SliderContent", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
			local track = create("Frame", {
				Name = "Track",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, 4),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BackgroundTransparency = 0.84,
				BorderSizePixel = 0,
				Parent = sliderContent,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = track
			local fill = create("Frame", {
				Name = "Fill",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(0, 0, 0, 4),
				BackgroundColor3 = COLORS.AccentBlue,
				BackgroundTransparency = 0.05,
				BorderSizePixel = 0,
				Parent = sliderContent,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = fill
			local knob = create("Frame", {
				Name = "Knob",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(12, 12),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BorderSizePixel = 0,
				Parent = sliderContent,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = knob
			slider:SetContent(sliderContent)

			local function formatValue()
				if decimals == 0 then
					return tostring(math.floor(value + 0.5)) .. suffix
				end
				return string.format("%." .. decimals .. "f", value) .. suffix
			end

			local function applyVisual()
				local fraction = (value - minValue) / (maxValue - minValue)
				knob.Position = UDim2.fromScale(fraction, 0.5)
				fill.Size = UDim2.new(fraction, 0, 0, 4)
				valueLabel.Text = formatValue()
			end

			local controlConnections = {}
			control = {}
			function control:Set(newValue, silent)
				local snapped = snap(newValue)
				if snapped == value then
					return
				end
				value = snapped
				applyVisual()
				if flag then
					flags[flag] = value
				end
				if not silent and config.Callback then
					config.Callback(value)
				end
			end
			function control:Get()
				return value
			end
			function control:Destroy()
				if flag and flagControls[flag] == control then
					flagControls[flag] = nil
				end
				for _, connection in ipairs(controlConnections) do
					if connection.Connected ~= false then
						connection:Disconnect()
					end
				end
				controlConnections = {}
				slider:Destroy()
				row:Destroy()
			end

			local dragging = false
			local dragTouch = false
			local function connectControl(connection)
				table.insert(controlConnections, connection)
				return connection
			end
			local function setFromX(xPosition)
				local widthPixels = sliderContent.AbsoluteSize.X
				if widthPixels <= 0 then
					return
				end
				local fraction = math.clamp((xPosition - sliderContent.AbsolutePosition.X) / widthPixels, 0, 1)
				control:Set(minValue + fraction * (maxValue - minValue), false)
			end

			local handler = slider:GetFrame():FindFirstChild("InputHandler")
			if handler then
				connectControl(handler.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = true
						dragTouch = false
						setFromX(UserInputService:GetMouseLocation().X)
					elseif input.UserInputType == Enum.UserInputType.Touch then
						dragging = true
						dragTouch = true
						setFromX(input.Position.X)
					end
				end))
				connectControl(handler.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						dragging = false
						dragTouch = false
					end
				end))
			end
			-- Drag tracking is global, so the drag keeps working and always ends when the pointer leaves the slider.
			connectControl(UserInputService.InputChanged:Connect(function(input)
				if dragging and not dragTouch and input.UserInputType == Enum.UserInputType.MouseMovement then
					setFromX(UserInputService:GetMouseLocation().X)
				end
			end))
			connectControl(UserInputService.TouchMoved:Connect(function(touch)
				if dragging and dragTouch then
					setFromX(touch.Position.X)
				end
			end))
			connectControl(UserInputService.InputEnded:Connect(function(input)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
					dragging = false
					dragTouch = false
				end
			end))

			applyVisual()
			if flag then
				flags[flag] = value
				flagControls[flag] = control
			end
			return trackControl(control)
		end

		-- Dropdown --------------------------------------------------------------------
		function tab:CreateDropdown(config)
			config = config or {}
			local name = tostring(config.Name or "Dropdown")
			local flag = config.Flag
			local multi = config.Multi == true
			local options = {}
			for _, option in ipairs(config.Options or {}) do
				options[#options + 1] = tostring(option)
			end

			local function optionExists(text)
				for _, option in ipairs(options) do
					if option == text then
						return true
					end
				end
				return false
			end

			local selected = nil
			local selectedSet = {}
			if multi then
				local defaults = config.Default
				if type(defaults) == "table" then
					for _, entry in ipairs(defaults) do
						local text = tostring(entry)
						if optionExists(text) then
							selectedSet[text] = true
						end
					end
				elseif defaults ~= nil then
					local text = tostring(defaults)
					if optionExists(text) then
						selectedSet[text] = true
					end
				end
			else
				local default = config.Default
				if default ~= nil and optionExists(tostring(default)) then
					selected = tostring(default)
				elseif #options > 0 then
					selected = options[1]
				end
			end

			local row = addRow(46, "DropdownRow")
			addRowLabel(row, name)

			local control
			local header = nil
			local headerLabel = nil
			local popup = nil
			local optionRows = {}

			local function displayText()
				if multi then
					local parts = {}
					for _, option in ipairs(options) do
						if selectedSet[option] then
							parts[#parts + 1] = option
						end
					end
					if #parts == 0 then
						return "Select..."
					end
					return table.concat(parts, ", ")
				end
				return selected or "Select..."
			end

			local function closePopup()
				if activeDropdown and activeDropdown.control == control then
					activeDropdown = nil
				end
				if popup then
					popup:Destroy()
					popup = nil
				end
				optionRows = {}
			end

			local function refreshOptionLabels()
				for _, entry in ipairs(optionRows) do
					if entry.label then
						local isSelected = if multi then selectedSet[entry.option] == true else selected == entry.option
						entry.label.TextColor3 = if isSelected then COLORS.Selected else COLORS.Text
					end
				end
			end

			local function applySelection(silent)
				if headerLabel then
					headerLabel.Text = displayText()
				end
				refreshOptionLabels()
				if flag then
					flags[flag] = control:Get()
				end
				if not silent and config.Callback then
					config.Callback(control:Get())
				end
			end

			local function selectOption(option)
				if multi then
					if selectedSet[option] then
						selectedSet[option] = nil
					else
						selectedSet[option] = true
					end
					applySelection(false)
				else
					if selected == option then
						closePopup()
						return
					end
					selected = option
					applySelection(false)
					closePopup()
				end
			end

			local function buildPopup()
				if activeDropdown then
					activeDropdown.close()
				end

				local optionHeight = 32
				local optionGap = 4
				local popupWidth = 224
				local contentHeight = #options * (optionHeight + optionGap) - optionGap
				if contentHeight < 0 then
					contentHeight = 0
				end
				local popupHeight = math.min(16 + contentHeight, 252)

				local headerFrame = header:GetFrame()
				local scaleNow = scalerScale.Scale
				if scaleNow <= 0 then
					scaleNow = 1
				end
				local headerX = (headerFrame.AbsolutePosition.X - scaler.AbsolutePosition.X) / scaleNow
				local headerY = (headerFrame.AbsolutePosition.Y - scaler.AbsolutePosition.Y) / scaleNow
				local headerW = headerFrame.AbsoluteSize.X / scaleNow
				local headerH = headerFrame.AbsoluteSize.Y / scaleNow

				local x = headerX + headerW - popupWidth
				local y = headerY + headerH + 6
				if y + popupHeight > height - 4 then
					y = headerY - popupHeight - 6
				end
				x = math.clamp(x, 4, math.max(4, width - popupWidth - 4))
				y = math.clamp(y, 4, math.max(4, height - popupHeight - 4))

				popup = createStaticPanel(merge(darkGlass(COLORS.AccentPurple, { Mix = 0.18 }), {
					Name = "DropdownPopup",
					Parent = scaler,
					Size = UDim2.fromOffset(popupWidth, popupHeight),
					Position = UDim2.fromOffset(x, y),
					AnchorPoint = Vector2.zero,
					ZIndex = 50,
					CornerRadius = 14,
					ContentPadding = POPUP_PADDING,
					Shadow = NO_SHADOW,
				}))

				local popupContent = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
				local scroll = create("ScrollingFrame", {
					Name = "Options",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					CanvasSize = UDim2.new(0, 0, 0, 0),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					ScrollBarThickness = 2,
					ScrollBarImageColor3 = COLORS.Text,
					ScrollBarImageTransparency = 0.5,
					Parent = popupContent,
				})
				local list = create("Frame", {
					Name = "List",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Parent = scroll,
				})
				create("UIListLayout", {
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Left,
					VerticalAlignment = Enum.VerticalAlignment.Top,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, optionGap),
				}).Parent = list

				for index, option in ipairs(options) do
					local isSelected = if multi then selectedSet[option] == true else selected == option
					local pill = LiquidGlass.CreatePill(option, merge(TAB_THEME, {
						Name = "Option_" .. option,
						Parent = list,
						AnchorPoint = Vector2.zero,
						Position = UDim2.fromOffset(0, 0),
						Size = UDim2.new(1, 0, 0, optionHeight),
						CornerRadius = 10,
						ContentPadding = OPTION_PADDING,
						Shadow = NO_SHADOW,
						Interaction = TUNED_INTERACTION,
						onClick = function()
							selectOption(option)
						end,
					}))
					pill:GetFrame().LayoutOrder = index
					local pillLabel = findLabel(pill, "PillLabel")
					if pillLabel then
						pillLabel.TextColor3 = if isSelected then COLORS.Selected else COLORS.Text
						pillLabel.TextTruncate = Enum.TextTruncate.AtEnd
					end
					optionRows[index] = { pill = pill, label = pillLabel, option = option }
				end
				popup:SetContent(popupContent)
				activeDropdown = {
					control = control,
					close = closePopup,
					window = window,
					onWheel = function()
						-- The wheel scrolls the option list while the pointer is over it.
						local point = UserInputService:GetMouseLocation()
						if popup and pointInFrame(popup:GetFrame(), point) then
							return
						end
						closePopup()
					end,
					onPress = function(input)
						local point = pointerFromInput(input)
						-- Presses inside the popup belong to its options. Presses on the
						-- header toggle the popup through the header click.
						if popup and pointInFrame(popup:GetFrame(), point) then
							return
						end
						if header and pointInFrame(header:GetFrame(), point) then
							return
						end
						closePopup()
					end,
				}
			end

			local function togglePopup()
				if popup then
					closePopup()
				else
					buildPopup()
				end
			end

			header = LiquidGlass.CreateButton(displayText(), function()
				togglePopup()
			end, merge(PURPLE_THEME, {
				Name = "Dropdown_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(220, 40),
				CornerRadius = 14,
				Shadow = NO_SHADOW,
				Interaction = CONTROL_INTERACTION,
			}))
			trackElement(header)
			headerLabel = findLabel(header, "ButtonLabel")
			if headerLabel then
				headerLabel.TextXAlignment = Enum.TextXAlignment.Left
				headerLabel.TextTruncate = Enum.TextTruncate.AtEnd
				headerLabel.TextSize = 13
			end

			control = {}
			function control:Get()
				if multi then
					local parts = {}
					for _, option in ipairs(options) do
						if selectedSet[option] then
							parts[#parts + 1] = option
						end
					end
					return parts
				end
				return selected
			end
			function control:Set(value, silent)
				if multi then
					selectedSet = {}
					if type(value) == "table" then
						for _, entry in ipairs(value) do
							local text = tostring(entry)
							if optionExists(text) then
								selectedSet[text] = true
							end
						end
					elseif value ~= nil then
						local text = tostring(value)
						if optionExists(text) then
							selectedSet[text] = true
						end
					end
				else
					local text = if value ~= nil then tostring(value) else nil
					if text ~= nil and optionExists(text) then
						selected = text
					end
				end
				applySelection(silent)
			end
			function control:Destroy()
				if activeDropdown and activeDropdown.control == control then
					closePopup()
				end
				if flag and flagControls[flag] == control then
					flagControls[flag] = nil
				end
				header:Destroy()
				row:Destroy()
			end

			if flag then
				flags[flag] = control:Get()
				flagControls[flag] = control
			end
			return trackControl(control)
		end

		-- Input -----------------------------------------------------------------------
		function tab:CreateInput(config)
			config = config or {}
			local name = tostring(config.Name or "Input")
			local flag = config.Flag
			local lastValue = tostring(config.Default or "")
			local row = addRow(44, "InputRow")
			addRowLabel(row, name)

			local input = LiquidGlass.new(merge(CONTROL_THEME, {
				Name = "Input_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(220, 40),
				CornerRadius = 12,
				Shadow = NO_SHADOW,
				Interaction = interaction(1, 1),
			}))
			trackElement(input)

			local inputContent = create("Frame", { Name = "InputContent", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
			local box = create("TextBox", {
				Name = "TextBox",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.Gotham,
				Text = lastValue,
				PlaceholderText = tostring(config.Placeholder or "Type here..."),
				PlaceholderColor3 = COLORS.TextMuted,
				TextColor3 = COLORS.Text,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				ClearTextOnFocus = false,
				ClipsDescendants = true,
				Parent = inputContent,
			})
			input:SetContent(inputContent)

			local handler = input:GetFrame():FindFirstChild("InputHandler")
			if handler then
				handler.InputBegan:Connect(function(inputObject)
					if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
						box:CaptureFocus()
					end
				end)
			end

			local control
			local function commit()
				local text = tostring(box.Text or "")
				if text == lastValue then
					return
				end
				lastValue = text
				if flag then
					flags[flag] = text
				end
				if config.Callback then
					config.Callback(text)
				end
			end
			box.FocusLost:Connect(function()
				commit()
			end)

			control = {}
			function control:Get()
				return lastValue
			end
			function control:Set(text, silent)
				text = tostring(text or "")
				lastValue = text
				box.Text = text
				if flag then
					flags[flag] = text
				end
				if not silent and config.Callback then
					config.Callback(text)
				end
			end
			function control:Destroy()
				if flag and flagControls[flag] == control then
					flagControls[flag] = nil
				end
				input:Destroy()
				row:Destroy()
			end

			if flag then
				flags[flag] = lastValue
				flagControls[flag] = control
			end
			return trackControl(control)
		end

		-- Keybind ---------------------------------------------------------------------
		function tab:CreateKeybind(config)
			config = config or {}
			local name = tostring(config.Name or "Keybind")
			local flag = config.Flag
			local key = config.Default
			local row = addRow(44, "KeybindRow")
			addRowLabel(row, name, 164)

			local control
			local button = nil
			local function keyText()
				if key ~= nil then
					return tostring(key.Name)
				end
				return "None"
			end

			local function apply(silent)
				if button then
					local label = findLabel(button, "ButtonLabel")
					if label then
						label.Text = keyText()
					end
				end
				if flag then
					flags[flag] = if key ~= nil then tostring(key.Name) else nil
				end
				if not silent and config.Callback then
					config.Callback(key)
				end
			end

			button = LiquidGlass.CreateButton(keyText(), function()
				if listeningKeybind == control then
					listeningKeybind = nil
					apply(true)
					return
				end
				if listeningKeybind and listeningKeybind.Cancel then
					listeningKeybind.Cancel()
				end
				listeningKeybind = control
				local label = findLabel(button, "ButtonLabel")
				if label then
					label.Text = "Press a key..."
				end
			end, merge(PINK_THEME, {
				Name = "Keybind_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(140, 36),
				CornerRadius = 14,
				Shadow = NO_SHADOW,
				Interaction = CONTROL_INTERACTION,
			}))
			trackElement(button)
			local buttonLabel = findLabel(button, "ButtonLabel")
			if buttonLabel then
				buttonLabel.TextSize = 13
				buttonLabel.TextTruncate = Enum.TextTruncate.AtEnd
			end

			control = {}
			function control.HandleKey(keyCode)
				listeningKeybind = nil
				local changed = false
				if keyCode == Enum.KeyCode.Backspace or keyCode == Enum.KeyCode.Delete then
					if key ~= nil then
						key = nil
						changed = true
					end
				elseif keyCode ~= Enum.KeyCode.Escape then
					if key ~= keyCode then
						key = keyCode
						changed = true
					end
				end
				apply(not changed)
			end
			function control.Cancel()
				listeningKeybind = nil
				apply(true)
			end
			function control:Set(newKey, silent)
				if type(newKey) == "string" then
					local ok, resolved = pcall(function()
						return Enum.KeyCode[newKey]
					end)
					newKey = if ok then resolved else nil
				elseif newKey ~= nil and typeof(newKey) ~= "EnumItem" then
					newKey = nil
				end
				key = newKey
				apply(silent)
			end
			function control:Get()
				return key
			end
			function control:Destroy()
				if listeningKeybind == control then
					listeningKeybind = nil
				end
				if flag and flagControls[flag] == control then
					flagControls[flag] = nil
				end
				button:Destroy()
				row:Destroy()
			end

			if flag then
				flags[flag] = if key ~= nil then tostring(key.Name) else nil
				flagControls[flag] = control
			end
			return trackControl(control)
		end

		table.insert(self._tabs, tab)
		layoutTabBar()
		if #self._tabs == 1 then
			self:SelectTab(tab)
		end
		return tab
	end

	-- Window public methods ---------------------------------------------------------
	function window:SetVisible(visible)
		visible = visible == true
		self._visible = visible
		scaler.Visible = visible
		if not visible then
			if activeDropdown and activeDropdown.window == self then
				activeDropdown.close()
			end
			-- Clear hover and press state so no control stays lit while hidden.
			for _, element in ipairs(self._elements) do
				if element.ClearInteractionState then
					element:ClearInteractionState()
				end
			end
		end
	end

	function window:IsVisible()
		return self._visible
	end

	function window:Toggle()
		self:SetVisible(not self._visible)
	end

	function window:Destroy()
		if self._destroyed then
			return
		end
		self._destroyed = true
		if activeDropdown and activeDropdown.window == self then
			activeDropdown.close()
		end
		for _, control in ipairs(self._controls) do
			if control.Destroy then
				local ok, err = pcall(control.Destroy, control)
				if not ok then
					warn("[LiquidGlassFramework] control destroy error: " .. tostring(err))
				end
			end
		end
		self._controls = {}
		for _, connection in ipairs(self._connections) do
			if connection.Connected ~= false then
				connection:Disconnect()
			end
		end
		self._connections = {}
		for _, element in ipairs(self._elements) do
			element:Destroy()
		end
		self._elements = {}
		scaler:Destroy()
		for index, entry in ipairs(windows) do
			if entry == self then
				table.remove(windows, index)
				break
			end
		end
		if options.OnClose then
			local ok, err = pcall(options.OnClose)
			if not ok then
				warn("[LiquidGlassFramework] OnClose error: " .. tostring(err))
			end
		end
	end

	return window
end

return Framework
