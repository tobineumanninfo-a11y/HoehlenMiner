-- TeleportController (LocalScript) · StarterPlayerScripts/Client
-- Button "Teleport" über dem Pets-Button: Menü mit Shops, eigenem Grundstück und Zonen.
-- Gesperrte Zonen werden ausgegraut; ob man wirklich hin darf, prüft der Server (TeleportService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer

local COLORS = {
	Panel = Color3.fromRGB(22, 24, 30),
	Row = Color3.fromRGB(34, 37, 45),
	Text = Color3.fromRGB(235, 235, 240),
	Muted = Color3.fromRGB(150, 155, 165),
	Accent = Color3.fromRGB(110, 200, 255),
	Locked = Color3.fromRGB(70, 50, 55),
	Error = Color3.fromRGB(255, 95, 95),
	Success = Color3.fromRGB(110, 230, 130),
}

local gui = Create("ScreenGui", {
	Name = "Teleport",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Gleicher Stil und gleiche Spalte wie der Pets-Button (der sitzt bei 0.5 / +0), dieser 54 px darüber
local button = Create("TextButton", {
	Name = "TeleportButton",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, -54),
	Size = UDim2.fromOffset(140, 44),
	BackgroundColor3 = COLORS.Panel,
	BackgroundTransparency = 0.1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = COLORS.Text,
	Text = "🌀 Teleport",
	Parent = gui,
}, {
	Create("UICorner", { CornerRadius = UDim.new(0, 10) }),
	Create("UIStroke", { Color = COLORS.Accent, Thickness = 2, Transparency = 0.3 }),
})

-- Menü rechts neben den Buttons
local panel = Create("Frame", {
	Name = "Menu",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 164, 0.5, -54),
	Size = UDim2.fromOffset(310, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COLORS.Panel,
	BackgroundTransparency = 0.05,
	Visible = false,
	Parent = gui,
}, {
	Create("UICorner", { CornerRadius = UDim.new(0, 12) }),
	Create("UIStroke", { Color = COLORS.Accent, Thickness = 2, Transparency = 0.3 }),
	Create("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
	}),
	Create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function heading(text: string)
	Create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = COLORS.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(),
		Parent = panel,
	})
end

local status = nil :: TextLabel?
local targets: { { Button: TextButton, Id: string, Zone: any } } = {}

local function setStatus(text: string, color: Color3)
	if status then
		status.Text = text
		status.TextColor3 = color
	end
end

local function targetButton(id: string, text: string, zone)
	local b = Create("TextButton", {
		Name = id,
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = COLORS.Row,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(),
		Parent = panel,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 8) }),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 10) }),
	})
	b.Activated:Connect(function()
		setStatus("…", COLORS.Muted)
		local ok, message = Remotes.Teleport:InvokeServer(id)
		if ok then
			setStatus("", COLORS.Muted)
			panel.Visible = false
		else
			setStatus(message or "Geht gerade nicht.", COLORS.Error)
		end
	end)
	table.insert(targets, { Button = b, Id = id, Zone = zone })
end

heading("🏪 Shops")
targetButton("PickaxeShop", "⛏  Spitzhacken-Shop")
targetButton("EggStore", "🥚  Pet-Egg-Store")
targetButton("Plot", "🏠  Mein Grundstück")

heading("⛰ Zonen")
local zoneIds = {}
for zoneId in Config.Zones do
	table.insert(zoneIds, zoneId)
end
table.sort(zoneIds)
for _, zoneId in zoneIds do
	targetButton(`Zone{zoneId}`, `Zone {zoneId}: {Config.Zones[zoneId].Name}`, { Id = zoneId, Data = Config.Zones[zoneId] })
end

status = Create("TextLabel", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextWrapped = true,
	TextColor3 = COLORS.Muted,
	Text = "",
	LayoutOrder = nextOrder(),
	Parent = panel,
})

-- Zonen-Buttons: gekauft = normal, gesperrt = ausgegraut mit Preis
local function refresh(data)
	local unlockedZones = if data then data.UnlockedZones else nil
	for _, t in targets do
		if t.Zone then
			local zone = t.Zone.Data
			local unlocked = Config.IsZoneUnlocked(unlockedZones, t.Zone.Id)
			t.Button.BackgroundColor3 = if unlocked then COLORS.Row else COLORS.Locked
			t.Button.TextColor3 = if unlocked then COLORS.Text else COLORS.Muted
			t.Button.Text = if unlocked
				then `✔  Zone {t.Zone.Id}: {zone.Name}`
				else `🔒  Zone {t.Zone.Id}: {zone.Name} ({Config.FormatCash(zone.Price)})`
		end
	end
end

button.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		setStatus("", COLORS.Muted)
		refresh(ClientState.Data)
	end
end)

ClientState.Observe(refresh)
refresh(ClientState.Data)
