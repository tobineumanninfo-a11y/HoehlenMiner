-- MapBuilder (ModuleScript) · ServerScriptService/Server
-- Baut eine Prototyp-Map, FALLS im Workspace noch keine existiert:
--   Terrain         – Berg über der Mine, Hügel rund ums Tal, massiver Fels mit hineingegrabenen Höhlen
--   Workspace.World – Boden, Felsen, Höhleneingang & unsichtbare Grenzen (nicht hinter/auf den Berg)
--   Workspace.Cave  – Fackeln, Felsen, Tore & Erz-Spawnpunkte der 10 Zonen (die Räume selbst sind Terrain)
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

local TUNNEL_WIDTH, TUNNEL_HEIGHT = 12, 12 -- Öffnung im Boden am Höhleneingang
local ENTRANCE_START = Vector3.new(0, 0, 50) -- Höhleneingang an der Oberfläche

-- Höhlenabschnitte (Index = ZoneId): Z = Innenkante Eingangswand, FloorY = Bodenhöhe
local CHAMBERS = {
-- Spawns ist für bis zu 8 Spieler gleichzeitig ausgelegt
	{ Z = 150, FloorY = -40, Width = 80, Length = 80, Height = 30, Spawns = 30, Color = Color3.fromRGB(92, 78, 66), WallMaterial = Enum.Material.Limestone, FloorMaterial = Enum.Material.Ground },
	{ Z = 280, FloorY = -60, Width = 90, Length = 90, Height = 34, Spawns = 28, Color = Color3.fromRGB(74, 66, 86), WallMaterial = Enum.Material.Slate, FloorMaterial = Enum.Material.Slate },
	{ Z = 420, FloorY = -80, Width = 100, Length = 100, Height = 40, Spawns = 26, Color = Color3.fromRGB(62, 76, 70), WallMaterial = Enum.Material.Basalt, FloorMaterial = Enum.Material.Basalt },
	{ Z = 570, FloorY = -100, Width = 100, Length = 100, Height = 44, Spawns = 24, Color = Color3.fromRGB(66, 44, 40), Lava = true, WallMaterial = Enum.Material.Sandstone, FloorMaterial = Enum.Material.Sandstone },
	-- Tiefe Zonen 5–10 (jede Zone hat ihr eigenes Terrain-Material, weil die Farbe pro Material gilt)
	{ Z = 720, FloorY = -120, Width = 100, Length = 100, Height = 42, Spawns = 24, Color = Color3.fromRGB(38, 28, 50), WallMaterial = Enum.Material.Asphalt, FloorMaterial = Enum.Material.Pavement },
	{ Z = 870, FloorY = -140, Width = 100, Length = 100, Height = 44, Spawns = 24, Color = Color3.fromRGB(150, 200, 230), WallMaterial = Enum.Material.Glacier, FloorMaterial = Enum.Material.Snow },
	{ Z = 1020, FloorY = -160, Width = 104, Length = 104, Height = 44, Spawns = 24, Color = Color3.fromRGB(58, 78, 40), WallMaterial = Enum.Material.Mud, FloorMaterial = Enum.Material.LeafyGrass },
	{ Z = 1174, FloorY = -180, Width = 104, Length = 104, Height = 48, Spawns = 24, Color = Color3.fromRGB(34, 38, 78), WallMaterial = Enum.Material.Salt, FloorMaterial = Enum.Material.Concrete },
	{ Z = 1328, FloorY = -200, Width = 108, Length = 108, Height = 48, Spawns = 24, Color = Color3.fromRGB(30, 16, 44), WallMaterial = Enum.Material.Cobblestone, FloorMaterial = Enum.Material.Slate },
	{ Z = 1486, FloorY = -220, Width = 110, Length = 110, Height = 52, Spawns = 24, Color = Color3.fromRGB(70, 22, 18), Lava = true, WallMaterial = Enum.Material.Brick, FloorMaterial = Enum.Material.Sandstone },
}
local CAVE_END_Z = 1610 -- hinter dem letzten Raum (bis hier reicht der Fels unter der Erde)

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

-- ── Deko-Modelle aus Blender (ServerStorage.SceneryProps: Crystal, Mushroom, Pine, Tree, Fountain) ──
-- Jedes Modell hat seinen Drehpunkt unten in der Mitte. Fehlt eines, wird es einfach weggelassen.

local ServerStorage = game:GetService("ServerStorage")

local function placeProp(name: string, cframe: CFrame, scale: number, parent: Instance): Model?
	local folder = ServerStorage:FindFirstChild("SceneryProps")
	local template = folder and folder:FindFirstChild(name)
	if not template then
		return nil
	end
	local model = template:Clone()
	if scale ~= 1 then
		model:ScaleTo(model:GetScale() * scale)
	end
	model:PivotTo(cframe)
	model.Parent = parent
	return model
end

local function paint(model: Model?, partName: string, color: Color3, material: Enum.Material?): BasePart?
	local part = model and model:FindFirstChild(partName, true) -- Teile liegen beim Import in Unter-Modellen ("<Name>_Node")
	if part and part:IsA("BasePart") then
		part.Color = color
		if material then
			part.Material = material
		end
		return part
	end
	return nil
end

-- ── Höhle ───────────────────────────────────────────────────────

-- ── Gelände (Terrain) ───────────────────────────────────────────────
-- Berg über der Mine, Hügel rund ums Tal und massiver Fels, in den die Höhle gegraben wird.

local Terrain = workspace.Terrain
local AIR = Enum.Material.Air
local TUNNEL_RADIUS = 7 -- runde Tunnel, Boden liegt 2 Studs unter der Mittellinie
local MOUNTAIN_FRONT_Z = 58 -- hier beginnt der Berg (Höhleneingang bei Z = 50)
local MOUNTAIN_BARRIER_Z = 70 -- unsichtbare Wand am Berghang (erst ab Höhe 16, der Eingang bleibt frei)
local VALLEY_HALF_X = 120 -- spielbares Tal: |X| bis hier …
local VALLEY_BACK_Z = -150 -- … und nach hinten bis hier
local LAND_MIN = Vector3.new(-300, 0, -220)
local LAND_MAX = Vector3.new(300, 260, 768)

-- Farben der Terrain-Materialien (gelten für die ganze Map)
local TERRAIN_COLORS = {
	[Enum.Material.Grass] = Color3.fromRGB(96, 200, 72), -- kräftiges Cartoon-Grün
	[Enum.Material.Rock] = Color3.fromRGB(170, 150, 125),
	[Enum.Material.Snow] = Color3.fromRGB(245, 250, 255),
	[Enum.Material.Limestone] = Color3.fromRGB(120, 104, 88),
	[Enum.Material.Ground] = Color3.fromRGB(92, 78, 66),
	[Enum.Material.Slate] = Color3.fromRGB(82, 74, 96),
	[Enum.Material.Basalt] = Color3.fromRGB(60, 74, 68),
	[Enum.Material.Sandstone] = Color3.fromRGB(96, 56, 46),
	-- Tiefe Zonen
	[Enum.Material.Asphalt] = Color3.fromRGB(38, 28, 50), -- Obsidianhöhle
	[Enum.Material.Pavement] = Color3.fromRGB(28, 22, 36),
	[Enum.Material.Glacier] = Color3.fromRGB(150, 205, 235), -- Frostkluft
	[Enum.Material.Mud] = Color3.fromRGB(58, 78, 40), -- Giftgrotte
	[Enum.Material.LeafyGrass] = Color3.fromRGB(70, 110, 35),
	[Enum.Material.Salt] = Color3.fromRGB(34, 38, 78), -- Sternenkammer
	[Enum.Material.Concrete] = Color3.fromRGB(44, 46, 90),
	[Enum.Material.Cobblestone] = Color3.fromRGB(36, 20, 52), -- Leerenschlund
	[Enum.Material.Brick] = Color3.fromRGB(70, 22, 18), -- Drachenherz
}

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { Terrain }

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Höhe der Landschaft an (x, z); 0 = flaches Tal
local function surfaceHeight(x: number, z: number): number
	local mountain = smoothstep(MOUNTAIN_FRONT_Z, MOUNTAIN_FRONT_Z + 70, z)
		* smoothstep(LAND_MAX.Z, LAND_MAX.Z - 60, z)
		* (90 + 80 * math.exp(-(x / 110) ^ 2) + 35 * math.exp(-((z - 380) / 170) ^ 2)) -- Gipfel über der Mine
	local hills = 55 * math.max(
		smoothstep(VALLEY_HALF_X - 5, VALLEY_HALF_X + 50, math.abs(x)),
		smoothstep(VALLEY_BACK_Z + 5, VALLEY_BACK_Z - 45, z)
	)
	local height = math.max(mountain, hills)
	if height <= 0 then
		return 0
	end
	local detail = math.noise(x / 75, z / 75, 0.37) * 24 + math.noise(x / 24, z / 24, 4.1) * 7
	return math.max(height + detail * math.min(height / 40, 1), 0)
