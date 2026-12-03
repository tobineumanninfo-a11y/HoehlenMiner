-- ShopController (LocalScript) · StarterPlayerScripts/Client
-- Shop-Fenster: öffnet sich über den Prompt am Shop-Stand (Attribut "OpensShop").
-- Zeigt Spitzhacken (kaufen/ausrüsten) und Upgrades (Level, Effekt vorher → nachher, Preis).
-- Kaufen läuft über RemoteFunctions – der Server entscheidet, der Client zeigt nur an.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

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
	Muted = Color3.fromRGB(160, 165, 175),
	Accent = Color3.fromRGB(255, 205, 60),
	Buy = Color3.fromRGB(60, 170, 90),
	Equip = Color3.fromRGB(60, 130, 220),
	Disabled = Color3.fromRGB(70, 72, 80),
	TooExpensive = Color3.fromRGB(150, 60, 60),
	Success = Color3.fromRGB(110, 230, 130),
	Error = Color3.fromRGB(255, 95, 95),
}
-- Welcher abgeleitete Wert zu welchem Upgrade gehört (für "vorher → nachher")
local STAT_FOR_UPGRADE = { Speed = "WalkSpeed", MiningSpeed = "Cooldown", Strength = "Power", Backpack = "Capacity" }

-- ── Fenster ─────────────────────────────────────────────────────

local gui = Create("ScreenGui", {
	Name = "Shop",
	ResetOnSpawn = false,
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local window = Create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.92, 0.8),
	BackgroundColor3 = COLORS.Panel,
	Parent = gui,
}, {
	Create("UICorner", { CornerRadius = UDim.new(0, 12) }),
	Create("UISizeConstraint", { MaxSize = Vector2.new(560, 470) }),
	Create("UIStroke", { Color = COLORS.Accent, Thickness = 2, Transparency = 0.4 }),
})
Create("TextLabel", {
	Position = UDim2.fromOffset(16, 10),
	Size = UDim2.new(1, -230, 0, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = COLORS.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "⛏ Shop",
	Parent = window,
})
local cashLabel = Create("TextLabel", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -56, 0, 12),
	Size = UDim2.fromOffset(160, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = COLORS.Accent,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "$0",
	Parent = window,
})
local closeButton = Create("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(36, 36),
	BackgroundColor3 = COLORS.Row,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = COLORS.Text,
	Text = "✕",
	Parent = window,
}, { Create("UICorner", { CornerRadius = UDim.new(0, 8) }) })
local list = Create("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 52),
	Size = UDim2.new(1, -24, 1, -96),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	Parent = window,
}, {
	Create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local statusLabel = Create("TextLabel", {
	Position = UDim2.new(0, 16, 1, -38),
	Size = UDim2.new(1, -32, 0, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 15,
	TextColor3 = COLORS.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = window,
})

-- ── Bausteine ───────────────────────────────────────────────────

local rowUpdaters = {} -- Funktionen, die jede Zeile mit neuen Daten aktualisieren
local layoutOrder = 0
local busy = false

local function nextOrder(): number
	layoutOrder += 1
	return layoutOrder
end

local function setStatus(text: string, success: boolean?)
	statusLabel.Text = text
	statusLabel.TextColor3 = if success == nil then COLORS.Muted elseif success then COLORS.Success else COLORS.Error
end

local function setButton(button: TextButton, text: string, color: Color3)
	button.Text = text
	button.BackgroundColor3 = color
end

local function header(text: string)
	Create("TextLabel", {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		TextColor3 = COLORS.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		Parent = list,
	})
end

local function createRow(onClick: () -> ())
	local frame = Create("Frame", {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 56),
		BackgroundColor3 = COLORS.Row,
		Parent = list,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 8) }) })
	local title = Create("TextLabel", {
		Position = UDim2.fromOffset(12, 7),
		Size = UDim2.new(1, -156, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = frame,
	})
	local info = Create("TextLabel", {
		Position = UDim2.fromOffset(12, 29),
		Size = UDim2.new(1, -156, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	local button = Create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(128, 38),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = frame,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 8) }) })
	button.Activated:Connect(onClick)
	return title, info, button
end

-- Schickt eine Kauf-/Ausrüst-Anfrage und zeigt die Antwort des Servers
local function request(remote: RemoteFunction, argument: string)
	if busy then
		return
	end
	busy = true
	local ok, success, message = pcall(function()
		return remote:InvokeServer(argument)
	end)
	busy = false
	if not ok then
		setStatus("Verbindungsfehler – bitte nochmal versuchen.", false)
		return
	end
	setStatus(message or "", success == true)
