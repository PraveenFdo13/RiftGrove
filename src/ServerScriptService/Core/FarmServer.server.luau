-- FarmServer.server.luau
-- Placed in ServerScriptService.Core.FarmServer
-- Handles Remotes, rotating Seed Shop, planting, procedural crystal tree growth, harvesting, and selling.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeedData = require(Modules:WaitForChild("SeedData"))
local MutationData = require(Modules:WaitForChild("MutationData"))

-- Ensure Remotes folder and events exist
local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not Remotes then
	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	Remotes.Parent = ReplicatedStorage
end

local function ensureRemote(name: string): RemoteEvent
	local ev = Remotes:FindFirstChild(name)
	if not ev then
		ev = Instance.new("RemoteEvent")
		ev.Name = name
		ev.Parent = Remotes
	end
	return ev :: RemoteEvent
end

local PlantSeedRE = ensureRemote("PlantSeed")
local HarvestPlantRE = ensureRemote("HarvestPlant")
local BuySeedRE = ensureRemote("BuySeed")
local SellAllRE = ensureRemote("SellAll")
local ShopUpdatedRE = ensureRemote("ShopUpdated")
local StateSyncRE = ensureRemote("StateSync")
local NotifyRE = ensureRemote("Notify")
local OpenShopRE = ensureRemote("OpenShop")
ensureRemote("WeatherChanged")

local function syncPlayerState(player: Player)
	local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	StateSyncRE:FireClient(player, {
		Coins = data.Coins,
		Seeds = data.Seeds,
		HarvestedCount = #data.Harvested,
	})
end

local ActivePlants = Workspace:FindFirstChild("ActivePlants")
if not ActivePlants then
	ActivePlants = Instance.new("Folder")
	ActivePlants.Name = "ActivePlants"
	ActivePlants.Parent = Workspace
end

-- Rotating 5-minute Seed Shop
local SHOP_RESTOCK_INTERVAL = 300
local CurrentShopStock: { [string]: number } = {}

local function restockShop()
	CurrentShopStock = {}
	for seedId, cfg in pairs(SeedData) do
		if math.random() <= cfg.ShopChance then
			CurrentShopStock[seedId] = math.random(1, cfg.MaxStock)
		end
	end
	-- Always guarantee QuartzSprout is in stock
	if not CurrentShopStock.QuartzSprout then
		CurrentShopStock.QuartzSprout = 5
	end
	ShopUpdatedRE:FireAllClients(CurrentShopStock, os.time() + SHOP_RESTOCK_INTERVAL)
end

-- Procedural crystal tree model builder (no Blender required)
local function buildCrystalTree(seedCfg: any, slotPart: BasePart, ownerUserId: number, slotName: string): Model
	local model = Instance.new("Model")
	model.Name = "Plant_" .. ownerUserId .. "_" .. slotName
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("SlotName", slotName)
	model:SetAttribute("SeedId", seedCfg.Id)
	model:SetAttribute("Grown", false)

	local trunk = Instance.new("Part")
	trunk.Name = "Trunk"
	trunk.Anchored = true
	trunk.CanCollide = false
	trunk.Material = Enum.Material.Slate
	trunk.Color = seedCfg.TrunkColor
	trunk.Size = Vector3.new(0.8, 1.5, 0.8)
	trunk.CFrame = slotPart.CFrame * CFrame.new(0, 1.25, 0)
	trunk.Parent = model

	local crystal = Instance.new("Part")
	crystal.Name = "CrystalCrown"
	crystal.Anchored = true
	crystal.CanCollide = false
	crystal.Material = Enum.Material.Neon
	crystal.Color = seedCfg.CrystalColor
	crystal.Shape = Enum.PartType.Ball
	crystal.Size = Vector3.new(1, 1, 1)
	crystal.CFrame = trunk.CFrame * CFrame.new(0, 1.2, 0)
	crystal.Parent = model

	local particles = Instance.new("ParticleEmitter")
	particles.Name = "MutationParticles"
	particles.Rate = 0
	particles.Lifetime = NumberRange.new(0.8, 1.6)
	particles.Speed = NumberRange.new(1, 3)
	particles.Size = NumberSequence.new(0.35, 0)
	particles.Color = ColorSequence.new(seedCfg.CrystalColor)
	particles.Parent = crystal

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Harvest"
	prompt.ObjectText = seedCfg.DisplayName
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 12
	prompt.Enabled = false
	prompt.Parent = crystal

	prompt.Triggered:Connect(function(triggerPlayer)
		if triggerPlayer.UserId ~= ownerUserId then return end
		HarvestPlantRE:FireClient(triggerPlayer, slotName)
		_G.RiftGrove.Farm.HarvestSlot(triggerPlayer, slotName)
	end)

	model.PrimaryPart = trunk
	model.Parent = ActivePlants
	return model
