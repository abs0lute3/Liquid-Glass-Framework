--[[
    Liquid Glass Framework - Example

    A complete demo screen built with LiquidGlassPro.luau:
      - a glass toolbar
      - an info panel and a playground card
      - three glass buttons  (CreateButton)
      - four tinted glass pills  (CreatePill)
      - two status badges  (CreateStatusBadge)
      - a click-to-close glass modal  (CreateModal)

    How to run in Roblox Studio:
      1. Put LiquidGlassPro.luau in ReplicatedStorage as a ModuleScript named "LiquidGlassPro".
      2. Put this file in StarterPlayerScripts as a LocalScript.
      3. Press Play.

    How to run in an executor:
      Keep LiquidGlassPro.luau and this file in the same folder, then run this file.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

-- Load the library: a ModuleScript in Studio, or LiquidGlassPro.luau next to this file in an executor.
local LiquidGlass = (function()
	local module = game:GetService("ReplicatedStorage"):FindFirstChild("LiquidGlassPro")
	if module and module:IsA("ModuleScript") then
		return require(module)
	end

	local compile = loadstring or load
	local read = readfile
	if compile and read then
		return compile(read("LiquidGlassPro.luau"))()
	end

	error("LiquidGlassPro not found. In Studio, put LiquidGlassPro.luau in ReplicatedStorage as a ModuleScript named 'LiquidGlassPro'. In an executor, keep LiquidGlassPro.luau next to this file.")
end)()

-- Create an Instance and apply a table of properties.
local function new(className, properties)
	local instance = Instance.new(className)
	for key, value in pairs(properties) do
		instance[key] = value
	end
	return instance
end

--// Screen GUI ------------------------------------------------------------------

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = new("ScreenGui", {
	Name = "LiquidGlassExample",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	Parent = playerGui,
})

--// Backdrop --------------------------------------------------------------------

local backdrop = new("Frame", {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(10, 12, 30),
	BorderSizePixel = 0,
})
backdrop.Parent = screenGui

new("UIGradient", {
	Rotation = 35,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 16, 72)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(12, 44, 96)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(58, 18, 104)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 22, 54)),
	}),
}).Parent = backdrop

-- Soft color circles behind the glass give the frosted and refractive layers something to bend.
local function addBlob(color, diameter, position, drift)
	local blob = new("Frame", {
		Name = "Blob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(diameter, diameter),
		Position = UDim2.fromScale(position.X, position.Y),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	})
	new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = blob
	blob.Parent = backdrop

	local tween = TweenService:Create(
		blob,
		TweenInfo.new(5 + drift / 40, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = UDim2.new(position.X, drift, position.Y, -drift) }
	)
	tween:Play()
end

addBlob(Color3.fromRGB(0, 120, 255), 460, Vector2.new(0.30, 0.30), 30)
addBlob(Color3.fromRGB(255, 40, 150), 420, Vector2.new(0.70, 0.28), -34)
addBlob(Color3.fromRGB(0, 210, 190), 400, Vector2.new(0.68, 0.74), 26)
addBlob(Color3.fromRGB(140, 70, 255), 440, Vector2.new(0.32, 0.72), -28)

--// Stage -----------------------------------------------------------------------
-- Every glass element lives on a fixed 1000x600 stage. A UIScale keeps the stage
-- inside the screen on small displays.

local STAGE_WIDTH = 1000
local STAGE_HEIGHT = 600

local stage = new("Frame", {
	Name = "Stage",
	Size = UDim2.fromOffset(STAGE_WIDTH, STAGE_HEIGHT),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
})
stage.Parent = screenGui

local stageScale = new("UIScale", { Scale = 1 })
stageScale.Parent = stage

local function updateStageScale()
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local scale = math.min(viewport.X / STAGE_WIDTH, viewport.Y / STAGE_HEIGHT)
	stageScale.Scale = math.clamp(scale, 0.3, 1.2)
end

updateStageScale()
local viewportConnection = nil
local camera = workspace.CurrentCamera
if camera then
	viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateStageScale)
end

--// Toolbar ---------------------------------------------------------------------

-- Copy the Toolbar preset and override its layout for this screen.
local toolbarConfig = table.clone(LiquidGlass.Presets.Toolbar)
toolbarConfig.Name = "Toolbar"
toolbarConfig.Parent = stage
toolbarConfig.Size = UDim2.fromOffset(920, 60)
toolbarConfig.Position = UDim2.fromOffset(40, 24)
toolbarConfig.AnchorPoint = Vector2.zero

local toolbar = LiquidGlass.new(toolbarConfig)

