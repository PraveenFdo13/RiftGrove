-- FarmServer.server.luau
-- Placed in ServerScriptService.Core.FarmServer
-- Handles Remotes, rotating Seed Shop, planting, watering, locking, procedural multi-crystal trees,
-- live overhead BillboardGuis, harvesting, and individual / bulk selling.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeedData = require(Modules:WaitForChild("SeedData"))
local MutationData = require(Modules:WaitForChild("MutationData"))
local FormatNumber = require(Modules:WaitForChild("FormatNumber"))

-- Ensure Remotes folder and all events exist immediately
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
local BuyWaterRE = ensureRemote("BuyWater")
local SellAllRE = ensureRemote("SellAll")
local SellItemRE = ensureRemote("SellItem")
local WaterPlantRE = ensureRemote("WaterPlant")
local ToggleLockRE = ensureRemote("ToggleLock")
local ShopUpdatedRE = ensureRemote("ShopUpdated")
local StateSyncRE = ensureRemote("StateSync")
local RequestSyncRE = ensureRemote("RequestSync")
local NotifyRE = ensureRemote("Notify")
local OpenShopRE = ensureRemote("OpenShop")
local OpenSellRE = ensureRemote("OpenSell")
local VFXEventRE = ensureRemote("VFXEvent")
local ServerAnnouncementRE = ensureRemote("ServerAnnouncement")
ensureRemote("WeatherChanged")

local RARE_RARITIES = {
	Rare = true,
	Epic = true,
	Legendary = true,
	Mythic = true,
}

local WATER_COIN_PACK_COST = 75
local WATER_COIN_PACK_QTY = 5

local ActivePlants = Workspace:FindFirstChild("ActivePlants")
if not ActivePlants then
	ActivePlants = Instance.new("Folder")
	ActivePlants.Name = "ActivePlants"
	ActivePlants.Parent = Workspace
end

-- Rotating 5-minute Seed Shop
local SHOP_RESTOCK_INTERVAL = 300
local CurrentShopStock: { [string]: number } = {}
local NextRestockAt = os.time() + SHOP_RESTOCK_INTERVAL

local function restockShop()
	CurrentShopStock = {}
	for seedId, cfg in pairs(SeedData) do
		if math.random() <= cfg.ShopChance then
			CurrentShopStock[seedId] = math.random(1, cfg.MaxStock)
		end
	end
	-- Always guarantee starter seeds are in stock
	CurrentShopStock.QuartzSprout = math.max(CurrentShopStock.QuartzSprout or 0, 6)
	CurrentShopStock.AmberFern = math.max(CurrentShopStock.AmberFern or 0, 3)
	NextRestockAt = os.time() + SHOP_RESTOCK_INTERVAL
	ShopUpdatedRE:FireAllClients(CurrentShopStock, NextRestockAt)
end

-- Generate unique IDs for harvested crystals (used for individual selling & trading)
local nextItemUid = 1
local function makeItemUid(): string
	nextItemUid += 1
	return tostring(os.time()) .. "_" .. tostring(nextItemUid)
end

local function ensureHarvestedUids(data: any)
	for _, item in ipairs(data.Harvested) do
		if not item.Uid then
			item.Uid = makeItemUid()
		end
	end
end

local function syncPlayerState(player: Player)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	if data.WaterCans == nil then data.WaterCans = 5 end
	ensureHarvestedUids(data)
	StateSyncRE:FireClient(player, {
		Coins = data.Coins,
		WaterCans = data.WaterCans,
		Seeds = data.Seeds,
		Harvested = data.Harvested,
		HarvestedCount = #data.Harvested,
	})
end

-- Watering cooldowns: [userId .. "_" .. slotName] = lastWaterTime
local WaterCooldowns: { [string]: number } = {}
local WATER_COOLDOWN = 5