end

local function updatePlantVisual(model: Model, seedCfg: any, progress: number, mutations: { string })
	local trunk = model:FindFirstChild("Trunk") :: BasePart?
	local crystal = model:FindFirstChild("CrystalCrown") :: BasePart?
	if not trunk or not crystal then return end

	local clamped = math.clamp(progress, 0.1, 1)
	local targetScale = seedCfg.BaseScale
	trunk.Size = Vector3.new(
		math.max(0.5, targetScale.X * 0.28 * clamped),
		math.max(1, targetScale.Y * 0.65 * clamped),
		math.max(0.5, targetScale.Z * 0.28 * clamped)
	)
	local basePos = trunk.Position - Vector3.new(0, trunk.Size.Y * 0.5, 0)
	-- Keep anchored above slot when scaling up
	local slotName = model:GetAttribute("SlotName")
	local ownerId = model:GetAttribute("OwnerUserId")
	local owner = ownerId and Players:GetPlayerByUserId(ownerId)
	local plot = owner and _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(owner)
	local slotsFolder = plot and plot:FindFirstChild("SoilSlots")
	local slotPart = slotsFolder and slotsFolder:FindFirstChild(slotName) :: BasePart?
	if slotPart then
		trunk.CFrame = slotPart.CFrame * CFrame.new(0, slotPart.Size.Y * 0.5 + trunk.Size.Y * 0.5, 0)
	end

	crystal.Size = Vector3.new(
		targetScale.X * 0.85 * clamped,
		targetScale.Y * 0.55 * clamped,
		targetScale.Z * 0.85 * clamped
	)
	crystal.CFrame = trunk.CFrame * CFrame.new(0, trunk.Size.Y * 0.5 + crystal.Size.Y * 0.25, 0)

	local isGrown = clamped >= 1
	model:SetAttribute("Grown", isGrown)
	local prompt = crystal:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = isGrown
	end

	if #mutations > 0 then
		local lastMut = mutations[#mutations]
		local mutCfg = MutationData.ByMutationId[lastMut]
		if mutCfg then
			crystal.Color = mutCfg.Color
			local emitter = crystal:FindFirstChild("MutationParticles") :: ParticleEmitter?
			if emitter then
				emitter.Color = ColorSequence.new(mutCfg.Color)
				emitter.Rate = 12
			end
		end
	end
end

local Farm = {}

function Farm.RestockShop()
	restockShop()
end

function Farm.InstantGrowAll(player: Player)
	local data = _G.RiftGrove.Data.Get(player)
	if not data then return end
	for _, record in pairs(data.Plots) do
		record.Elapsed = record.GrowTime
	end
end

function Farm.SpawnPlayerPlants(player: Player)
	local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	local plot = _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(player)
	if not data or not plot then return end

	local slotsFolder = plot:FindFirstChild("SoilSlots")
	if not slotsFolder then return end

	for slotName, record in pairs(data.Plots) do
		local slotPart = slotsFolder:FindFirstChild(slotName) :: BasePart?
		local seedCfg = SeedData[record.SeedId]
		if slotPart and seedCfg then
			record.Elapsed = record.Elapsed or 0
			local model = buildCrystalTree(seedCfg, slotPart, player.UserId, slotName)
			local progress = record.Elapsed / math.max(1, record.GrowTime)
			updatePlantVisual(model, seedCfg, progress, record.Mutations)
		end
	end
end

function Farm.HarvestSlot(player: Player, slotName: string)
	local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	local record = data.Plots[slotName]
	if not record then return end

	if (record.Elapsed or 0) < record.GrowTime then return end

	local seedCfg = SeedData[record.SeedId]
	if not seedCfg then return end

	local mult = MutationData.CalculateMultiplier(record.Mutations)
	local value = math.floor(seedCfg.BaseValue * mult)

	table.insert(data.Harvested, {
		SeedId = record.SeedId,
		Value = value,
		Mutations = record.Mutations,
	})
	data.Plots[slotName] = nil

	local modelName = "Plant_" .. player.UserId .. "_" .. slotName
	local model = ActivePlants:FindFirstChild(modelName)
	if model then
		model:Destroy()
	end
	syncPlayerState(player)
	NotifyRE:FireClient(player, string.format("Harvested %s (Worth %d)!", seedCfg.DisplayName, value))
end

BuySeedRE.OnServerEvent:Connect(function(player, seedId: string)
	local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	local cfg = SeedData[seedId]
	if not data or not cfg then return end

	local stock = CurrentShopStock[seedId] or 0
	if stock <= 0 then
		NotifyRE:FireClient(player, cfg.DisplayName .. " is out of stock!")
		return
	end
	if data.Coins < cfg.Cost then
		NotifyRE:FireClient(player, "Not enough Coins for " .. cfg.DisplayName .. "!")
		return
	end

	_G.RiftGrove.Data.AddCoins(player, -cfg.Cost)
	CurrentShopStock[seedId] = stock - 1
	data.Seeds[seedId] = (data.Seeds[seedId] or 0) + 1
	ShopUpdatedRE:FireAllClients(CurrentShopStock, os.time() + SHOP_RESTOCK_INTERVAL)
	syncPlayerState(player)
	NotifyRE:FireClient(player, "Bought 1x " .. cfg.DisplayName .. "!")
end)

PlantSeedRE.OnServerEvent:Connect(function(player, slotName: string, seedId: string)
	local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	local plot = _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(player)
	local cfg = SeedData[seedId]
	if not data or not plot or not cfg then return end

	if data.Plots[slotName] then return end
	if (data.Seeds[seedId] or 0) <= 0 then return end

	local slotsFolder = plot:FindFirstChild("SoilSlots")
	local slotPart = slotsFolder and slotsFolder:FindFirstChild(slotName) :: BasePart?
	if not slotPart then return end

	data.Seeds[seedId] -= 1
	local growMult = (data.OwnedPasses and data.OwnedPasses.FastGrow) and 0.5 or 1.0
	local record = {
		SeedId = seedId,
		Elapsed = 0,
		GrowTime = math.max(5, math.floor(cfg.GrowTime * growMult)),
		Mutations = {},
		Locked = false,
	}
	data.Plots[slotName] = record

	local model = buildCrystalTree(cfg, slotPart, player.UserId, slotName)
	updatePlantVisual(model, cfg, 0.1, record.Mutations)
	syncPlayerState(player)
end)

HarvestPlantRE.OnServerEvent:Connect(function(player, slotName: string)
	Farm.HarvestSlot(player, slotName)
end)

SellAllRE.OnServerEvent:Connect(function(player)
	local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data or #data.Harvested == 0 then
		NotifyRE:FireClient(player, "Nothing to sell yet!")
		return
	end

	local count = #data.Harvested
	local total = 0
	for _, item in ipairs(data.Harvested) do
		total += item.Value
	end
	data.Harvested = {}
	_G.RiftGrove.Data.AddCoins(player, total)
	syncPlayerState(player)
	NotifyRE:FireClient(player, string.format("Sold %d crystals for %d Coins!", count, total))
end)

-- Wire SeedShop & SellStand ProximityPrompts if present in Workspace.Map
task.spawn(function()
	local map = Workspace:FindFirstChild("Map")
	if not map then return end
	local seedShop = map:FindFirstChild("SeedShop")
	if seedShop then
		local prompt = seedShop:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(p)
				OpenShopRE:FireClient(p)
			end)
		end
	end
	local sellStand = map:FindFirstChild("SellStand")
	if sellStand then
		local prompt = sellStand:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(p)
				local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(p)
				if not data or #data.Harvested == 0 then
					NotifyRE:FireClient(p, "Nothing to sell yet!")
					return
				end
				local count = #data.Harvested
				local total = 0
				for _, item in ipairs(data.Harvested) do
					total += item.Value
				end
				data.Harvested = {}
				_G.RiftGrove.Data.AddCoins(p, total)
				syncPlayerState(p)
				NotifyRE:FireClient(p, string.format("Sold %d crystals for %d Coins!", count, total))
			end)
		end
	end
end)

-- Online-only growth update loop
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local data = _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
			if data then
				for slotName, record in pairs(data.Plots) do
					record.Elapsed = math.min(record.GrowTime, (record.Elapsed or 0) + 1)
					local model = ActivePlants:FindFirstChild("Plant_" .. player.UserId .. "_" .. slotName)
					local cfg = SeedData[record.SeedId]
					if model and cfg then
						local progress = record.Elapsed / math.max(1, record.GrowTime)
						updatePlantVisual(model, cfg, progress, record.Mutations)
					end
				end
			end
		end
	end
end)

-- Shop restock loop
task.spawn(function()
	restockShop()
	while true do
		task.wait(SHOP_RESTOCK_INTERVAL)
		restockShop()
	end
end)

-- Restore saved plants and sync initial UI when players join (online-only progress)
Players.PlayerAdded:Connect(function(player)
	task.wait(2)
	Farm.SpawnPlayerPlants(player)
	syncPlayerState(player)
	ShopUpdatedRE:FireClient(player, CurrentShopStock, os.time() + SHOP_RESTOCK_INTERVAL)
end)

_G.RiftGrove = _G.RiftGrove or {}
_G.RiftGrove.Farm = Farm
