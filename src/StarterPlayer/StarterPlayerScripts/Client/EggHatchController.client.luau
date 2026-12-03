-- EggHatchController (LocalScript) · StarterPlayerScripts/Client
-- Spielt die Schlüpf-Animation ab, wenn der Server ein Ei vergibt (Remotes.EggHatched):
-- Das Ei wackelt in drei immer stärkeren Stößen und bekommt Risse, zittert zum Schluss,
-- dann Blitz und das Pet erscheint. Mehrere Eier kurz hintereinander werden nacheinander gezeigt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))

local player = Players.LocalPlayer

-- ── Einstellungen ───────────────────────────────────────────────────

local WOBBLES = { -- drei Wackel-Stöße, jeder stärker als der vorige
	{ Duration = 0.55, Angle = 10, Speed = 22 },
	{ Duration = 0.6, Angle = 18, Speed = 26 },
	{ Duration = 0.65, Angle = 28, Speed = 30 },
}
local PAUSE = 0.3 -- Ruhe zwischen den Stößen
local SHAKE_TIME = 0.6 -- schnelles Zittern direkt vor dem Aufbrechen
local SHOW_TIME = 3.5 -- so lange bleibt das Pet sichtbar (Klick schließt früher)

local EGG_SIZE = Vector2.new(150, 190)

-- ── Oberfläche ──────────────────────────────────────────────────────

local gui = Create("ScreenGui", {
	Name = "EggHatch",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 50,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Abgedunkelter Hintergrund; ein Klick darauf schließt die Anzeige, sobald das Pet da ist
local backdrop = Create("TextButton", {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Text = "",
	Parent = gui,
})

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tween(instance: Instance, time: number, props, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

-- Ein Riss: zwei schräge dunkle Striche im Zickzack
local function addCrack(egg: Frame, x: number, y: number, angle: number)
	local crack = Create("Frame", {
		Name = "Crack",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromOffset(46, 46),
		BackgroundTransparency = 1,
		Rotation = angle,
		ZIndex = 3,
		Parent = egg,
	})
	for i, segment in { { -10, -6, 40 }, { 6, 4, -35 }, { 18, -4, 30 } } do
		Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, segment[1], 0.5, segment[2]),
			Size = UDim2.fromOffset(if i == 1 then 18 else 16, 3),
			Rotation = segment[3],
			BackgroundColor3 = Color3.fromRGB(40, 30, 25),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = crack,
		})
	end
	local scale = Create("UIScale", { Scale = 0, Parent = crack })
	tween(scale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function buildEgg(eggColor: Color3, parent: GuiObject, offsetX: number)
	local holder = Create("Frame", {
		Name = "EggHolder",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, offsetX, 0.5, EGG_SIZE.Y / 2),
		Size = UDim2.fromOffset(EGG_SIZE.X, EGG_SIZE.Y),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	-- Schatten unter dem Ei
	local shadow = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, 4),
		Size = UDim2.fromOffset(EGG_SIZE.X * 0.8, 22),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6,
		Parent = holder,
	}, { Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })

	-- Das Ei dreht sich um seinen Boden (AnchorPoint unten), damit es wie ein echtes Ei kippelt
	local egg = Create("Frame", {
		Name = "Egg",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
		Parent = holder,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Create("UIStroke", { Color = darken(eggColor, 0.45), Thickness = 4 }),
		Create("UIGradient", {
			Rotation = 60,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, lighten(eggColor, 0.55)),
				ColorSequenceKeypoint.new(0.45, eggColor),
				ColorSequenceKeypoint.new(1, darken(eggColor, 0.3)),
			}),
		}),
	})
	-- Punkte auf der Schale
	for _, spot in { { 0.3, 0.35, 26 }, { 0.68, 0.55, 20 }, { 0.42, 0.75, 16 }, { 0.7, 0.25, 12 } } do
		Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(spot[1], spot[2]),
			Size = UDim2.fromOffset(spot[3], spot[3]),
			BackgroundColor3 = darken(eggColor, 0.2),
			BackgroundTransparency = 0.2,
			ZIndex = 2,
			Parent = egg,
		}, { Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	-- Glanzpunkt
	Create("Frame", {
		Position = UDim2.fromScale(0.22, 0.12),
		Size = UDim2.fromOffset(22, 34),
		Rotation = 20,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.35,
		ZIndex = 2,
		Parent = egg,
	}, { Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })

	local scale = Create("UIScale", { Scale = 1, Parent = holder })
	return holder, egg, scale, shadow
end

-- Wackelt das Ei für die Dauer eines Stoßes (Ausschlag schwillt an und wieder ab)
local function wobble(egg: Frame, duration: number, maxAngle: number, speed: number)
	local elapsed = 0
	local done = false
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		local p = math.clamp(elapsed / duration, 0, 1)
		local envelope = math.sin(p * math.pi) -- 0 → 1 → 0
		egg.Rotation = math.sin(elapsed * speed) * maxAngle * envelope
		if p >= 1 then
			egg.Rotation = 0
			connection:Disconnect()
			done = true
		end
	end)
	while not done do
		task.wait()
	end