-- Procedural multi-crystal tree builder with BillboardGui + Water/Harvest ProximityPrompt
local function buildCrystalTree(seedCfg: any, slotPart: BasePart, ownerUserId: number, slotName: string): Model
	local model = Instance.new("Model")
	model.Name = "Plant_" .. ownerUserId .. "_" .. slotName
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("SlotName", slotName)
	model:SetAttribute("SeedId", seedCfg.Id)
	model:SetAttribute("Grown", false)
	model:SetAttribute("Locked", false)

	local trunk = Instance.new("Part")
	trunk.Name = "Trunk"
	trunk.Anchored = true
	trunk.CanCollide = false
	trunk.Material = Enum.Material.Wood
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

	-- Side crystal shards for richer silhouette
	for i = 1, 3 do
		local shard = Instance.new("Part")
		shard.Name = "Shard" .. i
		shard.Anchored = true
		shard.CanCollide = false
		shard.Material = Enum.Material.Neon
		shard.Color = seedCfg.CrystalColor
		shard.Size = Vector3.new(0.5, 1.2, 0.5)
		shard.Parent = model
	end

	local light = Instance.new("PointLight")
	light.Name = "CrystalLight"
	light.Color = seedCfg.CrystalColor
	light.Range = 12
	light.Brightness = 1.4
	light.Parent = crystal

	local particles = Instance.new("ParticleEmitter")
	particles.Name = "MutationParticles"
	particles.Rate = 2
	particles.Lifetime = NumberRange.new(0.8, 1.6)
	particles.Speed = NumberRange.new(1, 2.5)
	particles.Size = NumberSequence.new(0.3, 0)
	particles.Color = ColorSequence.new(seedCfg.CrystalColor)
	particles.Parent = crystal

	-- Overhead BillboardGui showing name, growth %, mutations, and value
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StatusGui"
	billboard.Size = UDim2.new(0, 190, 0, 58)
	billboard.StudsOffset = Vector3.new(0, 3.8, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 45
	billboard.Parent = crystal

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	bg.BackgroundTransparency = 0.25
	bg.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -8, 0, 22)
	titleLbl.Position = UDim2.new(0, 4, 0, 3)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextColor3 = seedCfg.CrystalColor
	titleLbl.Text = seedCfg.DisplayName
	titleLbl.Parent = bg

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "Sub"
	subLbl.Size = UDim2.new(1, -8, 0, 28)
	subLbl.Position = UDim2.new(0, 4, 0, 25)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextSize = 11
	subLbl.TextWrapped = true
	subLbl.TextColor3 = Color3.fromRGB(220, 230, 245)
	subLbl.Text = "Growing: 10%"
	subLbl.Parent = bg

	-- Primary prompt: Water while growing, Harvest when grown
	local promptAttach = Instance.new("Attachment")
	promptAttach.Name = "PromptAttach"
	promptAttach.Position = Vector3.new(0, 1.5, 0)
	promptAttach.Parent = trunk

	local mainPrompt = Instance.new("ProximityPrompt")
	mainPrompt.Name = "MainPrompt"
	mainPrompt.ActionText = "Water (+15%)"
	mainPrompt.ObjectText = seedCfg.DisplayName
	mainPrompt.KeyboardKeyCode = Enum.KeyCode.E
	mainPrompt.HoldDuration = 0
	mainPrompt.MaxActivationDistance = 14
	mainPrompt.RequiresLineOfSight = false
	mainPrompt.Enabled = true
	mainPrompt.Parent = promptAttach

	mainPrompt.Triggered:Connect(function(triggerPlayer)
		if triggerPlayer.UserId ~= ownerUserId then return end
		if model:GetAttribute("Grown") then
			_G.RiftGrove.Farm.HarvestSlot(triggerPlayer, slotName)
		else
			_G.RiftGrove.Farm.WaterSlot(triggerPlayer, slotName)
		end
	end)

	-- Secondary prompt (F key): Lock/Unlock grown trophy plant
	local lockPrompt = Instance.new("ProximityPrompt")
	lockPrompt.Name = "LockPrompt"
	lockPrompt.ActionText = "Lock Trophy"
	lockPrompt.ObjectText = seedCfg.DisplayName
	lockPrompt.KeyboardKeyCode = Enum.KeyCode.F
	lockPrompt.HoldDuration = 0
	lockPrompt.MaxActivationDistance = 14
	lockPrompt.RequiresLineOfSight = false
	lockPrompt.Enabled = false
	lockPrompt.Parent = promptAttach

	lockPrompt.Triggered:Connect(function(triggerPlayer)
		if triggerPlayer.UserId ~= ownerUserId then return end
		_G.RiftGrove.Farm.ToggleLock(triggerPlayer, slotName)
	end)

	model.PrimaryPart = trunk
	model.Parent = ActivePlants
	return model
end

