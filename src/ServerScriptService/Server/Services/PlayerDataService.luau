-- PlayerDataService (ModuleScript) · ServerScriptService/Server/Services
-- Lädt & speichert Spielerdaten (DataStore), erstellt die leaderstats und schickt dem Client jede Änderung.
-- Andere Services ändern Daten NUR über die Funktionen hier → leaderstats & UI bleiben automatisch synchron.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))

local PlayerDataService = {}

type Profile = {
	Data: any,
	CanSave: boolean, -- false, wenn das Laden fehlschlug (dann nie speichern → kein Überschreiben)
	Leaderstats: { Cash: IntValue, Ores: IntValue, Pickaxe: StringValue },
}

local profiles: { [Player]: Profile } = {}
local loadedCallbacks = {}
local store = nil -- DataStore oder nil (z. B. unveröffentlichter Place)

-- ── Hilfsfunktionen ─────────────────────────────────────────────

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function getDefaultData()
	local starter = Config.Pickaxes[1].Id
	return {
		Cash = 0,
		Pickaxe = starter, -- aktuell ausgerüstete Spitzhacke
		OwnedPickaxes = { [starter] = true },
		Upgrades = { Speed = 0, MiningSpeed = 0, Strength = 0, Backpack = 0 },
		Ores = {}, -- getragene Erze: { [OreId] = Anzahl }
		Stats = { TotalMined = 0, TotalEarned = 0 },
		Pets = {}, -- { [PetId] = { Name, Equipped, Obtained } } (siehe PetService)
		Boosts = {}, -- { [BoostId] = Ablaufzeit (os.time) } (siehe MarketService)
		GamePasses = {}, -- { [PassKey] = true } (siehe RobuxShopService, wird beim Betreten geprüft)
		Receipts = {}, -- zuletzt vergebene Robux-Käufe (PurchaseIds), damit nichts doppelt vergeben wird
		FreePetClaimed = false,
		UnlockedZones = {}, -- { ["2"] = true, ... } mit Geld freigekaufte Zonen (siehe ZoneService)
	}
end

-- Ergänzt fehlende Felder (neue Features → alte Spielstände bleiben kompatibel)
local function reconcile(data, template)
	for key, value in template do
		if data[key] == nil then
			data[key] = deepCopy(value)
		elseif type(value) == "table" and type(data[key]) == "table" then
			reconcile(data[key], value)
		end
	end
end

local function countOres(data): number
	local total = 0
	for _, amount in data.Ores do
		total += amount
	end
	return total
end

local function getKey(player: Player): string
	return "Player_" .. player.UserId
end

-- ── Laden & Speichern ───────────────────────────────────────────

local function loadData(player: Player)
	if not store then
		return getDefaultData(), false
	end
	-- In Studio nur 1 Versuch (sonst wartest du bei deaktiviertem API-Zugriff unnötig lange)
	local attempts = if RunService:IsStudio() then 1 else 3
	for attempt = 1, attempts do
		local ok, result = pcall(function()
			return store:GetAsync(getKey(player))
		end)
		if ok then
			local data = if type(result) == "table" then result else getDefaultData()
			reconcile(data, getDefaultData())
			return data, true
		end
		warn(`[PlayerData] Laden fehlgeschlagen ({attempt}/{attempts}) für {player.Name}: {result}`)
		if attempt < attempts then
			task.wait(attempt * 2)
		end
	end
	return getDefaultData(), false
end

local function saveData(player: Player)
	local profile = profiles[player]
	if not profile or not profile.CanSave or not store then
		return
	end
	local ok, err = pcall(function()
		store:UpdateAsync(getKey(player), function()
			return profile.Data
		end)
	end)
	if not ok then
		warn(`[PlayerData] Speichern fehlgeschlagen für {player.Name}: {err}`)
	end
end

-- ── Sync (leaderstats + Client) ─────────────────────────────────

local function buildSnapshot(data)
	local snapshot = deepCopy(data)
	snapshot.Derived = Config.GetDerivedStats(data.Pickaxe, data.Upgrades, data.Boosts, data.GamePasses)
	snapshot.Receipts = nil -- braucht der Client nicht
	snapshot.OreCount = countOres(data)
	-- Restzeit der Boosts in Sekunden (der Client zählt selbst herunter; vermeidet Uhr-Unterschiede)
	snapshot.BoostsLeft = {}
	local now = os.time()
	for boostId, expiresAt in data.Boosts or {} do
		if type(expiresAt) == "number" and expiresAt > now then
			snapshot.BoostsLeft[boostId] = expiresAt - now
		end
	end
	return snapshot
end

local function createLeaderstats(player: Player)
	local folder = Create("Folder", { Name = "leaderstats" })
	local stats = {
		Cash = Create("IntValue", { Name = "Geld", Parent = folder }),
		Ores = Create("IntValue", { Name = "Erze", Parent = folder }),
		Pickaxe = Create("StringValue", { Name = "Spitzhacke", Parent = folder }),
	}
	folder.Parent = player
	return stats
end

