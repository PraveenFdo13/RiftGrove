-- StoreHandler.server.luau
-- Placed in ServerScriptService.Monetization.StoreHandler
-- Handles Game Passes, Developer Products, Auto-Harvest loop, VIP Gold Plot,
-- 3-minute Starter Pack popup, and Studio Test Mode when IDs are still 0.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local MonetizationConfig = require(Modules:WaitForChild("MonetizationConfig"))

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

local PurchaseItemRE = ensureRemote("PurchaseItem")
local PassesSyncRE = ensureRemote("PassesSync")
local ShowStarterPackRE = ensureRemote("ShowStarterPack")
local NotifyRE = ensureRemote("Notify")
local ServerAnnouncementRE = ensureRemote("ServerAnnouncement")

local function applyVIPVisuals(player: Player)
	local plot = _G.RiftGrove and _G.RiftGrove.Plots and _G.RiftGrove.Plots.GetPlot(player)
	if not plot then return end
	for _, borderName in ipairs({ "BorderN", "BorderS", "BorderW", "BorderE" }) do
		local part = plot:FindFirstChild(borderName)
		if part and part:IsA("BasePart") then
			part.Material = Enum.Material.Neon
			part.Color = Color3.fromRGB(255, 205, 55)
		end
	end
end

local function syncPasses(player: Player)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	data.OwnedPasses = data.OwnedPasses or {}
	PassesSyncRE:FireClient(player, {
		OwnedPasses = data.OwnedPasses,
		StarterPackClaimed = data.StarterPackClaimed == true,
	})
end

