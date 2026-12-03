-- MiningService (ModuleScript) · ServerScriptService/Server/Services
-- Spawnt Erz-Vorkommen an Spawnpunkten (Tag "OreSpawn"), prüft jede Abbau-Anfrage
-- (Distanz, Werkzeug, Cooldown, Härte, Rucksack), verteilt Schaden und respawnt abgebaute Erze.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local MiningService = {}

local NODE_TAG = Config.Mining.NodeTag
local SPAWN_TAG = Config.Mining.SpawnTag
local ROCK_COLOR = Color3.fromRGB(78, 74, 72)

local rng = Random.new()
local nodeSpawnPoints: { [Instance]: BasePart } = {} -- Erz → Spawnpunkt (für Respawn)
local lastHitTime: { [Player]: number } = {}
local lastWarningTime: { [Player]: number } = {}

-- Gewichtete Zufallsauswahl aus der Erz-Tabelle der Zone
local function pickOre(zoneId: number): string
	local zone = Config.Zones[zoneId] or Config.Zones[1]
	local total = 0
	for _, weight in zone.Ores do
		total += weight
	end
	local roll = rng:NextNumber() * total
	local fallback = "Stein"
	for oreId, weight in zone.Ores do
		fallback = oreId
		roll -= weight
		if roll <= 0 then
			return oreId
		end
	end
	return fallback
end

-- Hinweis an den Spieler, max. alle 1,5 s (kein Spam beim Dauerklicken)
local function warnPlayer(player: Player, message: string)
	local now = os.clock()
	if now - (lastWarningTime[player] or 0) < 1.5 then
		return
	end
	lastWarningTime[player] = now
	Remotes.Notify:FireClient(player, message, "Error")
end

-- ── Aussehen eines Vorkommens ───────────────────────────────────

-- Anzeige über dem Erz: Name · Preis + Seltenheit · Härte · HP-Balken
local function createHealthBar(base: BasePart, oreId: string, ore)
	local rarity = Config.Rarities[ore.Rarity] or Config.Rarities.Common
	local priceText = Config.FormatCash(Config.GetOrePrice(oreId))
	Create("BillboardGui", {
		Name = "HealthBar",
		Size = UDim2.fromOffset(190, 66),
		StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0),
		MaxDistance = 40,
		LightInfluence = 0,
		Parent = base,
	}, {
		Create("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			Font = Enum.Font.GothamBlack,
			TextSize = 16,
			TextColor3 = rarity.Color,
			TextStrokeTransparency = 0.2,
			Text = ore.DisplayName,
		}),
		Create("TextLabel", {
			Name = "PriceRarity",
			Position = UDim2.fromOffset(0, 18),
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 16),
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.2,
			RichText = true,
			Text = `<font color="#FFCD3C">{priceText}</font> · <font color="#{rarity.Color:ToHex()}">★ {rarity.DisplayName}</font>`,
		}),
		Create("TextLabel", {
			Name = "Hardness",
			Position = UDim2.fromOffset(0, 34),
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 14),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(210, 210, 215),
			TextStrokeTransparency = 0.3,
			Text = `Härte {ore.Hardness}`,
		}),
		Create("Frame", {
			Name = "Back",
			Position = UDim2.fromOffset(35, 52),
			Size = UDim2.new(1, -70, 0, 9),
			BackgroundColor3 = Color3.fromRGB(25, 25, 30),
			BorderSizePixel = 0,
		}, {
			Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Create("Frame", {
				Name = "Fill",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = ore.Color,
				BorderSizePixel = 0,
			}, { Create("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
		}),
	})
end

local function updateHealthBar(node: Model)
	local base = node.PrimaryPart
	local bar = base and base:FindFirstChild("HealthBar")
	local fill = bar and bar:FindFirstChild("Back") and bar.Back:FindFirstChild("Fill")
	if fill then
		local ratio = (node:GetAttribute("Health") or 0) / (node:GetAttribute("MaxHealth") or 1)
		fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	end
end

local function buildNode(oreId: string, ore, floorCFrame: CFrame): Model
	local model = Create("Model", { Name = oreId })
	local isCrystal = ore.Style == "Crystal"
	local baseSize = if isCrystal then Vector3.new(3.2, 1.6, 3.2) else Vector3.new(3.8, 3.2, 3.8)
	local tilt = CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.2, 0.2))

	local base = Create("Part", {
		Name = "Base",
		Size = baseSize,
		CFrame = floorCFrame * CFrame.new(0, baseSize.Y / 2 - 0.3, 0) * tilt,
		Color = if ore.NoVeins then ore.Color else ROCK_COLOR,
		Material = Enum.Material.Slate,
		Anchored = true,
		Parent = model,
	})

	if isCrystal then
		-- Kristallgruppe: ein großer Kristall in der Mitte, mehrere schräge drumherum
		local count = rng:NextInteger(3, 5)
		for i = 1, count do
			local height = if i == 1 then rng:NextNumber(3.6, 4.6) else rng:NextNumber(2, 3.4)
			local lean = if i == 1 then 0 else rng:NextNumber(0.3, 0.6)
			Create("Part", {
				Name = "Crystal",
				Size = Vector3.new(0.9, height, 0.9),
				CFrame = base.CFrame
					* CFrame.new(0, baseSize.Y / 2 - 0.2, 0)
					* CFrame.Angles(0, (i / count) * math.pi * 2, 0)
					* CFrame.Angles(lean, 0, 0)
					* CFrame.new(0, height / 2, 0)
					* CFrame.Angles(0, math.rad(45), 0),
				Color = ore.Color,
				Material = Enum.Material.Neon,
				Transparency = 0.1,
				Anchored = true,
				CanCollide = false,
				Parent = model,
			})
		end
		Create("PointLight", { Color = ore.Color, Range = 12, Brightness = 1.4, Parent = base })
	elseif not ore.NoVeins then
		-- Gesteinsbrocken mit farbigen Erz-Adern
		for _ = 1, 5 do
			local direction = rng:NextUnitVector()
			direction = Vector3.new(direction.X, math.abs(direction.Y) * 0.7, direction.Z).Unit
			Create("Part", {
				Name = "Vein",
				Size = Vector3.one * rng:NextNumber(0.8, 1.3),
				CFrame = CFrame.new(base.Position + direction * (baseSize.X / 2 - 0.25))
					* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0),
				Color = ore.Color,
				Material = Enum.Material.Metal,
				Reflectance = 0.15,
				Anchored = true,
				CanCollide = false,
				Parent = model,
			})
		end
	end

	model.PrimaryPart = base
	model:SetAttribute("OreId", oreId)
	model:SetAttribute("Health", ore.MaxHealth)
	model:SetAttribute("MaxHealth", ore.MaxHealth)
	createHealthBar(base, oreId, ore)
	return model