end

local function surfaceMaterial(height: number, slope: number, x: number, z: number): Enum.Material
	if height > 165 + math.noise(x / 40, z / 40, 9.2) * 15 then
		return Enum.Material.Snow
	end
	if slope > 0.85 or height > 115 then
		return Enum.Material.Rock
	end
	return Enum.Material.Grass
end

-- Berg & Hügel per WriteVoxels, danach massiver Fels unter dem Berg
local function buildLandscape()
	for material, color in TERRAIN_COLORS do
		Terrain:SetMaterialColor(material, color)
	end

	local nx = (LAND_MAX.X - LAND_MIN.X) / 4
	local ny = (LAND_MAX.Y - LAND_MIN.Y) / 4
	local nz = (LAND_MAX.Z - LAND_MIN.Z) / 4
	local heights = {}
	for ix = 0, nx + 1 do
		local column = {}
		local x = LAND_MIN.X + (ix - 0.5) * 4
		for iz = 0, nz + 1 do
			column[iz] = surfaceHeight(x, LAND_MIN.Z + (iz - 0.5) * 4)
		end
		heights[ix] = column
	end

	local CHUNK = 16 -- Voxel-Scheiben entlang Z pro WriteVoxels-Aufruf
	for z0 = 1, nz, CHUNK do
		local depth = math.min(CHUNK, nz - z0 + 1)
		local materials, occupancy = table.create(nx), table.create(nx)
		for ix = 1, nx do
			local matX, occX = table.create(ny), table.create(ny)
			for iy = 1, ny do
				matX[iy] = table.create(depth, AIR)
				occX[iy] = table.create(depth, 0)
			end
			local x = LAND_MIN.X + (ix - 0.5) * 4
			for dz = 1, depth do
				local iz = z0 + dz - 1
				local height = heights[ix][iz]
				if height > 0 then
					local slope = math.max(
						math.abs(heights[ix + 1][iz] - heights[ix - 1][iz]),
						math.abs(heights[ix][iz + 1] - heights[ix][iz - 1])
					) / 8
					local top = surfaceMaterial(height, slope, x, LAND_MIN.Z + (iz - 0.5) * 4)
					for iy = 1, math.min(ny, math.ceil(height / 4)) do
						local bottom = LAND_MIN.Y + (iy - 1) * 4
						matX[iy][dz] = if bottom + 4 > height - 8 then top else Enum.Material.Rock
						occX[iy][dz] = math.clamp((height - bottom) / 4, 0, 1)
					end
				end
			end
			materials[ix], occupancy[ix] = matX, occX
		end
		local zStart = LAND_MIN.Z + (z0 - 1) * 4
		local region = Region3.new(Vector3.new(LAND_MIN.X, LAND_MIN.Y, zStart), Vector3.new(LAND_MAX.X, LAND_MAX.Y, zStart + depth * 4))
		Terrain:WriteVoxels(region, 4, materials, occupancy)
		task.wait()
	end

	-- Massiver Fels unter dem Berg (y -260 bis 0), in den die Höhle gegraben wird – bis hinter die letzte Zone.
	-- Vorne (Z < 70) nur bis -4, damit er nicht mit dem Boden-Part flackert.
	Terrain:FillBlock(CFrame.new(0, -132, (40 + CAVE_END_Z) / 2), Vector3.new(170, 256, CAVE_END_Z - 40), Enum.Material.Rock)
	Terrain:FillBlock(CFrame.new(0, -2, (70 + CAVE_END_Z) / 2), Vector3.new(170, 4, CAVE_END_Z - 70), Enum.Material.Rock)
end

-- Punkt auf der Tunnel-Mittellinie (Boden), leicht geschlängelt; die Enden liegen genau auf start/finish
local function tunnelPoint(start: Vector3, finish: Vector3, t: number, seed: number): Vector3
	local sway = math.noise(t * 3, seed, 0.5) * 10 * math.sin(t * math.pi)
	return start:Lerp(finish, t) + Vector3.new(sway, 0, 0)
end

-- Runden Tunnel aus Kugeln ins Gestein graben
local function carveTunnel(start: Vector3, finish: Vector3, seed: number)
	local steps = math.ceil((finish - start).Magnitude / 3)
	for i = 0, steps do
		local point = tunnelPoint(start, finish, i / steps, seed)
		Terrain:FillBall(point + Vector3.new(0, TUNNEL_RADIUS - 2, 0), TUNNEL_RADIUS, AIR)
	end
end

-- Fackel genau an die nächste Felswand in Richtung `direction` hängen
local function wallTorch(parent, origin: Vector3, direction: Vector3, color: Color3)
	local hit = workspace:Raycast(origin, direction, terrainParams)
	if hit then
		torch(parent, hit.Position + hit.Normal * 0.8, color)
	end
end

local function lightTunnel(parent, start: Vector3, finish: Vector3, seed: number, color: Color3)
	local length = (finish - start).Magnitude
	local right = CFrame.lookAt(start, finish).RightVector
	for d = 8, length - 8, 20 do
		local point = tunnelPoint(start, finish, d / length, seed) + Vector3.new(0, 6, 0)
		for _, side in { -1, 1 } do
			wallTorch(parent, point, right * side * 20, color)
		end
	end
end

-- Höhlenraum ins Gestein graben: Grundraum (Width × Length × Height) mit unregelmäßigen Wänden
-- und Decke, Felsvorsprüngen und ebenem Boden (wichtig für die Erz-Spawnpunkte).
local function carveChamber(c)
	local centerZ = c.Z + c.Length / 2
	local y = c.FloorY

	-- Hülle aus dem Gestein der Zone
	local shellBottom, shellTop = y - 24, math.min(y + c.Height + 20, -4)
	Terrain:FillBlock(
		CFrame.new(0, (shellBottom + shellTop) / 2, centerZ),
		Vector3.new(c.Width + 40, shellTop - shellBottom, c.Length + 30),
		c.WallMaterial
	)
	-- Grundraum
	Terrain:FillBlock(CFrame.new(0, y + c.Height / 2, centerZ), Vector3.new(c.Width, c.Height, c.Length), AIR)

	-- Buchten in den Seitenwänden und Gewölbe in der Decke (nicht hinter Vorder-/Rückwand → Tore bleiben dicht)
	for _ = 1, math.floor((c.Width + c.Length * 2) / 5) do
		local radius = rng:NextNumber(5, 11)
		local z = rng:NextNumber(c.Z + radius, c.Z + c.Length - radius)
		local center
		if rng:NextNumber() < 0.6 then
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			center = Vector3.new(side * (c.Width / 2 + rng:NextNumber(-1, 3)), rng:NextNumber(y + radius * 0.4, y + c.Height - 2), z)
		else
			center = Vector3.new(rng:NextNumber(-c.Width / 2 + 4, c.Width / 2 - 4), y + c.Height + rng:NextNumber(-2, 4), z)
		end
		Terrain:FillBall(center, radius, AIR)
	end

	-- Felsvorsprünge, die in den Raum ragen
	for _ = 1, 8 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local center = Vector3.new(side * (c.Width / 2 + 3), rng:NextNumber(y + 6, y + c.Height - 4), rng:NextNumber(c.Z + 10, c.Z + c.Length - 10))
		Terrain:FillBall(center, rng:NextNumber(4, 6), c.WallMaterial)
	end

	-- Ebener Boden auf genau FloorY (auch in den Buchten)
	Terrain:FillBlock(CFrame.new(0, y - 6, centerZ), Vector3.new(c.Width + 44, 12, c.Length), c.FloorMaterial)

	-- Lava-Zone: glühender Boden nur entlang der Wände (dort fließen die Lavaströme)
	if c.Lava then
		for _, side in { -1, 1 } do
			Terrain:FillBlock(CFrame.new(side * (c.Width / 2 + 2), y - 2, centerZ), Vector3.new(16, 4, c.Length), Enum.Material.CrackedLava)
		end
	end
