-- RobuxShopController (LocalScript) · StarterPlayerScripts/Client
-- Das "Geschäft"-Fenster (Button "🛒 Shop" über dem Teleport-Button):
-- Vorgestellt (Ei), Geld-Pakete, Spielpässe, Gratis-Pet. Inhalt kommt aus ReplicatedStorage.Shared.RobuxShop.
-- Der Client öffnet nur den Roblox-Kaufdialog; vergeben wird auf dem Server (RobuxShopService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Create = require(Shared:WaitForChild("Create"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local RobuxShop = require(Shared:WaitForChild("RobuxShop"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local petModels = ReplicatedStorage:WaitForChild("PetModels", 10)

local PET_NAMES = { Cat = "Katze", Dog = "Hund", Frog = "Frosch", Bunny = "Hase", Cow = "Kuh", Ostrich = "Strauß" }
local EGG_NAMES = { ["Starter Egg"] = "Starter-Ei", ["Rare Egg"] = "Seltenes Ei" }

local C = {
	Body = Color3.fromRGB(28, 30, 40),
	Card = Color3.fromRGB(40, 43, 56),
	Text = Color3.fromRGB(245, 245, 250),
	Muted = Color3.fromRGB(170, 175, 190),
	Orange1 = Color3.fromRGB(255, 176, 50),
	Orange2 = Color3.fromRGB(240, 105, 30),
	Buy = Color3.fromRGB(70, 200, 90),
	BuyDark = Color3.fromRGB(40, 140, 60),
	Soon = Color3.fromRGB(95, 98, 110),
	Close = Color3.fromRGB(230, 60, 60),
	Cash1 = Color3.fromRGB(60, 190, 95),
	Cash2 = Color3.fromRGB(25, 110, 60),
	Pass1 = Color3.fromRGB(165, 95, 255),
	Pass2 = Color3.fromRGB(85, 40, 160),
	Free1 = Color3.fromRGB(70, 190, 255),
	Free2 = Color3.fromRGB(30, 95, 190),
	Ribbon = Color3.fromRGB(255, 70, 90),
}

-- ── Hilfen ──────────────────────────────────────────────────────────────

local function corner(radius: number)
	return Create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function gradient(top: Color3, bottom: Color3)
	return Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) })
end

local function stroke(color: Color3, thickness: number)
	return Create("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function textStroke()
	return Create("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.3 })
end

local function label(props)
	local l = Create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.Text,
		TextScaled = true,
	})
	for key, value in props do
		if key ~= "Stroke" then
			l[key] = value
		end
	end
	if props.Stroke ~= false then
		textStroke().Parent = l
	end
	return l
end

-- Grüner Kaufen-Knopf; gibt den Button zurück
local function buyButton(parent: Instance, text: string, props)
	local b = Create("TextButton", {
		Name = "Buy",
		BackgroundColor3 = C.Buy,
		AutoButtonColor = true,
		Font = Enum.Font.FredokaOne,
		TextScaled = true,
		TextColor3 = C.Text,
		Text = text,
		Parent = parent,
	}, {
		corner(10),
		stroke(C.BuyDark, 3),
		textStroke(),
		Create("UIPadding", { PaddingTop = UDim.new(0.18, 0), PaddingBottom = UDim.new(0.18, 0), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	})
	for key, value in props do
		b[key] = value
	end
	return b
end

-- Pet-Modell in einem ViewportFrame (dreht sich langsam)
local spinning: { { Model: Model, Base: CFrame } } = {}
local function petViewport(parent: Instance, petName: string, props)
	local vp = Create("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1),
		Parent = parent,
	})
	for key, value in props do
		vp[key] = value
	end
	local template = petModels and petModels:FindFirstChild(petName)
	if not template then
		return vp
	end
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	local cf, size = model:GetBoundingBox()
	local base = CFrame.new(-cf.Position) -- Mitte auf (0,0,0)
	model:PivotTo(base) -- Pet-Modelle schauen nach -Z, also zur Kamera
	model.Parent = vp
	local camera = Create("Camera", { FieldOfView = 40, Parent = vp })
	-- so nah, dass das Pet die Kachel fast füllt (FieldOfView 40 → Höhe * 1.37 passt genau)
	local distance = math.max(size.Y, size.X, size.Z * 0.8) * 1.45
	camera.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.1, -distance), Vector3.zero)
	vp.CurrentCamera = camera
	table.insert(spinning, { Model = model, Base = base })
	return vp
end

-- ── Fenster ─────────────────────────────────────────────────────────────

local gui = Create("ScreenGui", {
	Name = "RobuxShop",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 5,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local openButton = Create("TextButton", {
	Name = "ShopButton",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, -108),
	Size = UDim2.fromOffset(140, 44),
	BackgroundColor3 = C.Orange2,
	Font = Enum.Font.FredokaOne,
	TextSize = 20,
	TextColor3 = C.Text,
	Text = "🛒 Shop",
	Parent = gui,
}, {
	corner(10),
	gradient(C.Orange1, C.Orange2),
	stroke(Color3.fromRGB(150, 60, 10), 2),
	textStroke(),
})

local window = Create("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.86, 0.84),
	BackgroundColor3 = C.Body,
	Visible = false,
	Parent = gui,
}, {
	corner(18),
	stroke(Color3.fromRGB(15, 15, 20), 4),
	Create("UISizeConstraint", { MaxSize = Vector2.new(860, 600) }),
})
local windowScale = Create("UIScale", { Scale = 1, Parent = window })

-- Kopfzeile (orange)
local header = Create("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = C.Orange1,
	Parent = window,
}, {
	corner(18),
	gradient(C.Orange1, C.Orange2),
})
-- untere Ecken der Kopfzeile gerade machen
Create("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundColor3 = C.Orange2,
	BorderSizePixel = 0,
	Parent = header,
})
label({
	Position = UDim2.fromOffset(20, 10),
	Size = UDim2.new(1, -110, 0, 44),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "🛒 Geschäft",
	ZIndex = 2,
	Parent = header,
})
local closeButton = Create("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(48, 48),
	BackgroundColor3 = C.Close,
	Font = Enum.Font.FredokaOne,
	TextSize = 30,
	TextColor3 = C.Text,
	Text = "X",
	ZIndex = 2,
	Parent = header,
}, {
	corner(12),
	stroke(Color3.fromRGB(130, 20, 20), 3),
	textStroke(),
})

