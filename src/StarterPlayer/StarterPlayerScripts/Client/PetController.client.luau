-- PetController (LocalScript) · StarterPlayerScripts/Client
-- Pet-UI: Egg-Shop (öffnet sich am Stand "EggShop" in der Base) und Pet-Inventar (ausrüsten/ablegen).
-- Kaufen und Würfeln passiert nur auf dem Server; der Client schickt Anfragen und zeigt den Stand aus ClientState.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local PetViewport = require(script.Parent:WaitForChild("PetViewport"))

local player = Players.LocalPlayer

local COLORS = {
	Panel = Color3.fromRGB(22, 24, 30),
	Row = Color3.fromRGB(34, 37, 45),
	Text = Color3.fromRGB(235, 235, 240),
	Muted = Color3.fromRGB(160, 165, 175),
	Accent = Color3.fromRGB(255, 205, 60),
	Buy = Color3.fromRGB(60, 170, 90),
	Equip = Color3.fromRGB(60, 130, 220),
	Unequip = Color3.fromRGB(200, 120, 50),
	TooExpensive = Color3.fromRGB(150, 60, 60),
	Success = Color3.fromRGB(110, 230, 130),
	Error = Color3.fromRGB(255, 95, 95),
}

local gui = Create("ScreenGui", {
	Name = "Pets",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- ── Buttons links ───────────────────────────────────────────────

local function sideButton(name: string, text: string, offsetY: number): TextButton
	return Create("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, offsetY),
		Size = UDim2.fromOffset(140, 44),
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		Text = text,
		Parent = gui,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 10) }),
		Create("UIStroke", { Color = COLORS.Accent, Thickness = 2, Transparency = 0.4 }),
	})
end

local petsButton = sideButton("PetsButton", "🐾 Pets", 0)

-- ── Fenster-Vorlage ─────────────────────────────────────────────

local function createWindow(name: string, title: string, maxSize: Vector2)
	local frame = Create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.8),
		BackgroundColor3 = COLORS.Panel,
		Visible = false,
		Parent = gui,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 12) }),
		Create("UISizeConstraint", { MaxSize = maxSize }),
		Create("UIStroke", { Color = COLORS.Accent, Thickness = 2, Transparency = 0.4 }),
	})
	Create("TextLabel", {
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -70, 0, 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		Parent = frame,
	})
	local info = Create("TextLabel", {
		Position = UDim2.fromOffset(16, 40),
		Size = UDim2.new(1, -32, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Parent = frame,
	})
	local close = Create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = COLORS.Row,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = COLORS.Text,
		Text = "✕",
		Parent = frame,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 8) }) })
	close.Activated:Connect(function()
		frame.Visible = false
	end)
	local list = Create("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 68),
		Size = UDim2.new(1, -24, 1, -108),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		Parent = frame,
	}, {
		Create("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 10),
		}),
	})
	local status = Create("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -8),
		Size = UDim2.new(1, -32, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = COLORS.Success,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = frame,
	})

	local token = 0
	local function setStatus(text: string, isError: boolean)
		token += 1
		local current = token
		status.Text = text
		status.TextColor3 = if isError then COLORS.Error else COLORS.Success
		task.delay(3, function()
			if token == current then
				status.Text = ""
			end
		end)
	end

	return { Frame = frame, Info = info, List = list, SetStatus = setStatus }
end

local eggWindow = createWindow("EggShop", "🥚 Egg-Shop", Vector2.new(520, 360))
local petWindow = createWindow("PetInventory", "🐾 Pet-Inventar", Vector2.new(600, 470))

Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = eggWindow.List })
Create("UIGridLayout", {
	CellSize = UDim2.fromOffset(130, 172),
	CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = petWindow.List,
})

local emptyLabel = Create("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -40, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 16,
	TextColor3 = COLORS.Muted,
	TextWrapped = true,
	Text = "Noch keine Pets – kauf ein Ei im Egg-Shop!",
	Visible = false,
	Parent = petWindow.Frame,
})

