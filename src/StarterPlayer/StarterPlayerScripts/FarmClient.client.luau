-- FarmClient.client.luau
-- Placed in StarterPlayer.StarterPlayerScripts.FarmClient
-- Handles clicking soil slots to plant the selected seed and listening to shop updates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlantSeedRE = Remotes:WaitForChild("PlantSeed") :: RemoteEvent
local ShopUpdatedRE = Remotes:WaitForChild("ShopUpdated") :: RemoteEvent

-- Default selected seed (can be wired to your SeedShopUI / Hotbar later)
local selectedSeedId = "QuartzSprout"

ShopUpdatedRE.OnClientEvent:Connect(function(stock, nextRestockAt)
	-- Hook your SeedShopUI update here
	print("[RiftGrove] Seed shop restocked! Next restock at:", nextRestockAt)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local target = mouse.Target
		if target and target.Parent and target.Parent.Name == "SoilSlots" then
			local plot = target.Parent.Parent
			if plot and plot:GetAttribute("OwnerUserId") == player.UserId then
				PlantSeedRE:FireServer(target.Name, selectedSeedId)
			end
		end
	end
end)
