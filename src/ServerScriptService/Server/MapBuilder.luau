-- MapBuilder (ModuleScript) · ServerScriptService/Server
-- Baut eine Prototyp-Map, FALLS im Workspace noch keine existiert:
--   Workspace.World – Boden, Felsen & Höhleneingang
--   Workspace.Cave  – Eingangstunnel + 4 Zonen (Räume) mit Tunneln, Toren, Fackeln, Erz-Spawnpunkten
--   Workspace.Base  – Spawn, Shop, Egg-Shop, Infotafel
--   Workspace.Plots – 8 eingezäunte Grundstücke (je 4 links/rechts der Base), jedes mit
--                     eigener Säure-Maschine: Säurekanister → Rohr → Raffinerie
-- Eigene Map? Lege Modelle/Ordner mit denselben Namen in den Workspace – dann wird hier nichts gebaut.
-- Tipp: Play → im Explorer World, Cave & Base kopieren → Stop → einfügen. Dann kannst du alles frei bearbeiten.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local Create = require(Shared:WaitForChild("Create"))

local MapBuilder = {}

local rng = Random.new(1337) -- fester Seed → die Map sieht auf jedem Server gleich aus

local DOOR_WIDTH, DOOR_HEIGHT = 12, 14
local TUNNEL_WIDTH, TUNNEL_HEIGHT = 12, 12
local WALL = 2
local ENTRANCE_START = Vector3.new(0, 0, 50) -- Höhleneingang an der Oberfläche

-- Höhlenabschnitte (Index = ZoneId): Z = Innenkante Eingangswand, FloorY = Bodenhöhe
local CHAMBERS = {
-- Spawns ist für bis zu 8 Spieler gleichzeitig ausgelegt
	{ Z = 150, FloorY = -40, Width = 80, Length = 80, Height = 30, Spawns = 30, Color = Color3.fromRGB(92, 78, 66) },
	{ Z = 280, FloorY = -60, Width = 90, Length = 90, Height = 34, Spawns = 28, Color = Color3.fromRGB(74, 66, 86) },
	{ Z = 420, FloorY = -80, Width = 100, Length = 100, Height = 40, Spawns = 26, Color = Color3.fromRGB(62, 76, 70) },
	{ Z = 570, FloorY = -100, Width = 100, Length = 100, Height = 44, Spawns = 24, Color = Color3.fromRGB(66, 44, 40), Lava = true },
}

-- ── Bausteine ───────────────────────────────────────────────────

local function block(props)
	props.Anchored = true
	return Create("Part", props)
end

local function rock(parent, size: Vector3, cframe: CFrame, color: Color3)
	return block({ Size = size, CFrame = cframe, Color = color, Material = Enum.Material.Slate, Parent = parent })
end

local function randomRotation(): CFrame
	return CFrame.Angles(rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2))
end

local function addText(part: BasePart, face: Enum.NormalId, text: string, color: Color3)
	Create("SurfaceGui", {
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 0,
		Parent = part,
	}, {
		Create("TextLabel", {
			Name = "Info",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextColor3 = color,
			TextScaled = true,
			TextWrapped = true,
			Text = text,
		}, {
			Create("UIPadding", {
				PaddingLeft = UDim.new(0.05, 0),
				PaddingRight = UDim.new(0.05, 0),
				PaddingTop = UDim.new(0.08, 0),
				PaddingBottom = UDim.new(0.08, 0),
			}),
		}),
	})
end