local statusLabel = label({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -6),
	Size = UDim2.new(1, -40, 0, 22),
	TextColor3 = C.Orange1,
	Text = "",
	ZIndex = 3,
	Parent = window,
})

local body = Create("ScrollingFrame", {
	Name = "Body",
	Position = UDim2.fromOffset(0, 64),
	Size = UDim2.new(1, 0, 1, -64),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	ScrollBarImageColor3 = C.Orange1,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	Parent = window,
}, {
	Create("UIPadding", {
		PaddingLeft = UDim.new(0, 18),
		PaddingRight = UDim.new(0, 22),
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 34),
	}),
	Create("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local statusToken = 0
local function setStatus(text: string)
	statusToken += 1
	local token = statusToken
	statusLabel.Text = text
	task.delay(3, function()
		if token == statusToken then
			statusLabel.Text = ""
		end
	end)
end

-- Abschnitts-Überschrift als Pille
local function section(text: string, color: Color3)
	local pill = Create("Frame", {
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = color,
		LayoutOrder = nextOrder(),
		Parent = body,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
		stroke(color:Lerp(Color3.new(0, 0, 0), 0.4), 3),
	})
	label({
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 26,
		Text = text,
		Parent = pill,
	})
end

local function promptProduct(product)
	if product.ProductId == 0 then
		setStatus("Bald verfügbar!")
		return
	end
	MarketplaceService:PromptProductPurchase(player, product.ProductId)
end

-- ── 1) Vorgestellt: Ei ────────────────────────────────────────────────

section("⭐ Vorgestellt", C.Orange2)
do
	local eggName = RobuxShop.FeaturedEgg
	local egg = PetConfig.Eggs[eggName]
	local eggColor = egg and egg.Color or Color3.fromRGB(120, 170, 255)
	local card = Create("Frame", {
		Name = "FeaturedEgg",
		Size = UDim2.new(1, 0, 0, 250),
		BackgroundColor3 = eggColor,
		LayoutOrder = nextOrder(),
		Parent = body,
	}, {
		corner(16),
		gradient(eggColor, eggColor:Lerp(Color3.new(0, 0, 0.15), 0.6)),
		stroke(eggColor:Lerp(Color3.new(0, 0, 0), 0.5), 4),
	})
	label({
		Position = UDim2.fromOffset(18, 12),
		Size = UDim2.new(0.6, 0, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = `🥚 {EGG_NAMES[eggName] or eggName}`,
		Parent = card,
	})
	-- "Neu!"-Schild
	Create("Frame", {
		Position = UDim2.new(0, 18, 0, 56),
		Size = UDim2.fromOffset(70, 26),
		BackgroundColor3 = C.Ribbon,
		Rotation = -4,
		Parent = card,
	}, {
		corner(8),
		label({ Size = UDim2.fromScale(1, 1), Text = "Neu!" }),
	})
	label({
		Position = UDim2.fromOffset(100, 56),
		Size = UDim2.new(0.55, -100, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(230, 240, 255),
		Text = "Sofort öffnen – egal wo du bist!",
		Parent = card,
	})

	-- Pet-Kacheln mit Chancen
	local tiles = Create("Frame", {
		Position = UDim2.fromOffset(18, 92),
		Size = UDim2.new(0.7, -36, 0, 142),
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for index, entry in (egg and egg.Chances or {}) do
		local pet = PetConfig.Pets[entry.Pet]
		local rarityColor = pet and PetConfig.RarityColors[pet.Rarity] or C.Muted
		local tile = Create("Frame", {
			Size = UDim2.new(1 / 3, -7, 1, 0),
			BackgroundColor3 = Color3.fromRGB(20, 25, 45),
			BackgroundTransparency = 0.35,
			LayoutOrder = index,
			Parent = tiles,
		}, {
			corner(12),
			stroke(rarityColor, 3),
		})
		petViewport(tile, entry.Pet, { Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -54) })
		label({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 4, 1, -24),
			Size = UDim2.new(1, -8, 0, 24),
			TextColor3 = rarityColor,
			Text = PET_NAMES[entry.Pet] or entry.Pet,
			Parent = tile,
		})
		label({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 4, 1, -3),
			Size = UDim2.new(1, -8, 0, 20),
			Text = string.format("%g %%  ·  x%.1f", math.floor(PetConfig.GetChancePercent(eggName, entry.Pet) * 10 + 0.5) / 10, pet and pet.Multiplier or 1),
			Parent = tile,
		})
	end

	-- Kaufen-Knöpfe rechts
	local buttons = Create("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 92),
		Size = UDim2.new(0.3, -12, 0, 142),
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Create("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for index, product in RobuxShop.Products do
		if product.Kind == "Egg" and product.Egg == eggName then
			local b = buyButton(buttons, `x{product.Count} kaufen  R$ {product.Price}`, {
				Size = UDim2.new(1, 0, 0, 64),
				LayoutOrder = index,
			})
			b.Activated:Connect(function()
				promptProduct(product)
			end)
		end
	end
end

-- ── 2) Geld-Pakete ────────────────────────────────────────────────────

section("💵 Geld-Pakete", C.Cash2)
do
	-- Ersparnis: verglichen mit dem teuersten Preis pro Geld (= kleinstes Paket)
	local smallestRate = 0 -- Robux pro 1 Geld
	for _, product in RobuxShop.Products do
		if product.Kind == "Cash" then
			smallestRate = math.max(smallestRate, product.Price / product.Amount)
		end
	end

	local row = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 236),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = body,
	}, {
		Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local stacks = { "💵", "💵💵", "💰", "💰💎" }
	local count = 0
	for index, product in RobuxShop.Products do
		if product.Kind == "Cash" then
			count += 1
			local card = Create("Frame", {
				Size = UDim2.new(0.25, -9, 1, 0),
				BackgroundColor3 = C.Cash1,
				LayoutOrder = index,
				Parent = row,
			}, {
				corner(14),
				gradient(C.Cash1, C.Cash2),
				stroke(Color3.fromRGB(15, 70, 35), 3),
			})
			label({
				Position = UDim2.fromOffset(6, 32),
				Size = UDim2.new(1, -12, 0, 56),
				Text = stacks[count] or "💰",
				Stroke = false,
				Parent = card,
			})
			label({
				Position = UDim2.fromOffset(6, 90),
				Size = UDim2.new(1, -12, 0, 38),
				Text = `+{Config.FormatCash(product.Amount)}`,
				Parent = card,
			})
			-- Was das Paket zum Preis des kleinsten Pakets kosten würde → so viel spart man
			local normalPrice = math.floor(product.Amount * smallestRate + 0.5)
			local saved = normalPrice - product.Price
			if saved > 0 then
				local percent = math.floor(saved / normalPrice * 100 + 0.5)
				Create("Frame", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 132),
					Size = UDim2.new(1, -20, 0, 36),
					BackgroundColor3 = Color3.fromRGB(255, 215, 40),
					Parent = card,
				}, {
					corner(10),
					stroke(Color3.fromRGB(140, 90, 0), 2),
					label({
						Position = UDim2.fromScale(0.05, 0.04),
						Size = UDim2.fromScale(0.9, 0.56),
						TextColor3 = Color3.fromRGB(120, 40, 0),
						Text = `Spare {percent} %!`,
						Stroke = false,
					}),
					label({
						Position = UDim2.fromScale(0.05, 0.58),
						Size = UDim2.fromScale(0.9, 0.38),
						Font = Enum.Font.GothamBold,
						TextColor3 = Color3.fromRGB(110, 70, 10),
						RichText = true,
						Text = `statt <s>R$ {normalPrice}</s>`,
						Stroke = false,
					}),
				})
			else
				label({
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 138),
					Size = UDim2.new(1, -20, 0, 22),
					Font = Enum.Font.GothamBold,
					TextColor3 = Color3.fromRGB(210, 255, 220),
					Text = "Starter-Paket",
					Stroke = false,
					Parent = card,
				})
			end
			local b = buyButton(card, `R$ {product.Price}`, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -10),
				Size = UDim2.new(1, -20, 0, 48),
			})
			b.Activated:Connect(function()
				promptProduct(product)
			end)
			if product.Ribbon then
				Create("Frame", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, -6),
					Size = UDim2.new(0.9, 0, 0, 30),
					BackgroundColor3 = C.Ribbon,
					Parent = card,
				}, {
					corner(8),
					stroke(Color3.fromRGB(130, 20, 40), 2),
					label({
						Size = UDim2.fromScale(1, 1),
						Text = product.Ribbon,
					}),
				})
			end
		end
	end