local toolbarContent = new("Frame", {
	Name = "ToolbarContent",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
})
new("TextLabel", {
	Name = "Title",
	Position = UDim2.fromOffset(20, 0),
	Size = UDim2.new(1, -180, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Liquid Glass Framework",
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left,
}).Parent = toolbarContent
new("TextLabel", {
	Name = "Version",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -20, 0.5, 0),
	Size = UDim2.fromOffset(130, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = "Pro  v" .. LiquidGlass.VERSION,
	TextColor3 = Color3.fromRGB(200, 215, 240),
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Right,
}).Parent = toolbarContent
toolbar:SetContent(toolbarContent)

--// Info panel ------------------------------------------------------------------

local panel = LiquidGlass.CreatePanel({
	Name = "InfoPanel",
	Parent = stage,
	Size = UDim2.fromOffset(420, 448),
	Position = UDim2.fromOffset(40, 108),
	AnchorPoint = Vector2.zero,
})

local panelContent = new("Frame", {
	Name = "PanelContent",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
})
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 10),
}).Parent = panelContent

new("TextLabel", {
	LayoutOrder = 1,
	Size = UDim2.new(1, 0, 0, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Liquid Glass for Roblox",
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextSize = 28,
	TextXAlignment = Enum.TextXAlignment.Left,
}).Parent = panelContent

new("TextLabel", {
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = "Frosted glass, light, and spring motion in one Luau module.",
	TextColor3 = Color3.fromRGB(190, 208, 238),
	TextSize = 15,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
}).Parent = panelContent

new("Frame", {
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.8,
	BorderSizePixel = 0,
}).Parent = panelContent

new("TextLabel", {
	LayoutOrder = 4,
	Size = UDim2.new(1, 0, 0, 132),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = table.concat({
		"•  Frosted glass and edge refraction",
		"•  Chromatic RGB colors at the rim",
		"•  Border and glow that follow the mouse",
		"•  Spring physics on hover and press",
		"•  8 presets and 6 factory helpers",
		"•  One file, no external assets",
	}, "\n"),
	TextColor3 = Color3.fromRGB(228, 236, 250),
	TextSize = 15,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
}).Parent = panelContent

new("Frame", {
	LayoutOrder = 5,
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.8,
	BorderSizePixel = 0,
}).Parent = panelContent

new("TextLabel", {
	LayoutOrder = 6,
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	Text = 'LiquidGlass.CreateButton("Click me", onClick, {\n\tParent = stage,\n})',
	TextColor3 = Color3.fromRGB(170, 225, 255),
	TextSize = 13,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
}).Parent = panelContent

new("TextLabel", {
	LayoutOrder = 7,
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Hover the glass. Try the controls on the right.",
	TextColor3 = Color3.fromRGB(160, 178, 208),
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
}).Parent = panelContent

panel:SetContent(panelContent)

--// Playground card -------------------------------------------------------------

local card = LiquidGlass.CreateCard({
	Name = "PlaygroundCard",
	Parent = stage,
	Size = UDim2.fromOffset(480, 200),
	Position = UDim2.fromOffset(480, 108),
	AnchorPoint = Vector2.zero,
})

local cardContent = new("Frame", {
	Name = "CardContent",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
})
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 6),
}).Parent = cardContent

new("TextLabel", {
	LayoutOrder = 1,
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Playground",
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Left,
}).Parent = cardContent

local counterLabel = new("TextLabel", {
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = "Clicks: 0",
	TextColor3 = Color3.fromRGB(185, 220, 255),
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
})
counterLabel.Parent = cardContent

local lastActionLabel = new("TextLabel", {
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 38),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Last action: none yet",
	TextColor3 = Color3.fromRGB(176, 192, 220),
	TextSize = 13,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
})
lastActionLabel.Parent = cardContent

new("TextLabel", {
	LayoutOrder = 4,
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "All controls below are separate LiquidGlass objects.",
	TextColor3 = Color3.fromRGB(150, 168, 198),
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
}).Parent = cardContent

card:SetContent(cardContent)

--// State -----------------------------------------------------------------------

local clicks = 0
local cardRadius = 20

local function setLastAction(message)
	lastActionLabel.Text = "Last action: " .. message
end

--// Buttons ---------------------------------------------------------------------

local clickButton = LiquidGlass.CreateButton("Click me", function()
	clicks += 1
	counterLabel.Text = "Clicks: " .. clicks
	setLastAction("Click me pressed")
end, {
	Name = "ClickButton",
	Parent = stage,
	AnchorPoint = Vector2.zero,
	Position = UDim2.fromOffset(480, 334),
	Size = UDim2.fromOffset(152, 48),
	Frost = { TintColor = Color3.fromRGB(150, 200, 255) },
})

