-- BoostHudController (LocalScript) · StarterPlayerScripts/Client
-- Zeigt die aktiven Markt-Boosts (Config.Boosts) mit Restzeit unter dem Status-Panel oben links.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Create = require(Shared:WaitForChild("Create"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer

local BOOST_COLORS = {
	Speed = Color3.fromRGB(255, 110, 110),
	Mining = Color3.fromRGB(255, 190, 90),
	Cash = Color3.fromRGB(110, 230, 130),
}

local gui = Create("ScreenGui", {
	Name = "Boosts",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local list = Create("Frame", {
	Name = "List",
	Position = UDim2.fromOffset(12, 142), -- direkt unter dem Status-Panel (12 + 124 + Abstand)
	Size = UDim2.fromOffset(270, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
})

local chips = {}
for index, boostId in Config.BoostOrder do
	local boost = Config.Boosts[boostId]
	local color = BOOST_COLORS[boostId] or Color3.new(1, 1, 1)
	local chip = Create("Frame", {
		Name = boostId,
		LayoutOrder = index,
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = Color3.fromRGB(22, 24, 30),
		BackgroundTransparency = 0.15,
		Visible = false,
		Parent = list,
	}, {
		Create("UICorner", { CornerRadius = UDim.new(0, 8) }),
		Create("UIStroke", { Color = color, Thickness = 1.5 }),
		Create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
	})
	Create("TextLabel", {
		Size = UDim2.fromScale(0.75, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = `{boost.Icon} {boost.DisplayName} aktiv`, -- kurz halten, sonst wird der Text abgeschnitten
		Parent = chip,
	})
	local timeLabel = Create("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.25, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = chip,
	})
	chips[boostId] = { Frame = chip, Time = timeLabel }
end

-- Restzeiten vom Server (Sekunden) + Zeitpunkt, an dem sie ankamen
local left, receivedAt = {}, os.clock()
ClientState.Observe(function(data)
	left = data.BoostsLeft or {}
	receivedAt = os.clock()
end)

while true do
	local elapsed = os.clock() - receivedAt
	for boostId, chip in chips do
		local remaining = math.ceil((left[boostId] or 0) - elapsed)
		chip.Frame.Visible = remaining > 0
		if remaining > 0 then
			chip.Time.Text = string.format("%d:%02d", remaining // 60, remaining % 60)
		end
	end
	task.wait(0.25)
end
