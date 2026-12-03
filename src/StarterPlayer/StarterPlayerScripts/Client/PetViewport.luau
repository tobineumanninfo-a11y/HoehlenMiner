-- PetViewport (ModuleScript) · StarterPlayerScripts/Client
-- Zeigt ein Pet aus ReplicatedStorage.PetModels als 3D-Bild in einem ViewportFrame (für Karten in der UI).
-- silhouette = true: nur der schwarze Umriss mit "???" (Pet noch nie geschlüpft).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Create = require(Shared:WaitForChild("Create"))

local PetViewport = {}

-- Hat der Spieler dieses Pet schon mal bekommen? (Pets lassen sich nicht löschen → Besitz = gezogen)
function PetViewport.HasPet(pets, petName: string): boolean
	if type(pets) ~= "table" then
		return false
	end
	for _, pet in pets do
		if type(pet) == "table" and pet.Name == petName then
			return true
		end
	end
	return false
end

function PetViewport.Create(petName: string, silhouette: boolean?, props): ViewportFrame
	local vp = Create("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1),
	})
	if silhouette then
		-- ImageColor3 färbt das gerenderte Bild: schwarz = reiner Umriss
		vp.ImageColor3 = Color3.new(0, 0, 0)
		vp.ImageTransparency = 0.15
	end

	local petModels = ReplicatedStorage:FindFirstChild("PetModels")
	local template = petModels and petModels:FindFirstChild(petName)
	if template and template:IsA("Model") then
		local model = template:Clone()
		model:PivotTo(CFrame.new())
		local cf, size = model:GetBoundingBox()
		-- Mitte auf (0,0,0), leicht schräg gedreht, damit man das Tier räumlich sieht
		model:PivotTo(CFrame.Angles(0, math.rad(-25), 0) * CFrame.new(-cf.Position))
		model.Parent = vp
		local camera = Create("Camera", { FieldOfView = 40, Parent = vp })
		local distance = math.max(size.Y, size.X, size.Z * 0.8) * 1.6
		camera.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.15, -distance), Vector3.zero)
		vp.CurrentCamera = camera
	end

	if silhouette then
		Create("TextLabel", {
			Name = "Unknown",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.2,
			Text = "???",
			ZIndex = 2,
			Parent = vp,
		}, {
			Create("UIPadding", {
				PaddingTop = UDim.new(0.22, 0),
				PaddingBottom = UDim.new(0.22, 0),
			}),
		})
	end

	if props then
		for key, value in props do
			vp[key] = value
		end
	end
	return vp
end

return PetViewport