end

-- Felsbrocken, Stalaktiten, Fackeln, Licht (und Lava in der tiefsten Zone)
local function decorateChamber(geometry, lights, c, zone)
	local centerZ = c.Z + c.Length / 2
	-- Felsbrocken & Stalaktiten aus demselben Gestein wie die Wände der Zone
	local stoneColor = (TERRAIN_COLORS[c.WallMaterial] or c.Color):Lerp(Color3.new(0, 0, 0), 0.15)
	local function stone(size: Vector3, cframe: CFrame)
		return block({ Size = size, CFrame = cframe, Color = stoneColor, Material = c.WallMaterial, Parent = geometry })
	end

	for _ = 1, 16 do
		local size = rng:NextNumber(4, 9)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local position = Vector3.new(side * (c.Width / 2 - rng:NextNumber(0.5, 3)), c.FloorY + size * 0.25, rng:NextNumber(c.Z + 4, c.Z + c.Length - 4))
		stone(Vector3.new(size, size * rng:NextNumber(0.7, 1.3), size), CFrame.new(position) * randomRotation())
	end

	for _ = 1, 22 do
		local length = rng:NextNumber(3, 9)
		-- Stalaktit hängt an der echten (unregelmäßigen) Decke
		local below = Vector3.new(rng:NextNumber(-c.Width / 2 + 3, c.Width / 2 - 3), c.FloorY + 4, rng:NextNumber(c.Z + 3, c.Z + c.Length - 3))
		local hit = workspace:Raycast(below, Vector3.new(0, c.Height + 30, 0), terrainParams)
		local top = if hit then hit.Position + Vector3.new(0, 1, 0) else below + Vector3.new(0, c.Height - 4, 0)
		local spin = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		-- nach unten spitz zulaufend: drei immer dünnere Stücke
		local y = 0
		for _, piece in { { 2.4, 0.45 }, { 1.5, 0.35 }, { 0.7, 0.3 } } do
			local pieceLength = length * piece[2]
			stone(Vector3.new(piece[1], pieceLength + 0.4, piece[1]), CFrame.new(top - Vector3.new(0, y + pieceLength / 2, 0)) * spin)
			y += pieceLength
		end
	end

	for z = c.Z + 10, c.Z + c.Length - 10, 22 do
		for _, side in { -1, 1 } do
			wallTorch(lights, Vector3.new(0, c.FloorY + 9, z), Vector3.new(side * (c.Width / 2 + 30), 0, 0), zone.LightColor)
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

-- Leuchtende Kristalle, Leuchtpilze und schwebende Funken (Kristalle in der Lichtfarbe der Zone)
-- Lava-Zonen und Frostkluft haben keine Pilze
local MUSHROOM_COLORS = {
	[1] = Color3.fromRGB(70, 220, 255),
	[2] = Color3.fromRGB(205, 120, 255),
	[3] = Color3.fromRGB(120, 255, 150),
	[5] = Color3.fromRGB(255, 70, 170),
	[7] = Color3.fromRGB(150, 255, 60),
	[8] = Color3.fromRGB(110, 160, 255),
	[9] = Color3.fromRGB(190, 60, 255),
}

local function floatingParticles(parent, c, color: Color3, embers: boolean)
	local volume = block({
		Name = "Particles",
		Size = Vector3.new(c.Width, c.Height * 0.8, c.Length),
		CFrame = CFrame.new(0, c.FloorY + c.Height * 0.45, c.Z + c.Length / 2),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = parent,
	})
	Create("ParticleEmitter", {
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Rate = if embers then 30 else 14,
		Lifetime = NumberRange.new(5, 9),
		Speed = NumberRange.new(0.3, 1.2),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = if embers then Vector3.new(0, 2.5, 0) else Vector3.zero,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.2, if embers then 0.35 else 0.22),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Color = ColorSequence.new(color),
		LightEmission = 1,
		LightInfluence = 0,
		Parent = volume,
	})
end

local function decorateChamberGlow(geometry, c, zoneId: number, zone)
	local crystalColor = zone.LightColor
	local baseColor = (TERRAIN_COLORS[c.WallMaterial] or c.Color):Lerp(Color3.new(0, 0, 0), 0.2)
	local function crystal(cframe: CFrame, scale: number, withLight: boolean)
		local model = placeProp("Crystal", cframe, scale, geometry)
		local part = paint(model, "Crystal", crystalColor, Enum.Material.Neon)
		paint(model, "Base", baseColor, c.WallMaterial)
		if part and withLight then
			Create("PointLight", { Color = crystalColor, Range = 16, Brightness = 1.4, Parent = part })
		end
	end

	-- Kristalle am Rand (Erz-Spawns liegen weiter innen, Abstand ≥ 11 zur Wand)
	for i = 1, if zoneId == 2 or zoneId == 6 or zoneId == 8 then 18 else 11 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local position = Vector3.new(side * (c.Width / 2 - rng:NextNumber(0.5, 4)), c.FloorY - 0.4, rng:NextNumber(c.Z + 6, c.Z + c.Length - 6))
		local tilt = CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25))
		crystal(CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * tilt, rng:NextNumber(0.7, 1.6), i % 2 == 0)
	end
	-- Kristalle, die von der Decke hängen
	for _ = 1, if zoneId == 2 then 8 else 4 do
		local below = Vector3.new(rng:NextNumber(-c.Width / 2 + 6, c.Width / 2 - 6), c.FloorY + 4, rng:NextNumber(c.Z + 8, c.Z + c.Length - 8))
		local hit = workspace:Raycast(below, Vector3.new(0, c.Height + 30, 0), terrainParams)
		if hit then
			crystal(CFrame.new(hit.Position + Vector3.new(0, 0.6, 0)) * CFrame.Angles(math.pi, rng:NextNumber(0, math.pi * 2), 0), rng:NextNumber(0.6, 1.1), false)
		end
	end

	-- Leuchtpilze
	local mushroomColor = MUSHROOM_COLORS[zoneId]
	if mushroomColor and not c.Lava then
		for i = 1, 9 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local position = Vector3.new(side * (c.Width / 2 - rng:NextNumber(1, 5)), c.FloorY, rng:NextNumber(c.Z + 5, c.Z + c.Length - 5))
			local model = placeProp("Mushroom", CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), rng:NextNumber(1.3, 2.3), geometry)
			local cap = paint(model, "Cap", mushroomColor, Enum.Material.Neon)
			paint(model, "Gills", mushroomColor:Lerp(Color3.new(1, 1, 1), 0.55))
			if cap and i % 3 == 0 then
				Create("PointLight", { Color = mushroomColor, Range = 12, Brightness = 1.2, Parent = cap })
			end
		end
	end

	-- Schwebende Funken (in der Lava-Zone steigende Glut)
	floatingParticles(geometry, c, if c.Lava then Color3.fromRGB(255, 140, 50) else crystalColor:Lerp(Color3.new(1, 1, 1), 0.3), c.Lava == true)
end

-- Holzstützen im Tunnel (zwischen den Fackeln), damit er wie ein echter Minenstollen aussieht
local function supportTunnel(parent, start: Vector3, finish: Vector3, seed: number)
	local length = (finish - start).Magnitude
	local wood = Color3.fromRGB(105, 72, 42)
	for d = 18, length - 12, 20 do
		local point = tunnelPoint(start, finish, d / length, seed)
		local ahead = tunnelPoint(start, finish, (d + 1) / length, seed)
		local cf = CFrame.lookAt(point, Vector3.new(ahead.X, point.Y, ahead.Z))
		for _, side in { -1, 1 } do
			block({ Name = "Beam", Size = Vector3.new(0.9, 10, 0.9), CFrame = cf * CFrame.new(side * 4.3, 3.5, 0), Color = wood, Material = Enum.Material.WoodPlanks, Parent = parent })
		end
		block({ Name = "Beam", Size = Vector3.new(10.4, 0.9, 1.1), CFrame = cf * CFrame.new(0, 8.6, 0), Color = wood, Material = Enum.Material.WoodPlanks, Parent = parent })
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

