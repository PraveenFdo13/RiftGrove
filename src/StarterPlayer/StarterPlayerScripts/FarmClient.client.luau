-- FarmClient.client.luau
-- Placed in StarterPlayer.StarterPlayerScripts.FarmClient
-- Handles clicking soil slots to plant the currently selected seed from the hotbar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlantSeedRE = Remotes:WaitForChild("PlantSeed") :: RemoteEvent

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local target = mouse.Target
		if target and target.Parent and target.Parent.Name == "SoilSlots" then
			local plot = target.Parent.Parent
			if plot and plot:GetAttribute("OwnerUserId") == player.UserId then
				local seedId = _G.RiftGroveSelectedSeed or "QuartzSprout"
				PlantSeedRE:FireServer(target.Name, seedId)
			end
		end
	end
end)
