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
	GateTag = "ZoneGate", -- Tag für Zonen-Tore (Attribut ZoneId; Zonen werden mit Geld freigekauft)
	HealthResetTime = 12, -- Sekunden ohne Treffer → angeschlagenes Erz heilt sich wieder
}

-- Seltenheitsstufen (Anzeige über den Erzen)
Config.Rarities = {
	Common = { DisplayName = "Gewöhnlich", Color = rgb(190, 190, 195) },
	Uncommon = { DisplayName = "Ungewöhnlich", Color = rgb(90, 220, 110) },
	Rare = { DisplayName = "Selten", Color = rgb(70, 150, 255) },
	Epic = { DisplayName = "Episch", Color = rgb(190, 90, 255) },
	Legendary = { DisplayName = "Legendär", Color = rgb(255, 170, 30) },
	Mythic = { DisplayName = "Mythisch", Color = rgb(255, 60, 140) },
	Divine = { DisplayName = "Göttlich", Color = rgb(255, 245, 140) },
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
	-- Tiefe Zonen (5–10): eigene Erze
	Obsidian = { DisplayName = "Obsidian", Rarity = "Epic", Hardness = 16, MaxHealth = 170, Value = 1000, RespawnTime = 26, Style = "Crystal", Color = rgb(85, 45, 125) },
	Frostkristall = { DisplayName = "Frostkristall", Rarity = "Legendary", Hardness = 18, MaxHealth = 220, Value = 1500, RespawnTime = 28, Style = "Crystal", Color = rgb(130, 225, 255) },
	Mondstein = { DisplayName = "Mondstein", Rarity = "Legendary", Hardness = 19, MaxHealth = 260, Value = 2200, RespawnTime = 28, Style = "Rock", Color = rgb(215, 225, 255) },
	Giftjade = { DisplayName = "Giftjade", Rarity = "Legendary", Hardness = 21, MaxHealth = 330, Value = 3300, RespawnTime = 30, Style = "Crystal", Color = rgb(140, 255, 60) },
	Sonnenstein = { DisplayName = "Sonnenstein", Rarity = "Mythic", Hardness = 22, MaxHealth = 420, Value = 5000, RespawnTime = 32, Style = "Crystal", Color = rgb(255, 150, 30) },
	Meteorit = { DisplayName = "Meteorit", Rarity = "Mythic", Hardness = 24, MaxHealth = 540, Value = 7500, RespawnTime = 34, Style = "Rock", Color = rgb(255, 95, 45) },
	Sternenquarz = { DisplayName = "Sternenquarz", Rarity = "Mythic", Hardness = 25, MaxHealth = 680, Value = 11000, RespawnTime = 36, Style = "Crystal", Color = rgb(110, 130, 255) },
	Leerenkristall = { DisplayName = "Leerenkristall", Rarity = "Mythic", Hardness = 27, MaxHealth = 880, Value = 17000, RespawnTime = 38, Style = "Crystal", Color = rgb(150, 50, 230) },
	Plasmait = { DisplayName = "Plasmait", Rarity = "Divine", Hardness = 28, MaxHealth = 1100, Value = 25000, RespawnTime = 40, Style = "Crystal", Color = rgb(255, 80, 220) },
	Drachenglas = { DisplayName = "Drachenglas", Rarity = "Divine", Hardness = 29, MaxHealth = 1400, Value = 37000, RespawnTime = 42, Style = "Crystal", Color = rgb(255, 50, 40) },
	Urprisma = { DisplayName = "Urprisma", Rarity = "Divine", Hardness = 30, MaxHealth = 1800, Value = 55000, RespawnTime = 45, Style = "Crystal", Color = rgb(255, 255, 255) },
}

-- Index = ZoneId. Price = Geld, um die Zone am Tor freizukaufen (der Reihe nach: erst die vorherige Zone).
-- LegacyPower = alte Power-Grenze: wer die schon erreicht hat, behält die Zone (alte Spielstände).
-- Ores = Spawn-Gewichtung. (Jede Zone braucht einen Raum in MapBuilder.CHAMBERS.)
Config.Zones = {
	{ Name = "Einstiegshöhle", Price = 0, LightColor = rgb(255, 170, 90), Ores = { Stein = 50, Kupfer = 35, Quarz = 15 } },
	{ Name = "Kristallgrotte", Price = 750, LegacyPower = 3, LightColor = rgb(175, 115, 255), Ores = { Kupfer = 15, Eisen = 50, Amethyst = 35 } },
	{ Name = "Goldader-Schlucht", Price = 4000, LegacyPower = 6, LightColor = rgb(120, 255, 170), Ores = { Eisen = 20, Gold = 50, Smaragd = 30 } },
	{ Name = "Glutkern", Price = 15000, LegacyPower = 11, LightColor = rgb(255, 90, 40), Ores = { Gold = 20, Rubin = 50, Diamant = 30 } },
	{ Name = "Obsidianhöhle", Price = 60000, LightColor = rgb(255, 70, 170), Ores = { Rubin = 15, Diamant = 30, Obsidian = 55 } },
	{ Name = "Frostkluft", Price = 200000, LightColor = rgb(120, 220, 255), Ores = { Obsidian = 20, Frostkristall = 50, Mondstein = 30 } },
	{ Name = "Giftgrotte", Price = 600000, LightColor = rgb(150, 255, 60), Ores = { Mondstein = 20, Giftjade = 50, Sonnenstein = 30 } },
	{ Name = "Sternenkammer", Price = 1800000, LightColor = rgb(110, 130, 255), Ores = { Sonnenstein = 20, Meteorit = 50, Sternenquarz = 30 } },
	{ Name = "Leerenschlund", Price = 5000000, LightColor = rgb(190, 60, 255), Ores = { Sternenquarz = 20, Leerenkristall = 50, Plasmait = 30 } },
	{ Name = "Drachenherz", Price = 15000000, LightColor = rgb(255, 60, 30), Ores = { Plasmait = 20, Drachenglas = 50, Urprisma = 30 } },
}