-- Nach JEDER Datenänderung aufrufen: aktualisiert leaderstats und schickt den Stand an den Client
function PlayerDataService.Sync(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = profile.Data
	local pickaxe = Config.GetPickaxe(data.Pickaxe)
	profile.Leaderstats.Cash.Value = data.Cash
	profile.Leaderstats.Ores.Value = countOres(data)
	profile.Leaderstats.Pickaxe.Value = if pickaxe then pickaxe.DisplayName else data.Pickaxe
	Remotes.DataUpdated:FireClient(player, buildSnapshot(data))
end

-- ── Öffentliche API ─────────────────────────────────────────────

function PlayerDataService.GetData(player: Player)
	local profile = profiles[player]
	return profile and profile.Data
end

function PlayerDataService.GetDerivedStats(player: Player)
	local data = PlayerDataService.GetData(player)
	return data and Config.GetDerivedStats(data.Pickaxe, data.Upgrades, data.Boosts, data.GamePasses)
end

function PlayerDataService.GetOreCount(player: Player): number
	local data = PlayerDataService.GetData(player)
	return if data then countOres(data) else 0
end

function PlayerDataService.AddCash(player: Player, amount: number)
	local data = PlayerDataService.GetData(player)
	if not data then
		return
	end
	data.Cash += amount
	if amount > 0 then
		data.Stats.TotalEarned += amount
	end
	PlayerDataService.Sync(player)
end

-- Zieht Geld ab, wenn genug da ist. Gibt true/false zurück.
function PlayerDataService.SpendCash(player: Player, amount: number): boolean
	local data = PlayerDataService.GetData(player)
	if not data or amount < 0 or data.Cash < amount then
		return false
	end
	data.Cash -= amount
	PlayerDataService.Sync(player)
	return true
end

-- Legt Erze in den Rucksack. false, wenn kein Platz mehr ist.
function PlayerDataService.AddOre(player: Player, oreId: string, amount: number?): boolean
	local data = PlayerDataService.GetData(player)
	local count = amount or 1
	if not data then
		return false
	end
	local stats = Config.GetDerivedStats(data.Pickaxe, data.Upgrades, data.Boosts, data.GamePasses)
	if countOres(data) + count > stats.Capacity then
		return false
	end
	data.Ores[oreId] = (data.Ores[oreId] or 0) + count
	data.Stats.TotalMined += count
	PlayerDataService.Sync(player)
	return true
end

-- Leert den Rucksack und gibt die Erze zurück: ({ [OreId] = Anzahl }, Gesamtzahl)
function PlayerDataService.TakeAllOres(player: Player)
	local data = PlayerDataService.GetData(player)
	if not data then
		return {}, 0
	end
	local ores, total = data.Ores, countOres(data)
	data.Ores = {}
	PlayerDataService.Sync(player)
	return ores, total
end

-- Speichert sofort (z. B. nach einem Robux-Kauf). true = gespeichert oder Speichern ist hier gar nicht möglich (Studio ohne DataStore).
function PlayerDataService.SaveNow(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if not store or not profile.CanSave then
		return RunService:IsStudio() -- im echten Spiel: lieber später nochmal versuchen
	end
	local ok, err = pcall(function()
		store:UpdateAsync(getKey(player), function()
			return profile.Data
		end)
	end)
	if not ok then
		warn(`[PlayerData] Sofort-Speichern fehlgeschlagen für {player.Name}: {err}`)
	end
	return ok
end

-- callback(player, data) läuft, sobald die Daten eines Spielers geladen sind
function PlayerDataService.OnPlayerLoaded(callback: (Player, any) -> ())
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		task.spawn(callback, player, profile.Data)
	end
end

-- ── Spieler betreten / verlassen ────────────────────────────────

local function onPlayerAdded(player: Player)
	local data, canSave = loadData(player)
	if not player:IsDescendantOf(Players) then
		return -- hat das Spiel während des Ladens verlassen
	end
	profiles[player] = { Data = data, CanSave = canSave, Leaderstats = createLeaderstats(player) }
	PlayerDataService.Sync(player)
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, data)
	end
	if not canSave then
		Remotes.Notify:FireClient(player, "Hinweis: Spielstand wird nicht gespeichert (DataStore nicht verfügbar).", "Error")
	end
end

local function onPlayerRemoving(player: Player)
	saveData(player)
	profiles[player] = nil
end

-- Wird von Main als LETZTES aufgerufen (alle Services haben ihre Callbacks dann registriert)
function PlayerDataService.Start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStore.Name)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStore nicht verfügbar – es wird nicht gespeichert:", result)
	end

	Remotes.GetData.OnServerInvoke = function(player: Player)
		local started = os.clock()
		while not profiles[player] and os.clock() - started < 10 do
			task.wait(0.1)
		end
		local profile = profiles[player]
		return profile and buildSnapshot(profile.Data)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Autosave
	task.spawn(function()
		while true do
			task.wait(Config.DataStore.AutosaveInterval)
			for player in profiles do
				task.spawn(saveData, player)
			end
		end
	end)

	-- Beim Herunterfahren alle speichern (max. ~25 s)
	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				saveData(player)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.1)
		end
	end)
end

return PlayerDataService