local function torch(parent, position: Vector3, color: Color3)
	block({ Name = "Torch", Size = Vector3.new(0.5, 1.6, 0.5), CFrame = CFrame.new(position), Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood, CanCollide = false, Parent = parent })
	local flame = block({
		Name = "Flame",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 0.7,
		CFrame = CFrame.new(position + Vector3.new(0, 1.1, 0)),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	Create("PointLight", { Color = color, Range = 24, Brightness = 1.6, Parent = flame })
	Create("Fire", { Size = 2, Heat = 3, Color = color, SecondaryColor = Color3.fromRGB(255, 230, 150), Parent = flame })
end

local function ambientLight(parent, position: Vector3, color: Color3, range: number)
	local anchor = block({ Name = "AmbientLight", Size = Vector3.one, CFrame = CFrame.new(position), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = parent })
	Create("PointLight", { Color = color, Range = range, Brightness = 0.8, Parent = anchor })
end

-- ── Höhle ───────────────────────────────────────────────────────

-- Schräger, geschlossener Tunnel. Die Boden-Oberkante verläuft genau von startPos nach endPos.
local function buildTunnel(parent, startPos: Vector3, endPos: Vector3, color: Color3, lightColor: Color3)
	local offset = endPos - startPos
	local length = offset.Magnitude + 2 -- 2 Studs Überlappung am unteren Ende
	local cf = CFrame.lookAt(startPos, endPos) * CFrame.new(0, 0, -length / 2)
	rock(parent, Vector3.new(TUNNEL_WIDTH + 2, 1, length), cf * CFrame.new(0, -0.5, 0), color)
	rock(parent, Vector3.new(TUNNEL_WIDTH + 2, 1, length), cf * CFrame.new(0, TUNNEL_HEIGHT + 0.5, 0), color)
	for _, side in { -1, 1 } do
		rock(parent, Vector3.new(1, TUNNEL_HEIGHT + 2, length), cf * CFrame.new(side * (TUNNEL_WIDTH / 2 + 0.5), TUNNEL_HEIGHT / 2, 0), color)
	end
	for z = -length / 2 + 8, length / 2 - 8, 20 do
		for _, side in { -1, 1 } do
			torch(parent, (cf * CFrame.new(side * (TUNNEL_WIDTH / 2 - 0.4), 7, z)).Position, lightColor)
		end
	end
end

-- Geschlossener Raum mit Türöffnungen in der Vorder- (Eingang) und Rückwand (Ausgang)
local function buildChamber(parent, c, hasEntry: boolean, hasExit: boolean)
	local centerZ = c.Z + c.Length / 2
	local y = c.FloorY
	local fullWidth, fullLength = c.Width + WALL * 2, c.Length + WALL * 2
	rock(parent, Vector3.new(fullWidth, WALL, fullLength), CFrame.new(0, y - WALL / 2, centerZ), c.Color)
	rock(parent, Vector3.new(fullWidth, WALL, fullLength), CFrame.new(0, y + c.Height + WALL / 2, centerZ), c.Color)
	for _, side in { -1, 1 } do
		rock(parent, Vector3.new(WALL, c.Height, fullLength), CFrame.new(side * (c.Width / 2 + WALL / 2), y + c.Height / 2, centerZ), c.Color)
	end
	for _, wall in { { c.Z - WALL / 2, hasEntry }, { c.Z + c.Length + WALL / 2, hasExit } } do
		local z, hasDoor = wall[1], wall[2]
		if hasDoor then
			local sideWidth = (c.Width - DOOR_WIDTH) / 2
			for _, side in { -1, 1 } do
				rock(parent, Vector3.new(sideWidth, c.Height, WALL), CFrame.new(side * (DOOR_WIDTH / 2 + sideWidth / 2), y + c.Height / 2, z), c.Color)
			end
			rock(parent, Vector3.new(DOOR_WIDTH, c.Height - DOOR_HEIGHT, WALL), CFrame.new(0, y + DOOR_HEIGHT + (c.Height - DOOR_HEIGHT) / 2, z), c.Color)
		else
			rock(parent, Vector3.new(c.Width, c.Height, WALL), CFrame.new(0, y + c.Height / 2, z), c.Color)
		end
	end
end

-- Felsbrocken, Stalaktiten, Fackeln, Licht (und Lava in der tiefsten Zone)
local function decorateChamber(geometry, lights, c, zone)
	local centerZ = c.Z + c.Length / 2
	local darker = c.Color:Lerp(Color3.new(0, 0, 0), 0.25)

	for _ = 1, 16 do
		local size = rng:NextNumber(4, 9)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local position = Vector3.new(side * (c.Width / 2 - rng:NextNumber(0.5, 3)), c.FloorY + size * 0.25, rng:NextNumber(c.Z + 4, c.Z + c.Length - 4))
		rock(geometry, Vector3.new(size, size * rng:NextNumber(0.7, 1.3), size), CFrame.new(position) * randomRotation(), darker)
	end

	for _ = 1, 22 do
		local length = rng:NextNumber(3, 9)
		local top = Vector3.new(rng:NextNumber(-c.Width / 2 + 3, c.Width / 2 - 3), c.FloorY + c.Height, rng:NextNumber(c.Z + 3, c.Z + c.Length - 3))
		local spin = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		rock(geometry, Vector3.new(2, length * 0.6, 2), CFrame.new(top - Vector3.new(0, length * 0.3, 0)) * spin, darker)
		rock(geometry, Vector3.new(1, length * 0.4, 1), CFrame.new(top - Vector3.new(0, length * 0.8, 0)) * spin, darker)
	end

	for z = c.Z + 10, c.Z + c.Length - 10, 22 do
		for _, side in { -1, 1 } do
			torch(lights, Vector3.new(side * (c.Width / 2 - 0.5), c.FloorY + 11, z), zone.LightColor)
		end
	end
	for _, offset in { -0.25, 0.25 } do
		ambientLight(lights, Vector3.new(0, c.FloorY + c.Height - 3, centerZ + offset * c.Length), zone.LightColor, 55)
	end

	if c.Lava then
		for _, side in { -1, 1 } do
			local lava = block({
				Name = "Lava",
				Size = Vector3.new(5, 0.4, c.Length - 8),
				CFrame = CFrame.new(side * (c.Width / 2 - 2.5), c.FloorY + 0.2, centerZ),
				Color = Color3.fromRGB(255, 90, 20),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = geometry,
			})
			Create("PointLight", { Color = Color3.fromRGB(255, 100, 30), Range = 30, Brightness = 1.2, Parent = lava })
		end
	end
end

-- Unsichtbare Spawnpunkte für Erze (Abstand zu Wänden, Türen und untereinander)
local function placeSpawns(zoneFolder, c, zoneId: number)
	local folder = Create("Folder", { Name = "OreSpawns", Parent = zoneFolder })
	local placed = {}
	local attempts = 0
	while #placed < c.Spawns and attempts < 600 do
		attempts += 1
		local x = rng:NextNumber(-c.Width / 2 + 11, c.Width / 2 - 11)
		local z = rng:NextNumber(c.Z + 8, c.Z + c.Length - 8)
		local position = Vector3.new(x, c.FloorY, z)
		local valid = not (math.abs(x) < 10 and (z < c.Z + 14 or z > c.Z + c.Length - 14))
		for _, other in placed do
			if (other - position).Magnitude < 8 then
				valid = false
				break
			end
		end
		if valid then
			table.insert(placed, position)
			block({
				Name = "OreSpawn",
				Size = Vector3.one,
				CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0)),
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Attributes = { ZoneId = zoneId },
				Tags = { Config.Mining.SpawnTag },
				Parent = folder,
			})
		end
	end