end

-- Schnelles Zittern (Position + Drehung) während das Ei anschwillt
local function shake(holder: Frame, egg: Frame, scale: UIScale, duration: number)
	local basePosition = holder.Position
	local elapsed = 0
	local done = false
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		local p = math.clamp(elapsed / duration, 0, 1)
		local strength = 2 + 6 * p
		holder.Position = basePosition + UDim2.fromOffset(math.random(-10, 10) / 10 * strength, math.random(-10, 10) / 10 * strength * 0.5)
		egg.Rotation = math.random(-10, 10) / 10 * (4 + 8 * p)
		scale.Scale = 1 + 0.15 * p
		if p >= 1 then
			holder.Position = basePosition
			connection:Disconnect()
			done = true
		end
	end)
	while not done do
		task.wait()
	end
end

local function hop(holder: Frame, height: number)
	local base = holder.Position
	tween(holder, 0.12, { Position = base - UDim2.fromOffset(0, height) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.delay(0.12, function()
		tween(holder, 0.16, { Position = base }, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
	end)
end

-- Pet-Anzeige nach dem Aufbrechen
-- 3D-Pet (ReplicatedStorage.PetModels) in einem ViewportFrame, das sich langsam dreht
local function addPetViewport(parent: Frame, petName: string, rarityColor: Color3): ((number) -> ())?
	local petModels = ReplicatedStorage:FindFirstChild("PetModels")
	local template = petModels and petModels:FindFirstChild(petName)
	if not template or not template:IsA("Model") then
		return nil
	end
	local viewport = Create("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(240, 240),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 180),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		ZIndex = 3,
		Parent = parent,
	})
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	model.Parent = viewport
	local _, size = model:GetBoundingBox()
	local height = size.Y
	local camera = Create("Camera", { FieldOfView = 40, Parent = viewport })
	viewport.CurrentCamera = camera
	-- Kamera vor dem Gesicht (das Modell schaut nach -Z), Abstand passend zur Größe
	local target = Vector3.new(0, height * 0.5, 0)
	local distance = math.max(size.X, size.Y, size.Z) * 1.6
	camera.CFrame = CFrame.lookAt(target + Vector3.new(0, height * 0.12, -distance), target)
	local angle = 0
	return function(dt: number)
		angle += dt
		model:PivotTo(CFrame.Angles(0, math.sin(angle * 1.5) * 0.6, 0))
	end
end

local function buildReveal(definition, petName: string, parent: GuiObject, offsetX: number)
	local rarityColor = PetConfig.RarityColors[definition.Rarity] or Color3.new(1, 1, 1)
	local reveal = Create("Frame", {
		Name = "Reveal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, offsetX, 0.5, 0),
		Size = UDim2.fromOffset(360, 360),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	-- Strahlen: zwei gedrehte Quadrate in Seltenheitsfarbe, die sich langsam drehen
	local rays = {}
	for i = 1, 2 do
		table.insert(rays, Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.4),
			Size = UDim2.fromOffset(200, 200),
			Rotation = (i - 1) * 45,
			BackgroundColor3 = rarityColor,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			Parent = reveal,
		}, { Create("UICorner", { CornerRadius = UDim.new(0, 18) }) }))
	end
	local circle = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(140, 140),
		BackgroundColor3 = definition.Color,
		ZIndex = 2,
		Parent = reveal,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Create("UIStroke", { Color = rarityColor, Thickness = 5 }),
	})
	local turnPet = addPetViewport(reveal, petName, rarityColor)
	if turnPet then
		-- Mit 3D-Modell: Kreis wird zum dunklen Hintergrund-Teller, damit sich das Pet gut abhebt
		circle.BackgroundColor3 = darken(definition.Color, 0.65)
		circle.BackgroundTransparency = 0.1
	end
	Create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 34,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.3,
		Text = definition.DisplayName .. "!",
		ZIndex = 2,
		Parent = reveal,
	})
	Create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.84),
		Size = UDim2.new(0.86, 0, 0, 26), -- schmaler, damit nebeneinander stehende Pets nicht überlappen
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextSize = 20,
		TextColor3 = rarityColor,
		TextStrokeTransparency = 0.4,
		Text = string.format("%s · x%.1f Raffinerie-Bonus", definition.Rarity, definition.Multiplier),
		ZIndex = 2,
		Parent = reveal,
	})
	local scale = Create("UIScale", { Scale = 0, Parent = reveal })
	return reveal, scale, rays, turnPet