local function updatePlantVisual(model: Model, seedCfg: any, progress: number, mutations: { string }, locked: boolean?)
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

	local slotName = model:GetAttribute("SlotName")
	local ownerId = model:GetAttribute("OwnerUserId")
	local owner = ownerId and Players:GetPlayerByUserId(ownerId)
	local plot = owner and _G.RiftGrove and _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(owner)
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

	-- Position side shards around crystal crown
	local activeColor = seedCfg.CrystalColor
	if #mutations > 0 then
		local lastMut = mutations[#mutations]
		local mutCfg = MutationData.ByMutationId[lastMut]
		if mutCfg then
			activeColor = mutCfg.Color
		end
	end

	crystal.Color = activeColor
	local light = crystal:FindFirstChild("CrystalLight") :: PointLight?
	if light then
		light.Color = activeColor
	end

	for i = 1, 3 do
		local shard = model:FindFirstChild("Shard" .. i) :: BasePart?
		if shard then
			local angle = math.rad(i * 120)
			local offset = Vector3.new(math.cos(angle) * crystal.Size.X * 0.45, -crystal.Size.Y * 0.1, math.sin(angle) * crystal.Size.Z * 0.45)
			shard.Size = Vector3.new(
				math.max(0.3, targetScale.X * 0.22 * clamped),
				math.max(0.8, targetScale.Y * 0.38 * clamped),
				math.max(0.3, targetScale.Z * 0.22 * clamped)
			)
			shard.Color = activeColor
			shard.CFrame = (crystal.CFrame + offset) * CFrame.Angles(math.rad(22), angle, math.rad(18))
		end
	end

	local isGrown = clamped >= 1
	local isLocked = locked == true
	model:SetAttribute("Grown", isGrown)
	model:SetAttribute("Locked", isLocked)

	local promptAttach = trunk:FindFirstChild("PromptAttach")
	if promptAttach then
		local mainPrompt = promptAttach:FindFirstChild("MainPrompt") :: ProximityPrompt?
		local lockPrompt = promptAttach:FindFirstChild("LockPrompt") :: ProximityPrompt?
		if mainPrompt then
			if isGrown then
				mainPrompt.ActionText = isLocked and "Locked (Press F)" or "Harvest"
				mainPrompt.Enabled = not isLocked
			else
				mainPrompt.ActionText = "Water (+15%)"
				mainPrompt.Enabled = true
			end
		end
		if lockPrompt then
			lockPrompt.Enabled = isGrown
			lockPrompt.ActionText = isLocked and "Unlock Trophy" or "Lock Trophy"
		end
	end

	-- Update BillboardGui text
	local billboard = crystal:FindFirstChild("StatusGui")
	local bg = billboard and billboard:FindFirstChildOfClass("Frame")
	local subLbl = bg and bg:FindFirstChild("Sub") :: TextLabel?
	if subLbl then
		local mult = MutationData.CalculateMultiplier(mutations)
		local val = math.floor(seedCfg.BaseValue * mult)
		if isGrown then
			local lockTag = isLocked and " [LOCKED]" or ""
			if #mutations > 0 then
				subLbl.Text = string.format("%s (%dx) | %s Coins%s", table.concat(mutations, "+"), mult, FormatNumber(val), lockTag)
			else
				subLbl.Text = string.format("READY | %s Coins%s", FormatNumber(val), lockTag)
			end
		else
			subLbl.Text = string.format("Growing: %d%% (Press E to Water)", math.floor(clamped * 100))
		end
	end

	local emitter = crystal:FindFirstChild("MutationParticles") :: ParticleEmitter?
	if emitter then
		emitter.Color = ColorSequence.new(activeColor)
		emitter.Rate = (#mutations > 0) and 14 or (isGrown and 4 or 1)
	end
end

local Farm = {}

function Farm.SyncPlayer(player: Player)
	syncPlayerState(player)
end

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

function Farm.WaterSlot(player: Player, slotName: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	local record = data.Plots[slotName]
	if not record then return end
	if (record.Elapsed or 0) >= record.GrowTime then return end

	if (data.WaterCans or 0) <= 0 then
		NotifyRE:FireClient(player, "Out of Water Cans! Buy more at the Seed Shop or Store.")
		return
	end

	local key = tostring(player.UserId) .. "_" .. slotName
	local now = os.clock()
	if WaterCooldowns[key] and (now - WaterCooldowns[key]) < 3 then
		NotifyRE:FireClient(player, "Plant was just watered! Wait a moment.")
		return
	end
	WaterCooldowns[key] = now

	data.WaterCans -= 1
	local boost = math.max(4, math.floor(record.GrowTime * 0.20))
	record.Elapsed = math.min(record.GrowTime, (record.Elapsed or 0) + boost)
	local model = ActivePlants:FindFirstChild("Plant_" .. player.UserId .. "_" .. slotName)
	local cfg = SeedData[record.SeedId]
	if model and cfg then
		updatePlantVisual(model, cfg, record.Elapsed / math.max(1, record.GrowTime), record.Mutations, record.Locked)
		local crown = model:FindFirstChild("CrystalCrown") :: BasePart?
		if crown then
			VFXEventRE:FireClient(player, { Type = "Water", Pos = crown.Position, Color = Color3.fromRGB(70, 215, 255) })
		end
	end
	syncPlayerState(player)
	NotifyRE:FireClient(player, string.format("Watered %s (+%ds)! Water left: %d", cfg and cfg.DisplayName or slotName, boost, data.WaterCans))
end

function Farm.ToggleLock(player: Player, slotName: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	local record = data.Plots[slotName]
	if not record then return end
	record.Locked = not (record.Locked == true)
	local model = ActivePlants:FindFirstChild("Plant_" .. player.UserId .. "_" .. slotName)
	local cfg = SeedData[record.SeedId]
	if model and cfg then
		updatePlantVisual(model, cfg, (record.Elapsed or 0) / math.max(1, record.GrowTime), record.Mutations, record.Locked)
	end
	NotifyRE:FireClient(player, record.Locked and "Locked crystal as trophy!" or "Unlocked crystal for harvest.")
end

function Farm.SpawnPlayerPlants(player: Player)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	local plot = _G.RiftGrove and _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(player)
	if not data or not plot then return end

	local slotsFolder = plot:FindFirstChild("SoilSlots")
	if not slotsFolder then return end

	for slotName, record in pairs(data.Plots) do
		local existing = ActivePlants:FindFirstChild("Plant_" .. player.UserId .. "_" .. slotName)
		if not existing then
			local slotPart = slotsFolder:FindFirstChild(slotName) :: BasePart?
			local seedCfg = SeedData[record.SeedId]
			if slotPart and seedCfg then
				record.Elapsed = record.Elapsed or 0
				local model = buildCrystalTree(seedCfg, slotPart, player.UserId, slotName)
				local progress = record.Elapsed / math.max(1, record.GrowTime)
				updatePlantVisual(model, seedCfg, progress, record.Mutations, record.Locked)
			end
		end
	end
end

function Farm.HarvestSlot(player: Player, slotName: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	local record = data.Plots[slotName]
	if not record then return end
	if record.Locked then
		NotifyRE:FireClient(player, "This plant is locked! Press F to unlock it first.")
		return
	end
	if (record.Elapsed or 0) < record.GrowTime then return end

	local seedCfg = SeedData[record.SeedId]
	if not seedCfg then return end

	local mult = MutationData.CalculateMultiplier(record.Mutations)
	local value = math.floor(seedCfg.BaseValue * mult)

	table.insert(data.Harvested, {
		Uid = makeItemUid(),
		SeedId = record.SeedId,
		DisplayName = seedCfg.DisplayName,
		Value = value,
		Multiplier = mult,
		Mutations = record.Mutations,
	})
	data.Plots[slotName] = nil

	local modelName = "Plant_" .. player.UserId .. "_" .. slotName
	local model = ActivePlants:FindFirstChild(modelName)
	local burstPos = nil
	if model then
		local crown = model:FindFirstChild("CrystalCrown") :: BasePart?
		burstPos = crown and crown.Position or nil
		model:Destroy()
	end
	syncPlayerState(player)
	VFXEventRE:FireClient(player, {
		Type = "Harvest",
		Pos = burstPos,
		Color = seedCfg.CrystalColor,
		Text = "+" .. seedCfg.DisplayName .. " (" .. FormatNumber(value) .. ")",
	})
	if RARE_RARITIES[seedCfg.Rarity] or mult >= 10 then
		ServerAnnouncementRE:FireAllClients({
			Title = string.format("🌟 %s HARVESTED A %s %s!", string.upper(player.DisplayName), string.upper(seedCfg.Rarity), string.upper(seedCfg.DisplayName)),
			Subtitle = string.format("Worth %s Coins (%dx Multiplier)!", FormatNumber(value), mult),
			Color = seedCfg.CrystalColor,
		})
	end
	NotifyRE:FireClient(player, string.format("Harvested %s (%s Coins)!", seedCfg.DisplayName, FormatNumber(value)))
end

function Farm.SellAll(player: Player)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data or #data.Harvested == 0 then
		NotifyRE:FireClient(player, "Your bag is empty — harvest a crystal first!")
		return
	end

	local count = #data.Harvested
	local total = 0
	for _, item in ipairs(data.Harvested) do
		total += item.Value
	end
	if data.OwnedPasses and data.OwnedPasses.VIPPlot then
		total = math.floor(total * 1.25)
	end
	data.Harvested = {}
	_G.RiftGrove.Data.AddCoins(player, total)
	syncPlayerState(player)
	VFXEventRE:FireClient(player, {
		Type = "Sell",
		Amount = total,
		Text = "+" .. FormatNumber(total) .. " COINS!",
	})
	NotifyRE:FireClient(player, string.format("Sold %d crystals for %s Coins!", count, FormatNumber(total)))
end

function Farm.SellSingle(player: Player, uid: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	ensureHarvestedUids(data)
	for i, item in ipairs(data.Harvested) do
		if item.Uid == uid then
			local value = item.Value or 0
			if data.OwnedPasses and data.OwnedPasses.VIPPlot then
				value = math.floor(value * 1.25)
			end
			local name = item.DisplayName or item.SeedId
			table.remove(data.Harvested, i)
			_G.RiftGrove.Data.AddCoins(player, value)
			syncPlayerState(player)
			VFXEventRE:FireClient(player, {
				Type = "Sell",
				Amount = value,
				Text = "+" .. FormatNumber(value) .. " COINS!",
			})
			NotifyRE:FireClient(player, string.format("Sold %s for %s Coins!", name, FormatNumber(value)))
			return
		end
	end
end

BuyWaterRE.OnServerEvent:Connect(function(player)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	if data.Coins < WATER_COIN_PACK_COST then
		NotifyRE:FireClient(player, string.format("Need %d Coins for +%d Water Cans!", WATER_COIN_PACK_COST, WATER_COIN_PACK_QTY))
		return
	end
	_G.RiftGrove.Data.AddCoins(player, -WATER_COIN_PACK_COST)
	data.WaterCans = (data.WaterCans or 0) + WATER_COIN_PACK_QTY
	syncPlayerState(player)
	VFXEventRE:FireClient(player, { Type = "Buy" })
	NotifyRE:FireClient(player, string.format("Bought +%d Water Cans!", WATER_COIN_PACK_QTY))
end)

BuySeedRE.OnServerEvent:Connect(function(player, seedId: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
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
	ShopUpdatedRE:FireAllClients(CurrentShopStock, NextRestockAt)
	syncPlayerState(player)
	VFXEventRE:FireClient(player, { Type = RARE_RARITIES[cfg.Rarity] and "RarePull" or "Buy", Color = cfg.CrystalColor })
	if RARE_RARITIES[cfg.Rarity] then
		ServerAnnouncementRE:FireAllClients({
			Title = string.format("💎 %s PULLED A %s %s!", string.upper(player.DisplayName), string.upper(cfg.Rarity), string.upper(cfg.DisplayName)),
			Subtitle = "A rare crystal seed has entered the grove!",
			Color = cfg.CrystalColor,
		})
	end
	NotifyRE:FireClient(player, "Bought 1x " .. cfg.DisplayName .. "!")
end)

PlantSeedRE.OnServerEvent:Connect(function(player, slotName: string, seedId: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	local plot = _G.RiftGrove and _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(player)
	local cfg = SeedData[seedId]
	if not data or not plot or not cfg then return end

	if data.Plots[slotName] then
		NotifyRE:FireClient(player, "This soil slot already has a plant!")
		return
	end
	if (data.Seeds[seedId] or 0) <= 0 then
		NotifyRE:FireClient(player, "No " .. cfg.DisplayName .. " seeds left — buy more at the Seed Shop!")
		return
	end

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
	updatePlantVisual(model, cfg, 0.1, record.Mutations, record.Locked)
	syncPlayerState(player)
	VFXEventRE:FireClient(player, { Type = "Plant", Pos = slotPart.Position + Vector3.new(0, 1.5, 0), Color = cfg.CrystalColor })
	NotifyRE:FireClient(player, "Planted " .. cfg.DisplayName .. "!")
end)

HarvestPlantRE.OnServerEvent:Connect(function(player, slotName: string)
	Farm.HarvestSlot(player, slotName)
end)

WaterPlantRE.OnServerEvent:Connect(function(player, slotName: string)
	Farm.WaterSlot(player, slotName)
end)

ToggleLockRE.OnServerEvent:Connect(function(player, slotName: string)
	Farm.ToggleLock(player, slotName)
end)

SellAllRE.OnServerEvent:Connect(function(player)
	Farm.SellAll(player)
end)

SellItemRE.OnServerEvent:Connect(function(player, uid: string)
	Farm.SellSingle(player, uid)
end)

RequestSyncRE.OnServerEvent:Connect(function(player)
	syncPlayerState(player)
	ShopUpdatedRE:FireClient(player, CurrentShopStock, NextRestockAt)
end)

-- Wire SeedShop & SellStand with BOTH ProximityPrompt (on elevated Attachment) AND ClickDetector
local function wireBooth(booth: Instance, actionText: string, objectText: string, onInteract: (Player) -> ())
	local counter = booth:FindFirstChild("Counter") or booth:FindFirstChildWhichIsA("BasePart", true)
	if not counter or not counter:IsA("BasePart") then return end

	local prompt = counter:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		local attach = counter:FindFirstChild("BoothPromptAttach")
		if not attach then
			attach = Instance.new("Attachment")
			attach.Name = "BoothPromptAttach"
			attach.Position = Vector3.new(0, 2.2, 2.6)
			attach.Parent = counter
		end
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BoothPrompt"
		prompt.Parent = attach
	end

	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true
	prompt.Triggered:Connect(onInteract)

	local click = counter:FindFirstChildOfClass("ClickDetector")
	if not click then
		click = Instance.new("ClickDetector")
		click.Parent = counter
	end
	click.MaxActivationDistance = 24
	click.MouseClick:Connect(onInteract)
end

task.spawn(function()
	local map = Workspace:WaitForChild("Map", 10)
	if not map then return end

	local seedShop = map:FindFirstChild("SeedShop")
	if seedShop then
		wireBooth(seedShop, "Open Shop", "Seed Shop", function(p)
			ShopUpdatedRE:FireClient(p, CurrentShopStock, NextRestockAt)
			syncPlayerState(p)
			OpenShopRE:FireClient(p)
		end)
		print("[FarmServer] SeedShop prompt & click wired!")
	end

	local sellStand = map:FindFirstChild("SellStand")
	if sellStand then
		wireBooth(sellStand, "Open Sell Menu", "Crystal Merchant", function(p)
			syncPlayerState(p)
			OpenSellRE:FireClient(p)
		end)
		print("[FarmServer] SellStand prompt & click wired!")
	end
end)

-- Online-only growth update loop
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
			if data then
				for slotName, record in pairs(data.Plots) do
					record.Elapsed = math.min(record.GrowTime, (record.Elapsed or 0) + 1)
					local model = ActivePlants:FindFirstChild("Plant_" .. player.UserId .. "_" .. slotName)
					local cfg = SeedData[record.SeedId]
					if model and cfg then
						local progress = record.Elapsed / math.max(1, record.GrowTime)
						updatePlantVisual(model, cfg, progress, record.Mutations, record.Locked)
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

-- Handle both joining players AND already-connected players in Studio playtest
local function initPlayer(player: Player)
	task.spawn(function()
		local tries = 0
		while tries < 20 and (not _G.RiftGrove or not _G.RiftGrove.Data or not _G.RiftGrove.Data.Get(player)) do
			tries += 1
			task.wait(0.25)
		end
		Farm.SpawnPlayerPlants(player)
		syncPlayerState(player)
		ShopUpdatedRE:FireClient(player, CurrentShopStock, NextRestockAt)
	end)
end

Players.PlayerAdded:Connect(initPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	initPlayer(p)
end

_G.RiftGrove = _G.RiftGrove or {}
_G.RiftGrove.Farm = Farm