-- Tor in der Eingangstür einer Zone: am Prompt mit Geld freikaufen (ZoneService);
-- der Client (ZoneGateController) öffnet es, sobald die Zone gekauft ist.
local function buildGate(zoneFolder, c, zoneId: number, zone)
	local gate = block({
		Name = "Gate",
		Size = Vector3.new(TUNNEL_RADIUS * 2 + 6, TUNNEL_RADIUS * 2 + 6, 0.6), -- größer als der runde Tunnel
		CFrame = CFrame.new(0, c.FloorY + TUNNEL_RADIUS - 2, c.Z - 1),
		Color = Color3.fromRGB(255, 70, 70),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		Attributes = { ZoneId = zoneId, Price = zone.Price },
		Tags = { Config.Mining.GateTag },
		Parent = zoneFolder,
	})
	Create("ProximityPrompt", {
		Name = "BuyPrompt",
		ActionText = "Zone kaufen",
		ObjectText = `Zone {zoneId}: {zone.Name} · {Config.FormatCash(zone.Price)}`,
		HoldDuration = 0.6,
		MaxActivationDistance = 14,
		RequiresLineOfSight = false,
		Attributes = { BuyZone = zoneId },
		Parent = gate,
	})

	-- Gut lesbares Schild über dem Durchgang: dunkle Tafel mit Rahmen, vor dem Tor und unter der Tunneldecke.
	-- Der Client (ZoneGateController) setzt Text und Rahmenfarbe je nach Power des Spielers.
	local sign = block({
		Name = "GateSign",
		Size = Vector3.new(11, 3.6, 0.3),
		CFrame = CFrame.new(0, c.FloorY + 8.6, c.Z - 1.6),
		Color = Color3.fromRGB(25, 25, 30),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = gate,
	})
	Create("SurfaceGui", {
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 50,
		LightInfluence = 0,
		Parent = sign,
	}, {
		Create("TextLabel", {
			Name = "Info",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(20, 20, 26),
			Font = Enum.Font.GothamBold,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.3,
			TextScaled = true,
			TextWrapped = true,
			Text = `🔒 Zone {zoneId}: {zone.Name}\n{Config.FormatCash(zone.Price)}`,
		}, {
			Create("UIStroke", { Name = "Border", Color = Color3.fromRGB(255, 70, 70), Thickness = 8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			Create("UIPadding", {
				PaddingLeft = UDim.new(0.06, 0),
				PaddingRight = UDim.new(0.06, 0),
				PaddingTop = UDim.new(0.1, 0),
				PaddingBottom = UDim.new(0.1, 0),
			}),
		}),
	})
end

local function buildCave()
	local cave = Create("Folder", { Name = "Cave" })
	local tunnels = Create("Folder", { Name = "Tunnels", Parent = cave })
	local zones = Create("Folder", { Name = "Zones", Parent = cave })

	-- 1. Räume und Tunnel ins Gestein graben
	for _, c in CHAMBERS do
		carveChamber(c)
		task.wait()
	end
	local first = CHAMBERS[1]
	local tunnelList = { { ENTRANCE_START, Vector3.new(0, first.FloorY, first.Z), Color3.fromRGB(255, 170, 90) } }
	for zoneId, c in CHAMBERS do
		local nextChamber = CHAMBERS[zoneId + 1]
		if nextChamber then
			local from, to = Vector3.new(0, c.FloorY, c.Z + c.Length), Vector3.new(0, nextChamber.FloorY, nextChamber.Z)
			table.insert(tunnelList, { from, to, Config.Zones[zoneId].LightColor })
		end
	end
	for index, tunnel in tunnelList do
		carveTunnel(tunnel[1], tunnel[2], index * 7.3)
	end
	-- Höhlenmund in der Bergwand
	for z = ENTRANCE_START.Z + 4, ENTRANCE_START.Z + 24, 4 do
		Terrain:FillBall(Vector3.new(0, 5, z), 9, AIR)
	end
	task.wait() -- Terrain-Änderungen übernehmen, bevor Fackeln & Stalaktiten per Raycast platziert werden

	-- 2. Fackeln, Deko, Erz-Spawnpunkte, Tore
	for index, tunnel in tunnelList do
		lightTunnel(tunnels, tunnel[1], tunnel[2], index * 7.3, tunnel[3])
		supportTunnel(tunnels, tunnel[1], tunnel[2], index * 7.3)
	end
	for zoneId, c in CHAMBERS do
		local zone = Config.Zones[zoneId]
		local zoneFolder = Create("Folder", { Name = `Zone{zoneId}`, Attributes = { ZoneId = zoneId, ZoneName = zone.Name }, Parent = zones })
		local geometry = Create("Folder", { Name = "Geometry", Parent = zoneFolder })
		local lights = Create("Folder", { Name = "Lights", Parent = zoneFolder })

		decorateChamber(geometry, lights, c, zone)
		decorateChamberGlow(geometry, c, zoneId, zone)
		placeSpawns(zoneFolder, c, zoneId)
		if zone.Price > 0 then
			buildGate(zoneFolder, c, zoneId, zone)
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
		-- Rasen im klassischen Noppen-Look (Plastic + Studs oben)
		block({ Name = "Ground", Size = Vector3.new(x2 - x1, 4, z2 - z1), CFrame = CFrame.new((x1 + x2) / 2, -2, (z1 + z2) / 2), Color = grass, Material = Enum.Material.Plastic, TopSurface = Enum.SurfaceType.Studs, Parent = world })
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
		local z = rng:NextNumber(40, 120)
		local rotation = randomRotation()
		-- vor Grundstueck 4 (links, z < 68) bleibt der Platz frei
		if not (side < 0 and z < 68) then
			rock(world, Vector3.new(size, size * 0.8, size), CFrame.new(x, size * 0.15, z) * rotation, mountain)
		end
	end

	-- Torbogen mit Schild
	local wood = Color3.fromRGB(110, 78, 48)
	for _, side in { -1, 1 } do
		block({ Name = "Pillar", Size = Vector3.new(2, 16, 2), CFrame = CFrame.new(side * (half + 1), 8, ENTRANCE_START.Z - 1), Color = wood, Material = Enum.Material.Wood, Parent = world })
		torch(world, Vector3.new(side * (half + 1), 12, ENTRANCE_START.Z - 2.2), Color3.fromRGB(255, 170, 90))
	end
	local sign = block({ Name = "CaveSign", Size = Vector3.new(18, 4, 1), CFrame = CFrame.new(0, 17, ENTRANCE_START.Z - 1), Color = wood, Material = Enum.Material.Wood, Parent = world })
	addText(sign, Enum.NormalId.Front, "⛏ KRISTALLHÖHLE ⛏", Color3.fromRGB(255, 220, 140))

	-- Unsichtbare Grenzen: nicht aus dem Tal, nicht hinter den Berg und nicht den Berg hinauf.
	-- Die Wand am Berghang beginnt erst auf Höhe 16 – darunter liegt der Höhleneingang.
	local function barrier(size: Vector3, position: Vector3)
		block({ Name = "Boundary", Size = size, CFrame = CFrame.new(position), Transparency = 1, Parent = world })
	end
	local length = LAND_MAX.Z - LAND_MIN.Z
	for _, side in { -1, 1 } do
		barrier(Vector3.new(2, 600, length), Vector3.new(side * (VALLEY_HALF_X + 1), 300, (LAND_MIN.Z + LAND_MAX.Z) / 2))
	end
	barrier(Vector3.new(VALLEY_HALF_X * 2, 600, 2), Vector3.new(0, 300, VALLEY_BACK_Z - 1))
	barrier(Vector3.new(VALLEY_HALF_X * 2, 600, 2), Vector3.new(0, 16 + 300, MOUNTAIN_BARRIER_Z))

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
	local spawnPosition = Vector3.new(0, 1.5, -1) -- wird in buildMarketplace aufs Kompass-Mosaik gesetzt

	-- Platz reicht von z = 20 (Höhlenweg) bis vor die Shops (z = -97), damit dazwischen kein Gras mehr liegt
	-- 89 breit: endet genau an den Wegen vor den Grundstücken (Walkway-Innenkante bei x = ±44.5), keine Überlappung
	block({ Name = "Platform", Size = Vector3.new(89, 1, 117), CFrame = CFrame.new(0, 0.5, -38.5), Color = Color3.fromRGB(140, 138, 132), Material = Enum.Material.Concrete, Parent = base })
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
	-- Alter Shop-Stand nur, wenn es das neue Shop-Gebäude (Workspace.PickaxeShop) nicht gibt
	if not workspace:FindFirstChild("PickaxeShop") then
		buildShop(base, CFrame.new(-28, 1, -36) * CFrame.Angles(0, -math.pi / 2, 0))
	end
	local boardCFrame = CFrame.lookAt(Vector3.new(16, 1, 6), Vector3.new(spawnPosition.X, 1, spawnPosition.Z))
	for _, x in { -4, 4 } do
		block({ Name = "BoardPost", Size = Vector3.new(0.5, 5, 0.5), CFrame = boardCFrame * CFrame.new(x, 2.5, 0.3), Color = DARK_METAL, Material = Enum.Material.Metal, Parent = base })
	end
	local board = block({ Name = "InfoBoard", Size = Vector3.new(10, 6, 0.4), CFrame = boardCFrame * CFrame.new(0, 6, 0), Color = Color3.fromRGB(40, 44, 52), Material = Enum.Material.SmoothPlastic, Parent = base })
	addText(board, Enum.NormalId.Front, "SO FUNKTIONIERT'S\n1. Erze in der Höhle abbauen\n2. Auf DEINEM Grundstück in den Säurekanister füllen\n3. Raffinerie zahlt Geld aus\n4. Im Shop upgraden", Color3.new(1, 1, 1))

	-- Laternen
	for _, position in { Vector3.new(-42, 1, -94), Vector3.new(42, 1, -94), Vector3.new(-42, 1, -48), Vector3.new(42, 1, -48), Vector3.new(-42, 1, 18), Vector3.new(42, 1, 18) } do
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

	local floor = block({ Name = "Floor", Size = Vector3.new(PLOT_WIDTH, 1, PLOT_DEPTH), CFrame = CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(118, 160, 84), Material = Enum.Material.Plastic, TopSurface = Enum.SurfaceType.Studs, Parent = plot })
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

	-- Deko aus Blender (ServerStorage.PlotDecor): Steinweg, Platz, Blumenbeete, Bäume, Laternen, Bank, Lore, Kisten.
	-- Ihr Drehpunkt ist der Ursprung des Grundstücks (Mitte, Boden-Oberkante bei y = 1).
	local decorTemplate = game:GetService("ServerStorage"):FindFirstChild("PlotDecor")
	if decorTemplate then
		local decor = decorTemplate:Clone()
		decor.Name = "Decor"
		decor:PivotTo(CFrame.new())
		local pennants = decor:FindFirstChild("Accent", true)
		if pennants and pennants:IsA("BasePart") then
			pennants.Color = accent -- Wimpel in der Farbe des Grundstücks
		end
		decor.Parent = plot
	end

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

-- ── Umgebung: Bäume rund ums Tal und auf den Hügeln, Brunnen auf dem Spawn-Platz ──

local SCENERY_KEEP_OUT = { -- { minX, maxX, minZ, maxZ }: hier stehen keine Bäume
	{ -48, 48, -54, 24 }, -- Base
	{ -94, -42, -120, 60 }, -- Grundstücke links (mit Weg)
	{ 42, 94, -120, 60 }, -- Grundstücke rechts (mit Weg)
	{ -46, 48, -139, -54 }, -- Spitzhacken-Shop & Pet-Egg-Store samt Vorplatz bis zur Base
	{ -48, -14, 14, 70 }, -- Vorplatz von Grundstueck 4
	{ -14, 14, 20, 60 }, -- Weg & Höhleneingang
}
-- Brunnen genau in der Mitte des Platzes (Platz: x -45..45, z -97..20)
local FOUNTAIN_POSITION = Vector3.new(0, 1, -38.5)
local PLAZA_SCALE = 1.25 -- Pflasterring, Bänke & Blumenkübel um den Brunnen
local FLOWER_COLORS = {
	Color3.fromRGB(235, 60, 70),
	Color3.fromRGB(255, 200, 50),
	Color3.fromRGB(255, 130, 200),
	Color3.fromRGB(170, 110, 255),
	Color3.fromRGB(255, 255, 255),
}
local BUNTING_COLORS = {
	Color3.fromRGB(235, 60, 60),
	Color3.fromRGB(255, 200, 50),
	Color3.fromRGB(70, 160, 255),
	Color3.fromRGB(90, 210, 90),
	Color3.fromRGB(200, 110, 255),
}

-- Wimpelkette von a nach b, hängt in der Mitte durch
local function bunting(parent, a: Vector3, b: Vector3, sag: number)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
	end
	local segments = math.max(4, math.floor((b - a).Magnitude / 1.6))
	for i = 0, segments - 1 do
		local p0, p1 = at(i / segments), at((i + 1) / segments)
		block({ Name = "Rope", Size = Vector3.new(0.08, 0.08, (p1 - p0).Magnitude), CFrame = CFrame.lookAt((p0 + p1) / 2, p1), Color = Color3.fromRGB(240, 240, 240), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = parent })
		if i > 0 then
			-- Wimpel als Raute unter dem Seil, quer zur Kette
			local flat = CFrame.lookAt(p0, p0 + (p1 - p0) * Vector3.new(1, 0, 1))
			block({
				Name = "Flag",
				Size = Vector3.new(0.05, 0.8, 0.8),
				CFrame = flat * CFrame.new(0, -0.55, 0) * CFrame.Angles(math.rad(45), 0, 0),
				Color = BUNTING_COLORS[i % #BUNTING_COLORS + 1],
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
				Parent = parent,
			})
		end
	end
end

-- Hochbeet mit bunten Blumen (längs zur z-Achse)
local function flowerBed(parent, center: Vector3, length: number, rng: Random)
	block({ Name = "BedBorder", Size = Vector3.new(4.4, 1.2, length + 0.4), CFrame = CFrame.new(center + Vector3.new(0, 0.6, 0)), Color = Color3.fromRGB(150, 145, 138), Material = Enum.Material.Brick, Parent = parent })
	block({ Name = "BedSoil", Size = Vector3.new(3.8, 0.2, length - 0.2), CFrame = CFrame.new(center + Vector3.new(0, 1.15, 0)), Color = Color3.fromRGB(70, 48, 30), Material = Enum.Material.Ground, CanCollide = false, Parent = parent })
	for z = -length / 2 + 0.8, length / 2 - 0.8, 1.1 do
		for _, x in { -1.1, 0, 1.1 } do
			local p = center + Vector3.new(x + rng:NextNumber(-0.2, 0.2), 1.25, z + rng:NextNumber(-0.2, 0.2))
			local h = rng:NextNumber(0.5, 0.9)
			block({ Name = "FlowerStem", Size = Vector3.new(0.12, h, 0.12), CFrame = CFrame.new(p + Vector3.new(0, h / 2, 0)), Color = Color3.fromRGB(60, 140, 50), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false, Parent = parent })
			block({ Name = "Blossom", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(0.45, 0.65), CFrame = CFrame.new(p + Vector3.new(0, h, 0)), Color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)], Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false, Parent = parent })
		end
	end
end

-- Holzbank, Rücken zur Wand, Blick nach lookAt
local function parkBench(parent, position: Vector3, lookAt: Vector3)
	local cf = CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z))
	local wood, iron = Color3.fromRGB(150, 95, 50), Color3.fromRGB(40, 40, 46)
	for _, x in { -2.4, 2.4 } do
		block({ Name = "BenchLeg", Size = Vector3.new(0.3, 1.5, 1.8), CFrame = cf * CFrame.new(x, 0.75, 0), Color = iron, Material = Enum.Material.Metal, Parent = parent })
		block({ Name = "BenchArm", Size = Vector3.new(0.3, 1.5, 0.3), CFrame = cf * CFrame.new(x, 2.1, 0.75), Color = iron, Material = Enum.Material.Metal, Parent = parent })
	end
	-- echter Sitz: Spieler setzen sich beim Berühren hin (Springen steht wieder auf)
	Create("Seat", { Name = "BenchSeat", Anchored = true, Size = Vector3.new(5.6, 0.3, 1.9), CFrame = cf * CFrame.new(0, 1.6, 0), Color = wood, Material = Enum.Material.WoodPlanks, Parent = parent })
	block({ Name = "BenchBack", Size = Vector3.new(5.6, 1.1, 0.25), CFrame = cf * CFrame.new(0, 2.5, 0.85), Color = wood, Material = Enum.Material.WoodPlanks, Parent = parent })
