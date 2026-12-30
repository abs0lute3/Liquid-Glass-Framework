--[[
    Liquid Glass Framework
    A window and tab UI framework for Roblox scripts, built on LiquidGlassPro.luau.

    Usage (executor):
      local Framework = loadstring(game:HttpGet("https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassFramework.luau"))()

      This loads LiquidGlassPro.luau by itself, from disk first, then from GitHub.

    Usage (LocalScript, optional):
      1. Put LiquidGlassPro.luau and LiquidGlassFramework.luau in ReplicatedStorage as ModuleScripts.
      2. In a LocalScript:
           local Framework = require(game:GetService("ReplicatedStorage"):WaitForChild("LiquidGlassFramework"))
           local Window = Framework:CreateWindow({ Title = "My Panel", Subtitle = "Demo" })
           local Tab = Window:CreateTab("Main")
           Tab:CreateButton({ Name = "Click me", Callback = function() print("hi") end })

    Framework API:
      Framework:CreateWindow({ Title, Subtitle, Size, ToggleKey, Parent, OnClose }) -> Window
      Framework:Notify({ Title, Text, Duration, Color }) -> Notification
      Framework:GetFlag(name), Framework:SetFlag(name, value), Framework:GetFlags()
      Framework.LiquidGlass -> the LiquidGlassPro library table
      Framework.Version  -> "1.2.0"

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

    Animations:
      Windows fade and scale in and out. The tab selection slides between tabs and
      the new page fades in. Toggles, sliders, dropdowns, inputs, notifications and
      the close button use short ease-out animations.
]]

--// 1. Load LiquidGlassPro ------------------------------------------------------

local LIBRARY_URL = "https://raw.githubusercontent.com/abs0lute3/Liquid-Glass-Framework/main/LiquidGlassPro.luau"

local LiquidGlass = (function()
	-- Executor: load LiquidGlassPro.luau from disk, then from GitHub.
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

	-- LocalScript use: a ModuleScript in ReplicatedStorage.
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

	-- LocalScript use: a ModuleScript next to this one.
	local siblingOk, sibling = pcall(function()
		return script.Parent:FindFirstChild("LiquidGlassPro")
	end)
	if siblingOk and sibling and sibling:IsA("ModuleScript") then
		local loaded, result = pcall(require, sibling)
		if loaded and type(result) == "table" then
			return result
		end
	end

	error("[LiquidGlassFramework] LiquidGlassPro not found. In an executor, put LiquidGlassPro.luau next to this script, or allow readfile or HttpGet to GitHub. In a LocalScript, add LiquidGlassPro.luau to ReplicatedStorage as a ModuleScript.")
end)()

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--// 2. Shared state and helpers -------------------------------------------------

local Framework = {}
Framework.Version = "1.2.0"
Framework.LiquidGlass = LiquidGlass

