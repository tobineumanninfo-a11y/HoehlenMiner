-- EggBuyController (LocalScript) · StarterPlayerScripts/Client
-- Jedes Ei im Pet-Egg-Store einzeln kaufen: Prompt "Kaufe Ei!" am Sockel (Attribut BuyEgg) oder Klick
-- aufs Ei (ClickDetector mit Tag "EggClick") öffnen einen Dialog mit Chancen und "Kaufen 1 / Kaufen 3".
-- Gekauft und gewürfelt wird nur auf dem Server (PetService.buyEgg).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local PetViewport = require(script.Parent:WaitForChild("PetViewport"))

local player = Players.LocalPlayer

local COLORS = {
	Panel = Color3.fromRGB(245, 250, 255),
	Border = Color3.fromRGB(30, 60, 110),
	Title = Color3.fromRGB(40, 120, 220),
	Text = Color3.fromRGB(35, 45, 70),
	Buy = Color3.fromRGB(60, 150, 245),
	Cancel = Color3.fromRGB(230, 60, 60),
	Disabled = Color3.fromRGB(150, 160, 175),
	Error = Color3.fromRGB(220, 50, 50),
}

local gui = Create("ScreenGui", {
	Name = "EggBuy",
	ResetOnSpawn = false,
	DisplayOrder = 40,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
	Parent = player:WaitForChild("PlayerGui"),
})

local panel = Create("Frame", {
	Name = "Dialog",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(460, 380),
	BackgroundColor3 = COLORS.Panel,
	Parent = gui,
}, {
	Create("UICorner", { CornerRadius = UDim.new(0, 22) }),
	Create("UIStroke", { Color = COLORS.Border, Thickness = 5 }),
	Create("UISizeConstraint", { MaxSize = Vector2.new(460, 380) }),
})
local panelScale = Create("UIScale", { Scale = 1, Parent = panel })

-- "Hallo!"-Schild oben links, wie ein Aufkleber
Create("TextLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, -10, 0, 0),
	Size = UDim2.fromOffset(150, 50),
	BackgroundTransparency = 1,
	Font = Enum.Font.FredokaOne,
	TextSize = 40,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeColor3 = COLORS.Border,
	TextStrokeTransparency = 0,
	Rotation = -6,
	Text = "Hallo!",
	ZIndex = 3,
	Parent = panel,
})

local question = Create("TextLabel", {
	Position = UDim2.fromOffset(20, 30),
	Size = UDim2.new(1, -40, 0, 84),
	BackgroundTransparency = 1,
	Font = Enum.Font.FredokaOne,
	TextScaled = true,
	TextColor3 = COLORS.Title,
	TextStrokeColor3 = COLORS.Border,
	TextStrokeTransparency = 0.6,
	Text = "",
	Parent = panel,
})