end

-- Tor in der Eingangstür einer Zone (wird auf dem Client je nach Power geöffnet)
local function buildGate(zoneFolder, c, zoneId: number, zone)
	local gate = block({
		Name = "Gate",
		Size = Vector3.new(DOOR_WIDTH, DOOR_HEIGHT, 0.6),
		CFrame = CFrame.new(0, c.FloorY + DOOR_HEIGHT / 2, c.Z - WALL / 2),
		Color = Color3.fromRGB(255, 70, 70),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		Attributes = { ZoneId = zoneId, RequiredPower = zone.RequiredPower },
		Tags = { Config.Mining.GateTag },
		Parent = zoneFolder,
	})
	addText(gate, Enum.NormalId.Front, `🔒 Zone {zoneId}: {zone.Name}\nBenötigt Power {zone.RequiredPower}`, Color3.new(1, 1, 1))
end

local function buildCave()
	local cave = Create("Folder", { Name = "Cave" })
	local tunnels = Create("Folder", { Name = "Tunnels", Parent = cave })
	local zones = Create("Folder", { Name = "Zones", Parent = cave })

	local first = CHAMBERS[1]
	buildTunnel(tunnels, ENTRANCE_START, Vector3.new(0, first.FloorY, first.Z), Color3.fromRGB(96, 86, 76), Color3.fromRGB(255, 170, 90))

	for zoneId, c in CHAMBERS do
		local zone = Config.Zones[zoneId]
		local nextChamber = CHAMBERS[zoneId + 1]
		local zoneFolder = Create("Folder", { Name = `Zone{zoneId}`, Attributes = { ZoneId = zoneId, ZoneName = zone.Name }, Parent = zones })
		local geometry = Create("Folder", { Name = "Geometry", Parent = zoneFolder })
		local lights = Create("Folder", { Name = "Lights", Parent = zoneFolder })

		buildChamber(geometry, c, true, nextChamber ~= nil)
		decorateChamber(geometry, lights, c, zone)
		placeSpawns(zoneFolder, c, zoneId)
		if zone.RequiredPower > 0 then
			buildGate(zoneFolder, c, zoneId, zone)
		end
		if nextChamber then
			buildTunnel(tunnels, Vector3.new(0, c.FloorY, c.Z + c.Length), Vector3.new(0, nextChamber.FloorY, nextChamber.Z), c.Color, zone.LightColor)
		end
	end
	cave.Parent = workspace
end

-- ── Oberfläche ──────────────────────────────────────────────────

