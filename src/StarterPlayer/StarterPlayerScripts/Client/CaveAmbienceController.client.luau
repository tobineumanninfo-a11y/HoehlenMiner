-- CaveAmbienceController (LocalScript) · StarterPlayerScripts/Client
-- Blendet lokal zwischen Oberflächen-Look und Höhlen-Look über, je nachdem ob der Spieler unter der Erde ist:
-- In der Höhle kein heller Himmelsdunst, dafür dunkler Nebel, stärkeres Leuchten (Kristalle, Erze) und
-- keine Tiefenunschärfe. Die Oberflächenwerte setzt der MapBuilder; hier werden sie nur gemerkt.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local CAVE_Y = -14 -- darunter gilt man als "in der Höhle" (Tunnel beginnt am Eingang auf Höhe 0)
local FADE = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- "Lighting" = der Lighting-Dienst selbst (Himmelslicht darf nicht bis in die Höhle leuchten)
local CAVE = {
	Lighting = {
		EnvironmentDiffuseScale = 0.05,
		EnvironmentSpecularScale = 0.25,
		OutdoorAmbient = Color3.fromRGB(22, 20, 28),
		ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
		ExposureCompensation = 0.25,
	},
	Atmosphere = { Density = 0.38, Offset = 0, Haze = 0, Glare = 0, Color = Color3.fromRGB(28, 26, 36), Decay = Color3.fromRGB(20, 18, 28) },
	BloomEffect = { Intensity = 0.9, Size = 30, Threshold = 1.2 },
	ColorCorrectionEffect = { Saturation = 0.25, Contrast = 0.18 },
	DepthOfFieldEffect = { FarIntensity = 0 },
	SunRaysEffect = { Intensity = 0 },
}

-- Oberflächenwerte merken, sobald die Effekte da sind
local surface = {}
local function remember(): boolean
	for className, props in CAVE do
		local effect = if className == "Lighting" then Lighting else Lighting:FindFirstChildOfClass(className)
		if not effect then
			return false
		end
		surface[className] = {}
		for key in props do
			surface[className][key] = effect[key]
		end
	end
	return true
end

-- kurz warten, bis der Server Licht & Effekte eingestellt hat (MapBuilder)
while not remember() do
	task.wait(1)
end
task.wait(1)
remember()

local function apply(values)
	for className, props in values do
		local effect = if className == "Lighting" then Lighting else Lighting:FindFirstChildOfClass(className)
		if effect then
			TweenService:Create(effect, FADE, props):Play()
		end
	end
end

local inCave = false
while true do
	task.wait(0.3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local nowInCave = root.Position.Y < CAVE_Y
		if nowInCave ~= inCave then
			inCave = nowInCave
			apply(if inCave then CAVE else surface)
		end
	end
end
