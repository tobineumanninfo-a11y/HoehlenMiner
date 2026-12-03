-- Remotes (ModuleScript) · ReplicatedStorage/Shared/Remotes
-- Zentrale Liste aller RemoteEvents/RemoteFunctions.
-- Server: legt sie in ReplicatedStorage.Remotes an. Client: wartet, bis sie da sind.
-- Neue Remotes einfach in DEFINITIONS eintragen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DEFINITIONS = {
	-- Client → Server
	MineRequest = "RemoteEvent", -- (node) Erz anschlagen
	GetData = "RemoteFunction", -- () → Spieler-Snapshot
	BuyPickaxe = "RemoteFunction", -- (pickaxeId) → success, message
	EquipPickaxe = "RemoteFunction", -- (pickaxeId) → success, message
	BuyUpgrade = "RemoteFunction", -- (upgradeId) → success, message
	BuyEgg = "RemoteFunction", -- (eggName, count 1|3) → success, message
	EquipPet = "RemoteFunction", -- (petId) → success, message
	UnequipPet = "RemoteFunction", -- (petId) → success, message
	Teleport = "RemoteFunction", -- (targetId) → success, message ("PickaxeShop", "EggStore", "Plot", "Zone1"..)
	ClaimFreePet = "RemoteFunction", -- () → success, message (Gratis-Pet im Robux-Shop, einmal pro Spieler)
	BuyZone = "RemoteFunction", -- (zoneId) → success, message (Zone mit Geld freikaufen, siehe ZoneService)
	-- Server → Client
	DataUpdated = "RemoteEvent", -- (snapshot) neue Spielerdaten
	Notify = "RemoteEvent", -- (text, kind) Hinweis einblenden
	MineSwing = "RemoteEvent", -- (player, cooldown) ein anderer Spieler schlägt mit der Spitzhacke
	EggHatched = "RemoteEvent", -- (eggName, petName) Ei-Wackel- und Schlüpf-Animation abspielen
}

local Remotes = {}

if RunService:IsServer() then
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for name, className in DEFINITIONS do
		local remote = folder:FindFirstChild(name)
		if not remote then
			remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		Remotes[name] = remote
	end
else
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for name in DEFINITIONS do
		Remotes[name] = folder:WaitForChild(name)
	end
end

return Remotes