local function buildWorld()
	-- Die Standard-Baseplate würde den Höhleneingang blockieren (nur in dieser Spielsitzung entfernt)
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	local world = Create("Folder", { Name = "World" })
	local grass = Color3.fromRGB(84, 132, 60)
	local function ground(x1: number, x2: number, z1: number, z2: number)
		block({ Name = "Ground", Size = Vector3.new(x2 - x1, 4, z2 - z1), CFrame = CFrame.new((x1 + x2) / 2, -2, (z1 + z2) / 2), Color = grass, Material = Enum.Material.Grass, Parent = world })
	end
	-- Boden mit Loch, wo der Tunnel in die Erde führt
	local first = CHAMBERS[1]
	local slope = (ENTRANCE_START.Y - first.FloorY) / (first.Z - ENTRANCE_START.Z)
	local holeEnd = math.ceil(ENTRANCE_START.Z + (TUNNEL_HEIGHT + 2) / slope)
	local half = TUNNEL_WIDTH / 2 + 1
	ground(-300, -half, -200, 700)
	ground(half, 300, -200, 700)
	ground(-half, half, -200, ENTRANCE_START.Z)
	ground(-half, half, holeEnd, 700)

	-- Felsen rund um den Eingang
	local mountain = Color3.fromRGB(105, 100, 92)
	for _ = 1, 14 do
		local size = rng:NextNumber(12, 22)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * (half + 1 + size * 0.9 + rng:NextNumber(0, 8))
		rock(world, Vector3.new(size, size * 0.8, size), CFrame.new(x, size * 0.15, rng:NextNumber(40, 120)) * randomRotation(), mountain)
	end

	-- Torbogen mit Schild
	local wood = Color3.fromRGB(110, 78, 48)
	for _, side in { -1, 1 } do
		block({ Name = "Pillar", Size = Vector3.new(2, 16, 2), CFrame = CFrame.new(side * (half + 1), 8, ENTRANCE_START.Z - 1), Color = wood, Material = Enum.Material.Wood, Parent = world })
		torch(world, Vector3.new(side * (half + 1), 12, ENTRANCE_START.Z - 2.2), Color3.fromRGB(255, 170, 90))
	end
	local sign = block({ Name = "CaveSign", Size = Vector3.new(18, 4, 1), CFrame = CFrame.new(0, 17, ENTRANCE_START.Z - 1), Color = wood, Material = Enum.Material.Wood, Parent = world })
	addText(sign, Enum.NormalId.Front, "⛏ KRISTALLHÖHLE ⛏", Color3.fromRGB(255, 220, 140))

	world.Parent = workspace
end

-- ── Base ────────────────────────────────────────────────────────

local METAL = Color3.fromRGB(150, 155, 165)
local DARK_METAL = Color3.fromRGB(55, 58, 66)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- dreht Zylinder (Achse X) senkrecht

local function buildAcidCanister(parent, position: Vector3)
	local model = Create("Model", { Name = "AcidCanister" })
	block({ Name = "Stand", Size = Vector3.new(11, 1.5, 11), CFrame = CFrame.new(position + Vector3.new(0, 0.75, 0)), Color = DARK_METAL, Material = Enum.Material.DiamondPlate, Parent = model })
	local tank = block({
		Name = "Tank",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(10, 8, 8),
		CFrame = CFrame.new(position + Vector3.new(0, 6.5, 0)) * UPRIGHT,
		Color = Color3.fromRGB(200, 255, 220),
		Material = Enum.Material.Glass,
		Transparency = 0.6,
		Parent = model,
	})
	block({
		Name = "Liquid",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7, 7.4, 7.4),
		CFrame = CFrame.new(position + Vector3.new(0, 5.1, 0)) * UPRIGHT,
		Color = Color3.fromRGB(120, 255, 90),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		Parent = model,
	})
	for _, height in { 1.8, 6.5, 11.2 } do
		block({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 8.6, 8.6), CFrame = CFrame.new(position + Vector3.new(0, height, 0)) * UPRIGHT, Color = METAL, Material = Enum.Material.Metal, Parent = model })
	end
	block({ Name = "Outlet", Size = Vector3.new(1, 2, 2), CFrame = CFrame.new(position + Vector3.new(4.5, 7.5, 0)), Color = METAL, Material = Enum.Material.Metal, Parent = model })
	model.PrimaryPart = tank
	model.Parent = parent
end