-- unlockedZones = data.UnlockedZones ({ ["2"] = true, ... }); Zonen ohne Preis sind immer frei
function Config.IsZoneUnlocked(unlockedZones: any, zoneId: number): boolean
	local zone = Config.Zones[zoneId]
	if not zone then
		return false
	end
	return zone.Price <= 0 or (type(unlockedZones) == "table" and unlockedZones[tostring(zoneId)] == true)
end

-- Reihenfolge = Kaufreihenfolge (man muss die vorherige besitzen). Cooldown = Sekunden pro Schlag.
Config.Pickaxes = {
	{ Id = "Holzhacke", DisplayName = "Holzspitzhacke", Price = 0, Power = 1, Cooldown = 0.6, Color = rgb(150, 110, 70), Material = Enum.Material.Wood },
	{ Id = "Steinhacke", DisplayName = "Steinspitzhacke", Price = 150, Power = 2, Cooldown = 0.55, Color = rgb(130, 130, 135), Material = Enum.Material.Slate },
	{ Id = "Eisenhacke", DisplayName = "Eisenspitzhacke", Price = 900, Power = 4, Cooldown = 0.5, Color = rgb(200, 200, 210), Material = Enum.Material.Metal },
	{ Id = "Goldhacke", DisplayName = "Goldspitzhacke", Price = 4000, Power = 7, Cooldown = 0.45, Color = rgb(255, 200, 40), Material = Enum.Material.Metal },
	-- Ids bleiben wegen gespeicherter Spielstände; Aussehen kommt aus ServerStorage.PickaxeModels/<Id>
	{ Id = "Kristallhacke", DisplayName = "Amethystspitzhacke", Price = 15000, Power = 11, Cooldown = 0.4, Color = rgb(175, 105, 255), Material = Enum.Material.Glass },
	{ Id = "Diamanthacke", DisplayName = "Smaragdspitzhacke", Price = 60000, Power = 16, Cooldown = 0.35, Color = rgb(40, 205, 110), Material = Enum.Material.Glass },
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

-- Marktstände auf dem Marktplatz: zeitlich begrenzte Boosts (nochmal kaufen verlängert die Zeit).
-- Amount: Speed = +Laufgeschwindigkeit, Mining = Anteil weniger Zeit pro Schlag, Cash = Geld-Faktor der Raffinerie
Config.Boosts = {
	Speed = { DisplayName = "Energie-Apfel", Icon = "🍎", Description = "+8 Laufgeschwindigkeit", Price = 150, Duration = 300, Amount = 8 },
	Mining = { DisplayName = "Kraft-Kaffee", Icon = "☕", Description = "30 % schneller abbauen", Price = 250, Duration = 300, Amount = 0.3 },
	Cash = { DisplayName = "Glücks-Klee", Icon = "🍀", Description = "2× Geld aus der Raffinerie", Price = 400, Duration = 300, Amount = 2 },
}
Config.BoostOrder = { "Speed", "Mining", "Cash" }
Config.Market = {
	MaxBoostTime = 1800, -- höchstens so viele Sekunden Boost "auf Vorrat"
	SellRate = 0.7, -- Kristall-Markt: Erze sofort verkaufen für 70 % des Raffinerie-Werts (ohne Pet-Bonus)
	PromptDistance = 9,
}

-- boosts = data.Boosts ({ [BoostId] = Ablaufzeit als os.time() }); nur der Server rechnet damit
function Config.IsBoostActive(boosts: any, boostId: string, now: number?): boolean
	return type(boosts) == "table" and type(boosts[boostId]) == "number" and boosts[boostId] > (now or os.time())
end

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

-- Berechnet die echten Spielwerte aus Spitzhacke + Upgrade-Levels (+ aktive Boosts vom Markt und Spielpässe, falls übergeben)
function Config.GetDerivedStats(pickaxeId: string, upgrades: { [string]: number }, boosts: any?, gamePasses: any?)
	local pickaxe = pickaxesById[pickaxeId] or Config.Pickaxes[1]
	local u = Config.Upgrades
	local cooldown = pickaxe.Cooldown * (1 - u.MiningSpeed.PerLevel) ^ (upgrades.MiningSpeed or 0)
	local walkSpeed = Config.Player.BaseWalkSpeed + (upgrades.Speed or 0) * u.Speed.PerLevel
	if boosts then
		if Config.IsBoostActive(boosts, "Mining") then
			cooldown *= 1 - Config.Boosts.Mining.Amount
		end
		if Config.IsBoostActive(boosts, "Speed") then
			walkSpeed += Config.Boosts.Speed.Amount
		end
	end
	if type(gamePasses) == "table" and gamePasses.FastMining then
		cooldown *= 0.5 -- Spielpass "x2 Abbauspeed" (RobuxShop)
	end
	return {
		Power = pickaxe.Power + (upgrades.Strength or 0) * u.Strength.PerLevel,
		Cooldown = math.max(Config.Player.MinMineCooldown, cooldown),
		WalkSpeed = walkSpeed,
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
