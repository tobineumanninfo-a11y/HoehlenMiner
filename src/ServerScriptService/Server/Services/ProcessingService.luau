-- ProcessingService (ModuleScript) · ServerScriptService/Server/Services
-- Base-Kette: Erze in den Säurekanister füllen → Auflösen (Timer) → Erzlösung fliegt durchs Rohr
-- → Raffinerie verarbeitet (Timer) → Geld an den Besitzer.
-- Mehrspieler: Jeder Spieler hat eine eigene Warteschlange; alle Spieler werden PARALLEL verarbeitet.
-- Die Anzeigen über den Maschinen zeigen eine Zeile (mit Fortschrittsbalken) pro laufender Ladung.
-- Erwartet im Workspace: Base/AcidCanister (Tank, Liquid, Outlet) und Base/Refinery (Body, Inlet, Lamp, Chimney, Output).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local ProcessingService = {}

local ACID_COLOR = Color3.fromRGB(120, 255, 90)
local REFINERY_COLOR = Color3.fromRGB(255, 190, 40)
local LAMP_OFF = Color3.fromRGB(70, 70, 70)

type Batch = { Owner: Player, Count: number, Value: number, Color: Color3 }

local playerQueues: { [Player]: { Batch } } = {} -- wartende Ladungen je Spieler
local activeWorkers: { [Player]: boolean } = {} -- läuft für den Spieler gerade ein Worker?
local pendingCount: { [Player]: number } = {} -- Ladungen eines Spielers irgendwo in der Kette
local activeAcid, activeRefine = 0, 0
local rng = Random.new()

-- Maschinen-Teile (werden in Init gesucht)
local canister, liquid, outlet, inlet, lamp
local bubbles, smoke, coins
local acidBoard, refineryBoard

-- ── Status-Anzeige mit einer Zeile pro Ladung ───────────────────

local function createStatusBoard(adornee: BasePart, title: string, heightOffset: number, accent: Color3, idleText: string)
	local gui = Create("BillboardGui", {
		Name = "StatusBoard",
		Size = UDim2.fromOffset(280, 360),
		SizeOffset = Vector2.new(0, 0.5), -- Unterkante der Anzeige sitzt am Ankerpunkt
		StudsOffsetWorldSpace = Vector3.new(0, heightOffset, 0),
		MaxDistance = 90,
		LightInfluence = 0,
		Parent = adornee,
	})
	-- Panel wächst von unten nach oben, je mehr Ladungen laufen
	local panel = Create("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(20, 22, 28),
		BackgroundTransparency = 0.15,
		Parent = gui,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 8) }),
		Create("UIStroke", { Color = accent, Thickness = 2 }),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8) }),
		Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
	})
	Create("TextLabel", {
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		Parent = panel,
	})
	local idle = Create("TextLabel", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(200, 200, 205),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = idleText,
		Parent = panel,
	})

	local rowCount, rowOrder = 0, 1
	local board = {}

	function board.AddRow()
		rowCount += 1
		rowOrder += 1
		idle.Visible = false
		local row = Create("Frame", { LayoutOrder = rowOrder, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = panel })
		local label = Create("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			TextSize = 13,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		local back = Create("Frame", {
			Position = UDim2.fromOffset(0, 19),
			Size = UDim2.new(1, 0, 0, 8),
			BackgroundColor3 = Color3.fromRGB(45, 48, 56),
			BorderSizePixel = 0,
			Parent = row,
		}, { Create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		local fill = Create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = accent, BorderSizePixel = 0, Parent = back }, {
			Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		local removed = false
		return {
			SetText = function(text: string)
				label.Text = text
			end,
			SetProgress = function(alpha: number)
				fill.Size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1)
			end,
			Remove = function()
				if removed then
					return
				end
				removed = true
				row:Destroy()
				rowCount -= 1
				idle.Visible = rowCount == 0
			end,
		}
	end

	return board
end

-- ── Effekte ─────────────────────────────────────────────────────

local function setEmitter(emitter: ParticleEmitter?, enabled: boolean)
	if emitter then
		emitter.Enabled = enabled
	end
end

local function tweenColor(part: BasePart?, color: Color3)
	if part then
		TweenService:Create(part, TweenInfo.new(0.6), { Color = color }):Play()
	end
end

-- Kleine Erzbrocken fliegen vom Spieler in den Kanister
local function throwChunks(player: Player, ores: { [string]: number })
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local boxCFrame, boxSize = canister:GetBoundingBox()
	local target = boxCFrame.Position + Vector3.new(0, boxSize.Y / 2, 0)
	local thrown = 0
	for oreId, amount in ores do
		local ore = Config.Ores[oreId]
		for _ = 1, math.min(amount, 3) do
			if not ore or thrown >= 8 then
				break
			end
			thrown += 1
			local duration = 0.4 + thrown * 0.06
			local chunk = Create("Part", {
				Size = Vector3.one * 0.8,
				CFrame = root.CFrame,
				Color = ore.Color,
				Material = Enum.Material.Slate,
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Parent = workspace,
			})
			local offset = Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
			TweenService:Create(chunk, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(target + offset),
			}):Play()
			Debris:AddItem(chunk, duration)
		end
	end
