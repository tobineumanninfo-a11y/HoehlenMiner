-- Main (Script) · ServerScriptService/Server
-- Einstiegspunkt des Servers: Remotes anlegen → Map bauen (falls nötig) → Services starten.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes")) -- legt alle RemoteEvents/-Functions an

local Server = script.Parent
local Services = Server:WaitForChild("Services")

require(Server:WaitForChild("MapBuilder")).BuildIfMissing()

local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
require(Services:WaitForChild("ShopService")).Init()
require(Services:WaitForChild("MiningService")).Init()
require(Services:WaitForChild("ZoneService")).Init() -- Zonen mit Geld freikaufen (Tore in der Höhle)
require(Services:WaitForChild("PlotService")).Init() -- vor ProcessingService: die Maschinen stehen auf den Grundstücken
require(Services:WaitForChild("ProcessingService")).Init()
require(Services:WaitForChild("PetService")).Init()
require(Services:WaitForChild("TeleportService")).Init()
require(Services:WaitForChild("MarketService")).Init() -- Marktstände (Boosts & Erze verkaufen)
require(Services:WaitForChild("RobuxShopService")).Init() -- "Geschäft": Robux-Käufe, Spielpässe, Gratis-Pet

-- Nur zum Testen in Roblox Studio: Startgeld, damit man Eier & Shop sofort ausprobieren kann.
-- Im echten Spiel (nicht Studio) passiert hier nichts. Auf 0 setzen zum Abschalten.
local STUDIO_TEST_CASH = 1000000
if game:GetService("RunService"):IsStudio() and STUDIO_TEST_CASH > 0 then
	PlayerDataService.OnPlayerLoaded(function(player, data)
		data.Cash += STUDIO_TEST_CASH
		PlayerDataService.Sync(player)
		print(`[Studio-Test] {player.Name} bekommt {STUDIO_TEST_CASH} Test-Geld`)
	end)
end

-- Zuletzt: Spielerdaten laden (alle Services haben ihre Callbacks dann registriert)
PlayerDataService.Start()

print("[HöhlenMiner] Server gestartet")
