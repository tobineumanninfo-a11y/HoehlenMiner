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
	BuyEgg = "RemoteFunction", -- (eggName) → success, message
	EquipPet = "RemoteFunction", -- (petId) → success, message
	UnequipPet = "RemoteFunction", -- (petId) → success, message
	-- Server → Client
	DataUpdated = "RemoteEvent", -- (snapshot) neue Spielerdaten
	Notify = "RemoteEvent", -- (text, kind) Hinweis einblenden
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
