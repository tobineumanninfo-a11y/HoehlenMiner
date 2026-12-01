-- ZoneGateController (LocalScript) · StarterPlayerScripts/Client
-- Öffnet Zonen-Tore (Tag "ZoneGate") lokal, sobald die Power des Spielers reicht.
-- Lokal reicht hier: Selbst wer das Tor per Exploit umgeht, kann die harten Erze dahinter
-- nicht abbauen – die Härte prüft der Server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local GATE_TAG = Config.Mining.GateTag
local LOCKED_COLOR = Color3.fromRGB(255, 70, 70)
local UNLOCKED_COLOR = Color3.fromRGB(80, 255, 120)

local function refreshGate(gate: Instance)
	if not gate:IsA("BasePart") then
		return
	end
	local data = ClientState.Data
	local power = if data then data.Derived.Power else 0
	local required = gate:GetAttribute("RequiredPower") or 0
	local zoneId = gate:GetAttribute("ZoneId")
	local zone = zoneId and Config.Zones[zoneId]
	local zoneName = if zone then `Zone {zoneId}: {zone.Name}` else "Nächste Zone"
	local unlocked = power >= required

	gate.CanCollide = not unlocked
	gate.Color = if unlocked then UNLOCKED_COLOR else LOCKED_COLOR
	gate.Transparency = if unlocked then 0.9 else 0.55

	local label = gate:FindFirstChild("Info", true)
	if label and label:IsA("TextLabel") then
		label.Text = if unlocked
			then `✔ {zoneName}\nFreigeschaltet`
			else `🔒 {zoneName}\nBenötigt Power {required} (du: {power})`
	end
end

local function refreshAll()
	for _, gate in CollectionService:GetTagged(GATE_TAG) do
		refreshGate(gate)
	end
end

CollectionService:GetInstanceAddedSignal(GATE_TAG):Connect(refreshGate) -- auch für gestreamte Tore
ClientState.Observe(refreshAll)
refreshAll()