end

local function formatStat(upgradeId: string, derived): string
	local value = derived[STAT_FOR_UPGRADE[upgradeId]]
	if upgradeId == "MiningSpeed" then
		return string.format("%.2f s", value)
	end
	return tostring(value)
end

-- ── Spitzhacken ─────────────────────────────────────────────────

header("Spitzhacken")
for index, pickaxe in Config.Pickaxes do
	local title, info, button = createRow(function()
		local data = ClientState.Data
		if not data then
			return
		end
		if data.OwnedPickaxes[pickaxe.Id] then
			if data.Pickaxe ~= pickaxe.Id then
				request(Remotes.EquipPickaxe, pickaxe.Id)
			end
		else
			request(Remotes.BuyPickaxe, pickaxe.Id)
		end
	end)
	title.Text = pickaxe.DisplayName
	info.Text = `Power {pickaxe.Power} · {string.format("%.2f", pickaxe.Cooldown)} s pro Schlag`

	table.insert(rowUpdaters, function(data)
		local owned = data.OwnedPickaxes[pickaxe.Id]
		local previous = Config.Pickaxes[index - 1]
		local unlocked = previous == nil or data.OwnedPickaxes[previous.Id]
		if owned and data.Pickaxe == pickaxe.Id then
			setButton(button, "Ausgerüstet", COLORS.Disabled)
		elseif owned then
			setButton(button, "Ausrüsten", COLORS.Equip)
		elseif not unlocked then
			setButton(button, "🔒 Gesperrt", COLORS.Disabled)
		else
			setButton(button, Config.FormatCash(pickaxe.Price), if data.Cash >= pickaxe.Price then COLORS.Buy else COLORS.TooExpensive)
		end
	end)
end

-- ── Upgrades ────────────────────────────────────────────────────

header("Upgrades")
for _, upgradeId in Config.UpgradeOrder do
	local upgrade = Config.Upgrades[upgradeId]
	local title, info, button = createRow(function()
		request(Remotes.BuyUpgrade, upgradeId)
	end)

	table.insert(rowUpdaters, function(data)
		local level = data.Upgrades[upgradeId] or 0
		local cost = Config.GetUpgradeCost(upgradeId, level)
		title.Text = `{upgrade.DisplayName}  ·  Lv {level}/{upgrade.MaxLevel}`

		if cost then
			local nextUpgrades = table.clone(data.Upgrades)
			nextUpgrades[upgradeId] = level + 1
			local before = Config.GetDerivedStats(data.Pickaxe, data.Upgrades)
			local after = Config.GetDerivedStats(data.Pickaxe, nextUpgrades)
			info.Text = `{upgrade.Description} · {formatStat(upgradeId, before)} → {formatStat(upgradeId, after)}`
			setButton(button, Config.FormatCash(cost), if data.Cash >= cost then COLORS.Buy else COLORS.TooExpensive)
		else
			info.Text = `{upgrade.Description} · Maximum erreicht`
			setButton(button, "MAX", COLORS.Disabled)
		end
	end)
end

-- ── Öffnen / Schließen ──────────────────────────────────────────

local function render(data)
	cashLabel.Text = Config.FormatCash(data.Cash)
	for _, update in rowUpdaters do
		update(data)
	end
end

local function setOpen(open: boolean)
	gui.Enabled = open
	if open then
		setStatus("Klick auf einen Preis zum Kaufen.")
		if ClientState.Data then
			render(ClientState.Data)
		end
	end
end

closeButton.Activated:Connect(function()
	setOpen(false)
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensShop") then
		setOpen(true)
	end
end)

ClientState.Observe(function(data)
	if gui.Enabled then
		render(data)
	end
end)

-- Automatisch schließen, wenn man vom Shop weggeht
task.spawn(function()
	while true do
		task.wait(0.5)
		if gui.Enabled then
			-- neuer Spitzhacken-Shop (Punkt vor der Tür), sonst der alte Stand in der Base
			local building = workspace:FindFirstChild("PickaxeShop")
			local base = workspace:FindFirstChild("Base")
			local shop = (building and building:FindFirstChild("ShopPoint")) or (base and base:FindFirstChild("ShopStand"))
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if shop and root and (root.Position - shop:GetPivot().Position).Magnitude > Config.Shop.Range + 4 then
				setOpen(false)
			end
		end
	end
end)
