-- PlotService (ModuleScript) · ServerScriptService/Server/Services
-- Grundstücke: Jeder Spieler bekommt beim Beitreten automatisch ein freies Grundstück aus Workspace.Plots,
-- erscheint dort und sieht seinen Namen auf dem Schild am Eingang. Beim Verlassen wird es wieder frei.
-- Erwartet: Workspace.Plots/PlotN (Model mit Attribut PlotIndex, Teilen OwnerSign und PlotSpawn).

local Players = game:GetService("Players")

local PlotService = {}

local plots: { Model } = {} -- nach PlotIndex sortiert
local plotOwner: { [Model]: Player } = {}
local playerPlot: { [Player]: Model } = {}
local assignedCallbacks: { (Player, Model) -> () } = {}

local function setSignText(plot: Model, text: string)
	local sign = plot:FindFirstChild("OwnerSign")
	if not sign then
		return
	end
	for _, gui in sign:GetChildren() do
		local label = gui:IsA("SurfaceGui") and gui:FindFirstChild("Info")
		if label then
			label.Text = text
		end
	end
end

local function freeText(plot: Model): string
	return `Grundstück {plot:GetAttribute("PlotIndex")} · Frei`
end

-- Charakter auf das eigene Grundstück setzen
local function teleportToPlot(player: Player, character: Model)
	local plot = playerPlot[player]
	local spawn = plot and plot:FindFirstChild("PlotSpawn")
	if not spawn or not character:WaitForChild("HumanoidRootPart", 10) then
		return
	end
	task.wait() -- erst nach dem Standard-Spawn versetzen
	if character.Parent then
		character:PivotTo(spawn.CFrame + Vector3.new(0, 3, 0))
	end
end

local function assign(player: Player)
	if playerPlot[player] then
		return
	end
	for _, plot in plots do
		if not plotOwner[plot] then
			plotOwner[plot] = player
			playerPlot[player] = plot
			plot:SetAttribute("OwnerUserId", player.UserId)
			player:SetAttribute("PlotIndex", plot:GetAttribute("PlotIndex"))
			setSignText(plot, `{player.DisplayName}s Grundstück`)
			for _, callback in assignedCallbacks do
				task.spawn(callback, player, plot)
			end
			return
		end
	end
	warn(`[Plots] Kein freies Grundstück für {player.Name}`)
end

local function release(player: Player)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	playerPlot[player] = nil
	plotOwner[plot] = nil
	plot:SetAttribute("OwnerUserId", nil)
	setSignText(plot, freeText(plot))
end

function PlotService.GetPlot(player: Player): Model?
	return playerPlot[player]
end

function PlotService.GetOwner(plot: Model): Player?
	return plotOwner[plot]
end

function PlotService.GetPlots(): { Model }
	return plots
end

-- callback(player, plot), sobald ein Spieler ein Grundstück bekommt
function PlotService.OnAssigned(callback: (Player, Model) -> ())
	table.insert(assignedCallbacks, callback)
end

function PlotService.Init()
	local folder = workspace:FindFirstChild("Plots")
	if not folder then
		warn("[Plots] Workspace.Plots fehlt – keine Grundstücke.")
		return
	end
	for _, plot in folder:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("PlotIndex") then
			table.insert(plots, plot)
			setSignText(plot, freeText(plot))
		end
	end
	table.sort(plots, function(a, b)
		return a:GetAttribute("PlotIndex") < b:GetAttribute("PlotIndex")
	end)

	local function onPlayerAdded(player: Player)
		assign(player)
		player.CharacterAdded:Connect(function(character)
			teleportToPlot(player, character)
		end)
		if player.Character then
			task.spawn(teleportToPlot, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(release)
end

return PlotService
