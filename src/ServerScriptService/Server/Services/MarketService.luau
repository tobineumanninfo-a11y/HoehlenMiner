-- MarketService (ModuleScript) · ServerScriptService/Server/Services
-- Marktstände auf dem Marktplatz (Workspace.Scenery/MarketStall, Attribut "MarketOffer", gebaut vom MapBuilder):
--   Speed / Mining / Cash → zeitlich begrenzter Boost aus Config.Boosts (nochmal kaufen verlängert die Zeit)
--   Sell                  → alle getragenen Erze sofort verkaufen (Config.Market.SellRate des Raffinerie-Werts)
-- Boosts stehen in data.Boosts als Ablaufzeit (os.time); Config.GetDerivedStats rechnet sie in die Werte ein.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ShopService = require(script.Parent:WaitForChild("ShopService"))

local MarketService = {}

local expiryThreads: { [Player]: { [string]: thread } } = {}
local lastUse: { [Player]: number } = {}

local function notify(player: Player, text: string, kind: string)
	Remotes.Notify:FireClient(player, text, kind)
end

local function formatMinutes(seconds: number): string
	local minutes = math.floor(seconds / 60)
	return if minutes >= 1 then `{minutes} Min.` else `{seconds} s`
end

-- Werte neu an Client & Charakter geben (Laufgeschwindigkeit, Abbau-Tempo)
local function refresh(player: Player)
	if player.Parent ~= Players then
		return
	end
	PlayerDataService.Sync(player)
	ShopService.ApplyStats(player)
end

-- Beim Ablauf eines Boosts die Werte zurücksetzen
local function scheduleExpiry(player: Player, boostId: string, expiresAt: number)
	local threads = expiryThreads[player]
	if not threads then
		threads = {}
		expiryThreads[player] = threads
	end
	if threads[boostId] then
		task.cancel(threads[boostId])
	end
	threads[boostId] = task.delay(math.max(0, expiresAt - os.time()) + 0.5, function()
		threads[boostId] = nil
		local data = PlayerDataService.GetData(player)
		if not data or Config.IsBoostActive(data.Boosts, boostId) then
			return
		end
		data.Boosts[boostId] = nil
		refresh(player)
		local boost = Config.Boosts[boostId]
		notify(player, `{boost.Icon} {boost.DisplayName} ist abgelaufen.`, "Info")
	end)
end

local function buyBoost(player: Player, boostId: string)
	local data = PlayerDataService.GetData(player)
	local boost = Config.Boosts[boostId]
	if not data or not boost then
		return
	end
	data.Boosts = data.Boosts or {}
	local now = os.time()
	local current = math.max(data.Boosts[boostId] or 0, now)
	local left = current - now
	if left + boost.Duration > Config.Market.MaxBoostTime then
		notify(player, `{boost.Icon} Du hast schon {formatMinutes(left)} {boost.DisplayName} – mehr geht gerade nicht.`, "Error")
		return
	end
	if not PlayerDataService.SpendCash(player, boost.Price) then
		notify(player, `Nicht genug Geld – {boost.DisplayName} kostet {Config.FormatCash(boost.Price)}.`, "Error")
		return
	end
	data.Boosts[boostId] = current + boost.Duration
	refresh(player)
	scheduleExpiry(player, boostId, data.Boosts[boostId])
	if left > 0 then
		notify(player, `{boost.Icon} {boost.DisplayName} verlängert – noch {formatMinutes(left + boost.Duration)}!`, "Success")
	else
		notify(player, `{boost.Icon} {boost.DisplayName}: {boost.Description} für {formatMinutes(boost.Duration)}!`, "Success")
	end
end

local function sellOres(player: Player)
	if PlayerDataService.GetOreCount(player) == 0 then
		notify(player, "Du hast keine Erze dabei – ab in die Höhle!", "Error")
		return
	end
	local ores, count = PlayerDataService.TakeAllOres(player)
	local value = 0
	for oreId, amount in ores do
		local ore = Config.Ores[oreId]
		if ore then
			value += ore.Value * amount
		end
	end
	local payout = math.max(1, math.floor(value * Config.Processing.PayoutMultiplier * Config.Market.SellRate))
	PlayerDataService.AddCash(player, payout)
	notify(player, `💎 {count} Erze verkauft: +{Config.FormatCash(payout)}`, "Cash")
