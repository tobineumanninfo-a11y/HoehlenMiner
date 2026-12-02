-- HudController (LocalScript) · StarterPlayerScripts/Client
-- Status-Panel (Geld, Spitzhacke, Stats, Rucksack) + Hinweis-Einblendungen vom Server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer

local COLORS = {
	Panel = Color3.fromRGB(22, 24, 30),
	Text = Color3.fromRGB(235, 235, 240),
	Muted = Color3.fromRGB(160, 165, 175),
	Cash = Color3.fromRGB(255, 205, 60),
	Bar = Color3.fromRGB(90, 200, 255),
	Full = Color3.fromRGB(255, 80, 80),
}
local NOTIFY_COLORS = {
	Info = Color3.fromRGB(235, 235, 240),
	Success = Color3.fromRGB(110, 230, 130),
	Error = Color3.fromRGB(255, 95, 95),
	Cash = Color3.fromRGB(255, 205, 60),
	Pickup = Color3.fromRGB(190, 220, 255),
}
local MAX_NOTES = 5

local gui = Create("ScreenGui", {
	Name = "HUD",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local function textLabel(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamMedium
	props.TextColor3 = props.TextColor3 or COLORS.Text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return Create("TextLabel", props)
end

-- ── Status-Panel oben links ─────────────────────────────────────

local panel = Create("Frame", {
	Name = "Stats",
	Position = UDim2.fromOffset(12, 12),
	Size = UDim2.fromOffset(270, 124),
	BackgroundColor3 = COLORS.Panel,
	BackgroundTransparency = 0.15,
	Parent = gui,
}, {
	Create("UICorner", { CornerRadius = UDim.new(0, 10) }),
	Create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8) }),
})

local cashLabel = textLabel({ Name = "Cash", Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.GothamBlack, TextSize = 26, TextColor3 = COLORS.Cash, Text = "$0", Parent = panel })
local cashScale = Create("UIScale", { Parent = cashLabel })
local pickaxeLabel = textLabel({ Name = "Pickaxe", Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 18), TextSize = 14, Text = "⛏ …", Parent = panel })
local detailsLabel = textLabel({ Name = "Details", Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 16), TextSize = 12, TextColor3 = COLORS.Muted, Text = "", Parent = panel })
local backpackLabel = textLabel({ Name = "Backpack", Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 16), TextSize = 13, Text = "🎒 0 / 20", Parent = panel })
local barBack = Create("Frame", {
	Name = "BackpackBar",
	Position = UDim2.fromOffset(0, 96),
	Size = UDim2.new(1, 0, 0, 10),
	BackgroundColor3 = Color3.fromRGB(45, 48, 56),
	BorderSizePixel = 0,
	Parent = panel,
}, { Create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
local barFill = Create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = COLORS.Bar,
	BorderSizePixel = 0,
	Parent = barBack,
}, { Create("UICorner", { CornerRadius = UDim.new(1, 0) }) })

local lastCash = nil

local function render(data)
	local derived = data.Derived
	local pickaxe = Config.GetPickaxe(data.Pickaxe)

	cashLabel.Text = Config.FormatCash(data.Cash)
	if lastCash and data.Cash > lastCash then
		cashScale.Scale = 1.15
		TweenService:Create(cashScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	lastCash = data.Cash

	pickaxeLabel.Text = `⛏ {if pickaxe then pickaxe.DisplayName else data.Pickaxe} · Power {derived.Power}`
	detailsLabel.Text = `👟 Speed {derived.WalkSpeed} · ⏱ {string.format("%.2f", derived.Cooldown)} s pro Schlag`

	local full = data.OreCount >= derived.Capacity
	backpackLabel.Text = if full
		then `🎒 {data.OreCount} / {derived.Capacity} – VOLL! Zurück zum Grundstück`
		else `🎒 {data.OreCount} / {derived.Capacity} Erze`
	backpackLabel.TextColor3 = if full then COLORS.Full else COLORS.Text
	barFill.BackgroundColor3 = if full then COLORS.Full else COLORS.Bar
	TweenService:Create(barFill, TweenInfo.new(0.2), {
		Size = UDim2.fromScale(math.clamp(data.OreCount / derived.Capacity, 0, 1), 1),
	}):Play()
end

-- ── Hinweise unten mittig ───────────────────────────────────────

local feed = Create("Frame", {
	Name = "Notifications",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.fromOffset(460, 200),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Create("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
	}),
})
local noteCounter = 0

local function notify(text: string, kind: string?)
	noteCounter += 1
	local note = Create("TextLabel", {
		Name = "Note",
		LayoutOrder = noteCounter,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 30),
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = NOTIFY_COLORS[kind or "Info"] or COLORS.Text,
		Text = text,
		Parent = feed,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 8) }),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
	})

	-- Älteste Hinweise entfernen, wenn es zu viele sind
	local notes = {}
	for _, child in feed:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(notes, child)
		end
	end
	table.sort(notes, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #notes - MAX_NOTES do
		notes[i]:Destroy()
	end

	task.delay(2.5, function()
		if not note.Parent then
			return
		end
		local fade = TweenService:Create(note, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		note:Destroy()
	end)
end

ClientState.Observe(render)
Remotes.Notify.OnClientEvent:Connect(notify)

task.delay(2, notify, "Willkommen auf deinem Grundstück! Bau in der Höhle (Mitte der Map) Erze ab und füll sie hier in deinen Säurekanister.", "Info")