end

-- ── Spawnen & Abbauen ───────────────────────────────────────────

-- Erze landen im Zonen-Ordner: Zone/OreSpawns/Spawnpunkt → Zone/Ores
local function getOreFolder(spawnPoint: BasePart): Instance
	local container = spawnPoint.Parent and spawnPoint.Parent.Parent
	if not container or not container:IsDescendantOf(workspace) then
		container = workspace
	end
	local folder = container:FindFirstChild("Ores")
	if not folder then
		folder = Create("Folder", { Name = "Ores", Parent = container })
	end
	return folder
end

local function spawnNode(spawnPoint: Instance)
	if not spawnPoint:IsA("BasePart") or not spawnPoint:IsDescendantOf(workspace) then
		return
	end
	local zoneId = spawnPoint:GetAttribute("ZoneId") or 1
	local oreId = pickOre(zoneId)
	local ore = Config.Ores[oreId]
	local floorCFrame = spawnPoint.CFrame * CFrame.new(0, -spawnPoint.Size.Y / 2, 0)
	local node = buildNode(oreId, ore, floorCFrame)
	node:SetAttribute("ZoneId", zoneId)
	nodeSpawnPoints[node] = spawnPoint
	node.Parent = getOreFolder(spawnPoint)
	node:AddTag(NODE_TAG)
end

local function playBurst(position: Vector3, color: Color3)
	local anchor = Create("Part", {
		Size = Vector3.one,
		Position = position,
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = workspace,
	})
	local emitter = Create("ParticleEmitter", {
		Color = ColorSequence.new(color),
		LightEmission = 0.6,
		Size = NumberSequence.new(0.6, 0),
		Speed = NumberRange.new(8, 16),
		SpreadAngle = Vector2.new(180, 180),
		Lifetime = NumberRange.new(0.4, 0.8),
		Acceleration = Vector3.new(0, -30, 0),
		Rate = 0,
		Parent = anchor,
	})
	emitter:Emit(25)
	Debris:AddItem(anchor, 1.5)
end