end

-- ── Brunnen: dreistufiger Steinbrunnen aus Parts mit Wasserfällen und Wasserspeiern ──

local STONE = Color3.fromRGB(222, 216, 204)
local STONE_LIGHT = Color3.fromRGB(240, 236, 226)
local WATER = Color3.fromRGB(70, 165, 225)

local function disc(parent, name: string, center: Vector3, diameter: number, height: number, color: Color3, material: Enum.Material, extra)
	local props = { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter), CFrame = CFrame.new(center) * UPRIGHT, Color = color, Material = material, Parent = parent }
	for k, v in extra or {} do
		props[k] = v
	end
	return block(props)
end

-- runder Beckenrand aus Steinblöcken (unten bei y, Mittelpunkt center)
local function stoneRing(parent, center: Vector3, radius: number, thickness: number, height: number, y: number, segments: number, color: Color3)
	local len = 2 * math.pi * radius / segments + thickness * 0.35
	for i = 0, segments - 1 do
		local a = (i + 0.5) / segments * math.pi * 2
		local pos = Vector3.new(center.X + math.cos(a) * radius, y + height / 2, center.Z + math.sin(a) * radius)
		block({ Name = "Rim", Size = Vector3.new(len, height, thickness), CFrame = CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z)), Color = color, Material = Enum.Material.Marble, Parent = parent })
	end