local function toggle(window)
	local open = not window.Frame.Visible
	eggWindow.Frame.Visible = false
	petWindow.Frame.Visible = false
	window.Frame.Visible = open
end

-- Egg-Shop öffnet sich über den Prompt am Stand (Attribut "OpensEggShop")
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensEggShop") then
		petWindow.Frame.Visible = false
		eggWindow.Frame.Visible = true
	end
end)

-- Wer sich vom Stand entfernt, dem schließt sich das Egg-Shop-Fenster
task.spawn(function()
	while true do
		task.wait(0.5)
		if eggWindow.Frame.Visible then
			-- neuer Pet-Egg-Store (Messpunkt in der Mitte), sonst der alte Stand in der Base
			local store = workspace:FindFirstChild("PetEggStore")
			local base = workspace:FindFirstChild("Base")
			local stand = (store and store:FindFirstChild("EggPoint")) or (base and base:FindFirstChild("EggShop"))
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if stand and root and (root.Position - stand:GetPivot().Position).Magnitude > Config.Shop.Range then
				eggWindow.Frame.Visible = false
			end
		end
	end
end)
petsButton.Activated:Connect(function()
	toggle(petWindow)
end)

-- ── Server-Anfragen ─────────────────────────────────────────────

local busy = false

local function request(remote: RemoteFunction, argument: string, window)
	if busy then
		return
	end
	busy = true
	local ok, success, message = pcall(remote.InvokeServer, remote, argument)
	busy = false
	if not ok then
		window.SetStatus("Server nicht erreichbar.", true)
	elseif type(message) == "string" then
		window.SetStatus(message, not success)
	end
end

-- ── Egg-Shop ────────────────────────────────────────────────────

local eggButtons: { [string]: TextButton } = {}
local chanceLabels: { [string]: TextLabel } = {}

-- Chancen-Text; Pets, die man noch nie gezogen hat, heißen "???"
local function chanceText(eggName: string, pets): string
	local chances = {}
	for _, entry in PetConfig.Eggs[eggName].Chances do
		local definition = PetConfig.Pets[entry.Pet]
		local name = if PetViewport.HasPet(pets, entry.Pet) and definition then definition.DisplayName else "???"
		table.insert(chances, string.format("%s %g %%", name, PetConfig.GetChancePercent(eggName, entry.Pet)))
	end
	return table.concat(chances, " · ")
end

for eggName, egg in PetConfig.Eggs do
	local row = Create("Frame", {
		Name = eggName,
		LayoutOrder = egg.LayoutOrder,
		Size = UDim2.new(1, 0, 0, 84),
		BackgroundColor3 = COLORS.Row,
		Parent = eggWindow.List,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 10) }) })

	Create("Frame", {
		Position = UDim2.new(0, 12, 0.5, -28),
		Size = UDim2.fromOffset(44, 56),
		BackgroundColor3 = egg.Color,
		Parent = row,
	}, { Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })

	Create("TextLabel", {
		Position = UDim2.fromOffset(68, 10),
		Size = UDim2.new(1, -200, 0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = eggName,
		Parent = row,
	})

	local chanceLabel = Create("TextLabel", {
		Position = UDim2.fromOffset(68, 36),
		Size = UDim2.new(1, -200, 0, 38),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = "",
		Parent = row,
	})
	chanceLabels[eggName] = chanceLabel

	local button = Create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(116, 52),
		BackgroundColor3 = COLORS.Buy,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = COLORS.Text,
		Text = `Kaufen\n{Config.FormatCash(egg.Price)}`,
		Parent = row,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 8) }) })
	button.Activated:Connect(function()
		request(Remotes.BuyEgg, eggName, eggWindow)
	end)
	eggButtons[eggName] = button
end

-- ── Inventar ────────────────────────────────────────────────────