local function breakNode(node: Model, player: Player)
	local oreId = node:GetAttribute("OreId")
	local ore = Config.Ores[oreId]
	local spawnPoint = nodeSpawnPoints[node]
	nodeSpawnPoints[node] = nil
	local position = node:GetPivot().Position
	node:Destroy()
	playBurst(position, ore.Color)

	if PlayerDataService.AddOre(player, oreId, 1) then
		Remotes.Notify:FireClient(player, `+1 {ore.DisplayName} ({Config.FormatCash(Config.GetOrePrice(oreId))})`, "Pickup")
	end
	if spawnPoint then
		task.delay(ore.RespawnTime, spawnNode, spawnPoint)
	end
end

local function onMineRequest(player: Player, node: any)
	-- 1) Dem Client nie vertrauen: Typ, Tag und Existenz prüfen
	if typeof(node) ~= "Instance" or not node:HasTag(NODE_TAG) or not node:IsDescendantOf(workspace) then
		return
	end
	local data = PlayerDataService.GetData(player)
	local ore = Config.Ores[node:GetAttribute("OreId")]
	if not data or not ore then
		return
	end

	-- 2) Charakter lebt, hält eine Spitzhacke und steht nah genug
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not humanoid or humanoid.Health <= 0 or not root or not tool or not tool:GetAttribute("IsPickaxe") then
		return
	end
	if (root.Position - node:GetPivot().Position).Magnitude > Config.Player.MaxMineDistance then
		return
	end

	-- 3) Abbauspeed: Cooldown (15 % Toleranz für Netzwerk-Schwankungen)
	local stats = Config.GetDerivedStats(data.Pickaxe, data.Upgrades, data.Boosts, data.GamePasses) -- inkl. Kraft-Kaffee & Spielpass
	local now = os.clock()
	if now - (lastHitTime[player] or 0) < stats.Cooldown * 0.85 then
		return
	end
	lastHitTime[player] = now

	-- Schlag-Animation für alle anderen Spieler (der Schläger spielt sie schon selbst)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.MineSwing:FireClient(other, player, stats.Cooldown)
		end
	end

	-- 4) Zone gekauft? (Tore sind nur auf dem Client zu – hier die echte Prüfung)
	local zoneId = node:GetAttribute("ZoneId") or 1
	if not Config.IsZoneUnlocked(data.UnlockedZones, zoneId) then
		warnPlayer(player, `Diese Zone ist gesperrt – kauf sie am Tor.`)
		return
	end

	-- Härte (Power) & Rucksack
	if stats.Power < ore.Hardness then
		warnPlayer(player, `{ore.DisplayName} ist zu hart! Benötigt Power {ore.Hardness} (du hast {stats.Power}).`)
		return
	end
	if PlayerDataService.GetOreCount(player) >= stats.Capacity then
		warnPlayer(player, "Rucksack voll! Bring deine Erze zum Säurekanister auf deinem Grundstück.")
		return
	end

	-- 5) Schaden = Power
	local health = (node:GetAttribute("Health") or ore.MaxHealth) - stats.Power
	node:SetAttribute("LastHit", now)
	if health <= 0 then
		breakNode(node, player)
	else
		node:SetAttribute("Health", health)
		updateHealthBar(node)
	end
end

-- Angeschlagene Erze heilen sich, wenn länger niemand drauf haut
local function runRegeneration()
	while true do
		task.wait(2)
		local now = os.clock()
		for _, node in CollectionService:GetTagged(NODE_TAG) do
			local health, maxHealth = node:GetAttribute("Health"), node:GetAttribute("MaxHealth")
			local lastHit = node:GetAttribute("LastHit")
			if health and maxHealth and lastHit and health < maxHealth and now - lastHit > Config.Mining.HealthResetTime then
				node:SetAttribute("Health", maxHealth)
				updateHealthBar(node)
			end
		end
	end
end

function MiningService.Init()
	for _, spawnPoint in CollectionService:GetTagged(SPAWN_TAG) do
		spawnNode(spawnPoint)
	end
	-- Auch Spawnpunkte, die später hinzukommen (z. B. per Skript), bekommen ein Erz
	CollectionService:GetInstanceAddedSignal(SPAWN_TAG):Connect(spawnNode)

	Remotes.MineRequest.OnServerEvent:Connect(onMineRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastHitTime[player] = nil
		lastWarningTime[player] = nil
	end)
	task.spawn(runRegeneration)
end

return MiningService