end

-- Läuft `duration` Sekunden und meldet den Fortschritt (0..1)
local function runTimer(duration: number, onStep: (number) -> ())
	local started = os.clock()
	while true do
		local alpha = math.min((os.clock() - started) / duration, 1)
		onStep(alpha)
		if alpha >= 1 then
			break
		end
		task.wait(0.1)
	end
end

-- ── Verarbeitungsschritte ───────────────────────────────────────

-- Schritt 1: Erze lösen sich in der Säure auf
local function dissolve(batch: Batch)
	local settings = Config.Processing
	local duration = math.min(settings.AcidMaxTime, settings.AcidBaseTime + settings.AcidTimePerOre * batch.Count)
	local name = batch.Owner.DisplayName

	activeAcid += 1
	setEmitter(bubbles, true)
	tweenColor(liquid, batch.Color) -- Säure färbt sich nach der neuesten Ladung
	local row = acidBoard.AddRow()
	local ok, err = pcall(runTimer, duration, function(alpha)
		row.SetProgress(alpha)
		row.SetText(`{name}: {batch.Count} Erze lösen sich auf … {math.floor(alpha * 100)} %`)
	end)
	row.Remove()
	activeAcid -= 1
	if activeAcid == 0 then
		setEmitter(bubbles, false)
		tweenColor(liquid, ACID_COLOR)
	end
	if not ok then
		error(err)
	end
end

-- Schritt 2: Erzlösung fließt durchs Rohr zur Raffinerie
local function transfer(batch: Batch)
	local blob = Create("Part", {
		Name = "Erzloesung",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.3,
		CFrame = outlet.CFrame,
		Color = batch.Color,
		Material = Enum.Material.Neon,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = workspace,
	})
	local tween = TweenService:Create(blob, TweenInfo.new(Config.Processing.TransferTime, Enum.EasingStyle.Sine), {
		CFrame = inlet.CFrame,
	})
	tween:Play()
	tween.Completed:Wait()
	blob:Destroy()
end

-- Schritt 3: Raffinerie verarbeitet (parallel für alle Ladungen) und zahlt aus
local function refine(batch: Batch)
	local name = batch.Owner.DisplayName
	activeRefine += 1
	setEmitter(smoke, true)
	if lamp then
		lamp.Color = REFINERY_COLOR
	end
	local row = refineryBoard.AddRow()
	local ok, err = pcall(runTimer, Config.Processing.RefineTime, function(alpha)
		row.SetProgress(alpha)
		row.SetText(`{name}: raffiniert … {math.floor(alpha * 100)} %`)
	end)
	activeRefine -= 1
	if activeRefine == 0 then
		setEmitter(smoke, false)
		if lamp then
			lamp.Color = LAMP_OFF
		end
	end
	if not ok then
		row.Remove()
		error(err)
	end

	local payout = math.floor(batch.Value * Config.Processing.PayoutMultiplier)
	if batch.Owner.Parent == Players then -- Besitzer noch im Spiel?
		PlayerDataService.AddCash(batch.Owner, payout)
		Remotes.Notify:FireClient(batch.Owner, `+{Config.FormatCash(payout)} verdient!`, "Cash")
	end
	if coins then
		coins:Emit(30)
	end
	row.SetProgress(1)
	row.SetText(`✔ {name}: +{Config.FormatCash(payout)}`)
	task.delay(2, row.Remove)
end

-- Rohr + Raffinerie; zählt die Ladung danach in jedem Fall aus der Kette heraus
local function finishBatch(batch: Batch)
	local ok, err = pcall(function()
		transfer(batch)
		refine(batch)
	end)
	if not ok then
		warn("[Processing] Fehler:", err)
	end
	local owner = batch.Owner
	if pendingCount[owner] then
		pendingCount[owner] = math.max(pendingCount[owner] - 1, 0)
	end
end

-- Arbeitet die Ladungen EINES Spielers nacheinander ab (andere Spieler laufen parallel)
local function runPlayerWorker(player: Player)
	activeWorkers[player] = true
	while true do
		local queue = playerQueues[player]
		local batch = queue and table.remove(queue, 1)
		if not batch then
			break
		end
		local ok, err = pcall(dissolve, batch)
		if not ok then
			warn("[Processing] Fehler beim Auflösen:", err)
		end
		task.spawn(finishBatch, batch) -- Kanister ist sofort frei für die nächste Ladung
	end
	activeWorkers[player] = nil
end

-- ── Einfüllen ───────────────────────────────────────────────────

