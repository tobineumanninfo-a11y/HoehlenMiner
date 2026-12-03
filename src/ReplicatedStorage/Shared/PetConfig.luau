-- PetConfig (ModuleScript) · ReplicatedStorage/Shared/PetConfig
-- Eier, Pets, Wahrscheinlichkeiten und Multiplikatoren (Server & Client).
-- Gewürfelt wird NUR auf dem Server (PetService); der Client nutzt die Werte nur zur Anzeige.

local PetConfig = {}

PetConfig.MaxEquipped = 3 -- max. gleichzeitig ausgerüstete Pets
PetConfig.MaxInventory = 100 -- max. Pets im Inventar
PetConfig.ActionCooldown = 0.25 -- Sekunden zwischen Pet-Aktionen (Spam-Schutz)

PetConfig.RarityColors = {
	Common = Color3.fromRGB(190, 190, 190),
	Uncommon = Color3.fromRGB(90, 200, 110),
	Rare = Color3.fromRGB(80, 160, 255),
	Legendary = Color3.fromRGB(255, 190, 40),
}

PetConfig.Pets = {
	Cat = { DisplayName = "Cat", Multiplier = 1.2, Rarity = "Common", Color = Color3.fromRGB(255, 170, 80) },
	Dog = { DisplayName = "Dog", Multiplier = 1.5, Rarity = "Uncommon", Color = Color3.fromRGB(150, 110, 70) },
	Frog = { DisplayName = "Frog", Multiplier = 3.0, Rarity = "Legendary", Color = Color3.fromRGB(70, 190, 60) },
	-- Seltenes Ei
	Bunny = { DisplayName = "Bunny", Multiplier = 2.0, Rarity = "Uncommon", Color = Color3.fromRGB(240, 235, 230) },
	Cow = { DisplayName = "Cow", Multiplier = 3.5, Rarity = "Rare", Color = Color3.fromRGB(250, 250, 250) },
	Ostrich = { DisplayName = "Ostrich", Multiplier = 6.0, Rarity = "Legendary", Color = Color3.fromRGB(40, 38, 45) },
}

-- Umbenannte/ersetzte Pets: alte gespeicherte Namen werden beim Laden auf den neuen umgestellt
-- (der Drache wurde durch den Frosch ersetzt – wer einen Drachen hatte, bekommt einen Frosch)
PetConfig.Renamed = {
	Dragon = "Frog",
}

-- Preis in Geld (Cash aus dem PlayerDataService)
PetConfig.Eggs = {
	["Starter Egg"] = {
		Price = 100,
		LayoutOrder = 1,
		Color = Color3.fromRGB(240, 230, 200),
		Chances = {
			{ Pet = "Cat", Weight = 70 },
			{ Pet = "Dog", Weight = 25 },
			{ Pet = "Frog", Weight = 5 },
		},
	},
	["Rare Egg"] = {
		Price = 500,
		LayoutOrder = 2,
		Color = Color3.fromRGB(120, 170, 255),
		Chances = {
			{ Pet = "Bunny", Weight = 70 },
			{ Pet = "Cow", Weight = 25 },
			{ Pet = "Ostrich", Weight = 5 },
		},
	},
}

function PetConfig.GetTotalWeight(eggName: string): number
	local egg = PetConfig.Eggs[eggName]
	if not egg then
		return 0
	end
	local total = 0
	for _, entry in egg.Chances do
		total += entry.Weight
	end
	return total
end

-- Wahrscheinlichkeit in Prozent (nur Anzeige)
function PetConfig.GetChancePercent(eggName: string, petName: string): number
	local egg = PetConfig.Eggs[eggName]
	local total = PetConfig.GetTotalWeight(eggName)
	if not egg or total <= 0 then
		return 0
	end
	for _, entry in egg.Chances do
		if entry.Pet == petName then
			return entry.Weight / total * 100
		end
	end
	return 0
end

-- pets = { [PetId] = { Name, Equipped } } → (Anzahl gesamt, Anzahl ausgerüstet)
function PetConfig.CountPets(pets): (number, number)
	local total, equipped = 0, 0
	if type(pets) ~= "table" then
		return 0, 0
	end
	for _, pet in pets do
		if type(pet) == "table" and PetConfig.Pets[pet.Name] then
			total += 1
			if pet.Equipped then
				equipped += 1
			end
		end
	end
	return total, equipped
end

-- Additiver Bonus: 1 + Summe(Multiplikator - 1) aller ausgerüsteten Pets
function PetConfig.GetMultiplier(pets): number
	local multiplier = 1
	if type(pets) ~= "table" then
		return multiplier
	end
	for _, pet in pets do
		local definition = type(pet) == "table" and pet.Equipped and PetConfig.Pets[pet.Name]
		if definition then
			multiplier += definition.Multiplier - 1
		end
	end
	return math.floor(multiplier * 100 + 0.5) / 100
end

return PetConfig
