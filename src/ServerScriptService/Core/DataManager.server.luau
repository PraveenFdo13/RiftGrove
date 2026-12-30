-- DataManager.server.luau
-- Placed in ServerScriptService.Core.DataManager
-- Manages player data, DataStoreService persistence, and leaderstats (online-only growth).

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local DATASTORE_NAME = "RiftGrove_PlayerData_v1"
local AUTOSAVE_INTERVAL = 120

local store
local ok, err = pcall(function()
	store = DataStoreService:GetDataStore(DATASTORE_NAME)
end)
if not ok then
	warn("[DataManager] DataStore unavailable (Studio API access off?):", err)
end

export type PlantRecord = {
	SeedId: string,
	Elapsed: number, -- seconds grown while online
	GrowTime: number, -- effective seconds needed
	Mutations: { string },
	Locked: boolean?,
}

export type PlayerData = {
	Coins: number,
	WaterCans: number,
	Seeds: { [string]: number }, -- seedId -> count
	Harvested: { { SeedId: string, Value: number, Mutations: { string } } },
	Plots: { [string]: PlantRecord }, -- slotName -> PlantRecord
	OwnedPasses: { [string]: boolean },
}

local function defaultData(): PlayerData
	return {
		Coins = 100,
		WaterCans = 5,
		Seeds = {
			QuartzSprout = 2,
		},
		Harvested = {},
		Plots = {},
		OwnedPasses = {},
	}
end

local Profiles: { [number]: PlayerData } = {}

local DataManager = {}

function DataManager.Get(player: Player): PlayerData?
	return Profiles[player.UserId]
end

function DataManager.AddCoins(player: Player, amount: number)
	local data = Profiles[player.UserId]
	if not data then return end
	data.Coins = math.max(0, data.Coins + math.floor(amount))
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats and leaderstats:FindFirstChild("Coins") then
		leaderstats.Coins.Value = data.Coins
	end
end

function DataManager.Save(player: Player)
	local data = Profiles[player.UserId]
	if not data or not store then return end

	local key = "Player_" .. tostring(player.UserId)
	local success, saveErr = pcall(function()
		store:SetAsync(key, data)
	end)
	if not success then
		warn("[DataManager] Failed to save data for", player.Name, saveErr)
	end
end

local function loadPlayer(player: Player)
	local data: PlayerData = defaultData()

	if store then
		local key = "Player_" .. tostring(player.UserId)
		local success, result = pcall(function()
			return store:GetAsync(key)
		end)
		if success and type(result) == "table" then
			-- Merge defaults in case new fields were added
			for k, v in pairs(result) do
				(data :: any)[k] = v
			end
		elseif not success then
			warn("[DataManager] Failed to load data for", player.Name, result)
		end
	end

	Profiles[player.UserId] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coinsValue = Instance.new("IntValue")
	coinsValue.Name = "Coins"
	coinsValue.Value = data.Coins
	coinsValue.Parent = leaderstats
end

Players.PlayerAdded:Connect(loadPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(loadPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	DataManager.Save(player)
	Profiles[player.UserId] = nil
end)

game:BindToClose(function()
	if RunService:IsStudio() then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		DataManager.Save(player)
	end
end)

-- Periodic autosave
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(DataManager.Save, player)
		end
	end
end)

_G.RiftGrove = _G.RiftGrove or {}
_G.RiftGrove.Data = DataManager