end

local function waterEmitter(attachment: Attachment, rate: number, speed: NumberRange, lifetime: NumberRange, spread: number, size: number)
	return Create("ParticleEmitter", {
		Name = "Water",
		EmissionDirection = Enum.NormalId.Front,
		Rate = rate,
		Speed = speed,
		Lifetime = lifetime,
		SpreadAngle = Vector2.new(spread, spread),
		Acceleration = Vector3.new(0, -30, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.75) }),
		Color = ColorSequence.new(Color3.fromRGB(200, 235, 255)),
		LightEmission = 0.35,
		Parent = attachment,
	})
end

local function buildFountain(parent, base: Vector3)
	local fountain = Create("Model", { Name = "Fountain" })
	local function at(y: number): Vector3
		return base + Vector3.new(0, y, 0)
	end

	-- Unteres Becken (Radius 11.5)
	disc(fountain, "BasinFloor", at(0.2), 23, 0.4, Color3.fromRGB(45, 105, 135), Enum.Material.Slate)
	stoneRing(fountain, base, 11, 1.2, 2, base.Y, 32, STONE)
	stoneRing(fountain, base, 11, 1.9, 0.35, base.Y + 2, 32, STONE_LIGHT)
	disc(fountain, "Water", at(1.55), 21.2, 0.2, WATER, Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.15, CanCollide = false, CastShadow = false })

	-- Mittelsockel und mittlere Schale (Radius 5.5)
	disc(fountain, "Pedestal", at(2.2), 4.2, 3.6, STONE, Enum.Material.Marble)
	disc(fountain, "PedestalBand", at(3.6), 4.8, 0.4, STONE_LIGHT, Enum.Material.Marble)
	disc(fountain, "BowlFoot", at(4.4), 7, 0.6, STONE, Enum.Material.Marble)
	disc(fountain, "Bowl", at(4.9), 11.4, 0.5, STONE, Enum.Material.Marble)
	stoneRing(fountain, base, 5.4, 0.6, 0.7, base.Y + 5.1, 24, STONE_LIGHT)
	disc(fountain, "Water", at(5.5), 10.2, 0.15, WATER, Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.15, CanCollide = false, CastShadow = false })

	-- Säule und obere Schale (Radius 2.6)
	disc(fountain, "Column", at(7.1), 1.8, 3.8, STONE, Enum.Material.Marble)
	disc(fountain, "ColumnRing", at(6.2), 2.4, 0.4, STONE_LIGHT, Enum.Material.Marble)
	disc(fountain, "TopBowlFoot", at(8.9), 3, 0.5, STONE, Enum.Material.Marble)
	disc(fountain, "TopBowl", at(9.3), 5.6, 0.4, STONE, Enum.Material.Marble)
	stoneRing(fountain, base, 2.6, 0.4, 0.5, base.Y + 9.4, 16, STONE_LIGHT)
	disc(fountain, "Water", at(9.75), 4.8, 0.12, WATER, Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.15, CanCollide = false, CastShadow = false })

	-- Spitze: kleine Steinsäule mit Wasserkugel
	disc(fountain, "Spire", at(10.4), 0.8, 1.4, STONE_LIGHT, Enum.Material.Marble)
	local orb = block({ Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.3, CFrame = CFrame.new(at(11.5)), Color = Color3.fromRGB(150, 215, 255), Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.2, Parent = fountain })
	Create("PointLight", { Color = Color3.fromRGB(140, 205, 255), Range = 16, Brightness = 0.9, Parent = orb })

	-- Wasserspeier auf dem äußeren Rand (4 kleine Düsen)
	for k = 0, 3 do
		local a = math.rad(45 + 90 * k)
		local pos = base + Vector3.new(math.cos(a) * 10.6, 2.6, math.sin(a) * 10.6)
		block({ Name = "Nozzle", Size = Vector3.new(0.6, 0.5, 0.9), CFrame = CFrame.lookAt(pos, Vector3.new(base.X, pos.Y, base.Z)), Color = STONE_LIGHT, Material = Enum.Material.Marble, Parent = fountain })
	end

	-- Wassereffekte: alle Attachments an einem unsichtbaren Teil in der Mitte
	local fx = block({ Name = "WaterFX", Size = Vector3.one, CFrame = CFrame.new(at(6)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = fountain })
	local function emitterAt(worldCFrame: CFrame): Attachment
		local att = Create("Attachment", { Parent = fx })
		att.WorldCFrame = worldCFrame
		return att
	end
	-- Fontäne oben aus der Kugel
	waterEmitter(emitterAt(CFrame.lookAt(at(12), at(13))), 70, NumberRange.new(13, 15), NumberRange.new(0.9, 1.0), 8, 0.35)
	-- Wasservorhänge über die Schalenränder
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = at(9.9) + dir * 2.85
		waterEmitter(emitterAt(CFrame.lookAt(p, p + dir)), 14, NumberRange.new(1.2, 1.8), NumberRange.new(0.5, 0.55), 12, 0.3)
	end
	for i = 0, 19 do
		local a = i / 20 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = at(5.8) + dir * 5.75
		waterEmitter(emitterAt(CFrame.lookAt(p, p + dir)), 14, NumberRange.new(1.5, 2.2), NumberRange.new(0.45, 0.5), 12, 0.35)
	end
	-- Bögen aus den Wasserspeiern zur Mitte
	for k = 0, 3 do
		local a = math.rad(45 + 90 * k)
		local p = base + Vector3.new(math.cos(a) * 10.1, 2.7, math.sin(a) * 10.1)
		local inward = Vector3.new(-math.cos(a), 0, -math.sin(a))
		local dir = (inward + Vector3.new(0, 0.7, 0)).Unit
		waterEmitter(emitterAt(CFrame.lookAt(p, p + dir)), 40, NumberRange.new(11.5, 12.5), NumberRange.new(0.45, 0.5), 3, 0.3)
	end

	fountain.Parent = parent
	return fountain
end

local function buildMarketplace(scenery, base)
	local rng = Random.new(777)

	-- Pflasterring um den Brunnen, Bänke, Blumenkübel und Kompass-Mosaik (gedreht: Mosaik zeigt zur Höhle)
	local plaza = placeProp("PlazaDecor", CFrame.new(FOUNTAIN_POSITION) * CFrame.Angles(0, math.pi, 0), PLAZA_SCALE, scenery)
	local spawn = base and base:FindFirstChild("SpawnLocation")
	local mosaic = plaza and plaza:FindFirstChild("Mosaic1", true)
	if spawn and mosaic then
		spawn.Transparency = 1 -- das Mosaik ersetzt die blaue Platte; gespawnt wird auf dem Mosaik
		spawn.CanCollide = false
		spawn.CFrame = CFrame.new(mosaic.Position.X, spawn.Position.Y, mosaic.Position.Z) * CFrame.Angles(0, math.pi, 0)
	end
	-- Das Kompass-Mosaik (blau/gold) wird nicht gezeigt, nur seine Lage bestimmt den Spawn
	if plaza then
		for _, partName in { "Mosaic1", "Mosaic2", "Gold" } do
			local part = plaza:FindFirstChild(partName, true)
			if part then
				(if part.Parent ~= plaza then part.Parent else part):Destroy()
			end
		end
	end

	-- Runde Blumenkübel um den Brunnen weglassen: am Brunnen stehen nur noch Pflasterring und Bänke
	if plaza then
		for _, partName in { "PlanterStone", "Soil", "Bush", "Stem", "FlowerRed", "FlowerYellow", "FlowerPink", "FlowerPurple", "FlowerCenter" } do
			local part = plaza:FindFirstChild(partName, true)
			if part then
				(if part.Parent ~= plaza then part.Parent else part):Destroy() -- samt "<Name>_Node"
			end
		end
	end

	-- Die Bänke im Brunnenring sind ein Mesh: unsichtbare Sitze darauf, damit man sich hinsetzen kann
	-- (gleiche Lage wie in tools/blender/plaza_decor.py: diagonal, Radius 16.5, Sitzhöhe 1.15, Blick zur Mitte)
	if plaza then
		for k = 0, 3 do
			local angle = math.rad(45 + 90 * k)
			local r = 16.5 * PLAZA_SCALE
			local pos = FOUNTAIN_POSITION + Vector3.new(math.cos(angle) * r, 1.2 * PLAZA_SCALE, math.sin(angle) * r)
			Create("Seat", {
				Name = "PlazaBenchSeat",
				Anchored = true,
				Size = Vector3.new(5.6 * PLAZA_SCALE, 0.2, 1.4 * PLAZA_SCALE),
				CFrame = CFrame.lookAt(pos, Vector3.new(FOUNTAIN_POSITION.X, pos.Y, FOUNTAIN_POSITION.Z)),
				Transparency = 1,
				Parent = scenery,
			})
		end
	end

	-- helle Steinwege: von den Shops zum Brunnen und vom Brunnen zur Höhle
	local ringRadius = 17.5 * PLAZA_SCALE
	local walk = Color3.fromRGB(205, 195, 175)
	local northEnd, southEnd = FOUNTAIN_POSITION.Z - ringRadius, FOUNTAIN_POSITION.Z + ringRadius
	block({ Name = "PlazaWalk", Size = Vector3.new(10, 0.1, northEnd + 97), CFrame = CFrame.new(0, 1.03, (northEnd - 97) / 2), Color = walk, Material = Enum.Material.Slate, CanCollide = false, Parent = scenery })
	block({ Name = "PlazaWalk", Size = Vector3.new(10, 0.1, 20 - southEnd), CFrame = CFrame.new(0, 1.03, (southEnd + 20) / 2), Color = walk, Material = Enum.Material.Slate, CanCollide = false, Parent = scenery })
	for _, side in { -1, 1 } do
		for _, seg in { { -97, northEnd }, { southEnd, 20 } } do
			block({ Name = "WalkEdge", Size = Vector3.new(0.6, 0.14, seg[2] - seg[1]), CFrame = CFrame.new(side * 5.3, 1.05, (seg[1] + seg[2]) / 2), Color = Color3.fromRGB(110, 100, 92), Material = Enum.Material.Slate, CanCollide = false, Parent = scenery })
		end
	end

	-- Blumenbeete mit Bänken an den Seiten (zwischen den Grundstücks-Eingängen bei z = -96 / -52 / -8)
	for _, side in { -1, 1 } do
		for _, z in { -74, -30 } do
			flowerBed(scenery, Vector3.new(side * 40, 1, z), 14, rng)
			parkBench(scenery, Vector3.new(side * 36, 1, z), Vector3.new(0, 1, z))
		end
	end

end

local function buildScenery()
	local scenery = Create("Folder", { Name = "Scenery" })
	local sceneryRng = Random.new(4242)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Terrain, workspace:FindFirstChild("World") }

	local placed = {}
	local function isFree(x: number, z: number): boolean
		for _, r in SCENERY_KEEP_OUT do
			if x > r[1] - 3 and x < r[2] + 3 and z > r[3] - 3 and z < r[4] + 3 then
				return false
			end
		end
		for _, other in placed do
			if (other - Vector2.new(x, z)).Magnitude < 10 then
				return false
			end
		end
		return true
	end

	local trees, attempts = 0, 0
	while trees < 110 and attempts < 3000 do
		attempts += 1
		local x, z = sceneryRng:NextNumber(-175, 175), sceneryRng:NextNumber(-215, 50)
		if isFree(x, z) then
			local hit = workspace:Raycast(Vector3.new(x, 250, z), Vector3.new(0, -300, 0), params)
			if hit and hit.Position.Y < 70 then
				table.insert(placed, Vector2.new(x, z))
				trees += 1
				-- auf den Hügeln eher Tannen, im Tal gemischt
				local isPine = hit.Position.Y > 6 or sceneryRng:NextNumber() < 0.45
				local cf = CFrame.new(hit.Position - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, sceneryRng:NextNumber(0, math.pi * 2), 0)
				local model = placeProp(if isPine then "Pine" else "Tree", cf, sceneryRng:NextNumber(0.8, 1.35), scenery)
				local hue = sceneryRng:NextNumber(0.24, 0.33)
				if isPine then
					paint(model, "Needles", Color3.fromHSV(hue + 0.06, 0.6, sceneryRng:NextNumber(0.35, 0.45)))
				else
					paint(model, "Leaves", Color3.fromHSV(hue, 0.62, sceneryRng:NextNumber(0.55, 0.68)))
				end
			end
		end
	end

	-- Brunnen mitten auf dem Spawn-Platz
	buildFountain(scenery, FOUNTAIN_POSITION)

	-- Spawn-Platz: Pflaster statt glattem Beton und vier kleine Bäume an den Ecken
	local base = workspace:FindFirstChild("Base")
	local platform = base and base:FindFirstChild("Platform")
	if platform then
		platform.Material = Enum.Material.Cobblestone
		platform.Color = Color3.fromRGB(158, 150, 140)
	end
	for _, corner in { Vector3.new(-36, 1, -88), Vector3.new(36, 1, -88), Vector3.new(-36, 1, 12), Vector3.new(36, 1, 12) } do
		local planter = block({ Name = "Planter", Size = Vector3.new(7, 1.4, 7), CFrame = CFrame.new(corner + Vector3.new(0, 0.7, 0)), Color = Color3.fromRGB(120, 80, 48), Material = Enum.Material.WoodPlanks, Parent = scenery })
		block({ Name = "Soil", Size = Vector3.new(6, 0.2, 6), CFrame = planter.CFrame * CFrame.new(0, 0.65, 0), Color = Color3.fromRGB(70, 110, 45), Material = Enum.Material.Plastic, TopSurface = Enum.SurfaceType.Studs, Parent = scenery })
		local tree = placeProp("Tree", CFrame.new(corner + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, sceneryRng:NextNumber(0, math.pi * 2), 0), 0.7, scenery)
		paint(tree, "Leaves", Color3.fromRGB(95, 170, 70))
	end

	buildMarketplace(scenery, base)
	scenery.Parent = workspace
