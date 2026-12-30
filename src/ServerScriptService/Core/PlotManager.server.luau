-- PlotManager.server.luau
-- Placed in ServerScriptService.Core.PlotManager
-- Assigns floating plots under Workspace.Map.Plots to joining players.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PlotManager = {}
local AssignedPlots: { [number]: Model } = {} -- userId -> Plot Model
local PlotOwners: { [Model]: number } = {} -- Plot Model -> userId

local function getPlotsFolder(): Folder?
	local map = Workspace:FindFirstChild("Map")
	if not map then return nil end
	return map:FindFirstChild("Plots") :: Folder?
end

local function updateOwnerSign(plot: Model, ownerName: string?)
	local sign = plot:FindFirstChild("OwnerSign")
	if not sign then return end
	local surfaceGui = sign:FindFirstChildOfClass("SurfaceGui")
	if not surfaceGui then
		surfaceGui = Instance.new("SurfaceGui")
		surfaceGui.Face = Enum.NormalId.Front
		surfaceGui.Parent = sign
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Font = Enum.Font.GothamBold
		label.Parent = surfaceGui
	end
	local label = surfaceGui:FindFirstChild("Label") :: TextLabel?
	if label then
		label.Text = ownerName and (ownerName .. "'s Grove") or "Unclaimed Plot"
	end
end

function PlotManager.GetPlot(player: Player): Model?
	return AssignedPlots[player.UserId]
end

function PlotManager.AssignPlot(player: Player): Model?
	if AssignedPlots[player.UserId] then
		return AssignedPlots[player.UserId]
	end

	local plotsFolder = getPlotsFolder()
	if not plotsFolder then
		warn("[PlotManager] Missing Workspace.Map.Plots folder!")
		return nil
	end

	for _, child in ipairs(plotsFolder:GetChildren()) do
		if child:IsA("Model") and not PlotOwners[child] then
			PlotOwners[child] = player.UserId
			AssignedPlots[player.UserId] = child
			child:SetAttribute("OwnerUserId", player.UserId)
			updateOwnerSign(child, player.DisplayName)
			return child
		end
	end

	warn("[PlotManager] No free plots available for", player.Name)
	return nil
end

function PlotManager.ReleasePlot(player: Player)
	local plot = AssignedPlots[player.UserId]
	if not plot then return end

	PlotOwners[plot] = nil
	AssignedPlots[player.UserId] = nil
	plot:SetAttribute("OwnerUserId", nil)
	updateOwnerSign(plot, nil)

	-- Clean up active plants on this plot
	local activePlants = Workspace:FindFirstChild("ActivePlants")
	if activePlants then
		for _, plant in ipairs(activePlants:GetChildren()) do
			if plant:GetAttribute("OwnerUserId") == player.UserId then
				plant:Destroy()
			end
		end
	end
end

Players.PlayerAdded:Connect(function(player)
	PlotManager.AssignPlot(player)
end)

for _, player in ipairs(Players:GetPlayers()) do
	PlotManager.AssignPlot(player)
end

Players.PlayerRemoving:Connect(function(player)
	PlotManager.ReleasePlot(player)
end)

_G.RiftGrove = _G.RiftGrove or {}
_G.RiftGrove.Plots = PlotManager