local shapeButton = LiquidGlass.CreateButton("Shape shift", function()
	cardRadius = if cardRadius == 20 then 32 else 20
	card:SetProperty("CornerRadius", cardRadius)
	setLastAction("Card CornerRadius = " .. cardRadius)
end, {
	Name = "ShapeButton",
	Parent = stage,
	AnchorPoint = Vector2.zero,
	Position = UDim2.fromOffset(644, 334),
	Size = UDim2.fromOffset(152, 48),
	Frost = { TintColor = Color3.fromRGB(198, 176, 255) },
})

--// Modal -----------------------------------------------------------------------

local modal = nil

local function closeModal()
	if not modal then
		return
	end
	modal:Destroy()
	modal = nil
	setLastAction("Modal closed")
end

local function openModal()
	if modal then
		modal:Destroy()
		modal = nil
	end

	modal = LiquidGlass.CreateModal({
		Name = "DemoModal",
		Parent = stage,
		ZIndex = 10,
		onClick = closeModal,
		Frost = { TintColor = Color3.fromRGB(220, 226, 255) },
	})

	local modalContent = new("Frame", {
		Name = "ModalContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}).Parent = modalContent

	new("TextLabel", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = "Hello, glass!",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Center,
	}).Parent = modalContent

	new("TextLabel", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = "This card is one LiquidGlass.CreateModal() element.\nClick anywhere on it to close.",
		TextColor3 = Color3.fromRGB(220, 230, 248),
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	}).Parent = modalContent

	new("TextLabel", {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = "Preset: Modal",
		TextColor3 = Color3.fromRGB(160, 180, 212),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Center,
	}).Parent = modalContent

	modal:SetContent(modalContent)
	setLastAction("Modal opened (click the modal to close)")
end

local modalButton = LiquidGlass.CreateButton("Open modal", openModal, {
	Name = "ModalButton",
	Parent = stage,
	AnchorPoint = Vector2.zero,
	Position = UDim2.fromOffset(808, 334),
	Size = UDim2.fromOffset(152, 48),
	Frost = { TintColor = Color3.fromRGB(255, 182, 214) },
})

--// Feature pills ---------------------------------------------------------------

local function addPill(text, tint, x, message)
	return LiquidGlass.CreatePill(text, {
		Name = text .. "Pill",
		Parent = stage,
		AnchorPoint = Vector2.zero,
		Position = UDim2.fromOffset(x, 398),
		Size = UDim2.fromOffset(114, 36),
		Frost = { TintColor = tint },
		onClick = function()
			setLastAction(message)
		end,
	})
end

local frostPill = addPill("Frost", Color3.fromRGB(120, 180, 255), 480, "Frost: stacked blur layers tint the glass")
local refractionPill = addPill("Refraction", Color3.fromRGB(185, 145, 255), 602, "Refraction: light bends near the edges")
local chromaticPill = addPill("Chromatic", Color3.fromRGB(255, 150, 200), 724, "Chromatic: RGB channels split at the rim")
local springPill = addPill("Spring", Color3.fromRGB(120, 230, 190), 846, "Spring: hover and press use spring physics")

--// Status badges ---------------------------------------------------------------

local onlineBadge = LiquidGlass.CreateStatusBadge("Online", Color3.fromRGB(80, 225, 130), {
	Name = "OnlineBadge",
	Parent = stage,
	AnchorPoint = Vector2.zero,
	Position = UDim2.fromOffset(480, 450),
	Size = UDim2.fromOffset(96, 30),
	Frost = { TintOpacity = 0.4 },
})

local versionBadge = LiquidGlass.CreateStatusBadge("v" .. LiquidGlass.VERSION, Color3.fromRGB(100, 170, 255), {
	Name = "VersionBadge",
	Parent = stage,
	AnchorPoint = Vector2.zero,
	Position = UDim2.fromOffset(586, 450),
	Size = UDim2.fromOffset(96, 30),
	Frost = { TintOpacity = 0.4 },
})

--// Footer ----------------------------------------------------------------------

new("TextLabel", {
	Name = "Footer",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(640, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Every element above is one LiquidGlass object. Built with LiquidGlassPro.luau.",
	TextColor3 = Color3.fromRGB(150, 166, 196),
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Center,
}).Parent = stage

--// Cleanup ---------------------------------------------------------------------
-- Glass elements run a Heartbeat loop, so destroy them when the screen is removed.

screenGui.Destroying:Connect(function()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local elements = {
		toolbar, panel, card, clickButton, shapeButton, modalButton,
		frostPill, refractionPill, chromaticPill, springPill,
		onlineBadge, versionBadge,
	}
	for _, element in ipairs(elements) do
		element:Destroy()
	end
	if modal then
		modal:Destroy()
		modal = nil
	end
end)

print("[Liquid Glass Framework] Example UI created")