local function buildRefinery(parent, position: Vector3)
	local model = Create("Model", { Name = "Refinery" })
	local body = block({ Name = "Body", Size = Vector3.new(10, 9, 9), CFrame = CFrame.new(position + Vector3.new(0, 4.5, 0)), Color = Color3.fromRGB(60, 64, 72), Material = Enum.Material.DiamondPlate, Parent = model })
	block({ Name = "Stripe", Size = Vector3.new(10.2, 1, 9.2), CFrame = CFrame.new(position + Vector3.new(0, 2, 0)), Color = Color3.fromRGB(255, 190, 40), Material = Enum.Material.SmoothPlastic, Parent = model })
	block({ Name = "Lamp", Size = Vector3.new(4, 1.2, 0.4), CFrame = CFrame.new(position + Vector3.new(0, 6, -4.7)), Color = Color3.fromRGB(70, 70, 70), Material = Enum.Material.Neon, Parent = model })
	block({ Name = "Chimney", Shape = Enum.PartType.Cylinder, Size = Vector3.new(6, 2.4, 2.4), CFrame = CFrame.new(position + Vector3.new(2.5, 12, 2)) * UPRIGHT, Color = DARK_METAL, Material = Enum.Material.Metal, Parent = model })
	block({ Name = "Inlet", Size = Vector3.new(1, 2, 2), CFrame = CFrame.new(position + Vector3.new(-5.5, 7.5, 0)), Color = METAL, Material = Enum.Material.Metal, Parent = model })
	block({ Name = "Output", Size = Vector3.new(3, 0.4, 3), CFrame = CFrame.new(position + Vector3.new(-2, 9.2, -1.5)), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Neon, Parent = model })
	model.PrimaryPart = body
	model.Parent = parent
end

local function buildShop(parent, cframe: CFrame)
	local model = Create("Model", { Name = "ShopStand" })
	local wood = Color3.fromRGB(140, 95, 55)
	local counter = block({ Name = "Counter", Size = Vector3.new(12, 3.5, 3), CFrame = cframe * CFrame.new(0, 1.75, 0), Color = wood, Material = Enum.Material.Wood, Parent = model })
	block({ Name = "CounterTop", Size = Vector3.new(12.4, 0.4, 3.4), CFrame = cframe * CFrame.new(0, 3.7, 0), Color = wood:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood, Parent = model })
	for _, x in { -6, 6 } do
		block({ Name = "Post", Size = Vector3.new(0.6, 8, 0.6), CFrame = cframe * CFrame.new(x, 4, 1.5), Color = wood, Material = Enum.Material.Wood, Parent = model })
	end
	block({ Name = "Roof", Size = Vector3.new(14, 0.6, 6), CFrame = cframe * CFrame.new(0, 8.3, 0.5), Color = Color3.fromRGB(200, 60, 60), Material = Enum.Material.Fabric, Parent = model })
	local sign = block({ Name = "Sign", Size = Vector3.new(10, 2.5, 0.4), CFrame = cframe * CFrame.new(0, 9.9, -1), Color = Color3.fromRGB(35, 35, 40), Material = Enum.Material.SmoothPlastic, Parent = model })
	addText(sign, Enum.NormalId.Front, "⛏ SHOP", Color3.fromRGB(255, 205, 60))
	model.PrimaryPart = counter
	model.Parent = parent
end

-- Egg-Shop: Stand mit den Eiern aus der PetConfig auf der Theke (Prompt öffnet das Fenster im PetController)
local EGG_SHOP_CFRAME = CFrame.new(34, 1, -34) * CFrame.Angles(0, math.pi / 2, 0) -- Front zeigt zum Spawn

