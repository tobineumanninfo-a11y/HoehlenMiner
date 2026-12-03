-- ZoneService (ModuleScript) · ServerScriptService/Server/Services
-- Zonen werden mit Geld freigekauft (nicht mit Level/Power): Prompt "Zone kaufen" am Tor (Attribut BuyZone)
-- → der Client (ZoneGateController) ruft Remotes.BuyZone auf, geprüft und abgebucht wird nur hier.
-- Gekauft wird der Reihe nach (erst die vorherige Zone). Gespeichert in data.UnlockedZones = { ["2"] = true, ... }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local ZoneService = {}

local lastAction: { [Player]: number } = {}

function ZoneService.IsUnlocked(player: Player, zoneId: number): boolean
	local data = PlayerDataService.GetData(player)
	return data ~= nil and Config.IsZoneUnlocked(data.UnlockedZones, zoneId)
end

-- Gibt success, message zurück
function ZoneService.BuyZone(player: Player, zoneId: number): (boolean, string)
	local data = PlayerDataService.GetData(player)
	local zone = Config.Zones[zoneId]
	if not data or not zone then
		return false, "Unbekannte Zone."
	end
	if Config.IsZoneUnlocked(data.UnlockedZones, zoneId) then
		return false, `Zone {zoneId} gehört dir schon.`
	end
	if zoneId > 1 and not Config.IsZoneUnlocked(data.UnlockedZones, zoneId - 1) then
		return false, `🔒 Kauf zuerst Zone {zoneId - 1}: {Config.Zones[zoneId - 1].Name}.`
	end
	if not PlayerDataService.SpendCash(player, zone.Price) then
		return false, `Nicht genug Geld – {zone.Name} kostet {Config.FormatCash(zone.Price)}.`
	end
	data.UnlockedZones[tostring(zoneId)] = true
	PlayerDataService.Sync(player)
	return true, `🔓 Zone {zoneId}: {zone.Name} freigeschaltet!`
end

function ZoneService.Init()
	Remotes.BuyZone.OnServerInvoke = function(player: Player, zoneId: any)
		if type(zoneId) ~= "number" or zoneId ~= math.floor(zoneId) then
			return false, "Unbekannte Zone."
		end
		local now = os.clock()
		if now - (lastAction[player] or 0) < 0.5 then
			return false, "Nicht so schnell!"
		end
		lastAction[player] = now
		return ZoneService.BuyZone(player, zoneId)
	end

	-- Alte Spielstände: Wer die frühere Power-Grenze einer Zone schon erreicht hat, behält sie.
	-- Passiert genau einmal pro Spielstand (ZonesMigrated), sonst bekämen neue Spieler Zonen später gratis.
	PlayerDataService.OnPlayerLoaded(function(player, data)
		if type(data.UnlockedZones) ~= "table" then
			data.UnlockedZones = {}
		end
		if data.ZonesMigrated then
			return
		end
		data.ZonesMigrated = true
		local stats = Config.GetDerivedStats(data.Pickaxe, data.Upgrades)
		for zoneId, zone in Config.Zones do
			if zone.LegacyPower and stats.Power >= zone.LegacyPower then
				data.UnlockedZones[tostring(zoneId)] = true
			end
		end
		PlayerDataService.Sync(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
	end)
end

return ZoneService
