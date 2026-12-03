-- PetAnimator (LocalScript) · StarterPlayerScripts/Client
-- Lauf- und Ruhe-Animationen für die Pets ALLER Spieler (rein optisch, nur auf diesem Gerät).
-- Der Server hängt jedes Pet-Modell über das Gelenk "PetWeld" an den Spieler (PetService);
-- hier wird jedes Bild dessen C0 leicht verschoben/gedreht: Hüpfen, Wackeln, Froschsprünge.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Bewegungsstil je Pet (Name wie in PetConfig.Pets); unbekannte Pets nutzen "Default"
--   Freq: Schritte pro Sekunde (bei voller Laufgeschwindigkeit), Hop: Sprunghöhe in Studs,
--   Tilt: Vor-/Zurückkippen, Roll: Seitwärts-Wackeln, Yaw: Hin-und-her-Drehen, Jump: Froschsprung-Bogen
local STYLES = {
	Default = { Freq = 2.0, Hop = 0.35, Tilt = 0.08, Roll = 0.06, Yaw = 0.0 },
	Cat = { Freq = 2.0, Hop = 0.35, Tilt = 0.1, Roll = 0.06, Yaw = 0.04 },
	Dog = { Freq = 2.4, Hop = 0.45, Tilt = 0.08, Roll = 0.14, Yaw = 0.1 },
	Frog = { Freq = 1.1, Hop = 1.2, Tilt = 0.3, Roll = 0.0, Yaw = 0.0, Jump = true },
	Bunny = { Freq = 1.6, Hop = 0.9, Tilt = 0.2, Roll = 0.0, Yaw = 0.0, Jump = true }, -- Hasensprünge
	Cow = { Freq = 1.6, Hop = 0.2, Tilt = 0.05, Roll = 0.12, Yaw = 0.05 }, -- gemütliches Watscheln
	Ostrich = { Freq = 3.0, Hop = 0.3, Tilt = 0.12, Roll = 0.08, Yaw = 0.12 }, -- schnelles Trippeln
}
local WALK_SPEED = 16 -- bei dieser Geschwindigkeit laufen die Animationen mit voller Frequenz
local TAU = math.pi * 2

type State = { Moving: number, Phase: number, Seed: number }
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local function animatePet(model: Model, root: BasePart, dt: number, now: number)
	local primary = model.PrimaryPart
	local weld = primary and primary:FindFirstChild("PetWeld")
	local base = model:GetAttribute("BaseOffset")
	if not weld or typeof(base) ~= "CFrame" then
		return
	end
	local state = states[model]
	if not state then
		local index = model:GetAttribute("PetIndex") or 1
		state = { Moving = 0, Phase = index * 0.37, Seed = index * 1.7 }
		states[model] = state
	end
	local style = STYLES[model.Name] or STYLES.Default

	-- Wie schnell läuft der Spieler (nur waagerecht)? Weich überblenden zwischen Stehen und Laufen
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local target = if speed > 1.5 then math.clamp(speed / WALK_SPEED, 0.4, 1.3) else 0
	state.Moving += (target - state.Moving) * math.min(1, dt * 8)
	local moving = math.clamp(state.Moving, 0, 1)

	-- Schrittphase läuft nur beim Laufen weiter (so endet ein Sprung sauber am Boden)
	state.Phase = (state.Phase + dt * style.Freq * math.max(state.Moving, 0.15)) % 1
	local p = state.Phase * TAU

	local y, pitch, roll, yaw = 0, 0, 0, 0
	if style.Jump then
		-- Froschsprung: halbe Zeit in der Luft (Bogen), halbe Zeit hockend am Boden
		local s = math.sin(p)
		if s > 0 then
			y = style.Hop * s ^ 0.8
			pitch = style.Tilt * math.cos(p) -- beim Absprung Nase hoch, beim Landen runter
		else
			y = 0.05 * s -- kurz einfedern
		end
	else
		-- Traben: zwei Hüpfer pro Zyklus, dabei kippen und wackeln
		y = style.Hop * math.abs(math.sin(p))
		pitch = style.Tilt * math.sin(p * 2)
		roll = style.Roll * math.sin(p)
		yaw = style.Yaw * math.sin(p)
	end
	y *= moving
	pitch *= moving
	roll *= moving
	yaw *= moving

	-- Ruhe: leichtes Atmen und gemütliches Umschauen
	local idle = 1 - moving
	y += idle * 0.04 * (math.sin(now * 2.2 + state.Seed) + 1)
	yaw += idle * 0.3 * math.sin(now * 0.6 + state.Seed) * math.sin(now * 0.23 + state.Seed * 2)
	pitch += idle * 0.04 * math.sin(now * 2.2 + state.Seed)

	-- Gedreht wird um den Drehpunkt unten in der Mitte (die Füße)
	weld.C0 = base * CFrame.new(0, y, 0) * CFrame.Angles(pitch, yaw, roll)
end

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local folder = character and character:FindFirstChild("EquippedPets")
		if root and folder then
			for _, pet in folder:GetChildren() do
				if pet:IsA("Model") then
					animatePet(pet, root :: BasePart, dt, now)
				end
			end
		end
	end
end)
