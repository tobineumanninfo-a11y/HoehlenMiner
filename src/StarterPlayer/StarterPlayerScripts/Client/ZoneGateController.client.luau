-- ZoneGateController (LocalScript) · StarterPlayerScripts/Client
-- Öffnet Zonen-Tore (Tag "ZoneGate") lokal, sobald der Spieler die Zone gekauft hat.
-- Gekauft wird am Prompt "Zone kaufen" am Tor (ZoneService). Lokal reicht hier: Wer das Tor
-- per Exploit umgeht, kann dahinter trotzdem nichts abbauen – das prüft der Server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local GATE_TAG = Config.Mining.GateTag
local LOCKED_COLOR = Color3.fromRGB(255, 70, 70)
local UNLOCKED_COLOR = Color3.fromRGB(80, 255, 120)

local function refreshGate(gate: Instance)
	if not gate:IsA("BasePart") then
		return
	end
	local data = ClientState.Data
	local unlockedZones = if data then data.UnlockedZones else nil
	local cash = if data then data.Cash else 0
	local zoneId = gate:GetAttribute("ZoneId")
	local zone = zoneId and Config.Zones[zoneId]
	if not zone then
		return
	end
	local zoneName = `Zone {zoneId}: {zone.Name}`
	local unlocked = Config.IsZoneUnlocked(unlockedZones, zoneId)
	local previousUnlocked = zoneId <= 1 or Config.IsZoneUnlocked(unlockedZones, zoneId - 1)

	-- Kauf-Prompt nur zeigen, solange die Zone gesperrt ist
	local prompt = gate:FindFirstChild("BuyPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = not unlocked
	end

	gate.CanCollide = not unlocked
	gate.Color = if unlocked then UNLOCKED_COLOR else LOCKED_COLOR
	gate.Transparency = if unlocked then 0.9 else 0.55

	local label = gate:FindFirstChild("Info", true)
	if label and label:IsA("TextLabel") then
		local price = Config.FormatCash(zone.Price)
		label.Text = if unlocked
			then `✔ {zoneName}\nFreigeschaltet`
			elseif not previousUnlocked then `🔒 {zoneName}\n{price} · erst Zone {zoneId - 1} kaufen`
			elseif cash >= zone.Price then `🔒 {zoneName}\n{price} · [E] zum Kaufen`
			else `🔒 {zoneName}\n{price} · dir fehlen {Config.FormatCash(zone.Price - cash)}`
		-- Rahmen und Text in Rot (gesperrt) bzw. Grün (frei)
		local border = label:FindFirstChild("Border")
		if border then
			border.Color = gate.Color
		end
		label.TextColor3 = if unlocked then Color3.fromRGB(170, 255, 190) else Color3.fromRGB(255, 225, 225)
	end
end

local function refreshAll()
	for _, gate in CollectionService:GetTagged(GATE_TAG) do
		refreshGate(gate)
	end
end

-- "Zone kaufen" am Tor → Server prüft Geld & Reihenfolge und schaltet frei
local buying = false
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local zoneId = prompt:GetAttribute("BuyZone")
	if type(zoneId) ~= "number" or buying then
		return
	end
	buying = true
	local ok, success, message = pcall(Remotes.BuyZone.InvokeServer, Remotes.BuyZone, zoneId)
	buying = false
	-- Meldung über dem Tor einblenden (kurz), danach wieder der normale Text
	local gate = prompt.Parent
	local label = gate and gate:FindFirstChild("Info", true)
	if label and label:IsA("TextLabel") then
		label.Text = if ok then (message or "") else "Server nicht erreichbar."
		label.TextColor3 = if ok and success then Color3.fromRGB(170, 255, 190) else Color3.fromRGB(255, 150, 150)
		task.delay(2.5, function()
			if gate.Parent then
				refreshGate(gate)
			end
		end)
	end
end)

CollectionService:GetInstanceAddedSignal(GATE_TAG):Connect(refreshGate) -- auch für gestreamte Tore
ClientState.Observe(refreshAll)
refreshAll()