end

-- ── 3) Spielpässe ─────────────────────────────────────────────────────

local passButtons: { { Pass: any, Button: TextButton } } = {}
section("🎟 Spielpässe", C.Pass2)
do
	-- je zwei Pässe pro Zeile (mehr Pässe → neue Zeile)
	local row = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = body,
	}, {
		Create("UIGridLayout", {
			CellSize = UDim2.new(0.5, -6, 0, 170),
			CellPadding = UDim2.fromOffset(12, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for index, pass in RobuxShop.GamePasses do
		local card = Create("Frame", {
			BackgroundColor3 = C.Pass1,
			LayoutOrder = index,
			Parent = row,
		}, {
			corner(14),
			gradient(C.Pass1, C.Pass2),
			stroke(Color3.fromRGB(50, 20, 100), 3),
		})
		label({
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.new(0.3, 0, 1, -28),
			Text = pass.Icon,
			Stroke = false,
			Parent = card,
		})
		label({
			Position = UDim2.new(0.33, 0, 0, 14),
			Size = UDim2.new(0.67, -14, 0, 40),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = pass.Name,
			Parent = card,
		})
		label({
			Position = UDim2.new(0.33, 0, 0, 56),
			Size = UDim2.new(0.67, -14, 0, 40),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			Font = Enum.Font.GothamBold,
			TextColor3 = Color3.fromRGB(230, 220, 255),
			Text = pass.Description,
			Stroke = false,
			Parent = card,
		})
		local b = buyButton(card, `R$ {pass.Price}`, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0.33, 0, 1, -12),
			Size = UDim2.new(0.67, -14, 0, 50),
		})
		b.Activated:Connect(function()
			local data = ClientState.Data
			if data and data.GamePasses and data.GamePasses[pass.Key] then
				return
			end
			if pass.GamePassId == 0 then
				setStatus("Bald verfügbar!")
				return
			end
			MarketplaceService:PromptGamePassPurchase(player, pass.GamePassId)
		end)
		table.insert(passButtons, { Pass = pass, Button = b })
	end
end

-- ── 4) Kostenloses Pet ────────────────────────────────────────────────

local freeButton: TextButton
section("🎁 Kostenloses Pet", C.Free2)
do
	local petName = RobuxShop.FreePet
	local card = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 150),
		BackgroundColor3 = C.Free1,
		LayoutOrder = nextOrder(),
		Parent = body,
	}, {
		corner(14),
		gradient(C.Free1, C.Free2),
		stroke(Color3.fromRGB(15, 50, 110), 3),
	})
	petViewport(card, petName, { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(0, 160, 1, -10) })
	label({
		Position = UDim2.fromOffset(180, 18),
		Size = UDim2.new(0.6, -180, 0, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = `Gratis {PET_NAMES[petName] or petName}!`,
		Parent = card,
	})
	local pet = PetConfig.Pets[petName]
	label({
		Position = UDim2.fromOffset(180, 66),
		Size = UDim2.new(0.6, -180, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(220, 240, 255),
		Text = `x{pet and pet.Multiplier or 1} Raffinerie-Bonus – einmal pro Spieler`,
		Stroke = false,
		Parent = card,
	})
	freeButton = buyButton(card, "Abholen!", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.new(0.3, 0, 0, 64),
	})
	freeButton.Activated:Connect(function()
		local data = ClientState.Data
		if data and data.FreePetClaimed then
			return
		end
		local ok, message = Remotes.ClaimFreePet:InvokeServer()
		setStatus(message or "")
		if ok then
			window.Visible = false -- damit man die Schlüpf-Animation sieht
		end
	end)
end

-- ── Zustand (gekaufte Pässe, Gratis-Pet) ──────────────────────────────

local function setDone(button: TextButton, text: string)
	button.Text = text
	button.BackgroundColor3 = C.Soon
	button.AutoButtonColor = false
	local s = button:FindFirstChildOfClass("UIStroke")
	if s and s.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
		s.Color = Color3.fromRGB(55, 58, 68)
	end
end

local function refresh(data)
	if not data then
		return
	end
	for _, entry in passButtons do
		if data.GamePasses and data.GamePasses[entry.Pass.Key] then
			setDone(entry.Button, "✔ Gekauft")
		end
	end
	if data.FreePetClaimed then
		setDone(freeButton, "✔ Abgeholt!")
	end
end
ClientState.Observe(refresh)

-- ── Öffnen / Schließen ─────────────────────────────────────────────────

local function setOpen(open: boolean)
	if open then
		window.Visible = true
		windowScale.Scale = 0.85
		TweenService:Create(windowScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	else
		window.Visible = false
	end
end

openButton.Activated:Connect(function()
	setOpen(not window.Visible)
end)
closeButton.Activated:Connect(function()
	setOpen(false)
end)

-- Pets in den Kacheln langsam drehen (nur solange das Fenster offen ist)
task.spawn(function()
	local angle = 0
	while true do
		local dt = task.wait(1 / 30)
		if window.Visible then
			angle += dt * 0.8
			for _, entry in spinning do
				entry.Model:PivotTo(CFrame.Angles(0, math.sin(angle) * 0.6, 0) * entry.Base)
			end
		end
	end
end)