local function onDeposit(player: Player)
	if not PlayerDataService.GetData(player) then
		return
	end
	if PlayerDataService.GetOreCount(player) == 0 then
		Remotes.Notify:FireClient(player, "Du hast keine Erze dabei – ab in die Höhle!", "Error")
		return
	end
	if (pendingCount[player] or 0) >= Config.Processing.MaxBatchesPerPlayer then
		Remotes.Notify:FireClient(player, "Du hast schon genug Ladungen in der Verarbeitung – warte kurz.", "Error")
		return
	end

	local ores, count = PlayerDataService.TakeAllOres(player)
	local value, bestOre = 0, nil
	for oreId, amount in ores do
		local ore = Config.Ores[oreId]
		if ore then
			value += ore.Value * amount
			if not bestOre or ore.Value > bestOre.Value then
				bestOre = ore
			end
		end
	end

	pendingCount[player] = (pendingCount[player] or 0) + 1
	playerQueues[player] = playerQueues[player] or {}
	table.insert(playerQueues[player], {
		Owner = player,
		Count = count,
		Value = value,
		Color = if bestOre then bestOre.Color else ACID_COLOR,
	})
	if not activeWorkers[player] then
		task.spawn(runPlayerWorker, player)
	end

	throwChunks(player, ores)
	local payout = math.floor(value * Config.Processing.PayoutMultiplier)
	Remotes.Notify:FireClient(player, `{count} Erze eingefüllt (Wert {Config.FormatCash(payout)}) – wird aufgelöst …`, "Success")
end

function ProcessingService.Init()
	local base = workspace:FindFirstChild("Base")
	canister = base and base:FindFirstChild("AcidCanister")
	local refinery = base and base:FindFirstChild("Refinery")
	if not canister or not refinery then
		warn("[Processing] Workspace.Base.AcidCanister oder .Refinery fehlt – Verarbeitung deaktiviert.")
		return
	end

	local tank = canister:FindFirstChild("Tank") or canister.PrimaryPart or canister:FindFirstChildWhichIsA("BasePart", true)
	liquid = canister:FindFirstChild("Liquid")
	outlet = canister:FindFirstChild("Outlet") or tank
	local body = refinery:FindFirstChild("Body") or refinery.PrimaryPart or refinery:FindFirstChildWhichIsA("BasePart", true)
	inlet = refinery:FindFirstChild("Inlet") or body
	lamp = refinery:FindFirstChild("Lamp")

	-- Partikel (Zylinder sind um 90° gedreht → "Right" zeigt bei ihnen nach oben)
	if liquid then
		bubbles = Create("ParticleEmitter", {
			Name = "Bubbles",
			Enabled = false,
			Rate = 25,
			EmissionDirection = Enum.NormalId.Right,
			Lifetime = NumberRange.new(0.8, 1.4),
			Speed = NumberRange.new(2, 4),
			Size = NumberSequence.new(0.35, 0.1),
			Transparency = NumberSequence.new(0.2, 1),
			LightEmission = 0.8,
			Color = ColorSequence.new(Color3.fromRGB(200, 255, 170)),
			Parent = liquid,
		})
	end
	local chimney = refinery:FindFirstChild("Chimney")
	if chimney then
		smoke = Create("ParticleEmitter", {
			Name = "Smoke",
			Enabled = false,
			Rate = 8,
			EmissionDirection = Enum.NormalId.Right,
			Lifetime = NumberRange.new(2, 3),
			Speed = NumberRange.new(4, 6),
			Size = NumberSequence.new(1, 3),
			Transparency = NumberSequence.new(0.3, 1),
			Color = ColorSequence.new(Color3.fromRGB(150, 150, 155)),
			Parent = chimney,
		})
	end
	coins = Create("ParticleEmitter", {
		Name = "Coins",
		Rate = 0,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(0.8, 1.2),
		Speed = NumberRange.new(10, 16),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, -25, 0),
		Size = NumberSequence.new(0.5, 0),
		LightEmission = 1,
		Color = ColorSequence.new(REFINERY_COLOR),
		Parent = refinery:FindFirstChild("Output") or body,
	})

	acidBoard = createStatusBoard(tank, "🧪 Säurekanister", 6, ACID_COLOR, "Bereit – Erze hier einfüllen")
	refineryBoard = createStatusBoard(body, "⚙ Raffinerie", 10.5, REFINERY_COLOR, "Wartet auf Erzlösung …")

	local prompt = Create("ProximityPrompt", {
		Name = "DepositPrompt",
		ActionText = "Erze einfüllen",
		ObjectText = "Säurekanister",
		HoldDuration = 0.3,
		MaxActivationDistance = Config.Processing.PromptDistance,
		RequiresLineOfSight = false,
		Parent = tank,
	})
	prompt.Triggered:Connect(onDeposit)

	-- Wer geht, dessen wartende Ladungen verfallen
	Players.PlayerRemoving:Connect(function(player)
		local queue = playerQueues[player]
		if queue then
			table.clear(queue)
		end
		playerQueues[player] = nil
		pendingCount[player] = nil
	end)
end

return ProcessingService