-- Chancen der Pets in diesem Ei
local chances = Create("Frame", {
	Position = UDim2.fromOffset(20, 122),
	Size = UDim2.new(1, -40, 0, 122),
	BackgroundTransparency = 1,
	Parent = panel,
}, {
	Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local status = Create("TextLabel", {
	Position = UDim2.fromOffset(20, 248),
	Size = UDim2.new(1, -40, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = COLORS.Error,
	Text = "",
	Parent = panel,
})

local function bigButton(text: string, color: Color3, position: UDim2, size: UDim2): TextButton
	return Create("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = position,
		Size = size,
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = Enum.Font.FredokaOne,
		TextSize = 30,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = COLORS.Border,
		TextStrokeTransparency = 0.3,
		Text = text,
		Parent = panel,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 14) }),
		Create("UIStroke", { Color = COLORS.Border, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
end

local buy1 = bigButton("Kaufen 1", COLORS.Buy, UDim2.new(0.27, 0, 0, 276), UDim2.fromOffset(190, 58))
local buy3 = bigButton("Kaufen 3", COLORS.Buy, UDim2.new(0.73, 0, 0, 276), UDim2.fromOffset(190, 58))
local cancel = bigButton("Abbrechen", COLORS.Cancel, UDim2.new(0.5, 0, 1, -12), UDim2.fromOffset(180, 46))
cancel.TextSize = 24

local currentEgg: string? = nil
local busy = false

local function getStorePoint(): BasePart?
	local store = workspace:FindFirstChild("PetEggStore")
	local point = store and store:FindFirstChild("EggPoint")
	return if point and point:IsA("BasePart") then point else nil
end

local function close()
	currentEgg = nil
	gui.Enabled = false
end

-- "Kaufen 3" gibt es nur mit dem Spielpass "3 Eier auf einmal" (Robux-Shop)
local function hasTripleHatch(): boolean
	local data = ClientState.Data
	return data ~= nil and type(data.GamePasses) == "table" and data.GamePasses.TripleHatch == true
end

-- Knöpfe je nach Geld einfärben ("Kaufen 3" nur, wenn es für 3 reicht und der Pass da ist)
local function refreshButtons()
	local egg = currentEgg and PetConfig.Eggs[currentEgg]
	if not egg then
		return
	end
	local cash = if ClientState.Data then ClientState.Data.Cash else 0
	buy1.BackgroundColor3 = if cash >= egg.Price then COLORS.Buy else COLORS.Disabled
	if hasTripleHatch() then
		buy3.Text = "Kaufen 3"
		buy3.BackgroundColor3 = if cash >= egg.Price * 3 then COLORS.Buy else COLORS.Disabled
	else
		buy3.Text = "🔒 Kaufen 3"
		buy3.BackgroundColor3 = COLORS.Disabled
	end
end

local function open(eggName: string)
	local egg = PetConfig.Eggs[eggName]
	if not egg then
		return
	end
	currentEgg = eggName
	busy = false
	status.Text = ""
	question.Text = `Kaufe und öffne ein {eggName} für {Config.FormatCash(egg.Price)}?`

	for _, child in chances:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local ownedPets = if ClientState.Data then ClientState.Data.Pets else nil
	for index, chance in egg.Chances do
		local pet = PetConfig.Pets[chance.Pet]
		if pet then
			local rarity = PetConfig.RarityColors[pet.Rarity] or Color3.new(1, 1, 1)
			-- noch nie gezogen → nur Umriss mit "???"
			local known = PetViewport.HasPet(ownedPets, chance.Pet)
			local card = Create("Frame", {
				Size = UDim2.fromOffset(110, 122),
				BackgroundColor3 = Color3.fromRGB(225, 236, 250),
				LayoutOrder = index,
				Parent = chances,
			}, {
				Create("UICorner", { CornerRadius = UDim.new(0, 12) }),
				Create("UIStroke", { Color = rarity, Thickness = 3 }),
				Create("TextLabel", {
					Position = UDim2.fromOffset(0, 84),
					Size = UDim2.new(1, 0, 0, 18),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBold,
					TextSize = 15,
					TextColor3 = COLORS.Text,
					Text = if known then pet.DisplayName else "???",
				}),
				Create("TextLabel", {
					Position = UDim2.fromOffset(0, 102),
					Size = UDim2.new(1, 0, 0, 16),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBold,
					TextSize = 14,
					TextColor3 = rarity:Lerp(Color3.new(0, 0, 0), 0.25),
					Text = string.format("%g%%", math.floor(PetConfig.GetChancePercent(eggName, chance.Pet) * 10 + 0.5) / 10),
				}),
			})
			PetViewport.Create(chance.Pet, not known, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 4),
				Size = UDim2.fromOffset(80, 80),
				Parent = card,
			})
		end
	end

	refreshButtons()
	gui.Enabled = true
	panelScale.Scale = 0.6
	TweenService:Create(panelScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function buy(count: number)
	if busy or not currentEgg then
		return
	end
	busy = true
	status.Text = "…"
	status.TextColor3 = COLORS.Text
	local ok, message = Remotes.BuyEgg:InvokeServer(currentEgg, count)
	busy = false
	if ok then
		close() -- die Schlüpf-Animation übernimmt
	else
		status.Text = message or "Kauf fehlgeschlagen."
		status.TextColor3 = COLORS.Error
	end
end

buy1.Activated:Connect(function()
	buy(1)
end)
buy3.Activated:Connect(function()
	if not hasTripleHatch() then
		status.Text = "🔒 3 Eier auf einmal: im 🛒 Shop mit Robux freischalten!"
		status.TextColor3 = COLORS.Error
		return
	end
	buy(3)
end)
cancel.Activated:Connect(close)

-- Öffnen: Prompt am Sockel ...
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local eggName = prompt:GetAttribute("BuyEgg")
	if type(eggName) == "string" then
		open(eggName)
	end
end)

-- ... oder Klick aufs Ei
local function hookClick(detector: Instance)
	if detector:IsA("ClickDetector") then
		detector.MouseClick:Connect(function(who)
			local eggName = detector:GetAttribute("BuyEgg")
			if who == player and type(eggName) == "string" then
				open(eggName)
			end
		end)
	end
end
for _, detector in CollectionService:GetTagged("EggClick") do
	hookClick(detector)
end
CollectionService:GetInstanceAddedSignal("EggClick"):Connect(hookClick)

ClientState.Observe(function()
	if gui.Enabled then
		refreshButtons()
	end
end)

-- Schließen, wenn man den Laden verlässt
task.spawn(function()
	while true do
		task.wait(0.5)
		if gui.Enabled then
			local point = getStorePoint()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if point and root and (root.Position - point.Position).Magnitude > Config.Shop.Range + 4 then
				close()
			end
		end
	end
end)