end

-- ── Cartoon-Look für die Oberfläche ──────────────────────────────────
-- Realistische Materialien (Gras, Holz, Stein …) werden glattes Plastik mit kräftigeren Farben.
-- Glas, Neon, Metall-Glanz der Kristalle und der Noppen-Rasen (Plastic) bleiben. Die Höhle bleibt unverändert.
local REALISTIC = {}
for _, name in { "Grass", "LeafyGrass", "Ground", "Mud", "Slate", "Rock", "Limestone", "Granite", "Basalt", "Sandstone", "Wood", "WoodPlanks", "Brick", "Marble", "Concrete", "Cobblestone", "Pebble", "Sand", "Fabric", "DiamondPlate", "Metal", "CorrodedMetal", "Asphalt", "Pavement", "Plaster", "CeramicTiles", "ClayRoofTiles", "RoofShingles" } do
	REALISTIC[Enum.Material[name]] = true
end

local function popColor(color: Color3): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, math.min(1, s * 1.3 + 0.04), math.min(1, v * 1.08 + 0.03))
end

-- Handgemachte Cartoon-Texturen (tools/blender/toon_textures.py, MaterialVariants "Toon…" im MaterialService).
-- Die Texturen sind fast weiß, die Teilfarbe färbt sie ein.
local TOON = {
	Grass = { Enum.Material.Grass, "ToonGrass" },
	Leaves = { Enum.Material.LeafyGrass, "ToonLeaves" },
	Bark = { Enum.Material.Wood, "ToonBark" },
	Planks = { Enum.Material.WoodPlanks, "ToonPlanks" },
	Stone = { Enum.Material.Cobblestone, "ToonStone" },
	Roof = { Enum.Material.RoofShingles, "ToonRoof" },
	Paving = { Enum.Material.Pavement, "ToonPaving" },
	Rock = { Enum.Material.Rock, "ToonRock" },
	Plaster = { Enum.Material.Plaster, "ToonPlaster" },
}

