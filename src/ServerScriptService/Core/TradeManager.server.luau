-- TradeManager.server.luau
-- Placed in ServerScriptService.Core.TradeManager
-- Handles player-to-player trade requests, live dual-pane offers (Seeds, Harvested Crystals, Coins),
-- two-step Ready confirmation with anti-scam reset, and atomic server-verified swaps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local TradeRequestRE = ensureRemote("TradeRequest")
local TradeResponseRE = ensureRemote("TradeResponse")
local TradeUpdateOfferRE = ensureRemote("TradeUpdateOffer")
local TradeReadyRE = ensureRemote("TradeReady")
local TradeCancelRE = ensureRemote("TradeCancel")
local TradeStateRE = ensureRemote("TradeState")
local NotifyRE = ensureRemote("Notify")

type TradeOffer = {
	Coins: number,
	Seeds: { [string]: number }, -- seedId -> count
	Crystals: { string }, -- list of harvested item Uids
	Ready: boolean,
}

type TradeSession = {
	PlayerA: Player,
	PlayerB: Player,
	OfferA: TradeOffer,
	OfferB: TradeOffer,
}

local ActiveTrades: { [number]: TradeSession } = {} -- userId -> TradeSession
local PendingRequests: { [number]: number } = {} -- targetUserId -> senderUserId

local function newOffer(): TradeOffer
	return {
		Coins = 0,
		Seeds = {},
		Crystals = {},
		Ready = false,
	}
end

local function resolveCrystalList(player: Player, uids: { string }): { any }
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return {} end
	local result = {}
	for _, uid in ipairs(uids) do
		for _, item in ipairs(data.Harvested) do
			if item.Uid == uid then
				table.insert(result, item)
				break
			end
		end
	end
	return result
end

local function broadcastTradeState(session: TradeSession)
	local crystalsA = resolveCrystalList(session.PlayerA, session.OfferA.Crystals)
	local crystalsB = resolveCrystalList(session.PlayerB, session.OfferB.Crystals)

	TradeStateRE:FireClient(session.PlayerA, {
		Active = true,
		PartnerName = session.PlayerB.DisplayName,
		MyOffer = {
			Coins = session.OfferA.Coins,
			Seeds = session.OfferA.Seeds,
			Crystals = crystalsA,
			Ready = session.OfferA.Ready,
		},
		TheirOffer = {
			Coins = session.OfferB.Coins,
			Seeds = session.OfferB.Seeds,
			Crystals = crystalsB,
			Ready = session.OfferB.Ready,
		},
	})

	TradeStateRE:FireClient(session.PlayerB, {
		Active = true,
		PartnerName = session.PlayerA.DisplayName,
		MyOffer = {
			Coins = session.OfferB.Coins,
			Seeds = session.OfferB.Seeds,
			Crystals = crystalsB,
			Ready = session.OfferB.Ready,
		},
		TheirOffer = {
			Coins = session.OfferA.Coins,
			Seeds = session.OfferA.Seeds,
			Crystals = crystalsA,
			Ready = session.OfferA.Ready,
		},
	})
end

local function closeTrade(session: TradeSession, reason: string?)
	ActiveTrades[session.PlayerA.UserId] = nil
	ActiveTrades[session.PlayerB.UserId] = nil
	if session.PlayerA.Parent then
		TradeStateRE:FireClient(session.PlayerA, { Active = false, Reason = reason })
	end
	if session.PlayerB.Parent then
		TradeStateRE:FireClient(session.PlayerB, { Active = false, Reason = reason })
	end
end

local function verifyOfferOwnership(player: Player, offer: TradeOffer): boolean
	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return false end

	if offer.Coins < 0 or offer.Coins > data.Coins then
		return false
	end

	for seedId, qty in pairs(offer.Seeds) do
		if qty < 0 or (data.Seeds[seedId] or 0) < qty then
			return false
		end
	end

	local seen: { [string]: boolean } = {}
	for _, uid in ipairs(offer.Crystals) do
		if seen[uid] then return false end
		seen[uid] = true
		local found = false
		for _, item in ipairs(data.Harvested) do
			if item.Uid == uid then
				found = true
				break
			end
		end
		if not found then return false end
	end

	return true
