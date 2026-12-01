-- ClientState (ModuleScript) · StarterPlayerScripts/Client
-- Hält den letzten Daten-Snapshot vom Server, damit HUD, Shop & Co. nicht alle einzeln fragen müssen.
--   ClientState.Data              → aktueller Snapshot (oder nil)
--   ClientState.Observe(callback) → callback(data) sofort + bei jeder Änderung

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local ClientState = {}
ClientState.Data = nil

local changed = Instance.new("BindableEvent")

local function setData(snapshot)
	if type(snapshot) ~= "table" then
		return
	end
	ClientState.Data = snapshot
	changed:Fire(snapshot)
end

function ClientState.Observe(callback: (any) -> ()): RBXScriptConnection
	if ClientState.Data then
		task.spawn(callback, ClientState.Data)
	end
	return changed.Event:Connect(callback)
end

Remotes.DataUpdated.OnClientEvent:Connect(setData)

-- Erster Stand (falls das erste DataUpdated vor dem Laden dieses Skripts kam)
task.spawn(function()
	local ok, snapshot = pcall(function()
		return Remotes.GetData:InvokeServer()
	end)
	if ok and not ClientState.Data then
		setData(snapshot)
	end
end)

return ClientState
