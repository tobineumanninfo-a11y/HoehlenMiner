-- Config (ModuleScript) · ReplicatedStorage/Shared/Config
-- Alle Spielwerte an einem Ort: Erze, Zonen, Spitzhacken, Upgrades, Verarbeitung.
-- Server UND Client nutzen dieses Modul → Preise/Stats im UI stimmen immer mit der Server-Logik überein.
-- Balancing änderst du nur hier.

local rgb = Color3.fromRGB

local Config = {}

Config.Player = {
	BaseWalkSpeed = 16,
	BaseBackpackCapacity = 20, -- Erze, die man ohne Upgrade tragen kann
	MaxMineDistance = 14, -- max. Abstand (Studs) zwischen Spieler und Erz
	MinMineCooldown = 0.12, -- schnellster möglicher Schlag (Sekunden)
}

Config.Mining = {
	NodeTag = "OreNode", -- Tag aller abbaubaren Vorkommen (setzt der Server)
	SpawnTag = "OreSpawn", -- Tag für Spawnpunkte (Attribut ZoneId = Zone)
	GateTag = "ZoneGate", -- Tag für Zonen-Sperren (Attribut RequiredPower)
	HealthResetTime = 12, -- Sekunden ohne Treffer → angeschlagenes Erz heilt sich wieder
}

-- Seltenheitsstufen (Anzeige über den Erzen)
Config.Rarities = {
	Common = { DisplayName = "Gewöhnlich", Color = rgb(190, 190, 195) },
	Uncommon = { DisplayName = "Ungewöhnlich", Color = rgb(90, 220, 110) },
	Rare = { DisplayName = "Selten", Color = rgb(70, 150, 255) },
	Epic = { DisplayName = "Episch", Color = rgb(190, 90, 255) },
	Legendary = { DisplayName = "Legendär", Color = rgb(255, 170, 30) },
}

-- Hardness  = benötigte Power, um das Erz überhaupt abbauen zu können
-- MaxHealth = Treffer-HP (jeder Schlag macht "Power" Schaden)
-- Value     = Geld pro Erz nach Säure + Raffinerie (wird als Preis über dem Erz angezeigt)
-- Rarity    = Schlüssel aus Config.Rarities
-- Style     = "Rock" (Brocken mit farbigen Adern) oder "Crystal" (leuchtende Kristalle)
Config.Ores = {
	Stein = { DisplayName = "Stein", Rarity = "Common", Hardness = 1, MaxHealth = 3, Value = 2, RespawnTime = 6, Style = "Rock", NoVeins = true, Color = rgb(125, 122, 120) },
	Kupfer = { DisplayName = "Kupfer", Rarity = "Common", Hardness = 1, MaxHealth = 5, Value = 5, RespawnTime = 8, Style = "Rock", Color = rgb(205, 120, 65) },
	Quarz = { DisplayName = "Quarz", Rarity = "Uncommon", Hardness = 2, MaxHealth = 8, Value = 10, RespawnTime = 10, Style = "Crystal", Color = rgb(215, 235, 255) },
	Eisen = { DisplayName = "Eisen", Rarity = "Uncommon", Hardness = 3, MaxHealth = 14, Value = 22, RespawnTime = 12, Style = "Rock", Color = rgb(190, 180, 170) },
	Amethyst = { DisplayName = "Amethyst", Rarity = "Rare", Hardness = 4, MaxHealth = 20, Value = 40, RespawnTime = 14, Style = "Crystal", Color = rgb(165, 90, 255) },
	Gold = { DisplayName = "Gold", Rarity = "Rare", Hardness = 6, MaxHealth = 35, Value = 85, RespawnTime = 16, Style = "Rock", Color = rgb(255, 200, 40) },
	Smaragd = { DisplayName = "Smaragd", Rarity = "Epic", Hardness = 8, MaxHealth = 50, Value = 150, RespawnTime = 18, Style = "Crystal", Color = rgb(40, 225, 120) },
	Rubin = { DisplayName = "Rubin", Rarity = "Epic", Hardness = 11, MaxHealth = 80, Value = 300, RespawnTime = 22, Style = "Crystal", Color = rgb(245, 40, 75) },
	Diamant = { DisplayName = "Diamant", Rarity = "Legendary", Hardness = 14, MaxHealth = 120, Value = 600, RespawnTime = 26, Style = "Crystal", Color = rgb(90, 230, 255) },
}

-- Index = ZoneId. RequiredPower = Power, die man fürs Tor zur Zone braucht. Ores = Spawn-Gewichtung.
-- (Der MapBuilder baut genau 4 Räume – für mehr Zonen dort CHAMBERS erweitern.)
Config.Zones = {
	{ Name = "Einstiegshöhle", RequiredPower = 0, LightColor = rgb(255, 170, 90), Ores = { Stein = 50, Kupfer = 35, Quarz = 15 } },
	{ Name = "Kristallgrotte", RequiredPower = 3, LightColor = rgb(175, 115, 255), Ores = { Kupfer = 15, Eisen = 50, Amethyst = 35 } },
	{ Name = "Goldader-Schlucht", RequiredPower = 6, LightColor = rgb(120, 255, 170), Ores = { Eisen = 20, Gold = 50, Smaragd = 30 } },
	{ Name = "Glutkern", RequiredPower = 11, LightColor = rgb(255, 90, 40), Ores = { Gold = 20, Rubin = 50, Diamant = 30 } },
}

