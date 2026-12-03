-- ShopService (ModuleScript) · ServerScriptService/Server/Services
-- Spitzhacken kaufen/ausrüsten, Upgrades kaufen (Preis-Skalierung aus Config),
-- Stats anwenden (WalkSpeed) und dem Spieler das passende Spitzhacken-Tool geben.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local ShopService = {}

-- Neuer Spitzhacken-Shop (Gebäude aus Blender, Workspace.PickaxeShop) mit dem Punkt "ShopPoint" vor der Tür;
-- falls es ihn nicht gibt, der alte Stand in der Base.
local function getShopStand(): Instance?
	local building = workspace:FindFirstChild("PickaxeShop")
	local point = building and building:FindFirstChild("ShopPoint")
	if point then
		return point
	end
	local base = workspace:FindFirstChild("Base")
	return base and base:FindFirstChild("ShopStand")
end

-- Kaufen nur am Shop (Schutz gegen Exploits, die Remotes von überall feuern)
local function isNearShop(player: Player): boolean
	local shop = getShopStand()
	if not shop then
		return true -- kein Shop im Workspace → Check überspringen (praktisch zum Testen)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	return (root.Position - shop:GetPivot().Position).Magnitude <= Config.Shop.Range
end

-- ── Spitzhacken-Tool ────────────────────────────────────────────

-- Modell aus Blender (ServerStorage.PickaxeModels/<Id>, Teile Handle/Grip/Head/Binding/Gem, Stiel entlang Y,
-- Kopf quer entlang X) als Tool zusammenbauen. Gibt nil zurück, wenn es für diese Hacke kein Modell gibt.
local ServerStorage = game:GetService("ServerStorage")
local function createModelTool(pickaxe): Tool?
	local folder = ServerStorage:FindFirstChild("PickaxeModels")
	local template = folder and folder:FindFirstChild(pickaxe.Id)
	local templateHandle = template and template:FindFirstChild("Handle")
	if not templateHandle then
		return nil
	end
	local tool = Create("Tool", {
		Name = pickaxe.DisplayName,
		CanBeDropped = false,
		RequiresHandle = true,
		ToolTip = `Power {pickaxe.Power}`,
		-- Hand im unteren Drittel des Stiels (auf der Griff-Wicklung)
		Grip = CFrame.new(0, -templateHandle.Size.Y / 2 + 1.05, 0),
		Attributes = { IsPickaxe = true, PickaxeId = pickaxe.Id },
	})
	local handle
	for _, part in template:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			copy.Anchored = false
			copy.CanCollide = false
			copy.Massless = true
			copy.Parent = tool
			if part == templateHandle then
				handle = copy
			end
		end
	end
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part ~= handle then
			Create("WeldConstraint", { Part0 = handle, Part1 = part, Parent = part })
		end
	end
	return tool
end

local function createPickaxeTool(pickaxe): Tool
	local modelTool = createModelTool(pickaxe)
	if modelTool then
		return modelTool
	end
	-- Ersatz aus einfachen Teilen (z. B. Goldhacke, für die es noch kein Modell gibt)
	local tool = Create("Tool", {
		Name = pickaxe.DisplayName,
		CanBeDropped = false,
		RequiresHandle = true,
		ToolTip = `Power {pickaxe.Power}`,
		Grip = CFrame.new(0, -1, 0), -- Hand hält den Stiel im unteren Drittel
		Attributes = { IsPickaxe = true, PickaxeId = pickaxe.Id },
	})
	local handle = Create("Part", {
		Name = "Handle",
		Size = Vector3.new(0.35, 3.4, 0.35),
		Color = Color3.fromRGB(105, 70, 42),
		Material = Enum.Material.Wood,
		CanCollide = false,
		Massless = true,
		Parent = tool,
	})
	-- Kopf aus zwei leicht nach unten gebogenen Hälften
	for _, side in { -1, 1 } do
		local half = Create("Part", {
			Name = "Head",
			Size = Vector3.new(1.5, 0.45, 0.5),
			CFrame = handle.CFrame * CFrame.new(side * 0.65, 1.45, 0) * CFrame.Angles(0, 0, side * math.rad(-14)),
			Color = pickaxe.Color,
			Material = pickaxe.Material,
			CanCollide = false,
			Massless = true,
			Parent = tool,
		})
		Create("WeldConstraint", { Part0 = handle, Part1 = half, Parent = half })
	end
	return tool
end

local function removePickaxes(container: Instance?)
	if not container then
		return
	end
	for _, child in container:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("IsPickaxe") then
			child:Destroy()
		end
	end
end