end

-- ── Ablauf ────────────────────────────────────────────────────────────
-- Mehrere Eier (z. B. "Kaufen 3") stehen nebeneinander, wackeln gleichzeitig und brechen zusammen auf.

local CRACKS = { { 0.45, 0.3, 10 }, { 0.62, 0.5, -25 }, { 0.38, 0.62, 35 } }
local MAX_PARALLEL = 3 -- so viele Eier höchstens gleichzeitig auf dem Bildschirm
local GROUP_WINDOW = 0.25 -- Eier, die so kurz nacheinander ankommen, schlüpfen zusammen
local EGG_SPACING = 210 -- Abstand der Eier (Pixel)
local REVEAL_SPACING = 360 -- Abstand der Pet-Anzeigen (Pixel)
local STAGE_SIZE = Vector2.new(1100, 520)

-- Startet alle Funktionen gleichzeitig und wartet, bis alle fertig sind
local function runParallel(functions: { () -> () })
	local remaining = #functions
	for _, fn in functions do
		task.spawn(function()
			local ok, err = pcall(fn)
			if not ok then
				warn("[EggHatch]", err)
			end
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
end

local function playHatch(entries: { { string } })
	local items = {}
	for _, entry in entries do
		local egg = PetConfig.Eggs[entry[1]]
		local definition = PetConfig.Pets[entry[2]]
		if egg and definition then
			table.insert(items, { Egg = egg, Definition = definition, PetName = entry[2] })
		end
	end
	local count = #items
	if count == 0 then
		return
	end

	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	tween(backdrop, 0.3, { BackgroundTransparency = 0.35 })

	-- Bühne in der Bildschirmmitte; auf kleinen Bildschirmen (Handy) wird sie verkleinert
	local stage = Create("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(STAGE_SIZE.X, STAGE_SIZE.Y),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local screen = gui.AbsoluteSize
	local needed = if count > 1 then STAGE_SIZE else Vector2.new(400, 420)
	Create("UIScale", {
		Scale = math.clamp(math.min((screen.X - 20) / needed.X, (screen.Y - 20) / needed.Y), 0.35, 1),
		Parent = stage,
	})

	-- Eier fallen nacheinander herein
	for i, item in items do
		local offsetX = (i - (count + 1) / 2) * EGG_SPACING
		item.Holder, item.EggFrame, item.EggScale = buildEgg(item.Egg.Color, stage, offsetX)
		local rest = item.Holder.Position
		item.Holder.Position = rest - UDim2.fromScale(0, 0.9)
		task.delay((i - 1) * 0.1, function()
			tween(item.Holder, 0.45, { Position = rest }, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
		end)
	end
	task.wait(0.7 + (count - 1) * 0.1)

	-- Drei Wackel-Stöße gleichzeitig, jedes Ei etwas anders (Stärke/Tempo), nach jedem Stoß ein Riss
	for w, wob in WOBBLES do
		local jobs = {}
		for i, item in items do
			table.insert(jobs, function()
				local variation = 1 + ((i * 37) % 7 - 3) * 0.05
				hop(item.Holder, 6 + w * 4)
				wobble(item.EggFrame, wob.Duration, wob.Angle * variation, wob.Speed * (2 - variation))
				addCrack(item.EggFrame, CRACKS[w][1], CRACKS[w][2], CRACKS[w][3])
			end)
		end
		runParallel(jobs)
		task.wait(PAUSE)
	end

	-- Alle zittern und schwellen an, dann ein gemeinsamer Blitz
	local shakes = {}
	for _, item in items do
		table.insert(shakes, function()
			shake(item.Holder, item.EggFrame, item.EggScale, SHAKE_TIME)
		end)
	end
	runParallel(shakes)

	local flash = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		ZIndex = 10,
		Parent = gui,
	})
	for _, item in items do
		item.Holder:Destroy()
	end

	-- Pets nebeneinander zeigen (kurz versetzt aufploppen)
	local reveals = {}
	for i, item in items do
		local offsetX = (i - (count + 1) / 2) * REVEAL_SPACING
		local reveal, revealScale, rays, turnPet = buildReveal(item.Definition, item.PetName, stage, offsetX)
		table.insert(reveals, { Frame = reveal, Scale = revealScale, Rays = rays, Turn = turnPet })
		task.delay((i - 1) * 0.12, function()
			tween(revealScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end)
	end
	tween(flash, 0.6, { BackgroundTransparency = 1 })

	-- Strahlen drehen und Pets schwenken, bis geschlossen wird
	local spin = RunService.RenderStepped:Connect(function(dt)
		for _, r in reveals do
			for i, ray in r.Rays do
				ray.Rotation += dt * (if i == 1 then 40 else -30)
			end
			if r.Turn then
				r.Turn(dt)
			end
		end
	end)

	-- Schließen nach SHOW_TIME (bei mehreren Eiern etwas länger) oder per Klick
	local closed = false
	local click = backdrop.Activated:Connect(function()
		closed = true
	end)
	local started = os.clock()
	local showTime = SHOW_TIME + (count - 1) * 0.5
	while not closed and os.clock() - started < showTime do
		task.wait()
	end
	click:Disconnect()

	for _, r in reveals do
		tween(r.Scale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
	tween(backdrop, 0.25, { BackgroundTransparency = 1 })
	task.wait(0.25)
	spin:Disconnect()
	stage:Destroy()
	flash:Destroy()
end

-- Warteschlange: Eier, die (fast) gleichzeitig ankommen, schlüpfen zusammen nebeneinander
local queue = {}
local running = false

Remotes.EggHatched.OnClientEvent:Connect(function(eggName, petName)
	table.insert(queue, { eggName, petName })
	if running then
		return
	end
	running = true
	task.wait(GROUP_WINDOW) -- kurz sammeln (bei "Kaufen 3" kommen drei Eier direkt hintereinander)
	while #queue > 0 do
		local batch = {}
		while #queue > 0 and #batch < MAX_PARALLEL do
			table.insert(batch, table.remove(queue, 1))
		end
		local ok, err = pcall(playHatch, batch)
		if not ok then
			warn("[EggHatch] Animation fehlgeschlagen:", err)
		end
		-- Reste aufräumen, falls die Animation abgebrochen ist
		for _, child in gui:GetChildren() do
			if child ~= backdrop then
				child:Destroy()
			end
		end
	end
	gui.Enabled = false
	running = false
end)