-- Neutral dark palette, close to the Apple dark interface colors. Color is used
-- only where it has a meaning: blue for focus and selection, green for switches.
local COLORS = {
	Text = Color3.fromRGB(245, 245, 247),
	Label = Color3.fromRGB(232, 232, 236),
	TextSoft = Color3.fromRGB(168, 168, 173),
	TextMuted = Color3.fromRGB(118, 118, 123),
	TabIdle = Color3.fromRGB(152, 152, 157),
	Accent = Color3.fromRGB(10, 132, 255),
	Green = Color3.fromRGB(48, 209, 88),
	Backdrop = Color3.fromRGB(0, 0, 0),
	GlassDeep = Color3.fromRGB(12, 12, 14),
	Sep = Color3.fromRGB(255, 255, 255),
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
local CONTROL_INTERACTION = interaction(1.02, 0.96)
local OPTION_INTERACTION = interaction(1.01, 0.99)

--// Theme ------------------------------------------------------------------------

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

-- A thin white rim that is a little brighter in the middle of each edge.
local function glassStops(edge, center)
	edge = edge or 0.87
	center = center or math.max(0.5, edge - 0.18)
	local side = (edge + center) / 2
	return {
		{ Position = 0, Color = COLORS.Sep, Transparency = edge },
		{ Position = 0.3, Color = COLORS.Sep, Transparency = side },
		{ Position = 0.5, Color = COLORS.Sep, Transparency = center },
		{ Position = 0.7, Color = COLORS.Sep, Transparency = side },
		{ Position = 1, Color = COLORS.Sep, Transparency = edge },
	}
end

-- Neutral dark glass: a near-black base, a gray frost tint, and a white rim.
local function darkGlass(options)
	options = options or {}
	local panel = options.Panel == true
	local tint = options.Tint or (if panel then Color3.fromRGB(22, 22, 25) else Color3.fromRGB(38, 38, 42))
	return {
		Frost = {
			Intensity = 0.8,
			Tint = tint,
			TintOpacity = options.TintOpacity or (if panel then 0.86 else 0.62),
			NoiseOpacity = 0.012,
			Layers = 2,
		},
		Background = {
			Color = COLORS.GlassDeep,
			Transparency = options.Behind or (if panel then 0.1 else 0.35),
			GradientEnabled = false,
		},
		Depth = {
			Enabled = true,
			TopGlowColor = COLORS.Sep,
			TopGlowOpacity = if panel then 0.05 else 0.07,
			BottomShadowColor = COLORS.Backdrop,
			BottomShadowOpacity = 0.2,
			InnerGlowColor = COLORS.Sep,
			InnerGlowOpacity = 0.035,
		},
		BorderGradient = {
			Enabled = true,
			Thickness = 1,
			Colors = glassStops(options.Edge, options.Shine),
		},
		Chromatic = if panel
			then { Enabled = true, Intensity = 0.35, Opacity = 0.05 }
			else { Enabled = false },
		Refraction = if panel
			then { Enabled = true, Intensity = 5, EdgeWidth = 16, Layers = 2 }
			else { Enabled = false },
	}
end

local PANEL_THEME = darkGlass({ Panel = true })
local HEADER_THEME = darkGlass({ Panel = true, Tint = Color3.fromRGB(26, 26, 29), Edge = 0.86 })
local TABBAR_THEME = darkGlass({ Panel = true, Tint = Color3.fromRGB(30, 30, 33), TintOpacity = 0.78, Behind = 0.2, Edge = 0.88 })
local BUTTON_THEME = darkGlass({ Tint = Color3.fromRGB(58, 58, 64), TintOpacity = 0.58, Behind = 0.3, Edge = 0.84, Shine = 0.68 })
local FIELD_THEME = darkGlass({ Tint = Color3.fromRGB(34, 34, 38), TintOpacity = 0.64, Behind = 0.32, Edge = 0.86 })
local OPTION_THEME = darkGlass({ Tint = Color3.fromRGB(48, 48, 54), TintOpacity = 0.5, Behind = 0.4, Edge = 0.88 })
local POPUP_THEME = darkGlass({ Panel = true, Tint = Color3.fromRGB(32, 32, 36), TintOpacity = 0.84, Behind = 0.14 })
local NOTIFY_THEME = darkGlass({ Panel = true, Tint = Color3.fromRGB(30, 30, 34), TintOpacity = 0.84, Behind = 0.14 })
local CLOSE_THEME = darkGlass({ Tint = Color3.fromRGB(56, 56, 62), TintOpacity = 0.55, Behind = 0.3, Edge = 0.86 })

local POPUP_PADDING = { Left = 6, Right = 6, Top = 6, Bottom = 6 }
local OPTION_PADDING = { Left = 10, Right = 10, Top = 0, Bottom = 0 }
local CARD_PADDING = { Left = 14, Right = 14, Top = 10, Bottom = 10 }

-- Notifications sit 16 px from the screen edge. Each card slides in from
-- 28 px to the right, inside a fade layer that reaches 12 px past the screen
-- edge, because a canvas group clips its content to its own bounds.
local NOTIFY_WIDTH = 320
local NOTIFY_SLIDE = 28
local NOTIFY_EDGE = 16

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

-- Play a short tween and return it so the caller can cancel it.
local function tweenProperty(instance, duration, style, direction, goals)
	local tween = TweenService:Create(instance, TweenInfo.new(duration, style, direction), goals)
	tween:Play()
	return tween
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
			Position = UDim2.new(1, NOTIFY_SLIDE - NOTIFY_EDGE, 0, NOTIFY_EDGE),
			Size = UDim2.fromOffset(NOTIFY_WIDTH + NOTIFY_SLIDE, 10),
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

	local cardWidth = NOTIFY_WIDTH
	local padLeft, padRight, padTop, padBottom = 14, 14, 10, 10
	local titleHeight = 18
	local textHeight = measureWrappedHeight(text, Enum.Font.Gotham, 13, cardWidth - padLeft - padRight)
	local cardHeight = math.max(58, padTop + titleHeight + 2 + textHeight + padBottom)

	local theme = NOTIFY_THEME
	if typeof(options.Color) == "Color3" then
		theme = merge(NOTIFY_THEME, {
			Frost = { Tint = COLORS.GlassDeep:Lerp(options.Color, 0.2) },
		})
	end

	notificationOrder += 1
	-- The row is a canvas group, so the card can fade as one piece while it
	-- slides in from the right. The list layout moves the row, not the card.
	local row = create("CanvasGroup", {
		Name = "NotificationRow",
		Parent = notificationArea,
		Size = UDim2.fromOffset(cardWidth + NOTIFY_SLIDE, cardHeight),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		LayoutOrder = notificationOrder,
		ZIndex = 100,
	})
	local card = createStaticPanel(merge(theme, {
		Name = "Notification",
		Parent = row,
		Size = UDim2.fromOffset(cardWidth, cardHeight),
		Position = UDim2.fromOffset(NOTIFY_SLIDE, 0),
		AnchorPoint = Vector2.zero,
		ZIndex = 100,
		CornerRadius = 14,
		ContentPadding = CARD_PADDING,
		Shadow = NO_SHADOW,
	}))
	local cardFrame = card:GetFrame()

	local content = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	create("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, titleHeight),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = COLORS.Text,
		TextSize = 14,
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

	-- Slide in and fade in.
	local fadeTween = tweenProperty(row, 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { GroupTransparency = 0 })
	local slideTween = tweenProperty(cardFrame, 0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Position = UDim2.fromOffset(0, 0) })

	local notification = { Element = card, Closed = false }
	function notification:Close()
		if self.Closed then
			return
		end
		self.Closed = true
		if fadeTween then
			fadeTween:Cancel()
		end
		if slideTween then
			slideTween:Cancel()
		end
		local cleaned = false
		local function cleanup()
			if cleaned then
				return
			end
			cleaned = true
			card:Destroy()
			if row.Parent then
				row:Destroy()
			end
			if options.OnClose then
				pcall(options.OnClose)
			end
		end
		-- Slide out to the right and fade out, then remove the row.
		fadeTween = tweenProperty(row, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { GroupTransparency = 1 })
		slideTween = tweenProperty(cardFrame, 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Position = UDim2.fromOffset(NOTIFY_SLIDE, 0) })
		fadeTween.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then
				cleanup()
			end
		end)
		task.delay(0.3, cleanup)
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

	local function computeFit()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		return math.clamp(math.min(viewport.X / (width + 48), viewport.Y / (height + 48)), 0.35, 1.15)
	end
	local baseScale = computeFit()
	scalerScale.Scale = baseScale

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
		Color = COLORS.Sep,
		Thickness = 1,
		Transparency = 0.88,
	}).Parent = backdrop

	-- Curtain: a black plate above the window that fades away when the window
	-- opens and fades back when it closes. It never takes input.
	local curtain = create("Frame", {
		Name = "Curtain",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = Vector2.zero,
		BackgroundColor3 = COLORS.Backdrop,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 500,
		Active = false,
		Parent = scaler,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 26) }).Parent = curtain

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

	-- Open and close animation state. Each change gets a token, so a late
	-- callback from an old animation never hides or destroys a shown window.
	local animToken = 0
	local animating = false
	local scaleTween = nil
	local curtainTween = nil

	local function updateScale()
		baseScale = computeFit()
		if not animating then
			scalerScale.Scale = baseScale
		end
	end
	local camera = workspace.CurrentCamera
	if camera then
		addConnection(camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
	end

	local function playOpen(token, instant)
		animToken = token
		animating = not instant
		scaler.Visible = true
		if scaleTween then
			scaleTween:Cancel()
			scaleTween = nil
		end
		if curtainTween then
			curtainTween:Cancel()
			curtainTween = nil
		end
		if instant then
			scalerScale.Scale = baseScale
			curtain.BackgroundTransparency = 1
			return
		end
		scalerScale.Scale = baseScale * 0.96
		curtain.BackgroundTransparency = 0
		scaleTween = tweenProperty(scalerScale, 0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Scale = baseScale })
		curtainTween = tweenProperty(curtain, 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 1 })
		scaleTween.Completed:Connect(function(state)
			if token ~= animToken then
				return
			end
			if state == Enum.PlaybackState.Completed then
				animating = false
				scalerScale.Scale = baseScale
				curtain.BackgroundTransparency = 1
			end
		end)
	end

	local function playClose(token, after)
		animToken = token
		animating = true
		if scaleTween then
			scaleTween:Cancel()
			scaleTween = nil
		end
		if curtainTween then
			curtainTween:Cancel()
			curtainTween = nil
		end
		scaleTween = tweenProperty(scalerScale, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Scale = baseScale * 0.97 })
		curtainTween = tweenProperty(curtain, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { BackgroundTransparency = 0 })
		local finished = false
		local function finish()
			if finished or token ~= animToken then
				return
			end
			finished = true
			animating = false
			scaler.Visible = false
			scalerScale.Scale = baseScale
			if after then
				after()
			end
		end
		scaleTween.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then
				finish()
			end
		end)
		-- Fallback: finish the close even if the tween never reports completion.
		task.delay(0.26, finish)
	end

	-- Header: a dark glass toolbar built from the Pro Toolbar preset. It holds
	-- the title, the subtitle, and the close button. The drag handle sits over
	-- the whole header, including the glass rim.
	local EDGE = 10
	local HEADER_HEIGHT = 56
	local TAB_HEIGHT = 34
	local TAB_EDGE = EDGE + 8
	local TAB_INSET = 3
	local PAGES_TOP = EDGE + HEADER_HEIGHT + 8 + TAB_HEIGHT + 8

	local headerElement = createPresetPanel(LiquidGlass.Presets.Toolbar, merge(HEADER_THEME, {
		Name = "WindowHeader",
		Parent = scaler,
		Size = UDim2.new(1, -EDGE * 2, 0, HEADER_HEIGHT),
		Position = UDim2.fromOffset(EDGE, EDGE),
		AnchorPoint = Vector2.zero,
		ZIndex = 1,
		CornerRadius = 18,
		ContentPadding = { Left = 16, Right = 12, Top = 6, Bottom = 6 },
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
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, -44, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = COLORS.Text,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
		Parent = header,
	})
	if subtitle ~= "" then
		create("TextLabel", {
			Name = "Subtitle",
			Position = UDim2.fromOffset(0, 24),
			Size = UDim2.new(1, -44, 0, 16),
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
		titleLabel.Position = UDim2.fromOffset(0, 0)
		titleLabel.Size = UDim2.new(1, -44, 1, 0)
		titleLabel.TextYAlignment = Enum.TextYAlignment.Center
	end

	local closeButton
	closeButton = LiquidGlass.CreateButton("×", function()
		window:_closeAndDestroy()
	end, merge(CLOSE_THEME, {
		Name = "CloseButton",
		Parent = header,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(30, 30),
		CornerRadius = 15,
		ZIndex = 5,
		Shadow = NO_SHADOW,
		Interaction = interaction(1.06, 0.94),
	}))
	trackElement(closeButton)
	local closeLabel = findLabel(closeButton, "ButtonLabel")
	if closeLabel then
		closeLabel.TextSize = 17
		closeLabel.Font = Enum.Font.GothamMedium
		closeLabel.TextColor3 = COLORS.Label
	end

	-- Tab bar: one glass track with equal segments, like a segmented control.
	-- A single light thumb slides under the active segment.
	local tabBar = createStaticPanel(merge(TABBAR_THEME, {
		Name = "TabBar",
		Parent = scaler,
		AnchorPoint = Vector2.zero,
		Position = UDim2.fromOffset(TAB_EDGE, EDGE + HEADER_HEIGHT + 8),
		Size = UDim2.new(1, -TAB_EDGE * 2, 0, TAB_HEIGHT),
		CornerRadius = 11,
		ContentPadding = { Left = 0, Right = 0, Top = 0, Bottom = 0 },
		Shadow = NO_SHADOW,
	}))
	trackElement(tabBar)
	local tabBarFrame = tabBar:GetFrame()
	local thumb = create("Frame", {
		Name = "Thumb",
		AnchorPoint = Vector2.zero,
		Position = UDim2.fromOffset(TAB_INSET, TAB_INSET),
		Size = UDim2.fromOffset(0, TAB_HEIGHT - TAB_INSET * 2),
		BackgroundColor3 = COLORS.Sep,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		ZIndex = 110,
		Parent = tabBarFrame,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 8) }).Parent = thumb

	-- Pages: each tab page is a glass panel that holds its glass controls.
	-- The whole page area is a canvas group, so a new page can fade in.
	local pages = create("CanvasGroup", {
		Name = "Pages",
		Position = UDim2.fromOffset(EDGE, PAGES_TOP),
		Size = UDim2.new(1, -EDGE * 2, 1, -(PAGES_TOP + EDGE)),
		BackgroundTransparency = 1,
		GroupTransparency = 0,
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
		local currentScale = scalerScale.Scale
		if not dragging or currentScale <= 0 then
			return
		end
		local delta = (mousePosition - dragStartMouse) / currentScale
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
	local thumbTween = nil
	local pageTween = nil

	-- Equal segments across the track. Every segment gets the same cell, and the
	-- thumb covers the cell of the active tab.
	local function layoutTabBar()
		local count = #window._tabs
		if count == 0 then
			return
		end
		local trackWidth = width - TAB_EDGE * 2
		-- No minimum width: with many tabs the cells get thin and the labels
		-- truncate, so the row always stays inside the track.
		local cellWidth = math.max(1, (trackWidth - TAB_INSET * 2) / count)
		for index, entry in ipairs(window._tabs) do
			local cellX = TAB_INSET + (index - 1) * cellWidth
			entry._cellX = cellX
			entry._cellWidth = cellWidth
			entry._segment.Position = UDim2.fromOffset(cellX, TAB_INSET)
			entry._segment.Size = UDim2.fromOffset(cellWidth, TAB_HEIGHT - TAB_INSET * 2)
		end
		local current = window._currentTab
		if current and current._cellX then
			if thumbTween then
				thumbTween:Cancel()
				thumbTween = nil
			end
			thumb.Position = UDim2.fromOffset(current._cellX, TAB_INSET)
			thumb.Size = UDim2.fromOffset(current._cellWidth, TAB_HEIGHT - TAB_INSET * 2)
		end
	end

	local function applyTab(target, animate)
		if type(target) == "string" then
			for _, tab in ipairs(window._tabs) do
				if tab.Name == target then
					target = tab
					break
				end
			end
		end
		if type(target) ~= "table" or not target._page then
			return
		end
		if window._currentTab == target then
			return
		end
		window._currentTab = target

		for _, tab in ipairs(window._tabs) do
			local active = tab == target
			tab._page.Visible = active
			tab._panel:SetVisible(active)
			if tab._colorTween then
				tab._colorTween:Cancel()
				tab._colorTween = nil
			end
			tab._label.Font = if active then Enum.Font.GothamBold else Enum.Font.GothamMedium
			tab._label.TextColor3 = if active then COLORS.Text else COLORS.TabIdle
		end

		-- Slide the selection thumb to the active tab.
		local targetPosition = UDim2.fromOffset(target._cellX or 0, TAB_INSET)
		local targetSize = UDim2.fromOffset(target._cellWidth or 0, TAB_HEIGHT - TAB_INSET * 2)
		if thumbTween then
			thumbTween:Cancel()
			thumbTween = nil
		end
		if animate then
			thumbTween = tweenProperty(thumb, 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, {
				Position = targetPosition,
				Size = targetSize,
			})
		else
			thumb.Position = targetPosition
			thumb.Size = targetSize
		end

		-- Fade the new page in.
		if pageTween then
			pageTween:Cancel()
			pageTween = nil
		end
		if animate then
			pages.GroupTransparency = 1
			pageTween = tweenProperty(pages, 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { GroupTransparency = 0 })
		else
			pages.GroupTransparency = 0
		end

		if activeDropdown and activeDropdown.window == window then
			activeDropdown.close()
		end
	end

	function window:SelectTab(target)
		applyTab(target, true)
	end

	-- Tab creation -------------------------------------------------------------------
	function window:CreateTab(tabName)
		tabName = tostring(tabName or "Tab")
		local tab = {
			Name = tabName,
		}

		-- Tab segment: an invisible button in the tab track, with its own label.
		local segment = create("TextButton", {
			Name = "Tab_" .. tabName,
			Parent = tabBarFrame,
			AnchorPoint = Vector2.zero,
			Position = UDim2.fromOffset(0, TAB_INSET),
			Size = UDim2.fromOffset(0, TAB_HEIGHT - TAB_INSET * 2),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 120,
		})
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
			ZIndex = 121,
			Parent = segment,
		})
		tab._segment = segment
		tab._label = tabLabel

		segment.Activated:Connect(function()
			window:SelectTab(tab)
		end)
		local function tintLabel(color, duration)
			if tab._colorTween then
				tab._colorTween:Cancel()
			end
			tab._colorTween = tweenProperty(tabLabel, duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { TextColor3 = color })
		end
		segment.MouseEnter:Connect(function()
			if window._currentTab ~= tab then
				tintLabel(COLORS.Label, 0.14)
			end
		end)
		segment.MouseLeave:Connect(function()
			if window._currentTab ~= tab then
				tintLabel(COLORS.TabIdle, 0.18)
			end
		end)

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
			local row = addRow(30, "SectionRow")
			create("TextLabel", {
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.new(1, 0, 1, -2),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = tostring(sectionTitle or "Section"),
				TextColor3 = COLORS.TextSoft,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Bottom,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = row,
			})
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
				BackgroundColor3 = COLORS.Sep,
				BackgroundTransparency = 0.88,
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
				Name = "Label",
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
				Size = UDim2.fromOffset(104, 34),
				CornerRadius = 11,
				Shadow = NO_SHADOW,
				Interaction = CONTROL_INTERACTION,
			}))
			trackElement(element)
			local label = findLabel(element, "ButtonLabel")
			if label then
				label.TextSize = 13
				label.TextTruncate = Enum.TextTruncate.AtEnd
			end
			local control = {}
			function control:Destroy()
				element:Destroy()
				row:Destroy()
			end
			return trackControl(control)
		end

		-- Toggle: an iOS style switch. Green means on. --------------------------------
		function tab:CreateToggle(config)
			config = config or {}
			local name = tostring(config.Name or "Toggle")
			local flag = config.Flag
			local state = config.Default == true
			local row = addRow(44, "ToggleRow")
			addRowLabel(row, name, 100)

			local SWITCH_W, SWITCH_H = 46, 28
			local KNOB = 22
			local OFF_X = 3
			local ON_X = SWITCH_W - KNOB - 3

			local switch = create("TextButton", {
				Name = "Switch",
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(SWITCH_W, SWITCH_H),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
			})
			local track = create("Frame", {
				Name = "Track",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = COLORS.Sep,
				BackgroundTransparency = 0.84,
				BorderSizePixel = 0,
				Parent = switch,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = track
			local knob = create("Frame", {
				Name = "Knob",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, OFF_X, 0.5, 0),
				Size = UDim2.fromOffset(KNOB, KNOB),
				BackgroundColor3 = COLORS.Sep,
				BorderSizePixel = 0,
				ZIndex = 2,
				Parent = switch,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = knob

			local control
			local knobTween = nil
			local trackTween = nil

			local function applyVisual(animate)
				local targetPosition = UDim2.new(0, if state then ON_X else OFF_X, 0.5, 0)
				local targetColor = if state then COLORS.Green else COLORS.Sep
				local targetTransparency = if state then 0 else 0.84
				if knobTween then
					knobTween:Cancel()
					knobTween = nil
				end
				if trackTween then
					trackTween:Cancel()
					trackTween = nil
				end
				if animate then
					knobTween = tweenProperty(knob, 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, {
						Position = targetPosition,
					})
					trackTween = tweenProperty(track, 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
						BackgroundColor3 = targetColor,
						BackgroundTransparency = targetTransparency,
					})
				else
					knob.Position = targetPosition
					track.BackgroundColor3 = targetColor
					track.BackgroundTransparency = targetTransparency
				end
			end

			switch.Activated:Connect(function()
				control:Set(not state, false)
			end)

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
				switch:Destroy()
				row:Destroy()
			end

			applyVisual(false)
			if flag then
				flags[flag] = state
				flagControls[flag] = control
			end
			return trackControl(control)
		end

		-- Slider: a bare track with a white knob. The knob grows while dragging. ----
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
				TextColor3 = COLORS.TextSoft,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})

			local SLIDER_W = 220
			local KNOB = 16
			local DRAG_KNOB = 20
			local PAD = 8
			local TRAVEL = SLIDER_W - KNOB

			local holder = create("TextButton", {
				Name = "Slider_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(SLIDER_W, 28),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
			})
			local track = create("Frame", {
				Name = "Track",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(0, 14),
				Size = UDim2.new(1, 0, 0, 4),
				BackgroundColor3 = COLORS.Sep,
				BackgroundTransparency = 0.8,
				BorderSizePixel = 0,
				Parent = holder,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = track
			local fill = create("Frame", {
				Name = "Fill",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(0, 14),
				Size = UDim2.new(0, 0, 0, 4),
				BackgroundColor3 = COLORS.Text,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				ZIndex = 2,
				Parent = holder,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = fill
			local knob = create("Frame", {
				Name = "Knob",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(PAD, 14),
				Size = UDim2.fromOffset(KNOB, KNOB),
				BackgroundColor3 = COLORS.Text,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = holder,
			})
			create("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = knob

			local function formatValue()
				if decimals == 0 then
					return tostring(math.floor(value + 0.5)) .. suffix
				end
				return string.format("%." .. decimals .. "f", value) .. suffix
			end

			local function applyVisual()
				local fraction = (value - minValue) / (maxValue - minValue)
				local x = PAD + fraction * TRAVEL
				fill.Size = UDim2.new(0, x, 0, 4)
				knob.Position = UDim2.fromOffset(x, 14)
				valueLabel.Text = formatValue()
			end

			local knobSizeTween = nil
			local function setKnobSize(size)
				if knobSizeTween then
					knobSizeTween:Cancel()
				end
				knobSizeTween = tweenProperty(knob, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
					Size = UDim2.fromOffset(size, size),
				})
			end

			local controlConnections = {}
			local control = {}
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
				holder:Destroy()
				row:Destroy()
			end

			local dragging = false
			local dragTouch = false
			local function connectControl(connection)
				table.insert(controlConnections, connection)
				return connection
			end
			local function setFromX(xPosition)
				local absWidth = holder.AbsoluteSize.X
				if absWidth <= 0 then
					return
				end
				local absStart = holder.AbsolutePosition.X + absWidth * (PAD / SLIDER_W)
				local absTravel = absWidth * (TRAVEL / SLIDER_W)
				if absTravel <= 0 then
					return
				end
				local fraction = math.clamp((xPosition - absStart) / absTravel, 0, 1)
				control:Set(minValue + fraction * (maxValue - minValue), false)
			end

			connectControl(holder.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 then
					dragging = true
					dragTouch = false
					setKnobSize(DRAG_KNOB)
					setFromX(UserInputService:GetMouseLocation().X)
				elseif input.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					dragTouch = true
					setKnobSize(DRAG_KNOB)
					setFromX(input.Position.X)
				end
			end))
			connectControl(holder.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = false
					dragTouch = false
					setKnobSize(KNOB)
				end
			end))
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
					setKnobSize(KNOB)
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
			local chevron = nil
			local chevronTween = nil
			local popup = nil
			local popupGroup = nil
			local popupFadeTween = nil
			local popupMoveTween = nil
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

			local function rotateChevron(opening)
				if not chevron then
					return
				end
				if chevronTween then
					chevronTween:Cancel()
				end
				chevronTween = tweenProperty(chevron, 0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, {
					Rotation = if opening then 180 else 0,
				})
			end

			local function closePopup(immediate)
				if activeDropdown and activeDropdown.control == control then
					activeDropdown = nil
				end
				rotateChevron(false)
				if popupFadeTween then
					popupFadeTween:Cancel()
					popupFadeTween = nil
				end
				if popupMoveTween then
					popupMoveTween:Cancel()
					popupMoveTween = nil
				end
				local dyingGroup = popupGroup
				local dyingPopup = popup
				popup = nil
				popupGroup = nil
				optionRows = {}
				if not dyingGroup then
					return
				end
				local function cleanup()
					if dyingPopup then
						dyingPopup:Destroy()
					end
					if dyingGroup.Parent then
						dyingGroup:Destroy()
					end
				end
				if immediate or not dyingGroup.Parent then
					cleanup()
					return
				end
				-- Fade the menu out and lift it a few pixels, then remove it.
				popupFadeTween = tweenProperty(dyingGroup, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { GroupTransparency = 1 })
				local current = dyingGroup.Position
				popupMoveTween = tweenProperty(dyingGroup, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In, {
					Position = UDim2.new(current.X.Scale, current.X.Offset, current.Y.Scale, current.Y.Offset - 4),
				})
				local cleaned = false
				local function done()
					if cleaned then
						return
					end
					cleaned = true
					cleanup()
				end
				popupFadeTween.Completed:Connect(function(state)
					if state == Enum.PlaybackState.Completed then
						done()
					end
				end)
				task.delay(0.24, done)
			end

			local function refreshOptionLabels()
				for _, entry in ipairs(optionRows) do
					if entry.label then
						local isSelected = if multi then selectedSet[entry.option] == true else selected == entry.option
						entry.label.TextColor3 = if isSelected then COLORS.Accent else COLORS.Text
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
						closePopup(false)
						return
					end
					selected = option
					applySelection(false)
					closePopup(false)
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

				-- The menu sits in a canvas group, so it can fade and slide as one piece.
				local group = create("CanvasGroup", {
					Name = "DropdownLayer",
					Parent = scaler,
					Size = UDim2.fromOffset(popupWidth, popupHeight),
					Position = UDim2.fromOffset(x, y + 4),
					AnchorPoint = Vector2.zero,
					BackgroundTransparency = 1,
					GroupTransparency = 1,
					ZIndex = 50,
				})
				popupGroup = group
				popup = createStaticPanel(merge(POPUP_THEME, {
					Name = "DropdownPopup",
					Parent = group,
					Size = UDim2.fromScale(1, 1),
					Position = UDim2.fromOffset(0, 0),
					AnchorPoint = Vector2.zero,
					ZIndex = 1,
					CornerRadius = 12,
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
					local pill = LiquidGlass.CreatePill(option, merge(OPTION_THEME, {
						Name = "Option_" .. option,
						Parent = list,
						AnchorPoint = Vector2.zero,
						Position = UDim2.fromOffset(0, 0),
						Size = UDim2.new(1, 0, 0, optionHeight),
						CornerRadius = 8,
						ContentPadding = OPTION_PADDING,
						Shadow = NO_SHADOW,
						Interaction = OPTION_INTERACTION,
						onClick = function()
							selectOption(option)
						end,
					}))
					pill:GetFrame().LayoutOrder = index
					local pillLabel = findLabel(pill, "PillLabel")
					if pillLabel then
						pillLabel.TextColor3 = if isSelected then COLORS.Accent else COLORS.Text
						pillLabel.TextXAlignment = Enum.TextXAlignment.Left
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
						closePopup(false)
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
						closePopup(false)
					end,
				}

				-- Fade the menu in and slide it down a few pixels.
				rotateChevron(true)
				popupFadeTween = tweenProperty(group, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { GroupTransparency = 0 })
				popupMoveTween = tweenProperty(group, 0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, { Position = UDim2.fromOffset(x, y) })
			end

			local function togglePopup()
				if popup then
					closePopup(false)
				else
					buildPopup()
				end
			end

			header = LiquidGlass.CreateButton(displayText(), function()
				togglePopup()
			end, merge(BUTTON_THEME, {
				Name = "Dropdown_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(220, 38),
				CornerRadius = 10,
				ContentPadding = { Left = 12, Right = 10, Top = 6, Bottom = 6 },
				Shadow = NO_SHADOW,
				Interaction = CONTROL_INTERACTION,
			}))
			trackElement(header)
			headerLabel = findLabel(header, "ButtonLabel")
			if headerLabel then
				headerLabel.TextXAlignment = Enum.TextXAlignment.Left
				headerLabel.TextTruncate = Enum.TextTruncate.AtEnd
				headerLabel.TextSize = 13
				headerLabel.Size = UDim2.new(1, -18, 1, 0)
			end
			-- A small chevron on the right side of the header. It turns over when
			-- the menu opens.
			local headerContent = header:GetContentFrame()
			chevron = create("Frame", {
				Name = "Chevron",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(12, 12),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Parent = headerContent,
			})
			for _, side in ipairs({ { 0.28, 45 }, { 0.72, -45 } }) do
				create("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(side[1], 0.48),
					Size = UDim2.fromOffset(2, 7),
					BackgroundColor3 = COLORS.TextSoft,
					BackgroundTransparency = 0.1,
					BorderSizePixel = 0,
					Rotation = side[2],
					Parent = chevron,
				})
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
					closePopup(true)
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

			local input = LiquidGlass.new(merge(FIELD_THEME, {
				Name = "Input_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(220, 38),
				CornerRadius = 10,
				ContentPadding = { Left = 12, Right = 12, Top = 6, Bottom = 6 },
				Shadow = NO_SHADOW,
				Interaction = interaction(1, 1),
			}))
			trackElement(input)
			local inputFrame = input:GetFrame()

			-- Focus ring: a thin blue line that fades in while the box has focus.
			local focusRing = create("Frame", {
				Name = "FocusRing",
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0, 0),
				BackgroundTransparency = 1,
				ZIndex = 150,
				Parent = inputFrame,
			})
			create("UICorner", { CornerRadius = UDim.new(0, 11) }).Parent = focusRing
			local ringStroke = create("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = COLORS.Accent,
				Thickness = 1.5,
				Transparency = 1,
			})
			ringStroke.Parent = focusRing
			local ringTween = nil
			local function setFocused(focused)
				if ringTween then
					ringTween:Cancel()
				end
				ringTween = tweenProperty(ringStroke, if focused then 0.18 else 0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
					Transparency = if focused then 0.25 else 1,
				})
			end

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

			local handler = inputFrame:FindFirstChild("InputHandler")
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
			box.Focused:Connect(function()
				setFocused(true)
			end)
			box.FocusLost:Connect(function()
				setFocused(false)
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
				if ringTween then
					ringTween:Cancel()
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
			local colorTween = nil
			local function keyText()
				if key ~= nil then
					return tostring(key.Name)
				end
				return "None"
			end

			-- Fade the button text between colors: blue while listening, white for a
			-- set key, gray when empty.
			local function tintLabel(label, color, animate)
				if not label then
					return
				end
				if colorTween then
					colorTween:Cancel()
					colorTween = nil
				end
				if animate then
					colorTween = tweenProperty(label, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { TextColor3 = color })
				else
					label.TextColor3 = color
				end
			end

			local function apply(silent)
				if button then
					local label = findLabel(button, "ButtonLabel")
					if label then
						label.Text = keyText()
						tintLabel(label, if key ~= nil then COLORS.Text else COLORS.TextSoft, true)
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
					tintLabel(label, COLORS.Accent, true)
				end
			end, merge(BUTTON_THEME, {
				Name = "Keybind_" .. name,
				Parent = row,
				AnchorPoint = RIGHT_ANCHOR,
				Position = RIGHT_POSITION,
				Size = UDim2.fromOffset(140, 34),
				CornerRadius = 10,
				Shadow = NO_SHADOW,
				Interaction = CONTROL_INTERACTION,
			}))
			trackElement(button)
			local buttonLabel = findLabel(button, "ButtonLabel")
			if buttonLabel then
				buttonLabel.TextSize = 13
				buttonLabel.TextTruncate = Enum.TextTruncate.AtEnd
				buttonLabel.TextColor3 = if key ~= nil then COLORS.Text else COLORS.TextSoft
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
				if colorTween then
					colorTween:Cancel()
					colorTween = nil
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
			applyTab(tab, false)
		end
		return tab
	end

	-- Window public methods ---------------------------------------------------------
	function window:SetVisible(visible)
		visible = visible == true
		if self._destroyed or visible == self._visible then
			return
		end
		self._visible = visible
		animToken += 1
		local token = animToken
		if visible then
			playOpen(token, false)
		else
			if activeDropdown and activeDropdown.window == self then
				activeDropdown.close(true)
			end
			-- Clear hover and press state so no control stays lit while hidden.
			for _, element in ipairs(self._elements) do
				if element.ClearInteractionState then
					element:ClearInteractionState()
				end
			end
			playClose(token, nil)
		end
	end

	function window:IsVisible()
		return self._visible
	end

	function window:Toggle()
		self:SetVisible(not self._visible)
	end

	-- The X button fades the window out, then destroys it.
	function window:_closeAndDestroy()
		if self._destroyed or not self._visible then
			return
		end
		self._visible = false
		animToken += 1
		local token = animToken
		if activeDropdown and activeDropdown.window == self then
			activeDropdown.close(true)
		end
		for _, element in ipairs(self._elements) do
			if element.ClearInteractionState then
				element:ClearInteractionState()
			end
		end
		playClose(token, function()
			if not self._destroyed then
				self:Destroy()
			end
		end)
	end

	function window:Destroy()
		if self._destroyed then
			return
		end
		self._destroyed = true
		self._visible = false
		animToken += 1
		if scaleTween then
			scaleTween:Cancel()
			scaleTween = nil
		end
		if curtainTween then
			curtainTween:Cancel()
			curtainTween = nil
		end
		if activeDropdown and activeDropdown.window == self then
			activeDropdown.close(true)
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

	-- Fade and scale the window in when it is created.
	animToken += 1
	playOpen(animToken, false)

	return window
end

return Framework