local function buildEggShop(parent, cframe: CFrame)
	local model = Create("Model", { Name = "EggShop" })
	local wood = Color3.fromRGB(125, 90, 150)
	local counter = block({ Name = "Counter", Size = Vector3.new(12, 3.5, 3), CFrame = cframe * CFrame.new(0, 1.75, 0), Color = wood, Material = Enum.Material.Wood, Parent = model })
	block({ Name = "CounterTop", Size = Vector3.new(12.4, 0.4, 3.4), CFrame = cframe * CFrame.new(0, 3.7, 0), Color = wood:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood, Parent = model })
	for _, x in { -6, 6 } do
		block({ Name = "Post", Size = Vector3.new(0.6, 8, 0.6), CFrame = cframe * CFrame.new(x, 4, 1.5), Color = wood, Material = Enum.Material.Wood, Parent = model })
	end
	block({ Name = "Roof", Size = Vector3.new(14, 0.6, 6), CFrame = cframe * CFrame.new(0, 8.3, 0.5), Color = Color3.fromRGB(90, 170, 255), Material = Enum.Material.Fabric, Parent = model })
	local sign = block({ Name = "Sign", Size = Vector3.new(10, 2.5, 0.4), CFrame = cframe * CFrame.new(0, 9.9, -1), Color = Color3.fromRGB(35, 35, 40), Material = Enum.Material.SmoothPlastic, Parent = model })
	addText(sign, Enum.NormalId.Front, "🥚 EGG SHOP", Color3.fromRGB(255, 230, 150))

	local eggs = {}
	for eggName, egg in PetConfig.Eggs do
		table.insert(eggs, { Name = eggName, Egg = egg })
	end
	table.sort(eggs, function(a, b)
		return a.Egg.LayoutOrder < b.Egg.LayoutOrder
	end)
	for index, entry in eggs do
		local x = ((#eggs + 1) / 2 - index) * 4 -- von vorne gesehen: erstes Ei links
		local eggPart = block({
			Name = entry.Name,
			Size = Vector3.new(1.6, 2.2, 1.6),
			CFrame = cframe * CFrame.new(x, 5, 0),
			Color = entry.Egg.Color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = model,
		})
		Create("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = eggPart })
		Create("BillboardGui", {
			Size = UDim2.fromOffset(130, 40),
			StudsOffset = Vector3.new(0, 2.1, 0),
			MaxDistance = 50,
			LightInfluence = 0,
			Parent = eggPart,
		}, {
			Create("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextScaled = true,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.3,
				Text = `{entry.Name}\n{Config.FormatCash(entry.Egg.Price)}`,
			}),
		})
	end

	Create("ProximityPrompt", {
		ActionText = "Egg-Shop öffnen",
		ObjectText = "Eier kaufen",
		HoldDuration = 0,
		MaxActivationDistance = 10,
		RequiresLineOfSight = false,
		Attributes = { OpensEggShop = true },
		Parent = counter,
	})
	model.PrimaryPart = counter
	model.Parent = parent
end

local function buildBase()
	local base = Create("Model", { Name = "Base" })
	local spawnPosition = Vector3.new(0, 1.5, -38)

	block({ Name = "Platform", Size = Vector3.new(90, 1, 70), CFrame = CFrame.new(0, 0.5, -15), Color = Color3.fromRGB(140, 138, 132), Material = Enum.Material.Concrete, Parent = base })
	block({ Name = "Path", Size = Vector3.new(10, 0.4, 30), CFrame = CFrame.new(0, 0.2, 35), Color = Color3.fromRGB(160, 140, 100), Material = Enum.Material.Ground, Parent = base })
	Create("SpawnLocation", {
		Name = "SpawnLocation",
		Anchored = true,
		Size = Vector3.new(14, 1, 14), -- groß genug für 8 Spieler gleichzeitig
		CFrame = CFrame.new(spawnPosition) * CFrame.Angles(0, math.pi, 0), -- Blick Richtung Höhle (+Z)
		Duration = 0,
		Color = Color3.fromRGB(90, 160, 255),
		Material = Enum.Material.SmoothPlastic,
		Parent = base,
	})

	-- Die Säure-Maschinen stehen jetzt auf den Grundstücken (siehe buildPlots)

	-- Shop (Front zeigt zum Spawn) & Infotafel
	buildShop(base, CFrame.new(-28, 1, -36) * CFrame.Angles(0, -math.pi / 2, 0))
	local boardCFrame = CFrame.lookAt(Vector3.new(18, 1, -36), Vector3.new(spawnPosition.X, 1, spawnPosition.Z))
	for _, x in { -4, 4 } do
		block({ Name = "BoardPost", Size = Vector3.new(0.5, 5, 0.5), CFrame = boardCFrame * CFrame.new(x, 2.5, 0.3), Color = DARK_METAL, Material = Enum.Material.Metal, Parent = base })
	end
	local board = block({ Name = "InfoBoard", Size = Vector3.new(10, 6, 0.4), CFrame = boardCFrame * CFrame.new(0, 6, 0), Color = Color3.fromRGB(40, 44, 52), Material = Enum.Material.SmoothPlastic, Parent = base })
	addText(board, Enum.NormalId.Front, "SO FUNKTIONIERT'S\n1. Erze in der Höhle abbauen\n2. Auf DEINEM Grundstück in den Säurekanister füllen\n3. Raffinerie zahlt Geld aus\n4. Im Shop upgraden", Color3.new(1, 1, 1))

	-- Laternen
	for _, position in { Vector3.new(-42, 1, -48), Vector3.new(42, 1, -48), Vector3.new(-42, 1, 18), Vector3.new(42, 1, 18) } do
		block({ Name = "LampPost", Size = Vector3.new(0.6, 10, 0.6), CFrame = CFrame.new(position + Vector3.new(0, 5, 0)), Color = DARK_METAL, Material = Enum.Material.Metal, Parent = base })
		local bulb = block({ Name = "Bulb", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.4, CFrame = CFrame.new(position + Vector3.new(0, 10.5, 0)), Color = Color3.fromRGB(255, 230, 170), Material = Enum.Material.Neon, Parent = base })
		Create("PointLight", { Range = 30, Brightness = 1.2, Color = Color3.fromRGB(255, 220, 160), Parent = bulb })
	end

	base.Parent = workspace
end

-- ── Grundstücke ──────────────────────────────────────────────────────────

local PLOT_WIDTH, PLOT_DEPTH = 40, 34 -- Breite (entlang der Front) × Tiefe
local PLOT_INNER_X = 56 -- Abstand der Grundstücks-Front von der Mitte (Base-Plattform endet bei 45)
local PLOT_ROWS_Z = { -96, -52, -8, 36 } -- je 4 Grundstücke links und rechts
local PLOT_COLORS = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(90, 160, 255),
	Color3.fromRGB(110, 220, 110),
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(200, 110, 255),
	Color3.fromRGB(255, 150, 60),
	Color3.fromRGB(70, 220, 220),
	Color3.fromRGB(255, 120, 200),
}
local FENCE_WOOD = Color3.fromRGB(150, 105, 60)
local ENTRANCE_WIDTH = 12

-- Zaun von a nach b (lokale Koordinaten, Boden-Oberkante y = 1)
local function fence(parent, a: Vector3, b: Vector3)
	local offset = b - a
	local length = offset.Magnitude
	local cf = CFrame.lookAt(a, b)
	local posts = math.max(1, math.floor(length / 4))
	for i = 0, posts do
		block({ Name = "FencePost", Size = Vector3.new(0.6, 3.6, 0.6), CFrame = cf * CFrame.new(0, 2.8, -length * i / posts), Color = FENCE_WOOD, Material = Enum.Material.Wood, Parent = parent })
	end
	for _, height in { 2.2, 3.8 } do
		block({ Name = "FenceRail", Size = Vector3.new(0.3, 0.5, length), CFrame = cf * CFrame.new(0, height, -length / 2), Color = FENCE_WOOD, Material = Enum.Material.Wood, Parent = parent })
	end
end

-- Ein Grundstück wird um den Ursprung gebaut (Front/Eingang zeigt nach -Z) und danach an seinen Platz gedreht
local function buildPlot(parent, index: number, targetCFrame: CFrame)
	local accent = PLOT_COLORS[(index - 1) % #PLOT_COLORS + 1]
	local plot = Create("Model", { Name = `Plot{index}`, Attributes = { PlotIndex = index } })
	local halfW, halfD = PLOT_WIDTH / 2, PLOT_DEPTH / 2

	local floor = block({ Name = "Floor", Size = Vector3.new(PLOT_WIDTH, 1, PLOT_DEPTH), CFrame = CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(118, 160, 84), Material = Enum.Material.Grass, Parent = plot })
	-- farbiger Rand in der Farbe des Grundstücks
	for _, edge in { { 0, -halfD + 0.5, PLOT_WIDTH, 1 }, { 0, halfD - 0.5, PLOT_WIDTH, 1 }, { -halfW + 0.5, 0, 1, PLOT_DEPTH }, { halfW - 0.5, 0, 1, PLOT_DEPTH } } do
		block({ Name = "Border", Size = Vector3.new(edge[3], 0.2, edge[4]), CFrame = CFrame.new(edge[1], 1.1, edge[2]), Color = accent, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = plot })
	end

	-- Zaun rundum, vorne mit Eingang
	local fences = Create("Folder", { Name = "Fence", Parent = plot })
	local gap = ENTRANCE_WIDTH / 2
	fence(fences, Vector3.new(-halfW, 0, -halfD), Vector3.new(-gap, 0, -halfD))
	fence(fences, Vector3.new(gap, 0, -halfD), Vector3.new(halfW, 0, -halfD))
	fence(fences, Vector3.new(-halfW, 0, halfD), Vector3.new(halfW, 0, halfD))
	fence(fences, Vector3.new(-halfW, 0, -halfD), Vector3.new(-halfW, 0, halfD))
	fence(fences, Vector3.new(halfW, 0, -halfD), Vector3.new(halfW, 0, halfD))

	-- Eingangstor mit Namensschild (PlotService schreibt den Besitzer hinein)
	for _, side in { -1, 1 } do
		block({ Name = "GatePillar", Size = Vector3.new(1.2, 10, 1.2), CFrame = CFrame.new(side * (gap + 0.6), 6, -halfD), Color = accent, Material = Enum.Material.SmoothPlastic, Parent = plot })
	end
	local sign = block({ Name = "OwnerSign", Size = Vector3.new(ENTRANCE_WIDTH + 3, 2.6, 0.6), CFrame = CFrame.new(0, 11.6, -halfD), Color = Color3.fromRGB(35, 35, 40), Material = Enum.Material.SmoothPlastic, Parent = plot })
	addText(sign, Enum.NormalId.Front, `Grundstück {index} · Frei`, Color3.new(1, 1, 1))
	addText(sign, Enum.NormalId.Back, `Grundstück {index} · Frei`, Color3.new(1, 1, 1))

	-- Spawnpunkt kurz hinter dem Eingang, Blick zur Maschine
	block({
		Name = "PlotSpawn",
		Size = Vector3.new(4, 1, 4),
		CFrame = CFrame.lookAt(Vector3.new(0, 1.5, -halfD + 6), Vector3.new(0, 1.5, halfD)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = plot,
	})

	-- Säure-Maschine: Kanister (links) → Rohr → Raffinerie (rechts)
	buildAcidCanister(plot, Vector3.new(-11, 1, 6))
	buildRefinery(plot, Vector3.new(11, 1, 6))
	local pipeStart, pipeEnd = Vector3.new(-6.5, 8.5, 6), Vector3.new(5.5, 8.5, 6)
	block({
		Name = "Pipe",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new((pipeEnd - pipeStart).Magnitude, 1.8, 1.8),
		CFrame = CFrame.new((pipeStart + pipeEnd) / 2),
		Color = Color3.fromRGB(180, 255, 190),
		Material = Enum.Material.Glass,
		Transparency = 0.5,
		Parent = plot,
	})
	block({ Name = "PipeSupport", Size = Vector3.new(0.6, 7, 0.6), CFrame = CFrame.new(-0.5, 4.5, 6), Color = DARK_METAL, Material = Enum.Material.Metal, Parent = plot })

	plot.PrimaryPart = floor
	plot:PivotTo(targetCFrame)
	plot.Parent = parent
end

local function buildPlots()
	local plots = Create("Folder", { Name = "Plots" })
	local centerX = PLOT_INNER_X + PLOT_DEPTH / 2
	local index = 0
	for _, side in { -1, 1 } do -- links, rechts
		for _, z in PLOT_ROWS_Z do
			index += 1
			-- y = 0.5: Pivot ist der Boden (Mitte), dessen Oberkante so auf Höhe 1 liegt wie die Base
			local center = Vector3.new(side * centerX, 0.5, z)
			-- Eingang (-Z lokal) zeigt zur Mitte der Map
			buildPlot(plots, index, CFrame.lookAt(center, Vector3.new(0, 0.5, z)))
		end
		-- Weg zwischen Base und den Grundstücken
		local first, last = PLOT_ROWS_Z[1] - PLOT_WIDTH / 2, PLOT_ROWS_Z[#PLOT_ROWS_Z] + PLOT_WIDTH / 2
		block({
			Name = "Walkway",
			Size = Vector3.new(PLOT_INNER_X - 45 + 1, 1, last - first),
			CFrame = CFrame.new(side * (45 + PLOT_INNER_X) / 2, 0.5, (first + last) / 2),
			Color = Color3.fromRGB(160, 140, 100),
			Material = Enum.Material.Ground,
			Parent = plots,
		})
	end
	plots.Parent = workspace
end

-- ── Licht & Atmosphäre ──────────────────────────────────────────

local function setupLighting()
	Lighting.ClockTime = 15
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(34, 32, 40) -- bestimmt, wie dunkel die Höhle ohne Fackeln ist
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 138)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		Create("Atmosphere", { Density = 0.3, Offset = 0.1, Color = Color3.fromRGB(199, 190, 175), Decay = Color3.fromRGB(92, 80, 70), Glare = 0, Haze = 1.2, Parent = Lighting })
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		Create("BloomEffect", { Intensity = 0.7, Size = 28, Threshold = 1.4, Parent = Lighting }) -- lässt Kristalle leuchten
	end
end

function MapBuilder.BuildIfMissing()
	local built = false
	if not workspace:FindFirstChild("Cave") then
		buildCave()
		if not workspace:FindFirstChild("World") then
			buildWorld()
		end
		built = true
	end
	if not workspace:FindFirstChild("Base") then
		buildBase()
		built = true
	end
	if not workspace:FindFirstChild("Plots") then
		buildPlots()
		built = true
	end
	-- Egg-Shop auch in eigene/ältere Base-Modelle einfügen
	local base = workspace:FindFirstChild("Base")
	if base and not base:FindFirstChild("EggShop") then
		buildEggShop(base, EGG_SHOP_CFRAME)
	end
	if built then
		setupLighting()
		print("[MapBuilder] Prototyp-Map gebaut.")
	end
end

return MapBuilder
