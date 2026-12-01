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
require(Services:WaitForChild("ProcessingService")).Init()

-- Zuletzt: Spielerdaten laden (alle Services haben ihre Callbacks dann registriert)
PlayerDataService.Start()

print("[HöhlenMiner] Server gestartet")
