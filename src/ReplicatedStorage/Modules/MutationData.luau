-- MutationData.luau
-- Placed in ReplicatedStorage.Modules.MutationData

export type WeatherConfig = {
	Id: string,
	DisplayName: string,
	Weight: number, -- Relative chance (sums to 100)
	MutationId: string,
	MutationName: string,
	Multiplier: number,
	ApplyChance: number, -- Base chance per tick/event to mutate a grown plant
	Color: Color3,
	FogColor: Color3,
	Ambient: Color3,
	Brightness: number,
	Duration: number, -- seconds
}

local MutationData = {}

MutationData.WeatherInterval = 600 -- 10 minutes between storms

MutationData.Weathers: { WeatherConfig } = {
	{
		Id = "Sunburst",
		DisplayName = "Sunburst",
		Weight = 40,
		MutationId = "Radiant",
		MutationName = "Radiant",
		Multiplier = 2,
		ApplyChance = 0.45,
		Color = Color3.fromRGB(255, 220, 90),
		FogColor = Color3.fromRGB(255, 230, 175),
		Ambient = Color3.fromRGB(165, 145, 95),
		Brightness = 3.2,
		Duration = 45,
	},
	{
		Id = "AcidRain",
		DisplayName = "Acid Rain",
		Weight = 30,
		MutationId = "Toxic",
		MutationName = "Toxic",
		Multiplier = 4,
		ApplyChance = 0.35,
		Color = Color3.fromRGB(80, 255, 110),
		FogColor = Color3.fromRGB(70, 145, 85),
		Ambient = Color3.fromRGB(55, 110, 65),
		Brightness = 1.6,
		Duration = 45,
	},
	{
		Id = "EMPStorm",
		DisplayName = "EMP Storm",
		Weight = 18,
		MutationId = "Glitched",
		MutationName = "Glitched",
		Multiplier = 10,
		ApplyChance = 0.25,
		Color = Color3.fromRGB(0, 235, 255),
		FogColor = Color3.fromRGB(45, 85, 120),
		Ambient = Color3.fromRGB(35, 75, 105),
		Brightness = 1.2,
		Duration = 40,
	},
	{
		Id = "BloodMoon",
		DisplayName = "Blood Moon",
		Weight = 9,
		MutationId = "Crimson",
		MutationName = "Crimson",
		Multiplier = 25,
		ApplyChance = 0.18,
		Color = Color3.fromRGB(255, 40, 55),
		FogColor = Color3.fromRGB(115, 25, 35),
		Ambient = Color3.fromRGB(95, 25, 35),
		Brightness = 0.9,
		Duration = 50,
	},
	{
		Id = "VoidEclipse",
		DisplayName = "Void Eclipse",
		Weight = 3,
		MutationId = "VoidTouched",
		MutationName = "Void-Touched",
		Multiplier = 100,
		ApplyChance = 0.12,
		Color = Color3.fromRGB(155, 65, 255),
		FogColor = Color3.fromRGB(22, 10, 38),
		Ambient = Color3.fromRGB(35, 15, 55),
		Brightness = 0.5,
		Duration = 60,
	},
}

MutationData.ById: { [string]: WeatherConfig } = {}
MutationData.ByMutationId: { [string]: WeatherConfig } = {}

for _, weather in ipairs(MutationData.Weathers) do
	MutationData.ById[weather.Id] = weather
	MutationData.ByMutationId[weather.MutationId] = weather
end

function MutationData.RollWeather(): WeatherConfig
	local totalWeight = 0
	for _, weather in ipairs(MutationData.Weathers) do
		totalWeight += weather.Weight
	end

	local roll = math.random() * totalWeight
	local cumulative = 0
	for _, weather in ipairs(MutationData.Weathers) do
		cumulative += weather.Weight
		if roll <= cumulative then
			return weather
		end
	end

	return MutationData.Weathers[1]
end

function MutationData.CalculateMultiplier(mutations: { string }): number
	local total = 1
	local seen: { [string]: boolean } = {}
	for _, mutId in ipairs(mutations) do
		if not seen[mutId] then
			seen[mutId] = true
			local config = MutationData.ByMutationId[mutId]
			if config then
				total *= config.Multiplier
			end
		end
	end
	return total
end

return MutationData
