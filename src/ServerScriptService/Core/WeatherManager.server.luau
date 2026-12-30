-- WeatherManager.server.luau
-- Placed in ServerScriptService.Core.WeatherManager
-- Runs the 10-minute server-wide Weather Event loop and applies multiplicative mutations to grown plants.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local MutationData = require(Modules:WaitForChild("MutationData"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local WeatherChangedRE = Remotes:WaitForChild("WeatherChanged") :: RemoteEvent
local ServerAnnouncementRE = Remotes:WaitForChild("ServerAnnouncement") :: RemoteEvent
local VFXEventRE = Remotes:WaitForChild("VFXEvent") :: RemoteEvent

local WeatherManager = {}
WeatherManager.CurrentWeather = nil :: any
WeatherManager.NextWeatherAt = os.time() + MutationData.WeatherInterval

local function applyMutationWave(weatherCfg: any)
	for _, player in ipairs(Players:GetPlayers()) do
		local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
		if data then
			local luckMult = (data.OwnedPasses and data.OwnedPasses.DoubleLuck) and 2.0 or 1.0
			local chance = math.clamp(weatherCfg.ApplyChance * luckMult, 0, 1)

			for slotName, record in pairs(data.Plots) do
				-- Only fully grown plants can absorb storm mutations
				if (record.Elapsed or 0) >= record.GrowTime then
					if not table.find(record.Mutations, weatherCfg.MutationId) then
						if math.random() <= chance then
							table.insert(record.Mutations, weatherCfg.MutationId)
							VFXEventRE:FireClient(player, {
								Type = "Mutation",
								Color = weatherCfg.Color,
								Text = weatherCfg.MutationName .. " (" .. tostring(weatherCfg.Multiplier) .. "x)!",
							})
							if weatherCfg.Multiplier >= 10 then
								ServerAnnouncementRE:FireAllClients({
									Title = string.format("⚡ %s MUTATED A %s (%dx) CRYSTAL!", string.upper(player.DisplayName), string.upper(weatherCfg.MutationName), weatherCfg.Multiplier),
									Subtitle = "Struck by " .. weatherCfg.DisplayName .. "!",
									Color = weatherCfg.Color,
								})
							end
						end
					end
				end
			end
		end
	end
end

function WeatherManager.TriggerWeather(weatherId: string?, summonerName: string?)
	local weatherCfg = weatherId and MutationData.ById[weatherId] or MutationData.RollWeather()
	if not weatherCfg then
		weatherCfg = MutationData.RollWeather()
	end

	WeatherManager.CurrentWeather = weatherCfg
	WeatherManager.NextWeatherAt = os.time() + MutationData.WeatherInterval

	WeatherChangedRE:FireAllClients({
		Active = true,
		WeatherId = weatherCfg.Id,
		DisplayName = weatherCfg.DisplayName,
		MutationName = weatherCfg.MutationName,
		Multiplier = weatherCfg.Multiplier,
		Duration = weatherCfg.Duration,
		Summoner = summonerName,
		NextWeatherAt = WeatherManager.NextWeatherAt,
	})

	-- Pulse mutation chances during the storm
	task.spawn(function()
		local pulses = 3
		for i = 1, pulses do
			task.wait(math.max(5, weatherCfg.Duration / (pulses + 1)))
			if WeatherManager.CurrentWeather == weatherCfg then
				applyMutationWave(weatherCfg)
			end
		end
		task.wait(math.max(2, weatherCfg.Duration / (pulses + 1)))
		if WeatherManager.CurrentWeather == weatherCfg then
			WeatherManager.CurrentWeather = nil
			WeatherChangedRE:FireAllClients({
				Active = false,
				NextWeatherAt = WeatherManager.NextWeatherAt,
			})
		end
	end)
end

-- Natural 10-minute server loop
task.spawn(function()
	while true do
		task.wait(MutationData.WeatherInterval)
		WeatherManager.TriggerWeather(nil, nil)
	end
end)

_G.RiftGrove = _G.RiftGrove or {}
_G.RiftGrove.Weather = WeatherManager
