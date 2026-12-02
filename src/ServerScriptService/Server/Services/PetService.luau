-- PetService (ModuleScript) · ServerScriptService/Server/Services
-- Pet-System: Eier kaufen (serverseitiges RNG), Inventar, Ausrüsten/Ablegen, Pets am Charakter.
-- Pets liegen in den Spielerdaten (data.Pets = { [PetId] = { Name, Equipped, Obtained } })
-- und werden zusammen mit dem Spielstand vom PlayerDataService gespeichert.
-- Der Multiplikator der ausgerüsteten Pets erhöht die Auszahlung der Raffinerie (ProcessingService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local PetService = {}

local MAX_ID_LENGTH = 64
local rng = Random.new()
local lastAction: { [Player]: number } = {}

local function isThrottled(player: Player): boolean
	local now = os.clock()
	if now - (lastAction[player] or 0) < PetConfig.ActionCooldown then
		return true
	end
	lastAction[player] = now
	return false
end

-- Gewichteter Zufall über die Chancen des Eis
-- Eier kaufen nur am Egg-Shop-Stand (Schutz gegen Exploits, die Remotes von überall feuern)
local function isNearEggShop(player: Player): boolean
	local base = workspace:FindFirstChild("Base")
	local stand = base and base:FindFirstChild("EggShop")
	if not stand then
		return true -- kein Stand im Workspace → Check überspringen
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	return (root.Position - stand:GetPivot().Position).Magnitude <= Config.Shop.Range
end

local function rollPet(eggName: string): string?
	local egg = PetConfig.Eggs[eggName]
	local total = PetConfig.GetTotalWeight(eggName)
	if not egg or total <= 0 then
		return nil
	end
	local roll = rng:NextNumber(0, total)
	local cumulative = 0
	for _, entry in egg.Chances do
		cumulative += entry.Weight
		if roll < cumulative then
			return entry.Pet
		end
	end
	return egg.Chances[#egg.Chances].Pet
end

-- Bereinigt geladene Pets (unbekannte raus, Limits für Inventar & Ausrüstung einhalten)
local function sanitizePets(data)
	if type(data.Pets) ~= "table" then
		data.Pets = {}
		return
	end
	local clean, count, equipped = {}, 0, 0
	for id, pet in data.Pets do
		if count >= PetConfig.MaxInventory then
			break
		end
		if type(id) == "string" and #id <= MAX_ID_LENGTH and type(pet) == "table" and PetConfig.Pets[pet.Name] then
			local isEquipped = pet.Equipped == true and equipped < PetConfig.MaxEquipped
			if isEquipped then
				equipped += 1
			end
			clean[id] = {
				Name = pet.Name,
				Equipped = isEquipped,
				Obtained = if type(pet.Obtained) == "number" then pet.Obtained else os.time(),
			}
			count += 1
		end
	end
	data.Pets = clean
end

-- Ausgerüstete Pets als Kugeln mit Namensschild hinter dem Spieler
local function refreshVisuals(player: Player)
	local data = PlayerDataService.GetData(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root then
		return
	end
	local old = character:FindFirstChild("EquippedPets")
	if old then
		old:Destroy()
	end

	local ids = {}
	for id, pet in data.Pets do
		if pet.Equipped then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		return
	end
	table.sort(ids)

	local folder = Create("Folder", { Name = "EquippedPets" })
	for index, id in ids do
		local pet = data.Pets[id]
		local definition = PetConfig.Pets[pet.Name]
		local offsetX = (index - (#ids + 1) / 2) * 2.5
		local part = Create("Part", {
			Name = pet.Name,
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.5,
			Color = definition.Color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Massless = true,
			CastShadow = false,
			CFrame = root.CFrame * CFrame.new(offsetX, 1, 3.5),
			Attributes = { PetId = id },
		})
		Create("WeldConstraint", { Part0 = root, Part1 = part, Parent = part })
		Create("BillboardGui", {
			Size = UDim2.fromOffset(100, 24),
			StudsOffset = Vector3.new(0, 1.4, 0),
			AlwaysOnTop = true,
			MaxDistance = 60,
			Parent = part,
		}, {
			Create("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextScaled = true,
				TextColor3 = PetConfig.RarityColors[definition.Rarity] or Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.4,
				Text = definition.DisplayName,
			}),
		})
		part.Parent = folder
	end
	folder.Parent = character
end

-- Nach jeder Pet-Änderung: Multiplikator-Attribut, Client-Sync, Modelle
local function afterChange(player: Player)
	local data = PlayerDataService.GetData(player)
	if data then
		player:SetAttribute("PetMultiplier", PetConfig.GetMultiplier(data.Pets))
	end
	PlayerDataService.Sync(player)
	refreshVisuals(player)
end

function PetService.GetMultiplier(player: Player): number
	local data = PlayerDataService.GetData(player)
	return if data then PetConfig.GetMultiplier(data.Pets) else 1
end

-- Gibt dem Spieler ein Ei: würfelt das Pet, speichert es und spielt beim Client die Schlüpf-Animation ab.
-- Für jede Ei-Quelle nutzen (Kauf, Belohnung, Geschenk ...). Gibt den Pet-Namen zurück oder nil + Grund.
function PetService.GiveEgg(player: Player, eggName: string): (string?, string?)
	local data = PlayerDataService.GetData(player)
	if not data or not PetConfig.Eggs[eggName] then
		return nil, "Unbekanntes Ei."
	end
	if PetConfig.CountPets(data.Pets) >= PetConfig.MaxInventory then
		return nil, "Dein Pet-Inventar ist voll."
	end
	local petName = rollPet(eggName)
	if not petName or not PetConfig.Pets[petName] then
		return nil, "Fehler beim Öffnen des Eis."
	end
	data.Pets[HttpService:GenerateGUID(false)] = { Name = petName, Equipped = false, Obtained = os.time() }
	afterChange(player)
	Remotes.EggHatched:FireClient(player, eggName, petName)
	return petName, nil
end

-- ── Remote-Handler (geben success, message zurück) ──────────────

local function buyEgg(player: Player, eggName: any)
	local data = PlayerDataService.GetData(player)
	local egg = type(eggName) == "string" and PetConfig.Eggs[eggName]
	if not data or not egg then
		return false, "Unbekanntes Ei."
	end
	if not isNearEggShop(player) then
		return false, "Du musst am Egg-Shop stehen."
	end
	if isThrottled(player) then
		return false, "Nicht so schnell!"
	end
	if PetConfig.CountPets(data.Pets) >= PetConfig.MaxInventory then
		return false, "Dein Pet-Inventar ist voll."
	end
	if not PlayerDataService.SpendCash(player, egg.Price) then
		return false, `Nicht genug Geld ({Config.FormatCash(egg.Price)} benötigt).`
	end

	-- Ergebnis zeigt die Schlüpf-Animation (EggHatched), nicht der Status-Text
	local petName, reason = PetService.GiveEgg(player, eggName)
	if not petName then
		-- Geld zurück, falls doch etwas schiefging (nicht über AddCash, das zählt als "verdient")
		data.Cash += egg.Price
		PlayerDataService.Sync(player)
		return false, reason
	end
	return true, "🥚 Ei gekauft!"
end

local function getOwnedPet(player: Player, petId: any)
	local data = PlayerDataService.GetData(player)
	if not data or type(petId) ~= "string" or #petId > MAX_ID_LENGTH then
		return nil, nil
	end
	return data, data.Pets[petId]
end

local function equipPet(player: Player, petId: any)
	local data, pet = getOwnedPet(player, petId)
	if not pet then
		return false, "Pet nicht gefunden."
	end
	if isThrottled(player) then
		return false, "Nicht so schnell!"
	end
	if pet.Equipped then
		return true, "Schon ausgerüstet."
	end
	local _, equipped = PetConfig.CountPets(data.Pets)
	if equipped >= PetConfig.MaxEquipped then
		return false, `Maximal {PetConfig.MaxEquipped} Pets gleichzeitig ausrüstbar.`
	end
	pet.Equipped = true
	afterChange(player)
	return true, `{pet.Name} ausgerüstet.`
end

local function unequipPet(player: Player, petId: any)
	local _, pet = getOwnedPet(player, petId)
	if not pet then
		return false, "Pet nicht gefunden."
	end
	if isThrottled(player) then
		return false, "Nicht so schnell!"
	end
	if not pet.Equipped then
		return true, "Ist nicht ausgerüstet."
	end
	pet.Equipped = false
	afterChange(player)
	return true, `{pet.Name} abgelegt.`
end

local function onCharacterAdded(player: Player, character: Model)
	if character:WaitForChild("HumanoidRootPart", 10) then
		refreshVisuals(player)
	end
end

function PetService.Init()
	Remotes.BuyEgg.OnServerInvoke = buyEgg
	Remotes.EquipPet.OnServerInvoke = equipPet
	Remotes.UnequipPet.OnServerInvoke = unequipPet

	PlayerDataService.OnPlayerLoaded(function(player, data)
		sanitizePets(data)
		player:SetAttribute("PetMultiplier", PetConfig.GetMultiplier(data.Pets))
		PlayerDataService.Sync(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
	end)
end

return PetService
