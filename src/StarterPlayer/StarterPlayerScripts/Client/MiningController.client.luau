-- MiningController (LocalScript) · StarterPlayerScripts/Client
-- Zielt auf Erze (Maus/Finger, sonst das nächste Erz in Reichweite), markiert das Ziel,
-- spielt Schwung & Funken lokal ab und schickt Abbau-Anfragen an den Server.
-- Maustaste gedrückt halten = Dauer-Abbau im Takt des Cooldowns. Der Server prüft alles erneut.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SwingAnimation = require(script.Parent:WaitForChild("SwingAnimation"))

local player = Players.LocalPlayer
local NODE_TAG = Config.Mining.NodeTag
local REACH = Config.Player.MaxMineDistance - 1 -- etwas Puffer zur Server-Prüfung
local CAN_MINE_COLOR = Color3.fromRGB(255, 255, 255)
local TOO_HARD_COLOR = Color3.fromRGB(255, 80, 80)

local holding = false
local lastSwing = 0
local hookedTools = setmetatable({}, { __mode = "k" })

local highlight = Create("Highlight", {
	FillTransparency = 1,
	OutlineColor = CAN_MINE_COLOR,
	DepthMode = Enum.HighlightDepthMode.Occluded,
	Parent = workspace.CurrentCamera,
})

-- ── Ziel finden ─────────────────────────────────────────────────

local function findNode(instance: Instance?): Instance?
	while instance and instance ~= workspace do
		if instance:HasTag(NODE_TAG) then
			return instance
		end
		instance = instance.Parent
	end
	return nil
end

local function getRoot(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getTarget(): Instance?
	local root = getRoot()
	if not root then
		return nil
	end

	-- 1) Erz unter dem Mauszeiger / Finger
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * 150, params)
	local hovered = result and findNode(result.Instance)
	if hovered and (hovered:GetPivot().Position - root.Position).Magnitude <= REACH then
		return hovered
	end

	-- 2) Sonst das nächste Erz in Reichweite (bequem & mobilfreundlich)
	local best, bestDistance = nil, REACH
	for _, node in CollectionService:GetTagged(NODE_TAG) do
		if node:IsDescendantOf(workspace) then
			local distance = (node:GetPivot().Position - root.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = node, distance
			end
		end
	end
	return best
end

-- ── Feedback ────────────────────────────────────────────────────

-- Ganzkörper-Schwung (Ausholen, Schlag, zurück); liefert die Zeit bis zum Treffer
local function playSwing(cooldown: number): number
	local duration = SwingAnimation.DurationFor(cooldown)
	SwingAnimation.Play(player.Character, duration)
	return duration * SwingAnimation.IMPACT
end


local function playSparks(node: Instance)
	local ore = Config.Ores[node:GetAttribute("OreId")]
	local anchor = Create("Part", {
		Size = Vector3.one,
		Position = node:GetPivot().Position + Vector3.new(0, 1, 0),
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = workspace,
	})
	local emitter = Create("ParticleEmitter", {
		Color = ColorSequence.new(if ore then ore.Color else Color3.new(1, 1, 1)),
		LightEmission = 0.8,
		Size = NumberSequence.new(0.3, 0),
		Speed = NumberRange.new(6, 12),
		SpreadAngle = Vector2.new(70, 70),
		Lifetime = NumberRange.new(0.2, 0.45),
		Acceleration = Vector3.new(0, -25, 0),
		Rate = 0,
		Parent = anchor,
	})
	emitter:Emit(10)
	Debris:AddItem(anchor, 1)
end

-- Treffer: Funken und ein kleiner Kamera-Ruck
local function playImpact(node: Instance)
	local camera = workspace.CurrentCamera
	local root = getRoot()
	if root and (camera.CFrame.Position - root.Position).Magnitude < 40 then
		camera.CFrame *= CFrame.Angles(math.rad(math.random(-10, 10) / 10), math.rad(math.random(-10, 10) / 10), 0)
	end
	playSparks(node)
end

-- ── Werkzeug-Eingaben ───────────────────────────────────────────

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or not tool:GetAttribute("IsPickaxe") or hookedTools[tool] then
		return
	end
	hookedTools[tool] = true
	tool.Activated:Connect(function()
		holding = true
	end)
	tool.Deactivated:Connect(function()
		holding = false
	end)
	tool.Unequipped:Connect(function()
		holding = false
	end)
end

local function watchContainer(container: Instance)
	for _, child in container:GetChildren() do
		hookTool(child)
	end
	container.ChildAdded:Connect(hookTool)
end

local function getEquippedPickaxe(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("IsPickaxe") then
		return tool
	end
	return nil
end

player.CharacterAdded:Connect(function(character)
	holding = false
	watchContainer(character)
end)
if player.Character then
	watchContainer(player.Character)
end
-- Der Backpack wird bei jedem Respawn neu erstellt
player.ChildAdded:Connect(function(child)
	if child:IsA("Backpack") then
		watchContainer(child)
	end
end)
local backpack = player:FindFirstChildOfClass("Backpack")
if backpack then
	watchContainer(backpack)
end

-- ── Haupt-Schleife ──────────────────────────────────────────────

RunService.Heartbeat:Connect(function()
	local tool = getEquippedPickaxe()
	local target = if tool then getTarget() else nil
	local data = ClientState.Data
	highlight.Adornee = target

	if target then
		local ore = Config.Ores[target:GetAttribute("OreId")]
		local power = if data then data.Derived.Power else 1
		highlight.OutlineColor = if ore and power >= ore.Hardness then CAN_MINE_COLOR else TOO_HARD_COLOR
	end
	if not (tool and holding and target) then
		return
	end

	local cooldown = if data then data.Derived.Cooldown else 0.6
	local now = os.clock()
	if now - lastSwing < cooldown then
		return
	end
	lastSwing = now
	local impactDelay = playSwing(cooldown)
	task.delay(impactDelay, function()
		if target.Parent then
			playImpact(target)
		end
	end)
	Remotes.MineRequest:FireServer(target)
end)
