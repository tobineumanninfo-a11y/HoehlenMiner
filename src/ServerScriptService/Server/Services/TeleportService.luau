-- TeleportService (ModuleScript) · ServerScriptService/Server/Services
-- Teleport-Menü: bringt Spieler zu den Shops, zum eigenen Grundstück und in freigeschaltete Zonen.
-- Der Server prüft, ob die Zone gekauft ist, damit niemand gesperrte Zonen-Tore überspringt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local MapBuilder = require(script.Parent.Parent:WaitForChild("MapBuilder"))

local TeleportService = {}

local COOLDOWN = 2 -- Sekunden zwischen zwei Teleports
local lastTeleport: { [Player]: number } = {}

-- Ziel vor einem Punkt, mit Blick auf ein anderes Ziel
local function standAt(position: Vector3, lookAt: Vector3): CFrame
	local flatLook = Vector3.new(lookAt.X, position.Y, lookAt.Z)
	if (flatLook - position).Magnitude < 0.1 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, flatLook)
end

-- Gibt das Ziel (CFrame) oder nil + Grund zurück
local function getTarget(player: Player, targetId: string): (CFrame?, string?)
	if targetId == "PickaxeShop" then
		local shop = workspace:FindFirstChild("PickaxeShop")
		local point = shop and shop:FindFirstChild("ShopPoint")
		if not point then
			return nil, "Den Spitzhacken-Shop gibt es nicht."
		end
		return standAt(point.Position + Vector3.new(0, 1, 5), point.Position), nil
	elseif targetId == "EggStore" then
		local store = workspace:FindFirstChild("PetEggStore")
		local point = store and store:FindFirstChild("EggPoint")
		local carpet = store and store:FindFirstChild("Carpet", true)
		if not point or not carpet then
			return nil, "Den Pet-Egg-Store gibt es nicht."
		end
		return standAt(Vector3.new(carpet.Position.X, point.Position.Y + 1, carpet.Position.Z), point.Position), nil
	elseif targetId == "Plot" then
		local plot = PlotService.GetPlot(player)
		local spawn = plot and plot:FindFirstChild("PlotSpawn", true)
		if not spawn then
			return nil, "Du hast gerade kein Grundstück."
		end
		return spawn.CFrame + Vector3.new(0, 3, 0), nil
	end

	local zoneId = tonumber(string.match(targetId, "^Zone(%d+)$"))
	local zone = zoneId and Config.Zones[zoneId]
	if not zone then
		return nil, "Unbekanntes Ziel."
	end
	local data = PlayerDataService.GetData(player)
	if not data or not Config.IsZoneUnlocked(data.UnlockedZones, zoneId) then
		return nil, `🔒 {zone.Name} ist gesperrt – kauf sie am Tor für {Config.FormatCash(zone.Price)}.`
	end
	local spawn = MapBuilder.GetZoneSpawn(zoneId)
	if not spawn then
		return nil, "Diese Zone gibt es nicht."
	end
	return spawn, nil
end

local function teleport(player: Player, targetId: any)
	if type(targetId) ~= "string" or #targetId > 20 then
		return false, "Unbekanntes Ziel."
	end
	local now = os.clock()
	if now - (lastTeleport[player] or 0) < COOLDOWN then
		return false, "Kurz warten …"
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return false, "Du kannst gerade nicht teleportieren."
	end
	local target, reason = getTarget(player, targetId)
	if not target then
		return false, reason
	end
	lastTeleport[player] = now
	if humanoid.Sit then
		humanoid.Sit = false
	end
	character:PivotTo(target)
	return true, "🌀 Teleportiert!"
end

function TeleportService.Init()
	Remotes.Teleport.OnServerInvoke = teleport
	Players.PlayerRemoving:Connect(function(player)
		lastTeleport[player] = nil
	end)
end

return TeleportService
