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
local PET_MODEL_HEIGHT = 2.4 -- so hoch (Studs) wird ein Pet-Modell hinter dem Spieler angezeigt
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

-- Neuer Pet-Egg-Store (Gebäude aus Blender, Workspace.PetEggStore) mit Messpunkt "EggPoint" in der Mitte;
-- falls es ihn nicht gibt, der alte Stand in der Base.
local function getEggShop(): Instance?
	local store = workspace:FindFirstChild("PetEggStore")
	local point = store and store:FindFirstChild("EggPoint")
	if point then
		return point
	end
	local base = workspace:FindFirstChild("Base")
	return base and base:FindFirstChild("EggShop")
end

-- Eier kaufen nur am Egg-Shop (Schutz gegen Exploits, die Remotes von überall feuern)
local function isNearEggShop(player: Player): boolean
	local stand = getEggShop()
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

-- Gewichteter Zufall über die Chancen des Eis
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
		-- ersetzte Pets umstellen (z. B. Dragon → Frog), damit niemand ein Pet verliert
		if type(pet) == "table" and PetConfig.Renamed and PetConfig.Renamed[pet.Name] then
			pet.Name = PetConfig.Renamed[pet.Name]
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
	local petModels = ReplicatedStorage:FindFirstChild("PetModels")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local groundOffset = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
	for index, id in ids do
		local pet = data.Pets[id]
		local definition = PetConfig.Pets[pet.Name]
		local offsetX = (index - (#ids + 1) / 2) * 2.5

		-- 3D-Modell aus ReplicatedStorage.PetModels (z. B. die Katze aus Blender), sonst eine farbige Kugel
		local template = petModels and petModels:FindFirstChild(pet.Name)
		if template and template:IsA("Model") and template.PrimaryPart then
			local model = template:Clone()
			-- ScaleTo ist absolut (bezogen auf die Import-Größe) → aktuelle Skala mitnehmen
			model:ScaleTo(template:GetScale() * PET_MODEL_HEIGHT / template:GetExtentsSize().Y)
			local offset = CFrame.new(offsetX, -groundOffset, 3.5)
			model:PivotTo(root.CFrame * offset)
			local primary = model.PrimaryPart
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = false
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.Massless = true
					if part ~= primary then
						Create("WeldConstraint", { Part0 = primary, Part1 = part, Parent = part })
					end
				end
			end
			-- Ein verstellbares Gelenk zum Spieler: Der Client (PetAnimator) bewegt C0 für die Lauf-Animation.
			-- C1 = Drehpunkt des Modells (unten in der Mitte), C0 = Platz hinter dem Spieler.
			Create("Weld", {
				Name = "PetWeld",
				Part0 = root,
				Part1 = primary,
				C0 = offset,
				C1 = primary.PivotOffset,
				Parent = primary,
			})
			model.Name = pet.Name
			model:SetAttribute("PetId", id)
			model:SetAttribute("BaseOffset", offset)
			model:SetAttribute("PetIndex", index)
			Create("BillboardGui", {
				Size = UDim2.fromOffset(100, 24),
				StudsOffset = Vector3.new(0, PET_MODEL_HEIGHT / 2 + 0.8, 0),
				AlwaysOnTop = true,
				MaxDistance = 60,
				Adornee = model.PrimaryPart,
				Parent = model,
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
			model.Parent = folder
			continue
		end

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
-- ignoreLimit = true bei Robux-Käufen: bezahlte Eier werden immer vergeben, auch über dem Inventar-Limit.
function PetService.GiveEgg(player: Player, eggName: string, ignoreLimit: boolean?): (string?, string?)
	local data = PlayerDataService.GetData(player)
	if not data or not PetConfig.Eggs[eggName] then
		return nil, "Unbekanntes Ei."
	end
	if not ignoreLimit and PetConfig.CountPets(data.Pets) >= PetConfig.MaxInventory then
		return nil, "Dein Pet-Inventar ist voll."
	end
	local petName = rollPet(eggName)
	if not petName or not PetConfig.Pets[petName] then
		return nil, "Fehler beim Öffnen des Eis."
	end
	return PetService.GivePet(player, petName, eggName)
end

-- Gibt dem Spieler ein bestimmtes Pet (ohne Würfeln) und zeigt es mit der Schlüpf-Animation von eggName.
function PetService.GivePet(player: Player, petName: string, eggName: string): (string?, string?)
	local data = PlayerDataService.GetData(player)
	if not data or not PetConfig.Pets[petName] then
		return nil, "Unbekanntes Pet."
	end
	data.Pets[HttpService:GenerateGUID(false)] = { Name = petName, Equipped = false, Obtained = os.time() }
	afterChange(player)
	Remotes.EggHatched:FireClient(player, eggName, petName)
	return petName, nil
end

-- ── Remote-Handler (geben success, message zurück) ──────────────

-- Kauft 1 oder 3 Eier auf einmal. Bei "3" werden so viele gekauft, wie Geld und Inventar erlauben.
local function buyEgg(player: Player, eggName: any, count: any)
	local data = PlayerDataService.GetData(player)
	local egg = type(eggName) == "string" and PetConfig.Eggs[eggName]
	if not data or not egg then
		return false, "Unbekanntes Ei."
	end
	local amount = if count == 3 then 3 else 1
	-- "Kaufen 3" nur mit dem Spielpass "3 Eier auf einmal" (RobuxShop: TripleHatch)
	if amount == 3 and not (type(data.GamePasses) == "table" and data.GamePasses.TripleHatch) then
		return false, "🔒 3 Eier auf einmal: im 🛒 Shop mit Robux freischalten!"
	end
	if not isNearEggShop(player) then
		return false, "Du musst am Egg-Shop stehen."
	end
	if isThrottled(player) then
		return false, "Nicht so schnell!"
	end

	local bought, problem = 0, nil
	for _ = 1, amount do
		if PetConfig.CountPets(data.Pets) >= PetConfig.MaxInventory then
			problem = "Dein Pet-Inventar ist voll."
			break
		end
		if not PlayerDataService.SpendCash(player, egg.Price) then
			problem = `Nicht genug Geld ({Config.FormatCash(egg.Price)} pro Ei).`
			break
		end
		-- Ergebnis zeigt die Schlüpf-Animation (EggHatched), nicht der Status-Text
		local petName, reason = PetService.GiveEgg(player, eggName)
		if not petName then
			-- Geld zurück, falls doch etwas schiefging (nicht über AddCash, das zählt als "verdient")
			data.Cash += egg.Price
			PlayerDataService.Sync(player)
			problem = reason
			break
		end
		bought += 1
	end

	if bought == 0 then
		return false, problem or "Kauf fehlgeschlagen."
	end
	if bought < amount then
		return true, `🥚 {bought} von {amount} Eiern gekauft – {problem}`
	end
	return true, if bought == 1 then "🥚 Ei gekauft!" else `🥚 {bought} Eier gekauft!`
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

-- Schild über einem Sockel im Egg-Store (farbiger Kasten wie ein Preisschild)
local function eggSign(parent: BasePart, offset: Vector3, size: Vector2, color: Color3, text: string)
	local old = parent:FindFirstChild("EggSign")
	if old then
		old:Destroy()
	end
	Create("BillboardGui", {
		Name = "EggSign",
		Size = UDim2.fromScale(size.X, size.Y),
		-- StudsOffsetWorldSpace rechnet in der Drehung des Teils → Welt-Versatz umrechnen
		StudsOffsetWorldSpace = parent.CFrame:VectorToObjectSpace(offset),
		MaxDistance = 70,
		LightInfluence = 0,
		Parent = parent,
	}, {
		Create("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.35),
			BackgroundTransparency = 0.1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.4,
			Text = text,
		}, {
			Create("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
			Create("UIStroke", { Color = color, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			Create("UIPadding", { PaddingLeft = UDim.new(0.06, 0), PaddingRight = UDim.new(0.06, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.08, 0) }),
		}),
	})
end

-- Füllt die Sockel im Egg-Store mit den Eiern aus der PetConfig (links → Mitte → rechts nach LayoutOrder).
-- Neue Eier in der PetConfig erscheinen so automatisch im Laden; freie Sockel zeigen "Bald verfügbar".
local function setupEggStore()
	local store = workspace:FindFirstChild("PetEggStore")
	if not store then
		return
	end
	local eggs = {}
	for eggName, egg in PetConfig.Eggs do
		table.insert(eggs, { Name = eggName, Egg = egg })
	end
	table.sort(eggs, function(a, b)
		return a.Egg.LayoutOrder < b.Egg.LayoutOrder
	end)

	-- Richtung zum Eingang: vom Messpunkt in der Mitte zum roten Teppich
	local point, carpet = store:FindFirstChild("EggPoint"), store:FindFirstChild("Carpet", true)
	local front = Vector3.zAxis
	if point and carpet then
		local d = (carpet.Position - point.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude > 0.1 then
			front = d.Unit
		end
	end

	local slot = 1
	while true do
		local pedestal = store:FindFirstChild(`Pedestal{slot}`, true)
		local eggPart = store:FindFirstChild(`Egg{slot}`, true)
		if not pedestal or not eggPart then
			break
		end
		local entry = eggs[slot]
		local oldPrompt = pedestal:FindFirstChild("EggPrompt")
		if oldPrompt then
			oldPrompt:Destroy()
		end
		local oldLight = eggPart:FindFirstChild("EggGlow")
		if oldLight then
			oldLight:Destroy()
		end

		if entry then
			local pets = {}
			for _, chance in entry.Egg.Chances do
				local pet = PetConfig.Pets[chance.Pet]
				table.insert(pets, if pet then pet.DisplayName else chance.Pet)
			end
			eggPart.Color = entry.Egg.Color
			eggPart.Material = Enum.Material.SmoothPlastic
			eggPart.Transparency = 0
			Create("PointLight", { Name = "EggGlow", Color = entry.Egg.Color, Range = 10, Brightness = 2, Parent = eggPart })
			eggSign(eggPart, Vector3.new(0, 4.2, 0), Vector2.new(7, 2.6), pedestal.Color, `{entry.Name}\n({table.concat(pets, ", ")})`)
			eggSign(pedestal, front * 3.4 + Vector3.new(0, 0.6, 0), Vector2.new(4.4, 1.6), pedestal.Color, Config.FormatCash(entry.Egg.Price))
			-- Jedes Ei einzeln kaufbar: Prompt "Kaufe Ei!" (Taste E / Antippen) und Klick aufs Ei
			-- öffnen beim Client den Kauf-Dialog (EggBuyController) für genau dieses Ei.
			Create("ProximityPrompt", {
				Name = "EggPrompt",
				ActionText = "Kaufe Ei!",
				ObjectText = `{entry.Name} · {Config.FormatCash(entry.Egg.Price)}`,
				HoldDuration = 0,
				MaxActivationDistance = 9,
				RequiresLineOfSight = false,
				Attributes = { BuyEgg = entry.Name },
				Parent = pedestal,
			})
			local oldClick = eggPart:FindFirstChild("EggClick")
			if oldClick then
				oldClick:Destroy()
			end
			Create("ClickDetector", {
				Name = "EggClick",
				MaxActivationDistance = 14,
				Attributes = { BuyEgg = entry.Name },
				Tags = { "EggClick" },
				Parent = eggPart,
			})
		else
			eggPart.Color = Color3.fromRGB(200, 200, 210)
			eggPart.Material = Enum.Material.Glass
			eggPart.Transparency = 0.5
			eggSign(eggPart, Vector3.new(0, 4.2, 0), Vector2.new(6, 2), pedestal.Color, "??? \nBald verfügbar")
			local priceSign = pedestal:FindFirstChild("EggSign")
			if priceSign then
				priceSign:Destroy()
			end
		end
		slot += 1
	end

	-- Auch an der Theke kann man den Shop öffnen
	local counter = store:FindFirstChild("Counter", true)
	if counter and not counter:FindFirstChild("EggPrompt") then
		Create("ProximityPrompt", {
			Name = "EggPrompt",
			ActionText = "Egg-Shop öffnen",
			ObjectText = "Eier kaufen",
			HoldDuration = 0,
			MaxActivationDistance = 10,
			RequiresLineOfSight = false,
			Attributes = { OpensEggShop = true },
			Parent = counter,
		})
	end
end

function PetService.Init()
	setupEggStore()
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