end

-- ── Stände einrichten ───────────────────────────────────────────

local function offerTexts(offer: string)
	if offer == "Sell" then
		local percent = math.floor(Config.Market.SellRate * 100)
		return "Erze verkaufen", "Kristall-Markt", "💎 Erze sofort verkaufen", `{percent} % vom Wert · kein Warten`, "ohne Pet-Bonus"
	end
	local boost = Config.Boosts[offer]
	return "Kaufen", `{boost.Icon} {boost.DisplayName} · {Config.FormatCash(boost.Price)}`, `{boost.Icon} {boost.DisplayName}`,
		`{boost.Description} · {formatMinutes(boost.Duration)}`, Config.FormatCash(boost.Price)
end

local function setupStall(stall: Model)
	local offer = stall:GetAttribute("MarketOffer")
	if offer ~= "Sell" and not Config.Boosts[offer] then
		return
	end
	local counter = stall:FindFirstChild("CounterTop", true)
	local sign = stall:FindFirstChild("Sign", true)
	if not counter or not sign then
		warn(`[Market] {stall:GetFullName()}: CounterTop oder Sign fehlt.`)
		return
	end
	local action, objectText, title, line, price = offerTexts(offer)

	-- Angebotstafel über dem Stand
	Create("BillboardGui", {
		Name = "Offer",
		Size = UDim2.fromOffset(230, 78),
		StudsOffset = Vector3.new(0, 3.2, 0),
		MaxDistance = 70,
		LightInfluence = 0,
		Parent = sign,
	}, {
		Create("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(22, 24, 30),
			BackgroundTransparency = 0.15,
		}, {
			Create("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Create("UIStroke", { Color = Color3.fromRGB(255, 205, 60), Thickness = 2 }),
			Create("TextLabel", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = Color3.new(1, 1, 1), Text = title }),
			Create("TextLabel", { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Color3.fromRGB(200, 205, 215), Text = line }),
			Create("TextLabel", { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 18, TextColor3 = Color3.fromRGB(255, 205, 60), Text = price }),
		}),
	})

	local prompt = Create("ProximityPrompt", {
		Name = "MarketPrompt",
		ActionText = action,
		ObjectText = objectText,
		HoldDuration = 0.4,
		MaxActivationDistance = Config.Market.PromptDistance,
		RequiresLineOfSight = false,
		Parent = counter,
	})
	prompt.Triggered:Connect(function(player)
		local now = os.clock()
		if now - (lastUse[player] or 0) < 0.5 then
			return
		end
		lastUse[player] = now
		if offer == "Sell" then
			sellOres(player)
		else
			buyBoost(player, offer)
		end
	end)
end

function MarketService.Init()
	local scenery = workspace:FindFirstChild("Scenery")
	-- Die Marktstände wurden vom Platz entfernt; falls wieder welche gebaut werden, bekommen sie hier ihre Prompts
	for _, child in (scenery and scenery:GetChildren() or {}) do
		if child:IsA("Model") and child:GetAttribute("MarketOffer") then
			setupStall(child)
		end
	end

	-- Noch laufende Boosts nach dem Beitreten weiter überwachen, abgelaufene entfernen
	PlayerDataService.OnPlayerLoaded(function(player, data)
		data.Boosts = data.Boosts or {}
		local now = os.time()
		for boostId, expiresAt in data.Boosts do
			if Config.Boosts[boostId] and type(expiresAt) == "number" and expiresAt > now then
				scheduleExpiry(player, boostId, expiresAt)
			else
				data.Boosts[boostId] = nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, thread in expiryThreads[player] or {} do
			task.cancel(thread)
		end
		expiryThreads[player] = nil
		lastUse[player] = nil
	end)
end

return MarketService