end

local function executeSwap(session: TradeSession)
	local pA, pB = session.PlayerA, session.PlayerB
	if not verifyOfferOwnership(pA, session.OfferA) or not verifyOfferOwnership(pB, session.OfferB) then
		closeTrade(session, "Trade cancelled: offer items no longer valid.")
		NotifyRE:FireClient(pA, "Trade failed validation and was cancelled.")
		NotifyRE:FireClient(pB, "Trade failed validation and was cancelled.")
		return
	end

	local dataA = _G.RiftGrove.Data.Get(pA)
	local dataB = _G.RiftGrove.Data.Get(pB)
	if not dataA or not dataB then
		closeTrade(session, "Player data unavailable.")
		return
	end

	-- 1. Swap Coins
	local netCoinsA = session.OfferB.Coins - session.OfferA.Coins
	local netCoinsB = session.OfferA.Coins - session.OfferB.Coins
	if netCoinsA ~= 0 then _G.RiftGrove.Data.AddCoins(pA, netCoinsA) end
	if netCoinsB ~= 0 then _G.RiftGrove.Data.AddCoins(pB, netCoinsB) end

	-- 2. Swap Seeds
	for seedId, qty in pairs(session.OfferA.Seeds) do
		if qty > 0 then
			dataA.Seeds[seedId] = (dataA.Seeds[seedId] or 0) - qty
			dataB.Seeds[seedId] = (dataB.Seeds[seedId] or 0) + qty
		end
	end
	for seedId, qty in pairs(session.OfferB.Seeds) do
		if qty > 0 then
			dataB.Seeds[seedId] = (dataB.Seeds[seedId] or 0) - qty
			dataA.Seeds[seedId] = (dataA.Seeds[seedId] or 0) + qty
		end
	end

	-- 3. Swap Harvested Crystals
	local function extractCrystals(data: any, uids: { string }): { any }
		local moved = {}
		for _, uid in ipairs(uids) do
			for i = #data.Harvested, 1, -1 do
				if data.Harvested[i].Uid == uid then
					table.insert(moved, table.remove(data.Harvested, i))
					break
				end
			end
		end
		return moved
	end

	local fromA = extractCrystals(dataA, session.OfferA.Crystals)
	local fromB = extractCrystals(dataB, session.OfferB.Crystals)
	for _, item in ipairs(fromA) do table.insert(dataB.Harvested, item) end
	for _, item in ipairs(fromB) do table.insert(dataA.Harvested, item) end

	closeTrade(session, "Trade completed!")
	if _G.RiftGrove.Farm and _G.RiftGrove.Farm.SyncPlayer then
		_G.RiftGrove.Farm.SyncPlayer(pA)
		_G.RiftGrove.Farm.SyncPlayer(pB)
	end
	NotifyRE:FireClient(pA, "Trade with " .. pB.DisplayName .. " completed!")
	NotifyRE:FireClient(pB, "Trade with " .. pA.DisplayName .. " completed!")
end

TradeRequestRE.OnServerEvent:Connect(function(sender, targetUserId: number)
	if type(targetUserId) ~= "number" or targetUserId == sender.UserId then return end
	if ActiveTrades[sender.UserId] then
		NotifyRE:FireClient(sender, "You are already in a trade!")
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		NotifyRE:FireClient(sender, "Player is no longer in the server.")
		return
	end
	if ActiveTrades[target.UserId] then
		NotifyRE:FireClient(sender, target.DisplayName .. " is already in a trade.")
		return
	end

	PendingRequests[target.UserId] = sender.UserId
	TradeRequestRE:FireClient(target, {
		FromUserId = sender.UserId,
		FromName = sender.DisplayName,
	})
	NotifyRE:FireClient(sender, "Trade request sent to " .. target.DisplayName .. "!")
end)