local function sortedPets(pets)
	local list = {}
	for id, pet in pets do
		if type(pet) == "table" and PetConfig.Pets[pet.Name] then
			table.insert(list, { Id = id, Name = pet.Name, Equipped = pet.Equipped == true })
		end
	end
	table.sort(list, function(a, b)
		if a.Equipped ~= b.Equipped then
			return a.Equipped
		end
		local multiplierA = PetConfig.Pets[a.Name].Multiplier
		local multiplierB = PetConfig.Pets[b.Name].Multiplier
		if multiplierA ~= multiplierB then
			return multiplierA > multiplierB
		end
		return a.Id < b.Id
	end)
	return list
end

local function createPetCard(pet, index: number)
	local definition = PetConfig.Pets[pet.Name]
	local rarityColor = PetConfig.RarityColors[definition.Rarity] or COLORS.Muted

	local card = Create("Frame", {
		Name = pet.Id,
		LayoutOrder = index,
		BackgroundColor3 = COLORS.Row,
		Parent = petWindow.List,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 10) }),
		Create("UIStroke", { Color = if pet.Equipped then COLORS.Success else rarityColor, Thickness = 2 }),
	})
	PetViewport.Create(pet.Name, false, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(76, 76),
		Parent = card,
	})
	Create("TextLabel", {
		Position = UDim2.fromOffset(4, 84),
		Size = UDim2.new(1, -8, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = COLORS.Text,
		Text = definition.DisplayName,
		Parent = card,
	})
	Create("TextLabel", {
		Position = UDim2.fromOffset(4, 104),
		Size = UDim2.new(1, -8, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = rarityColor,
		Text = string.format("%s · x%.1f", definition.Rarity, definition.Multiplier),
		Parent = card,
	})
	local button = Create("TextButton", {
		Position = UDim2.fromOffset(8, 130),
		Size = UDim2.new(1, -16, 0, 32),
		BackgroundColor3 = if pet.Equipped then COLORS.Unequip else COLORS.Equip,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = COLORS.Text,
		Text = if pet.Equipped then "Ablegen" else "Ausrüsten",
		Parent = card,
	}, { Create("UICorner", { CornerRadius = UDim.new(0, 8) }) })
	button.Activated:Connect(function()
		request(if pet.Equipped then Remotes.UnequipPet else Remotes.EquipPet, pet.Id, petWindow)
	end)
end

local lastSignature = nil

local function render(data)
	local pets = if type(data.Pets) == "table" then data.Pets else {}

	eggWindow.Info.Text = `Dein Geld: {Config.FormatCash(data.Cash)}`
	for eggName, button in eggButtons do
		button.BackgroundColor3 = if data.Cash >= PetConfig.Eggs[eggName].Price then COLORS.Buy else COLORS.TooExpensive
	end
	for eggName, label in chanceLabels do
		label.Text = chanceText(eggName, pets)
	end

	-- Karten nur neu bauen, wenn sich die Pets wirklich geändert haben (DataUpdated kommt auch bei jedem Erz)
	local list = sortedPets(pets)
	local parts = {}
	for _, pet in list do
		table.insert(parts, pet.Id .. (if pet.Equipped then "+" else "-"))
	end
	local signature = table.concat(parts, ",")
	if signature ~= lastSignature then
		lastSignature = signature
		for _, child in petWindow.List:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for index, pet in list do
			createPetCard(pet, index)
		end
	end

	local total, equipped = PetConfig.CountPets(pets)
	emptyLabel.Visible = total == 0
	petWindow.Info.Text = string.format(
		"Pets %d/%d · Ausgerüstet %d/%d · Bonus x%.2f auf Raffinerie-Geld",
		total,
		PetConfig.MaxInventory,
		equipped,
		PetConfig.MaxEquipped,
		PetConfig.GetMultiplier(pets)
	)
	petsButton.Text = `🐾 Pets ({total})`
end

ClientState.Observe(render)
