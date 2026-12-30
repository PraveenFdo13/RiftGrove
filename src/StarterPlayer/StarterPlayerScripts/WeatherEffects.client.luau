-- WeatherEffects.client.luau
-- Placed in StarterPlayer.StarterPlayerScripts.WeatherEffects
-- Smoothly tweens Lighting & Atmosphere when a server-wide Weather Event starts or ends.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local MutationData = require(Modules:WaitForChild("MutationData"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local WeatherChangedRE = Remotes:WaitForChild("WeatherChanged") :: RemoteEvent

local defaultLighting = {
	Ambient = Lighting.Ambient,
	FogColor = Lighting.FogColor,
	Brightness = Lighting.Brightness,
}

local tweenInfo = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

WeatherChangedRE.OnClientEvent:Connect(function(payload)
	if payload and payload.Active then
		local cfg = MutationData.ById[payload.WeatherId]
		if cfg then
			TweenService:Create(Lighting, tweenInfo, {
				Ambient = cfg.Ambient,
				FogColor = cfg.FogColor,
				Brightness = cfg.Brightness,
			}):Play()
		end
		if payload.Summoner then
			print(string.format("[Weather] %s summoned a %s! (%s %dx)",
				payload.Summoner, payload.DisplayName, payload.MutationName, payload.Multiplier))
		else
			print(string.format("[Weather] %s started! (%s %dx)",
				payload.DisplayName, payload.MutationName, payload.Multiplier))
		end
	else
		TweenService:Create(Lighting, tweenInfo, defaultLighting):Play()
		print("[Weather] The skies have cleared.")
	end
end)