TradeResponseRE.OnServerEvent:Connect(function(target, fromUserId: number, accepted: boolean)
	if PendingRequests[target.UserId] ~= fromUserId then return end
	PendingRequests[target.UserId] = nil

	local sender = Players:GetPlayerByUserId(fromUserId)
	if not sender then return end

	if not accepted then
		NotifyRE:FireClient(sender, target.DisplayName .. " declined your trade request.")
		return
	end

	if ActiveTrades[sender.UserId] or ActiveTrades[target.UserId] then
		NotifyRE:FireClient(target, "One of the players is already in a trade.")
		return
	end

	local session: TradeSession = {
		PlayerA = sender,
		PlayerB = target,
		OfferA = newOffer(),
		OfferB = newOffer(),
	}
	ActiveTrades[sender.UserId] = session
	ActiveTrades[target.UserId] = session
	broadcastTradeState(session)
end)

TradeUpdateOfferRE.OnServerEvent:Connect(function(player, payload: any)
	if type(payload) ~= "table" then return end
	local session = ActiveTrades[player.UserId]
	if not session then return end

	local data = _G.RiftGrove and _G.RiftGrove.Data and _G.RiftGrove.Data.Get(player)
	if not data then return end

	local myOffer = (session.PlayerA == player) and session.OfferA or session.OfferB
	local action = payload.Action

	if action == "AddSeed" and type(payload.Id) == "string" then
		local owned = data.Seeds[payload.Id] or 0
		local current = myOffer.Seeds[payload.Id] or 0
		if current < owned then
			myOffer.Seeds[payload.Id] = current + 1
		end
	elseif action == "RemoveSeed" and type(payload.Id) == "string" then
		local current = myOffer.Seeds[payload.Id] or 0
		if current > 1 then
			myOffer.Seeds[payload.Id] = current - 1
		else
			myOffer.Seeds[payload.Id] = nil
		end
	elseif action == "AddCrystal" and type(payload.Id) == "string" then
		if not table.find(myOffer.Crystals, payload.Id) then
			for _, item in ipairs(data.Harvested) do
				if item.Uid == payload.Id then
					table.insert(myOffer.Crystals, payload.Id)
					break
				end
			end
		end
	elseif action == "RemoveCrystal" and type(payload.Id) == "string" then
		local idx = table.find(myOffer.Crystals, payload.Id)
		if idx then
			table.remove(myOffer.Crystals, idx)
		end
	elseif action == "SetCoins" and type(payload.Amount) == "number" then
		local amt = math.floor(math.clamp(payload.Amount, 0, data.Coins))
		myOffer.Coins = amt
	end

	-- Anti-scam: any offer change resets Ready on both sides
	session.OfferA.Ready = false
	session.OfferB.Ready = false
	broadcastTradeState(session)
end)

TradeReadyRE.OnServerEvent:Connect(function(player)
	local session = ActiveTrades[player.UserId]
	if not session then return end

	local myOffer = (session.PlayerA == player) and session.OfferA or session.OfferB
	myOffer.Ready = not myOffer.Ready

	if session.OfferA.Ready and session.OfferB.Ready then
		executeSwap(session)
	else
		broadcastTradeState(session)
	end
end)

TradeCancelRE.OnServerEvent:Connect(function(player)
	local session = ActiveTrades[player.UserId]
	if not session then return end
	local other = (session.PlayerA == player) and session.PlayerB or session.PlayerA
	closeTrade(session, player.DisplayName .. " cancelled the trade.")
	if other.Parent then
		NotifyRE:FireClient(other, player.DisplayName .. " cancelled the trade.")
	end
end)

Players.PlayerRemoving:Connect(function(player)
	PendingRequests[player.UserId] = nil
	local session = ActiveTrades[player.UserId]
	if session then
		local other = (session.PlayerA == player) and session.PlayerB or session.PlayerA
		closeTrade(session, player.DisplayName .. " left the server.")
		if other.Parent then
			NotifyRE:FireClient(other, "Trade cancelled (" .. player.DisplayName .. " left).")
		end
	end
end)
