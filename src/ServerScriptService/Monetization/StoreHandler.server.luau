-- StoreHandler.server.luau
-- Placed in ServerScriptService.Monetization.StoreHandler
-- Handles Game Passes & Developer Products (replace placeholder IDs with your published IDs).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local GAME_PASS_IDS = {
	AutoHarvest = 0,     -- 199 R$
	DoubleLuck = 0,      -- 349 R$
	FastGrow = 0,        -- 249 R$ (+50% Grow Speed)
	VIPPlot = 0,         -- 299 R$ (+6 extra slots + gold border)
}

local DEV_PRODUCT_IDS = {
	SummonSunburst = 0,    -- 79 R$
	SummonVoidEclipse = 0, -- 249 R$
	InstantRestock = 0,    -- 49 R$
	InstantGrowAll = 0,    -- 39 R$
	StarterPack = 0,       -- 49 R$
}

local function checkPasses(player: Player)
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	data.OwnedPasses = data.OwnedPasses or {}

	for passKey, passId in pairs(GAME_PASS_IDS) do
		if passId > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
			end)
			if ok and owns then
				data.OwnedPasses[passKey] = true
			end
		end
	end
end

Players.PlayerAdded:Connect(function(player)
	task.wait(1.5)
	checkPasses(player)
end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if not wasPurchased then return end
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end
	for passKey, id in pairs(GAME_PASS_IDS) do
		if id == passId and id > 0 then
			data.OwnedPasses[passKey] = true
		end
	end
end)

MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local productId = receiptInfo.ProductId
	if productId == DEV_PRODUCT_IDS.SummonSunburst and productId > 0 then
		_G.RiftGrove.Weather.TriggerWeather("Sunburst", player.DisplayName)
	elseif productId == DEV_PRODUCT_IDS.SummonVoidEclipse and productId > 0 then
		_G.RiftGrove.Weather.TriggerWeather("VoidEclipse", player.DisplayName)
	elseif productId == DEV_PRODUCT_IDS.InstantRestock and productId > 0 then
		_G.RiftGrove.Farm.RestockShop()
	elseif productId == DEV_PRODUCT_IDS.InstantGrowAll and productId > 0 then
		_G.RiftGrove.Farm.InstantGrowAll(player)
	elseif productId == DEV_PRODUCT_IDS.StarterPack and productId > 0 then
		local data = _G.RiftGrove.Data.Get(player)
		if data then
			_G.RiftGrove.Data.AddCoins(player, 2500)
			data.Seeds.VoidRiftTree = (data.Seeds.VoidRiftTree or 0) + 1
		end
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end