local function grantGamePass(player: Player, passKey: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	data.OwnedPasses = data.OwnedPasses or {}
	data.OwnedPasses[passKey] = true
	if passKey == "VIPPlot" then
		applyVIPVisuals(player)
	end
	syncPasses(player)
	local cfg = MonetizationConfig.PassByKey[passKey]
	NotifyRE:FireClient(player, "Unlocked Game Pass: " .. (cfg and cfg.Name or passKey) .. "!")
end

local function grantDevProduct(player: Player, productKey: string)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end

	if productKey == "WaterPack" then
		data.WaterCans = (data.WaterCans or 0) + 25
		if _G.RiftGrove.Farm then
			_G.RiftGrove.Farm.SyncPlayer(player)
		end
		NotifyRE:FireClient(player, "+25 Water Cans added to your inventory!")
	elseif productKey == "SummonSunburst" then
		if _G.RiftGrove.Weather then
			_G.RiftGrove.Weather.TriggerWeather("Sunburst", player.DisplayName)
		end
		ServerAnnouncementRE:FireAllClients({
			Title = string.format("☀️ %s SUMMONED A SUNBURST STORM!", string.upper(player.DisplayName)),
			Subtitle = "2x Radiant Mutation chance active across the server!",
			Color = Color3.fromRGB(255, 220, 90),
		})
	elseif productKey == "SummonVoidEclipse" then
		if _G.RiftGrove.Weather then
			_G.RiftGrove.Weather.TriggerWeather("VoidEclipse", player.DisplayName)
		end
		ServerAnnouncementRE:FireAllClients({
			Title = string.format("🌌 %s SUMMONED A VOID ECLIPSE!", string.upper(player.DisplayName)),
			Subtitle = "MYTHIC 100x Void-Touched Mutation storm active now!",
			Color = Color3.fromRGB(175, 75, 255),
		})
	elseif productKey == "InstantRestock" then
		if _G.RiftGrove.Farm then
			_G.RiftGrove.Farm.RestockShop()
		end
		NotifyRE:FireClient(player, "Seed Shop restocked for the whole server!")
	elseif productKey == "InstantGrowAll" then
		if _G.RiftGrove.Farm then
			_G.RiftGrove.Farm.InstantGrowAll(player)
		end
		NotifyRE:FireClient(player, "All your planted trees finished growing!")
	elseif productKey == "StarterPack" then
		if data.StarterPackClaimed then
			NotifyRE:FireClient(player, "You already claimed the Starter Pack!")
			return
		end
		data.StarterPackClaimed = true
		_G.RiftGrove.Data.AddCoins(player, 2500)
		data.Seeds.VoidRiftTree = (data.Seeds.VoidRiftTree or 0) + 1
		if _G.RiftGrove.Farm then
			_G.RiftGrove.Farm.InstantGrowAll(player)
			_G.RiftGrove.Farm.SyncPlayer(player)
		end
		syncPasses(player)
		NotifyRE:FireClient(player, "Starter Pack claimed! +2,500 Coins & 1x Void Rift Tree!")
	end
end

-- Client requests to buy a Game Pass or Dev Product
PurchaseItemRE.OnServerEvent:Connect(function(player, kind: string, key: string)
	if kind == "GamePass" then
		local cfg = MonetizationConfig.PassByKey[key]
		if not cfg then return end
		local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
		if data and data.OwnedPasses and data.OwnedPasses[key] then
			NotifyRE:FireClient(player, "You already own " .. cfg.Name .. "!")
			return
		end
		if cfg.Id > 0 then
			MarketplaceService:PromptGamePassPurchase(player, cfg.Id)
		elseif RunService:IsStudio() then
			-- Studio Test Mode: grant immediately so you can test perks before publishing IDs
			grantGamePass(player, key)
		else
			NotifyRE:FireClient(player, cfg.Name .. " is coming soon (ID not set yet).")
		end
	elseif kind == "DevProduct" then
		local cfg = MonetizationConfig.ProductByKey[key]
		if not cfg then return end
		if key == "StarterPack" then
			local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
			if data and data.StarterPackClaimed then
				NotifyRE:FireClient(player, "You already claimed the Starter Pack!")
				return
			end
		end
		if cfg.Id > 0 then
			MarketplaceService:PromptProductPurchase(player, cfg.Id)
		elseif RunService:IsStudio() then
			grantDevProduct(player, key)
		else
			NotifyRE:FireClient(player, cfg.Name .. " is coming soon (ID not set yet).")
		end
	end
end)

-- Check owned passes on join & schedule 3-minute Starter Pack popup
local function initPlayerMonetization(player: Player)
	task.spawn(function()
		local tries = 0
		while tries < 20 and (not _G.RiftGrove or not _G.RiftGrove.Data or not _G.RiftGrove.Data.Get(player)) do
			tries += 1
			task.wait(0.25)
		end
		local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
		if not data then return end
		data.OwnedPasses = data.OwnedPasses or {}

		for _, cfg in ipairs(MonetizationConfig.GamePasses) do
			if cfg.Id > 0 then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, cfg.Id)
				end)
				if ok and owns then
					data.OwnedPasses[cfg.Key] = true
				end
			end
		end

		if data.OwnedPasses.VIPPlot then
			applyVIPVisuals(player)
		end
		syncPasses(player)

		-- Show Starter Pack popup after 3 minutes if not yet claimed
		if not data.StarterPackClaimed then
			task.delay(180, function()
				if player.Parent and not data.StarterPackClaimed then
					ShowStarterPackRE:FireClient(player)
				end
			end)
		end
	end)
end

Players.PlayerAdded:Connect(initPlayerMonetization)
for _, p in ipairs(Players:GetPlayers()) do
	initPlayerMonetization(p)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if not wasPurchased then return end
	for _, cfg in ipairs(MonetizationConfig.GamePasses) do
		if cfg.Id == passId and cfg.Id > 0 then
			grantGamePass(player, cfg.Key)
			break
		end
	end
end)

MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _, cfg in ipairs(MonetizationConfig.DevProducts) do
		if cfg.Id == receiptInfo.ProductId and cfg.Id > 0 then
			grantDevProduct(player, cfg.Key)
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Auto-Harvest & Sell loop for players who own the AutoHarvest Game Pass
task.spawn(function()
	while true do
		task.wait(5)
		for _, player in ipairs(Players:GetPlayers()) do
			local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
			if data and data.OwnedPasses and data.OwnedPasses.AutoHarvest and _G.RiftGrove.Farm then
				local harvestedAny = false
				for slotName, record in pairs(data.Plots) do
					if not record.Locked and (record.Elapsed or 0) >= record.GrowTime then
						_G.RiftGrove.Farm.HarvestSlot(player, slotName)
						harvestedAny = true
					end
				end
				if harvestedAny and #data.Harvested > 0 then
					_G.RiftGrove.Farm.SellAll(player)
				end
			end
		end
	end
end)
