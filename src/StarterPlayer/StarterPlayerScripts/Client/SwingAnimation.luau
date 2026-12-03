-- SwingAnimation (ModuleScript) · StarterPlayerScripts/Client
-- Prozedurale Spitzhacken-Schlag-Animation: Ausholen über den Kopf, kräftiger Schlag nach vorn,
-- zurück in die Haltepose. Wird über die Animate-Pose gelegt (Gelenk.Transform), braucht also
-- kein hochgeladenes Animations-Asset. Funktioniert für R15 und R6.
-- Eigener Schlag: MiningController ruft Play() auf. Schläge anderer Spieler kommen per
-- Remotes.MineSwing vom Server und werden hier lokal nachgespielt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local SwingAnimation = {}

-- Zeitpunkt (0..1) des Treffers innerhalb des Schwungs
SwingAnimation.IMPACT = 0.55
local WINDUP_END = 0.4

-- Winkel in Grad: Haltepose -> ausgeholt -> Treffer. weight = wie stark das Gelenk überschrieben wird
local R15_JOINTS = {
	{ part = "RightUpperArm", motor = "RightShoulder", axis = "X", sign = 1, settle = 90, windup = 200, strike = 35, weight = 1 },
	{ part = "RightLowerArm", motor = "RightElbow", axis = "X", sign = 1, settle = 10, windup = 40, strike = 5, weight = 1 },
	{ part = "RightHand", motor = "RightWrist", axis = "X", sign = 1, settle = 0, windup = 20, strike = -55, weight = 1 }, -- Spitze aufs Erz
	{ part = "LeftUpperArm", motor = "LeftShoulder", axis = "X", sign = 1, settle = 20, windup = 170, strike = 50, weight = 0.85 },
	{ part = "UpperTorso", motor = "Waist", axis = "X", sign = 1, settle = 0, windup = 12, strike = -20, weight = 1 },
}
local R6_JOINTS = {
	{ part = "Torso", motor = "Right Shoulder", axis = "Z", sign = 1, settle = 90, windup = 200, strike = 35, weight = 1 },
	{ part = "Torso", motor = "Left Shoulder", axis = "Z", sign = -1, settle = 20, windup = 170, strike = 50, weight = 0.85 },
}

local active = {} -- [character] = { start, duration, joints }
local jointCache = setmetatable({}, { __mode = "k" })

local function smooth(a: number): number
	return a * a * (3 - 2 * a)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function angleAt(pose, t: number): number
	if t < WINDUP_END then
		local a = t / WINDUP_END
		return lerp(pose.settle, pose.windup, 1 - (1 - a) ^ 2) -- schnell hoch, oben abbremsen
	elseif t < SwingAnimation.IMPACT then
		local a = (t - WINDUP_END) / (SwingAnimation.IMPACT - WINDUP_END)
		return lerp(pose.windup, pose.strike, a * a) -- beschleunigter Schlag
	else
		local a = (t - SwingAnimation.IMPACT) / (1 - SwingAnimation.IMPACT)
		return lerp(pose.strike, pose.settle, smooth(a))
	end
end

local function blendWeight(t: number): number
	if t < 0.12 then
		return smooth(t / 0.12)
	elseif t > 0.75 then
		return smooth((1 - t) / 0.25)
	end
	return 1
end

local function getJoints(character: Model)
	local cached = jointCache[character]
	if cached then
		local valid = true
		for _, j in cached do
			if not j.motor.Parent then
				valid = false
				break
			end
		end
		if valid and #cached > 0 then
			return cached
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local list = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 then R6_JOINTS else R15_JOINTS
	local joints = {}
	for _, pose in list do
		local part = character:FindFirstChild(pose.part)
		local motor = part and part:FindFirstChild(pose.motor)
		-- klassische Rigs: Motor6D, neue (physikalische) Rigs: AnimationConstraint - beide haben .Transform
		if motor and (motor:IsA("Motor6D") or motor:IsA("AnimationConstraint")) then
			table.insert(joints, { motor = motor, pose = pose })
		end
	end
	jointCache[character] = joints
	return joints
end

-- Schwungdauer passend zum Abbau-Cooldown
function SwingAnimation.DurationFor(cooldown: number): number
	return math.clamp(cooldown * 0.9, 0.22, 0.55)
end

function SwingAnimation.Play(character: Model?, duration: number)
	if not character then
		return
	end
	local joints = getJoints(character)
	if #joints == 0 then
		return
	end
	active[character] = { start = os.clock(), duration = duration, joints = joints }
end

-- Nach dem Animator, vor der Physik: Pose überlagern
RunService.PreSimulation:Connect(function()
	local now = os.clock()
	for character, swing in active do
		local t = (now - swing.start) / swing.duration
		if t >= 1 or not character.Parent then
			active[character] = nil
			continue
		end
		local w = blendWeight(t)
		for _, j in swing.joints do
			local pose = j.pose
			local r = math.rad(angleAt(pose, t) * pose.sign)
			local target = if pose.axis == "X" then CFrame.Angles(r, 0, 0) else CFrame.Angles(0, 0, r)
			j.motor.Transform = j.motor.Transform:Lerp(target, w * pose.weight)
		end
	end
end)

-- Schläge der anderen Spieler nachspielen
Remotes.MineSwing.OnClientEvent:Connect(function(swinger: Player, cooldown: number)
	if swinger ~= Players.LocalPlayer and typeof(cooldown) == "number" then
		SwingAnimation.Play(swinger.Character, SwingAnimation.DurationFor(cooldown))
	end
end)

return SwingAnimation