-- Reihenfolge = Kaufreihenfolge (man muss die vorherige besitzen). Cooldown = Sekunden pro Schlag.
Config.Pickaxes = {
	{ Id = "Holzhacke", DisplayName = "Holzspitzhacke", Price = 0, Power = 1, Cooldown = 0.6, Color = rgb(150, 110, 70), Material = Enum.Material.Wood },
	{ Id = "Steinhacke", DisplayName = "Steinspitzhacke", Price = 150, Power = 2, Cooldown = 0.55, Color = rgb(130, 130, 135), Material = Enum.Material.Slate },
	{ Id = "Eisenhacke", DisplayName = "Eisenspitzhacke", Price = 900, Power = 4, Cooldown = 0.5, Color = rgb(200, 200, 210), Material = Enum.Material.Metal },
	{ Id = "Goldhacke", DisplayName = "Goldspitzhacke", Price = 4000, Power = 7, Cooldown = 0.45, Color = rgb(255, 200, 40), Material = Enum.Material.Metal },
	{ Id = "Kristallhacke", DisplayName = "Kristallspitzhacke", Price = 15000, Power = 11, Cooldown = 0.4, Color = rgb(175, 110, 255), Material = Enum.Material.Neon },
	{ Id = "Diamanthacke", DisplayName = "Diamantspitzhacke", Price = 60000, Power = 16, Cooldown = 0.35, Color = rgb(90, 230, 255), Material = Enum.Material.Neon },
}

-- Preis für das nächste Level = BaseCost * CostGrowth ^ aktuellesLevel
Config.Upgrades = {
	Speed = { DisplayName = "Schnelligkeit", Description = "+1,5 Laufgeschwindigkeit", MaxLevel = 10, BaseCost = 50, CostGrowth = 1.6, PerLevel = 1.5 },
	MiningSpeed = { DisplayName = "Abbauspeed", Description = "-7 % Zeit pro Schlag", MaxLevel = 10, BaseCost = 75, CostGrowth = 1.65, PerLevel = 0.07 },
	Strength = { DisplayName = "Stärke", Description = "+1 Power (Schaden & Härte)", MaxLevel = 15, BaseCost = 100, CostGrowth = 1.55, PerLevel = 1 },
	Backpack = { DisplayName = "Rucksack", Description = "+10 Erz-Kapazität", MaxLevel = 10, BaseCost = 60, CostGrowth = 1.7, PerLevel = 10 },
}
Config.UpgradeOrder = { "Speed", "MiningSpeed", "Strength", "Backpack" }

Config.Processing = {
	AcidBaseTime = 3, -- Sekunden pro Ladung im Säurekanister …
	AcidTimePerOre = 0.15, -- … plus Zeit pro Erz
	AcidMaxTime = 12,
	TransferTime = 1.5, -- Flug der Erzlösung durchs Rohr
	RefineTime = 4, -- Raffinerie-Dauer pro Ladung
	PayoutMultiplier = 1, -- z. B. 1.5 für ein späteres "Raffinerie-Upgrade"
	MaxBatchesPerPlayer = 5, -- max. Ladungen pro Spieler gleichzeitig in der Kette
	PromptDistance = 10,
}

Config.Server = {
	MaxPlayers = 8, -- Info: die echte Servergröße stellst du in den Game Settings ein (Places → Max Players)
}

-- Verkaufspreis eines Erzes (inkl. Raffinerie-Multiplikator)
function Config.GetOrePrice(oreId: string): number
	local ore = Config.Ores[oreId]
	return if ore then math.floor(ore.Value * Config.Processing.PayoutMultiplier) else 0
end

Config.Shop = { Range = 18 } -- so nah muss man am Shop stehen (Server-Check)

Config.DataStore = { Name = "HoehlenMiner_PlayerData_v1", AutosaveInterval = 120 }

-- ── Hilfsfunktionen ─────────────────────────────────────────────

local pickaxesById = {}
for index, pickaxe in Config.Pickaxes do
	pickaxe.Index = index
	pickaxesById[pickaxe.Id] = pickaxe
end

function Config.GetPickaxe(pickaxeId: string)
	return pickaxesById[pickaxeId]
end

-- Preis des nächsten Levels oder nil, wenn das Maximum erreicht ist
function Config.GetUpgradeCost(upgradeId: string, currentLevel: number): number?
	local upgrade = Config.Upgrades[upgradeId]
	if not upgrade or currentLevel >= upgrade.MaxLevel then
		return nil
	end
	return math.floor(upgrade.BaseCost * upgrade.CostGrowth ^ currentLevel)
end

-- Berechnet die echten Spielwerte aus Spitzhacke + Upgrade-Levels
function Config.GetDerivedStats(pickaxeId: string, upgrades: { [string]: number })
	local pickaxe = pickaxesById[pickaxeId] or Config.Pickaxes[1]
	local u = Config.Upgrades
	return {
		Power = pickaxe.Power + (upgrades.Strength or 0) * u.Strength.PerLevel,
		Cooldown = math.max(Config.Player.MinMineCooldown, pickaxe.Cooldown * (1 - u.MiningSpeed.PerLevel) ^ (upgrades.MiningSpeed or 0)),
		WalkSpeed = Config.Player.BaseWalkSpeed + (upgrades.Speed or 0) * u.Speed.PerLevel,
		Capacity = Config.Player.BaseBackpackCapacity + (upgrades.Backpack or 0) * u.Backpack.PerLevel,
	}
end

function Config.FormatNumber(value: number): string
	local n = math.floor(value)
	local abs = math.abs(n)
	if abs >= 1e9 then
		return string.format("%.2fB", n / 1e9)
	elseif abs >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif abs >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

function Config.FormatCash(value: number): string
	return "$" .. Config.FormatNumber(value)
end

return Config