-- welches Cartoon-Material ein Teil bekommt: zuerst nach Name, sonst nach altem Material
local TOON_BY_NAME = {
	Leaves = "Leaves", Needles = "Leaves", Bush = "Leaves",
	Trunk = "Bark",
	Ground = "Grass", Floor = "Grass", Soil = "Grass",
}
local TOON_BY_MATERIAL = {
	[Enum.Material.Grass] = "Grass", [Enum.Material.LeafyGrass] = "Grass", [Enum.Material.Ground] = "Grass", [Enum.Material.Mud] = "Grass",
	[Enum.Material.Wood] = "Planks", [Enum.Material.WoodPlanks] = "Planks",
	[Enum.Material.Cobblestone] = "Paving", [Enum.Material.Pavement] = "Paving", [Enum.Material.Concrete] = "Paving", [Enum.Material.Marble] = "Paving", [Enum.Material.CeramicTiles] = "Paving",
	[Enum.Material.Slate] = "Stone", [Enum.Material.Brick] = "Stone", [Enum.Material.Granite] = "Stone", [Enum.Material.Limestone] = "Stone",
	[Enum.Material.Rock] = "Rock", [Enum.Material.Basalt] = "Rock", [Enum.Material.Sandstone] = "Rock",
	[Enum.Material.Plaster] = "Plaster", [Enum.Material.ClayRoofTiles] = "Roof", [Enum.Material.RoofShingles] = "Roof",
}

local function applyToon(part: BasePart, key: string)
	local toon = TOON[key]
	part.Material = toon[1]
	part.MaterialVariant = toon[2]
	if key ~= "Grass" and key ~= "Leaves" then -- Grün ist schon kräftig genug, sonst wirkt es neon
		part.Color = popColor(part.Color)
	end
end

local function stylizeSurface()
	local MaterialService = game:GetService("MaterialService")
	local hasToon = MaterialService:FindFirstChild("ToonGrass") ~= nil
	if hasToon then
		-- Gelände: Wiese und Berg mit Cartoon-Textur
		MaterialService:SetBaseMaterialOverride(Enum.Material.Grass, "ToonGrass")
		MaterialService:SetBaseMaterialOverride(Enum.Material.Rock, "ToonRock")
	end
	for _, name in { "World", "Scenery", "Plots", "Base" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, part in folder:GetDescendants() do
				if not part:IsA("BasePart") then
					continue
				end
				local studdedLawn = part.Material == Enum.Material.Plastic and part.TopSurface == Enum.SurfaceType.Studs
				local key = TOON_BY_NAME[part.Name]
				if key and not (studdedLawn or REALISTIC[part.Material]) then
					key = nil -- z. B. Neon-/Glas-Teile mit passendem Namen nicht anfassen
				end
				key = key or (if studdedLawn then "Grass" else TOON_BY_MATERIAL[part.Material])
				if hasToon and key then
					part.TopSurface = Enum.SurfaceType.Smooth
					applyToon(part, key)
				elseif REALISTIC[part.Material] then
					part.Material = Enum.Material.SmoothPlastic
					part.Color = popColor(part.Color)
				end
			end
		end
	end
end

-- ── Licht & Atmosphäre ──────────────────────────────────────────

-- Effekt holen oder anlegen und die Werte IMMER setzen (auch wenn er schon im Place liegt)
local function effect(className: string, props)
	local instance = Lighting:FindFirstChildOfClass(className) or Create(className, { Parent = Lighting })
	for key, value in props do
		instance[key] = value
	end
	return instance
end

-- Heller, bunter "Simulator"-Look – aber mit Tiefe: Nachmittagssonne (lange, weiche Schatten),
-- warmes Sonnenlicht, Dunst in der Ferne, leichte Tiefenunschärfe.
-- Tipp: In Studio Lighting → Technology = Future einstellen (Schatten von Fackeln & Kristallen);
-- das darf kein Skript setzen.
local function setupLighting()
	Lighting.ClockTime = 15.6 -- Nachmittag: Sonne steht schräg → sichtbare Schatten
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.6
	Lighting.ExposureCompensation = 0.05
	Lighting.Ambient = Color3.fromRGB(34, 32, 40) -- bestimmt, wie dunkel die Höhle ohne Fackeln ist
	Lighting.OutdoorAmbient = Color3.fromRGB(125, 132, 158) -- etwas dunkler → Schatten heben sich ab
	Lighting.ColorShift_Top = Color3.fromRGB(255, 236, 205) -- warmes Sonnenlicht
	Lighting.ColorShift_Bottom = Color3.fromRGB(150, 170, 220) -- kühles Licht von unten
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1 -- Metall, Glas & Wasser spiegeln den Himmel
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	effect("Atmosphere", { Density = 0.3, Offset = 0.2, Color = Color3.fromRGB(199, 222, 255), Decay = Color3.fromRGB(110, 145, 200), Glare = 0.3, Haze = 1.4 })
	effect("BloomEffect", { Intensity = 0.55, Size = 26, Threshold = 1.55 }) -- lässt Kristalle & Neon leuchten
	effect("ColorCorrectionEffect", { Saturation = 0.18, Contrast = 0.14, Brightness = 0.01, TintColor = Color3.fromRGB(255, 250, 242) })
	effect("SunRaysEffect", { Intensity = 0.09, Spread = 0.55 })
	-- Nur weit entfernte Dinge (Berg, Bäume am Rand) werden leicht weich
	effect("DepthOfFieldEffect", { FarIntensity = 0.18, FocusDistance = 55, InFocusRadius = 90, NearIntensity = 0 })
	local sky = Lighting:FindFirstChildOfClass("Sky") or Create("Sky", { Parent = Lighting })
	sky.SunAngularSize = 16
	sky.MoonAngularSize = 9
	sky.StarCount = 3000
	local clouds = Terrain:FindFirstChildOfClass("Clouds") or Create("Clouds", { Parent = Terrain })
	clouds.Cover = 0.6
	clouds.Density = 0.75
	clouds.Color = Color3.fromRGB(255, 255, 255)
	-- Wehende Grashalme (Terrain.Decoration) sind in Studio direkt am Terrain eingeschaltet – Skripte dürfen das nicht setzen.
end

function MapBuilder.BuildIfMissing()
	local built = false
	if not workspace:FindFirstChild("Cave") then
		buildLandscape() -- zuerst Berg & Fels, dann die Höhle hineingraben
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
	-- Alter Egg-Shop-Stand nur, wenn es den neuen Pet-Egg-Store (Workspace.PetEggStore) nicht gibt
	local base = workspace:FindFirstChild("Base")
	if base and not base:FindFirstChild("EggShop") and not workspace:FindFirstChild("PetEggStore") then
		buildEggShop(base, EGG_SHOP_CFRAME)
	end
	if not workspace:FindFirstChild("Scenery") then
		buildScenery()
		built = true
	end
	if built then
		stylizeSurface()
		setupLighting()
		print("[MapBuilder] Prototyp-Map gebaut.")
	end
end

-- Teleport-Ziel einer Zone: kurz hinter dem Eingang auf dem Boden des Raums, Blick in den Raum (+Z)
function MapBuilder.GetZoneSpawn(zoneId: number): CFrame?
	local c = CHAMBERS[zoneId]
	if not c then
		return nil
	end
	local position = Vector3.new(0, c.FloorY + 3, c.Z + 8)
	return CFrame.lookAt(position, position + Vector3.zAxis)
end

return MapBuilder