-- Ersetzt die Spitzhacke des Spielers durch die aktuell ausgerüstete
function ShopService.GiveTool(player: Player)
	local data = PlayerDataService.GetData(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	local character = player.Character
	local equipped = character and character:FindFirstChildOfClass("Tool")
	local wasEquipped = equipped ~= nil and equipped:GetAttribute("IsPickaxe") == true

	removePickaxes(backpack)
	removePickaxes(character)

	local tool = createPickaxeTool(Config.GetPickaxe(data.Pickaxe) or Config.Pickaxes[1])
	tool.Parent = backpack
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if wasEquipped and humanoid then
		humanoid:EquipTool(tool) -- hatte er die alte in der Hand, gleich die neue geben
	end
end

-- Wendet Upgrades auf den Charakter an (Abbauspeed & Stärke liest der MiningService direkt aus den Daten)
function ShopService.ApplyStats(player: Player)
	local data = PlayerDataService.GetData(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not humanoid then
		return
	end
	humanoid.WalkSpeed = Config.GetDerivedStats(data.Pickaxe, data.Upgrades, data.Boosts).WalkSpeed -- inkl. Energie-Apfel
end

-- ── Remote-Handler ──────────────────────────────────────────────

local function buyPickaxe(player: Player, pickaxeId: any)
	local data = PlayerDataService.GetData(player)
	local pickaxe = type(pickaxeId) == "string" and Config.GetPickaxe(pickaxeId)
	if not data or not pickaxe then
		return false, "Unbekannte Spitzhacke."
	end
	if not isNearShop(player) then
		return false, "Du musst am Shop stehen."
	end
	if data.OwnedPickaxes[pickaxe.Id] then
		return false, "Die hast du schon."
	end
	local previous = Config.Pickaxes[pickaxe.Index - 1]
	if previous and not data.OwnedPickaxes[previous.Id] then
		return false, `Kaufe zuerst die {previous.DisplayName}.`
	end
	if not PlayerDataService.SpendCash(player, pickaxe.Price) then
		return false, `Nicht genug Geld ({Config.FormatCash(pickaxe.Price)} benötigt).`
	end
	data.OwnedPickaxes[pickaxe.Id] = true
	data.Pickaxe = pickaxe.Id -- neue Hacke direkt ausrüsten
	PlayerDataService.Sync(player)
	ShopService.GiveTool(player)
	return true, `{pickaxe.DisplayName} gekauft und ausgerüstet!`
end

local function equipPickaxe(player: Player, pickaxeId: any)
	local data = PlayerDataService.GetData(player)
	local pickaxe = type(pickaxeId) == "string" and Config.GetPickaxe(pickaxeId)
	if not data or not pickaxe or not data.OwnedPickaxes[pickaxe.Id] then
		return false, "Diese Spitzhacke besitzt du nicht."
	end
	data.Pickaxe = pickaxe.Id
	PlayerDataService.Sync(player)
	ShopService.GiveTool(player)
	return true, `{pickaxe.DisplayName} ausgerüstet.`
end

local function buyUpgrade(player: Player, upgradeId: any)
	local data = PlayerDataService.GetData(player)
	local upgrade = type(upgradeId) == "string" and Config.Upgrades[upgradeId]
	if not data or not upgrade then
		return false, "Unbekanntes Upgrade."
	end
	if not isNearShop(player) then
		return false, "Du musst am Shop stehen."
	end
	local level = data.Upgrades[upgradeId] or 0
	local cost = Config.GetUpgradeCost(upgradeId, level)
	if not cost then
		return false, "Maximales Level erreicht."
	end
	if not PlayerDataService.SpendCash(player, cost) then
		return false, `Nicht genug Geld ({Config.FormatCash(cost)} benötigt).`
	end
	data.Upgrades[upgradeId] = level + 1
	PlayerDataService.Sync(player)
	ShopService.ApplyStats(player)
	return true, `{upgrade.DisplayName} ist jetzt Level {level + 1}!`
end

-- Sorgt dafür, dass der Shop-Stand einen Prompt hat (der Client öffnet damit das Shop-Fenster)
local function ensureShopPrompt()
	local shop = getShopStand()
	if not shop or shop:FindFirstChildWhichIsA("ProximityPrompt", true) then
		return
	end
	local adornee = if shop:IsA("BasePart") then shop else (shop.PrimaryPart or shop:FindFirstChildWhichIsA("BasePart", true))
	if adornee then
		Create("ProximityPrompt", {
			ActionText = "Shop öffnen",
			ObjectText = "Spitzhacken & Upgrades",
			HoldDuration = 0,
			MaxActivationDistance = 10,
			RequiresLineOfSight = false,
			Attributes = { OpensShop = true },
			Parent = adornee,
		})
	end
end

local function onCharacterAdded(player: Player, character: Model)
	character:WaitForChild("Humanoid", 10)
	ShopService.ApplyStats(player)
	ShopService.GiveTool(player)
end

function ShopService.Init()
	ensureShopPrompt()
	Remotes.BuyPickaxe.OnServerInvoke = buyPickaxe
	Remotes.EquipPickaxe.OnServerInvoke = equipPickaxe
	Remotes.BuyUpgrade.OnServerInvoke = buyUpgrade

	PlayerDataService.OnPlayerLoaded(function(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
	end)
end

return ShopService
