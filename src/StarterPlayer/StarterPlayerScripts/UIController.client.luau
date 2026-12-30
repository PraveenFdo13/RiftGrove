-- UIController.client.luau
-- Placed in StarterPlayer.StarterPlayerScripts.UIController
-- Builds and drives MainHUD, SeedShopUI, SellUI, TradeUI (Picker + Incoming + Dual-Pane), StoreUI, Hotbar, and Toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeedData = require(Modules:WaitForChild("SeedData"))
local MutationData = require(Modules:WaitForChild("MutationData"))
local FormatNumber = require(Modules:WaitForChild("FormatNumber"))
local MonetizationConfig = require(Modules:WaitForChild("MonetizationConfig"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BuySeedRE = Remotes:WaitForChild("BuySeed") :: RemoteEvent
local BuyWaterRE = Remotes:WaitForChild("BuyWater") :: RemoteEvent
local SellAllRE = Remotes:WaitForChild("SellAll") :: RemoteEvent
local SellItemRE = Remotes:WaitForChild("SellItem") :: RemoteEvent
local ShopUpdatedRE = Remotes:WaitForChild("ShopUpdated") :: RemoteEvent
local WeatherChangedRE = Remotes:WaitForChild("WeatherChanged") :: RemoteEvent
local StateSyncRE = Remotes:WaitForChild("StateSync") :: RemoteEvent
local RequestSyncRE = Remotes:WaitForChild("RequestSync") :: RemoteEvent
local NotifyRE = Remotes:WaitForChild("Notify") :: RemoteEvent
local OpenShopRE = Remotes:WaitForChild("OpenShop") :: RemoteEvent
local OpenSellRE = Remotes:WaitForChild("OpenSell") :: RemoteEvent
local ServerAnnouncementRE = Remotes:WaitForChild("ServerAnnouncement") :: RemoteEvent

-- Trade Remotes
local TradeRequestRE = Remotes:WaitForChild("TradeRequest") :: RemoteEvent
local TradeResponseRE = Remotes:WaitForChild("TradeResponse") :: RemoteEvent
local TradeUpdateOfferRE = Remotes:WaitForChild("TradeUpdateOffer") :: RemoteEvent
local TradeReadyRE = Remotes:WaitForChild("TradeReady") :: RemoteEvent
local TradeCancelRE = Remotes:WaitForChild("TradeCancel") :: RemoteEvent
local TradeStateRE = Remotes:WaitForChild("TradeState") :: RemoteEvent

-- Monetization Remotes
local PurchaseItemRE = Remotes:WaitForChild("PurchaseItem") :: RemoteEvent
local PassesSyncRE = Remotes:WaitForChild("PassesSync") :: RemoteEvent
local ShowStarterPackRE = Remotes:WaitForChild("ShowStarterPack") :: RemoteEvent

_G.RiftGroveSelectedSeed = "QuartzSprout"

local RARITY_COLORS = {
	Common = Color3.fromRGB(200, 210, 225),
	Uncommon = Color3.fromRGB(85, 190, 255),
	Rare = Color3.fromRGB(85, 240, 145),
	Epic = Color3.fromRGB(190, 100, 255),
	Legendary = Color3.fromRGB(255, 215, 65),
	Mythic = Color3.fromRGB(255, 75, 140),
}

local SEED_ORDER = {
	"QuartzSprout",
	"AmberFern",
	"CobaltShard",
	"JadeBloom",
	"AmethystSpire",
	"SolarisLotus",
	"VoidRiftTree",
}

local currentCoins = 100
local currentSeeds: { [string]: number } = {}
local currentHarvested: { any } = {}
local currentTradeState: any = nil

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

-- Root ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RiftGroveHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Toast Banner (shifted below centered stats pill)
local toastLabel = Instance.new("TextLabel")
toastLabel.Name = "Toast"
toastLabel.AnchorPoint = Vector2.new(0.5, 0)
toastLabel.Position = UDim2.new(0.5, 0, 0, 128)
toastLabel.Size = UDim2.new(0, 440, 0, 36)
toastLabel.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
toastLabel.BackgroundTransparency = 1
toastLabel.TextTransparency = 1
toastLabel.TextColor3 = Color3.fromRGB(255, 245, 200)
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 15
toastLabel.Text = ""
toastLabel.ZIndex = 20
toastLabel.Parent = screenGui
makeCorner(toastLabel, 10)

-- Dramatic Server-Wide Rare Pull / Mutation Broadcast Banner
local broadcastFrame = Instance.new("Frame")
broadcastFrame.AnchorPoint = Vector2.new(0.5, 0)
broadcastFrame.Position = UDim2.new(0.5, 0, 0, 170)
broadcastFrame.Size = UDim2.new(0, 560, 0, 68)
broadcastFrame.BackgroundColor3 = Color3.fromRGB(24, 16, 44)
broadcastFrame.BackgroundTransparency = 0.08
broadcastFrame.Visible = false
broadcastFrame.ZIndex = 25
broadcastFrame.Parent = screenGui
makeCorner(broadcastFrame, 14)
local broadcastStroke = Instance.new("UIStroke")
broadcastStroke.Color = Color3.fromRGB(255, 215, 75)
broadcastStroke.Thickness = 3
broadcastStroke.Parent = broadcastFrame

local broadcastTitle = Instance.new("TextLabel")
broadcastTitle.Position = UDim2.new(0, 12, 0, 6)
broadcastTitle.Size = UDim2.new(1, -24, 0, 30)
broadcastTitle.BackgroundTransparency = 1
broadcastTitle.Font = Enum.Font.GothamBlack
broadcastTitle.TextSize = 18
broadcastTitle.TextColor3 = Color3.fromRGB(255, 230, 100)
broadcastTitle.Text = ""
broadcastTitle.ZIndex = 26
broadcastTitle.Parent = broadcastFrame

local broadcastSub = Instance.new("TextLabel")
broadcastSub.Position = UDim2.new(0, 12, 0, 36)
broadcastSub.Size = UDim2.new(1, -24, 0, 24)
broadcastSub.BackgroundTransparency = 1
broadcastSub.Font = Enum.Font.GothamBold
broadcastSub.TextSize = 14
broadcastSub.TextColor3 = Color3.fromRGB(235, 240, 255)
broadcastSub.Text = ""
broadcastSub.ZIndex = 26
broadcastSub.Parent = broadcastFrame

local broadcastToken = 0
local function showBroadcast(title: string, subtitle: string, color: Color3?)
	broadcastToken += 1
	local myToken = broadcastToken
	broadcastTitle.Text = title
	broadcastSub.Text = subtitle or ""
	local accent = color or Color3.fromRGB(255, 215, 75)
	broadcastStroke.Color = accent
	broadcastTitle.TextColor3 = accent
	broadcastFrame.Size = UDim2.new(0, 480, 0, 56)
	broadcastFrame.Visible = true
	TweenService:Create(broadcastFrame, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 560, 0, 68),
	}):Play()
	task.delay(5, function()
		if broadcastToken == myToken then
			broadcastFrame.Visible = false
		end
	end)
end

local function showToast(msg: string, color: Color3?)
	toastLabel.Text = msg
	toastLabel.TextColor3 = color or Color3.fromRGB(255, 245, 200)
	toastLabel.BackgroundTransparency = 0.12
	toastLabel.TextTransparency = 0
	task.delay(3, function()
		if toastLabel.Text == msg then
			TweenService:Create(toastLabel, TweenInfo.new(0.4), {
				BackgroundTransparency = 1,
				TextTransparency = 1,
			}):Play()
		end
	end)
end

-- Top Center (Below Weather): Coins, Water Cans & Bag Pill (never obstructed by Roblox top-left CoreGui)
local statsFrame = Instance.new("Frame")
statsFrame.AnchorPoint = Vector2.new(0.5, 0)
statsFrame.Position = UDim2.new(0.5, 0, 0, 78)
statsFrame.Size = UDim2.new(0, 420, 0, 40)
statsFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
statsFrame.BackgroundTransparency = 0.12
statsFrame.Parent = screenGui
makeCorner(statsFrame, 12)
makeStroke(statsFrame, Color3.fromRGB(95, 130, 210), 2)

local statsLayout = Instance.new("UIListLayout")
statsLayout.FillDirection = Enum.FillDirection.Horizontal
statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
statsLayout.Padding = UDim.new(0, 14)
statsLayout.Parent = statsFrame

local coinsLabel = Instance.new("TextLabel")
coinsLabel.Size = UDim2.new(0, 135, 1, 0)
coinsLabel.BackgroundTransparency = 1
coinsLabel.Font = Enum.Font.GothamBlack
coinsLabel.TextSize = 17
coinsLabel.TextColor3 = Color3.fromRGB(255, 220, 75)
coinsLabel.Text = "Coins: 100"
coinsLabel.Parent = statsFrame

local waterLabel = Instance.new("TextLabel")
waterLabel.Size = UDim2.new(0, 115, 1, 0)
waterLabel.BackgroundTransparency = 1
waterLabel.Font = Enum.Font.GothamBlack
waterLabel.TextSize = 16
waterLabel.TextColor3 = Color3.fromRGB(90, 225, 255)
waterLabel.Text = "Water: 5"
waterLabel.Parent = statsFrame

local bagLabel = Instance.new("TextLabel")
bagLabel.Size = UDim2.new(0, 120, 1, 0)
bagLabel.BackgroundTransparency = 1
bagLabel.Font = Enum.Font.GothamBold
bagLabel.TextSize = 15
bagLabel.TextColor3 = Color3.fromRGB(190, 215, 255)
bagLabel.Text = "Bag: 0"
bagLabel.Parent = statsFrame

-- Top Center: Weather Banner & Timer
local weatherFrame = Instance.new("Frame")
weatherFrame.AnchorPoint = Vector2.new(0.5, 0)
weatherFrame.Position = UDim2.new(0.5, 0, 0, 16)
weatherFrame.Size = UDim2.new(0, 310, 0, 58)
weatherFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
weatherFrame.BackgroundTransparency = 0.15
weatherFrame.Parent = screenGui
makeCorner(weatherFrame, 12)
makeStroke(weatherFrame, Color3.fromRGB(130, 95, 255), 2)

local weatherTitle = Instance.new("TextLabel")
weatherTitle.Position = UDim2.new(0, 12, 0, 6)
weatherTitle.Size = UDim2.new(1, -24, 0, 24)
weatherTitle.BackgroundTransparency = 1
weatherTitle.Font = Enum.Font.GothamBlack
weatherTitle.TextSize = 16
weatherTitle.TextColor3 = Color3.fromRGB(220, 230, 255)
weatherTitle.Text = "Skies: Clear"
weatherTitle.Parent = weatherFrame

local weatherTimer = Instance.new("TextLabel")
weatherTimer.Position = UDim2.new(0, 12, 0, 30)
weatherTimer.Size = UDim2.new(1, -24, 0, 20)
weatherTimer.BackgroundTransparency = 1
weatherTimer.Font = Enum.Font.GothamMedium
weatherTimer.TextSize = 13
weatherTimer.TextColor3 = Color3.fromRGB(170, 185, 215)
weatherTimer.Text = "Next storm in 10:00"
weatherTimer.Parent = weatherFrame

-- Top Right: Action Buttons (Trade & Store only — walk up to SeedShop & SellStand booths!)
local actionsFrame = Instance.new("Frame")
actionsFrame.AnchorPoint = Vector2.new(1, 0)
actionsFrame.Position = UDim2.new(1, -18, 0, 18)
actionsFrame.Size = UDim2.new(0, 180, 0, 44)
actionsFrame.BackgroundTransparency = 1
actionsFrame.Parent = screenGui

local actionsLayout = Instance.new("UIListLayout")
actionsLayout.FillDirection = Enum.FillDirection.Horizontal
actionsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
actionsLayout.Padding = UDim.new(0, 8)
actionsLayout.Parent = actionsFrame

local function makeTopBtn(text: string, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 82, 0, 42)
	btn.BackgroundColor3 = color
	btn.Text = text
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.Parent = actionsFrame
	makeCorner(btn, 10)
	return btn
end

local tradeBtn = makeTopBtn("Trade", Color3.fromRGB(235, 145, 45))
local storeBtn = makeTopBtn("Store", Color3.fromRGB(155, 80, 235))

-- Bottom Seed Hotbar
local hotbar = Instance.new("Frame")
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Position = UDim2.new(0.5, 0, 1, -14)
hotbar.Size = UDim2.new(0, 580, 0, 66)
hotbar.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
hotbar.BackgroundTransparency = 0.15
hotbar.Parent = screenGui
makeCorner(hotbar, 12)
makeStroke(hotbar, Color3.fromRGB(70, 85, 120), 2)

local hotbarLayout = Instance.new("UIListLayout")
hotbarLayout.FillDirection = Enum.FillDirection.Horizontal
hotbarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hotbarLayout.VerticalAlignment = Enum.VerticalAlignment.Center
hotbarLayout.Padding = UDim.new(0, 6)
hotbarLayout.Parent = hotbar

local seedButtons: { [string]: TextButton } = {}

local function refreshHotbar()
	for _, seedId in ipairs(SEED_ORDER) do
		local btn = seedButtons[seedId]
		local count = currentSeeds[seedId] or 0
		if btn then
			local cfg = SeedData[seedId]
			local selected = (_G.RiftGroveSelectedSeed == seedId)
			btn.Text = string.format("%s\nx%d", string.sub(cfg.DisplayName, 1, 7), count)
			btn.BackgroundColor3 = selected and Color3.fromRGB(65, 95, 175) or Color3.fromRGB(32, 38, 56)
			local stroke = btn:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = selected and Color3.fromRGB(255, 225, 90) or RARITY_COLORS[cfg.Rarity]
				stroke.Thickness = selected and 2.5 or 1.2
			end
		end
	end
end

for _, seedId in ipairs(SEED_ORDER) do
	local cfg = SeedData[seedId]
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 76, 0, 50)
	btn.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.TextWrapped = true
	btn.Text = string.sub(cfg.DisplayName, 1, 7) .. "\nx0"
	btn.Parent = hotbar
	makeCorner(btn, 8)
	makeStroke(btn, RARITY_COLORS[cfg.Rarity], 1.2)
	btn.MouseButton1Click:Connect(function()
		_G.RiftGroveSelectedSeed = seedId
		refreshHotbar()
	end)
	seedButtons[seedId] = btn
end

-- Helper to create a clean modal frame
local function makeModal(title: string, width: number, height: number, borderColor: Color3): (Frame, TextLabel)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.new(0.5, 0, 0.5, 0)
	panel.Size = UDim2.new(0, width, 0, height)
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
	panel.Visible = false
	panel.ZIndex = 10
	panel.Parent = screenGui
	makeCorner(panel, 14)
	makeStroke(panel, borderColor, 2)

	local header = Instance.new("TextLabel")
	header.Position = UDim2.new(0, 16, 0, 10)
	header.Size = UDim2.new(1, -70, 0, 32)
	header.BackgroundTransparency = 1
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 20
	header.TextColor3 = Color3.new(1, 1, 1)
	header.Text = title
	header.ZIndex = 11
	header.Parent = panel

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 10)
	closeBtn.Size = UDim2.new(0, 34, 0, 32)
	closeBtn.BackgroundColor3 = Color3.fromRGB(200, 65, 75)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 15
	closeBtn.ZIndex = 11
	closeBtn.Parent = panel
	makeCorner(closeBtn, 8)
	closeBtn.MouseButton1Click:Connect(function() panel.Visible = false end)

	return panel, header
end

-- 1. SEED SHOP MODAL
local shopPanel = makeModal("Seed Shop", 490, 420, Color3.fromRGB(80, 150, 245))
local restockNowBtn = Instance.new("TextButton")
restockNowBtn.AnchorPoint = Vector2.new(1, 0)
restockNowBtn.Position = UDim2.new(1, -54, 0, 10)
restockNowBtn.Size = UDim2.new(0, 145, 0, 32)
restockNowBtn.BackgroundColor3 = Color3.fromRGB(155, 80, 235)
restockNowBtn.Text = "Restock (49 R$)"
restockNowBtn.TextColor3 = Color3.new(1, 1, 1)
restockNowBtn.Font = Enum.Font.GothamBold
restockNowBtn.TextSize = 13
restockNowBtn.ZIndex = 12
restockNowBtn.Parent = shopPanel
makeCorner(restockNowBtn, 8)
restockNowBtn.MouseButton1Click:Connect(function()
	PurchaseItemRE:FireServer("DevProduct", "InstantRestock")
end)
local shopList = Instance.new("ScrollingFrame")
shopList.Position = UDim2.new(0, 14, 0, 52)
shopList.Size = UDim2.new(1, -28, 1, -66)
shopList.BackgroundTransparency = 1
shopList.ScrollBarThickness = 6
shopList.CanvasSize = UDim2.new(0, 0, 0, (#SEED_ORDER + 1) * 58)
shopList.ZIndex = 11
shopList.Parent = shopPanel

local shopListLayout = Instance.new("UIListLayout")
shopListLayout.Padding = UDim.new(0, 6)
shopListLayout.Parent = shopList

-- Water Cans Pack (Buy with Coins) at top of Seed Shop
local waterRow = Instance.new("Frame")
waterRow.Size = UDim2.new(1, -10, 0, 52)
waterRow.BackgroundColor3 = Color3.fromRGB(22, 46, 68)
waterRow.ZIndex = 11
waterRow.Parent = shopList
makeCorner(waterRow, 8)
makeStroke(waterRow, Color3.fromRGB(80, 220, 255), 1.5)

local waterRowName = Instance.new("TextLabel")
waterRowName.Position = UDim2.new(0, 12, 0, 4)
waterRowName.Size = UDim2.new(0.6, 0, 0, 22)
waterRowName.BackgroundTransparency = 1
waterRowName.TextXAlignment = Enum.TextXAlignment.Left
waterRowName.Font = Enum.Font.GothamBlack
waterRowName.TextSize = 14
waterRowName.TextColor3 = Color3.fromRGB(100, 230, 255)
waterRowName.Text = "💧 Water Cans (x5)"
waterRowName.ZIndex = 12
waterRowName.Parent = waterRow

local waterRowDesc = Instance.new("TextLabel")
waterRowDesc.Position = UDim2.new(0, 12, 0, 26)
waterRowDesc.Size = UDim2.new(0.62, 0, 0, 20)
waterRowDesc.BackgroundTransparency = 1
waterRowDesc.TextXAlignment = Enum.TextXAlignment.Left
waterRowDesc.Font = Enum.Font.Gotham
waterRowDesc.TextSize = 12
waterRowDesc.TextColor3 = Color3.fromRGB(190, 225, 245)
waterRowDesc.Text = "+20% growth per watering can (Always in stock)"
waterRowDesc.ZIndex = 12
waterRowDesc.Parent = waterRow

local buyWaterBtn = Instance.new("TextButton")
buyWaterBtn.AnchorPoint = Vector2.new(1, 0.5)
buyWaterBtn.Position = UDim2.new(1, -10, 0.5, 0)
buyWaterBtn.Size = UDim2.new(0, 110, 0, 34)
buyWaterBtn.BackgroundColor3 = Color3.fromRGB(40, 165, 225)
buyWaterBtn.Text = "Buy 75"
buyWaterBtn.TextColor3 = Color3.new(1, 1, 1)
buyWaterBtn.Font = Enum.Font.GothamBold
buyWaterBtn.TextSize = 13
buyWaterBtn.ZIndex = 12
buyWaterBtn.Parent = waterRow
makeCorner(buyWaterBtn, 8)
buyWaterBtn.MouseButton1Click:Connect(function()
	BuyWaterRE:FireServer()
end)

local stockLabels: { [string]: TextLabel } = {}

for _, seedId in ipairs(SEED_ORDER) do
	local cfg = SeedData[seedId]
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -10, 0, 52)
	row.BackgroundColor3 = Color3.fromRGB(30, 35, 54)
	row.ZIndex = 11
	row.Parent = shopList
	makeCorner(row, 8)
	makeStroke(row, RARITY_COLORS[cfg.Rarity], 1.2)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.new(0, 12, 0, 4)
	nameLbl.Size = UDim2.new(0.6, 0, 0, 22)
	nameLbl.BackgroundTransparency = 1
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 14
	nameLbl.TextColor3 = RARITY_COLORS[cfg.Rarity]
	nameLbl.Text = string.format("%s (%s)", cfg.DisplayName, cfg.Rarity)
	nameLbl.ZIndex = 12
	nameLbl.Parent = row

	local infoLbl = Instance.new("TextLabel")
	infoLbl.Position = UDim2.new(0, 12, 0, 26)
	infoLbl.Size = UDim2.new(0.65, 0, 0, 20)
	infoLbl.BackgroundTransparency = 1
	infoLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoLbl.Font = Enum.Font.Gotham
	infoLbl.TextSize = 12
	infoLbl.TextColor3 = Color3.fromRGB(190, 205, 225)
	infoLbl.Text = string.format("Grow: %ds | Base: %s | Stock: ...", cfg.GrowTime, FormatNumber(cfg.BaseValue))
	infoLbl.ZIndex = 12
	infoLbl.Parent = row
	stockLabels[seedId] = infoLbl

	local buyBtn = Instance.new("TextButton")
	buyBtn.AnchorPoint = Vector2.new(1, 0.5)
	buyBtn.Position = UDim2.new(1, -10, 0.5, 0)
	buyBtn.Size = UDim2.new(0, 110, 0, 34)
	buyBtn.BackgroundColor3 = Color3.fromRGB(55, 175, 100)
	buyBtn.Text = "Buy " .. FormatNumber(cfg.Cost)
	buyBtn.TextColor3 = Color3.new(1, 1, 1)
	buyBtn.Font = Enum.Font.GothamBold
	buyBtn.TextSize = 13
	buyBtn.ZIndex = 12
	buyBtn.Parent = row
	makeCorner(buyBtn, 8)
	buyBtn.MouseButton1Click:Connect(function()
		BuySeedRE:FireServer(seedId)
	end)
end

-- 2. SELL MODAL (Individual + Sell All)
local sellPanel = makeModal("Crystal Merchant — Sell", 490, 410, Color3.fromRGB(65, 210, 120))
local sellAllBtn = Instance.new("TextButton")
sellAllBtn.Position = UDim2.new(0, 14, 0, 50)
sellAllBtn.Size = UDim2.new(1, -28, 0, 40)
sellAllBtn.BackgroundColor3 = Color3.fromRGB(50, 185, 100)
sellAllBtn.TextColor3 = Color3.new(1, 1, 1)
sellAllBtn.Font = Enum.Font.GothamBlack
sellAllBtn.TextSize = 16
sellAllBtn.Text = "Sell All (0 Coins)"
sellAllBtn.ZIndex = 11
sellAllBtn.Parent = sellPanel
makeCorner(sellAllBtn, 10)
sellAllBtn.MouseButton1Click:Connect(function()
	SellAllRE:FireServer()
end)

local sellList = Instance.new("ScrollingFrame")
sellList.Position = UDim2.new(0, 14, 0, 100)
sellList.Size = UDim2.new(1, -28, 1, -114)
sellList.BackgroundTransparency = 1
sellList.ScrollBarThickness = 6
sellList.ZIndex = 11
sellList.Parent = sellPanel
local sellLayout = Instance.new("UIListLayout")
sellLayout.Padding = UDim.new(0, 6)
sellLayout.Parent = sellList

local function refreshSellModal()
	clearChildren(sellList)
	local total = 0
	for _, item in ipairs(currentHarvested) do
		total += (item.Value or 0)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -10, 0, 48)
		row.BackgroundColor3 = Color3.fromRGB(28, 36, 52)
		row.ZIndex = 11
		row.Parent = sellList
		makeCorner(row, 8)

		local mutText = (item.Mutations and #item.Mutations > 0)
			and (" [" .. table.concat(item.Mutations, "+") .. " " .. tostring(item.Multiplier or 1) .. "x]")
			or ""

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.new(0, 12, 0, 0)
		lbl.Size = UDim2.new(0.68, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(230, 240, 255)
		lbl.Text = (item.DisplayName or item.SeedId) .. mutText
		lbl.ZIndex = 12
		lbl.Parent = row

		local sBtn = Instance.new("TextButton")
		sBtn.AnchorPoint = Vector2.new(1, 0.5)
		sBtn.Position = UDim2.new(1, -8, 0.5, 0)
		sBtn.Size = UDim2.new(0, 110, 0, 32)
		sBtn.BackgroundColor3 = Color3.fromRGB(60, 175, 100)
		sBtn.TextColor3 = Color3.new(1, 1, 1)
		sBtn.Font = Enum.Font.GothamBold
		sBtn.TextSize = 12
		sBtn.Text = "Sell " .. FormatNumber(item.Value or 0)
		sBtn.ZIndex = 12
		sBtn.Parent = row
		makeCorner(sBtn, 8)
		sBtn.MouseButton1Click:Connect(function()
			SellItemRE:FireServer(item.Uid)
		end)
	end

	if #currentHarvested == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 40)
		empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.GothamMedium
		empty.TextSize = 14
		empty.TextColor3 = Color3.fromRGB(165, 180, 205)
		empty.Text = "No harvested crystals yet. Plant seeds on your plot and press E to harvest!"
		empty.TextWrapped = true
		empty.ZIndex = 12
		empty.Parent = sellList
	end

	sellList.CanvasSize = UDim2.new(0, 0, 0, math.max(50, #currentHarvested * 54))
	sellAllBtn.Text = string.format("Sell All (%s Coins)", FormatNumber(total))
end

-- 3. TRADE PICKER MODAL
local tradePickerPanel = makeModal("Trade With Players", 400, 340, Color3.fromRGB(240, 155, 50))
local playerList = Instance.new("ScrollingFrame")
playerList.Position = UDim2.new(0, 14, 0, 52)
playerList.Size = UDim2.new(1, -28, 1, -66)
playerList.BackgroundTransparency = 1
playerList.ScrollBarThickness = 6
playerList.ZIndex = 11
playerList.Parent = tradePickerPanel
local playerListLayout = Instance.new("UIListLayout")
playerListLayout.Padding = UDim.new(0, 6)
playerListLayout.Parent = playerList

local function refreshTradePicker()
	clearChildren(playerList)
	local count = 0
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			count += 1
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -10, 0, 44)
			row.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
			row.ZIndex = 11
			row.Parent = playerList
			makeCorner(row, 8)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.new(0, 12, 0, 0)
			lbl.Size = UDim2.new(0.6, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 14
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = other.DisplayName
			lbl.ZIndex = 12
			lbl.Parent = row

			local reqBtn = Instance.new("TextButton")
			reqBtn.AnchorPoint = Vector2.new(1, 0.5)
			reqBtn.Position = UDim2.new(1, -8, 0.5, 0)
			reqBtn.Size = UDim2.new(0, 110, 0, 30)
			reqBtn.BackgroundColor3 = Color3.fromRGB(235, 145, 45)
			reqBtn.Text = "Trade"
			reqBtn.TextColor3 = Color3.new(1, 1, 1)
			reqBtn.Font = Enum.Font.GothamBold
			reqBtn.TextSize = 13
			reqBtn.ZIndex = 12
			reqBtn.Parent = row
			makeCorner(reqBtn, 8)
			reqBtn.MouseButton1Click:Connect(function()
				TradeRequestRE:FireServer(other.UserId)
				tradePickerPanel.Visible = false
			end)
		end
	end

	if count == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -10, 0, 60)
		empty.BackgroundTransparency = 1
		empty.TextWrapped = true
		empty.Font = Enum.Font.GothamMedium
		empty.TextSize = 14
		empty.TextColor3 = Color3.fromRGB(185, 195, 220)
		empty.Text = "No other players in this server yet.\nTo test trading in Studio, go to Test → Start Local Server (2 Players)!"
		empty.ZIndex = 12
		empty.Parent = playerList
	end
	playerList.CanvasSize = UDim2.new(0, 0, 0, math.max(70, count * 50))
end

-- 4. INCOMING TRADE REQUEST POPUP
local incomingFrame = Instance.new("Frame")
incomingFrame.AnchorPoint = Vector2.new(0.5, 0)
incomingFrame.Position = UDim2.new(0.5, 0, 0, 132)
incomingFrame.Size = UDim2.new(0, 360, 0, 96)
incomingFrame.BackgroundColor3 = Color3.fromRGB(24, 28, 46)
incomingFrame.Visible = false
incomingFrame.ZIndex = 18
incomingFrame.Parent = screenGui
makeCorner(incomingFrame, 12)
makeStroke(incomingFrame, Color3.fromRGB(245, 165, 55), 2)

local incomingText = Instance.new("TextLabel")
incomingText.Position = UDim2.new(0, 12, 0, 8)
incomingText.Size = UDim2.new(1, -24, 0, 34)
incomingText.BackgroundTransparency = 1
incomingText.Font = Enum.Font.GothamBold
incomingText.TextSize = 15
incomingText.TextColor3 = Color3.new(1, 1, 1)
incomingText.Text = "Incoming Trade Request"
incomingText.ZIndex = 19
incomingText.Parent = incomingFrame

local pendingFromUserId: number? = nil

local acceptTradeBtn = Instance.new("TextButton")
acceptTradeBtn.Position = UDim2.new(0, 20, 0, 48)
acceptTradeBtn.Size = UDim2.new(0, 148, 0, 36)
acceptTradeBtn.BackgroundColor3 = Color3.fromRGB(55, 185, 100)
acceptTradeBtn.Text = "Accept"
acceptTradeBtn.TextColor3 = Color3.new(1, 1, 1)
acceptTradeBtn.Font = Enum.Font.GothamBold
acceptTradeBtn.TextSize = 14
acceptTradeBtn.ZIndex = 19
acceptTradeBtn.Parent = incomingFrame
makeCorner(acceptTradeBtn, 8)

local declineTradeBtn = Instance.new("TextButton")
declineTradeBtn.AnchorPoint = Vector2.new(1, 0)
declineTradeBtn.Position = UDim2.new(1, -20, 0, 48)
declineTradeBtn.Size = UDim2.new(0, 148, 0, 36)
declineTradeBtn.BackgroundColor3 = Color3.fromRGB(205, 65, 75)
declineTradeBtn.Text = "Decline"
declineTradeBtn.TextColor3 = Color3.new(1, 1, 1)
declineTradeBtn.Font = Enum.Font.GothamBold
declineTradeBtn.TextSize = 14
declineTradeBtn.ZIndex = 19
declineTradeBtn.Parent = incomingFrame
makeCorner(declineTradeBtn, 8)

acceptTradeBtn.MouseButton1Click:Connect(function()
	if pendingFromUserId then
		TradeResponseRE:FireServer(pendingFromUserId, true)
		pendingFromUserId = nil
	end
	incomingFrame.Visible = false
end)

declineTradeBtn.MouseButton1Click:Connect(function()
	if pendingFromUserId then
		TradeResponseRE:FireServer(pendingFromUserId, false)
		pendingFromUserId = nil
	end
	incomingFrame.Visible = false
end)

-- 5. ACTIVE DUAL-PANE TRADE WINDOW
local tradeWindow, tradeHeader = makeModal("Trading", 620, 440, Color3.fromRGB(245, 165, 55))

local myPane = Instance.new("ScrollingFrame")
myPane.Position = UDim2.new(0, 14, 0, 52)
myPane.Size = UDim2.new(0.48, -10, 1, -118)
myPane.BackgroundColor3 = Color3.fromRGB(26, 30, 48)
myPane.ScrollBarThickness = 5
myPane.ZIndex = 11
myPane.Parent = tradeWindow
makeCorner(myPane, 10)
local myPaneLayout = Instance.new("UIListLayout")
myPaneLayout.Padding = UDim.new(0, 5)
myPaneLayout.Parent = myPane

local theirPane = Instance.new("ScrollingFrame")
theirPane.AnchorPoint = Vector2.new(1, 0)
theirPane.Position = UDim2.new(1, -14, 0, 52)
theirPane.Size = UDim2.new(0.48, -10, 1, -118)
theirPane.BackgroundColor3 = Color3.fromRGB(26, 30, 48)
theirPane.ScrollBarThickness = 5
theirPane.ZIndex = 11
theirPane.Parent = tradeWindow
makeCorner(theirPane, 10)
local theirPaneLayout = Instance.new("UIListLayout")
theirPaneLayout.Padding = UDim.new(0, 5)
theirPaneLayout.Parent = theirPane

local readyBtn = Instance.new("TextButton")
readyBtn.AnchorPoint = Vector2.new(0, 1)
readyBtn.Position = UDim2.new(0, 14, 1, -12)
readyBtn.Size = UDim2.new(0, 280, 0, 42)
readyBtn.BackgroundColor3 = Color3.fromRGB(55, 185, 100)
readyBtn.Text = "Ready Up"
readyBtn.TextColor3 = Color3.new(1, 1, 1)
readyBtn.Font = Enum.Font.GothamBlack
readyBtn.TextSize = 15
readyBtn.ZIndex = 12
readyBtn.Parent = tradeWindow
makeCorner(readyBtn, 10)

local cancelTradeBtn = Instance.new("TextButton")
cancelTradeBtn.AnchorPoint = Vector2.new(1, 1)
cancelTradeBtn.Position = UDim2.new(1, -14, 1, -12)
cancelTradeBtn.Size = UDim2.new(0, 280, 0, 42)
cancelTradeBtn.BackgroundColor3 = Color3.fromRGB(205, 65, 75)
cancelTradeBtn.Text = "Cancel Trade"
cancelTradeBtn.TextColor3 = Color3.new(1, 1, 1)
cancelTradeBtn.Font = Enum.Font.GothamBlack
cancelTradeBtn.TextSize = 15
cancelTradeBtn.ZIndex = 12
cancelTradeBtn.Parent = tradeWindow
makeCorner(cancelTradeBtn, 10)

readyBtn.MouseButton1Click:Connect(function()
	TradeReadyRE:FireServer()
end)

cancelTradeBtn.MouseButton1Click:Connect(function()
	TradeCancelRE:FireServer()
end)

local function addTradeRow(parent: Instance, text: string, btnText: string?, btnColor: Color3?, onClick: (() -> ())?)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 34)
	row.BackgroundColor3 = Color3.fromRGB(36, 42, 64)
	row.ZIndex = 12
	row.Parent = parent
	makeCorner(row, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 8, 0, 0)
	lbl.Size = UDim2.new(btnText and 0.65 or 0.94, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Text = text
	lbl.ZIndex = 13
	lbl.Parent = row

	if btnText and onClick then
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -6, 0.5, 0)
		b.Size = UDim2.new(0, 74, 0, 26)
		b.BackgroundColor3 = btnColor or Color3.fromRGB(70, 145, 235)
		b.Text = btnText
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.ZIndex = 13
		b.Parent = row
		makeCorner(b, 6)
		b.MouseButton1Click:Connect(onClick)
	end
end

local function renderTradeWindow()
	if not currentTradeState or not currentTradeState.Active then
		tradeWindow.Visible = false
		return
	end
	tradeWindow.Visible = true
	tradeHeader.Text = "Trading with " .. (currentTradeState.PartnerName or "Player")

	local myOffer = currentTradeState.MyOffer
	local theirOffer = currentTradeState.TheirOffer

	-- Render Left Pane (Your Offer + Controls to add/remove)
	clearChildren(myPane)
	addTradeRow(myPane, "YOUR OFFER" .. (myOffer.Ready and " [READY]" or ""), nil, nil, nil)
	addTradeRow(myPane, "Coins: " .. FormatNumber(myOffer.Coins or 0), "+100", Color3.fromRGB(220, 175, 45), function()
		TradeUpdateOfferRE:FireServer({ Action = "SetCoins", Amount = (myOffer.Coins or 0) + 100 })
	end)
	if (myOffer.Coins or 0) > 0 then
		addTradeRow(myPane, "Reset Offered Coins", "Clear", Color3.fromRGB(190, 70, 80), function()
			TradeUpdateOfferRE:FireServer({ Action = "SetCoins", Amount = 0 })
		end)
	end

	-- Seeds you own -> +1 / -1
	for _, seedId in ipairs(SEED_ORDER) do
		local owned = currentSeeds[seedId] or 0
		local offered = (myOffer.Seeds and myOffer.Seeds[seedId]) or 0
		if owned > 0 or offered > 0 then
			local cfg = SeedData[seedId]
			addTradeRow(myPane, string.format("%s (%d/%d)", cfg.DisplayName, offered, owned), offered < owned and "+1" or "Remove", offered < owned and Color3.fromRGB(60, 170, 105) or Color3.fromRGB(195, 70, 80), function()
				if offered < owned then
					TradeUpdateOfferRE:FireServer({ Action = "AddSeed", Id = seedId })
				else
					TradeUpdateOfferRE:FireServer({ Action = "RemoveSeed", Id = seedId })
				end
			end)
		end
	end

	-- Harvested Crystals -> Add / Remove
	local offeredUids: { [string]: boolean } = {}
	for _, item in ipairs(myOffer.Crystals or {}) do
		offeredUids[item.Uid] = true
	end
	for _, item in ipairs(currentHarvested) do
		local inOffer = offeredUids[item.Uid] == true
		addTradeRow(myPane, string.format("%s (%s)", item.DisplayName or item.SeedId, FormatNumber(item.Value or 0)), inOffer and "Remove" or "Add", inOffer and Color3.fromRGB(195, 70, 80) or Color3.fromRGB(65, 145, 235), function()
			TradeUpdateOfferRE:FireServer({ Action = inOffer and "RemoveCrystal" or "AddCrystal", Id = item.Uid })
		end)
	end
	myPane.CanvasSize = UDim2.new(0, 0, 0, #myPane:GetChildren() * 40)

	-- Render Right Pane (Partner's Offer)
	clearChildren(theirPane)
	addTradeRow(theirPane, (currentTradeState.PartnerName or "Partner") .. "'S OFFER" .. (theirOffer.Ready and " [READY]" or ""), nil, nil, nil)
	addTradeRow(theirPane, "Coins: " .. FormatNumber(theirOffer.Coins or 0), nil, nil, nil)
	for seedId, qty in pairs(theirOffer.Seeds or {}) do
		if qty > 0 then
			local cfg = SeedData[seedId]
			addTradeRow(theirPane, string.format("%s x%d", cfg and cfg.DisplayName or seedId, qty), nil, nil, nil)
		end
	end
	for _, item in ipairs(theirOffer.Crystals or {}) do
		local mutText = (item.Mutations and #item.Mutations > 0) and (" [" .. table.concat(item.Mutations, "+") .. "]") or ""
		addTradeRow(theirPane, string.format("%s%s (%s)", item.DisplayName or item.SeedId, mutText, FormatNumber(item.Value or 0)), nil, nil, nil)
	end
	theirPane.CanvasSize = UDim2.new(0, 0, 0, #theirPane:GetChildren() * 40)

	readyBtn.Text = myOffer.Ready and "Unready (Waiting...)" or "Ready Up"
	readyBtn.BackgroundColor3 = myOffer.Ready and Color3.fromRGB(220, 165, 45) or Color3.fromRGB(55, 185, 100)
end

-- 6. INTERACTIVE STORE MODAL (Game Passes & Developer Products)
local storePanel = makeModal("Rift Store (Robux)", 520, 440, Color3.fromRGB(175, 95, 255))
local storeList = Instance.new("ScrollingFrame")
storeList.Position = UDim2.new(0, 14, 0, 52)
storeList.Size = UDim2.new(1, -28, 1, -66)
storeList.BackgroundTransparency = 1
storeList.ScrollBarThickness = 6
storeList.ZIndex = 11
storeList.Parent = storePanel
local storeLayout = Instance.new("UIListLayout")
storeLayout.Padding = UDim.new(0, 7)
storeLayout.Parent = storeList

local ownedPasses: { [string]: boolean } = {}
local starterPackClaimed = false
local passButtons: { [string]: TextButton } = {}
local starterPackStoreBtn: TextButton? = nil

local function addStoreHeader(text: string, color: Color3)
	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, -10, 0, 24)
	h.BackgroundTransparency = 1
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.Font = Enum.Font.GothamBlack
	h.TextSize = 14
	h.TextColor3 = color
	h.Text = text
	h.ZIndex = 12
	h.Parent = storeList
end

local function addStoreItem(kind: string, cfg: any, accent: Color3): TextButton
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -10, 0, 58)
	row.BackgroundColor3 = Color3.fromRGB(30, 32, 54)
	row.ZIndex = 11
	row.Parent = storeList
	makeCorner(row, 8)
	makeStroke(row, accent, 1.3)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.new(0, 12, 0, 5)
	nameLbl.Size = UDim2.new(0.66, 0, 0, 22)
	nameLbl.BackgroundTransparency = 1
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 14
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.Text = cfg.Name
	nameLbl.ZIndex = 12
	nameLbl.Parent = row

	local descLbl = Instance.new("TextLabel")
	descLbl.Position = UDim2.new(0, 12, 0, 27)
	descLbl.Size = UDim2.new(0.68, 0, 0, 26)
	descLbl.BackgroundTransparency = 1
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextWrapped = true
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextSize = 11
	descLbl.TextColor3 = Color3.fromRGB(190, 200, 225)
	descLbl.Text = cfg.Description
	descLbl.ZIndex = 12
	descLbl.Parent = row

	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -10, 0.5, 0)
	btn.Size = UDim2.new(0, 108, 0, 34)
	btn.BackgroundColor3 = accent
	btn.Text = tostring(cfg.Price) .. " R$"
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 13
	btn.ZIndex = 12
	btn.Parent = row
	makeCorner(btn, 8)
	btn.MouseButton1Click:Connect(function()
		PurchaseItemRE:FireServer(kind, cfg.Key)
	end)

	return btn
end

addStoreHeader("GAME PASSES (PERMANENT PERKS)", Color3.fromRGB(255, 215, 85))
for _, cfg in ipairs(MonetizationConfig.GamePasses) do
	passButtons[cfg.Key] = addStoreItem("GamePass", cfg, Color3.fromRGB(145, 85, 235))
end

addStoreHeader("DEVELOPER PRODUCTS (BOOSTS & STORMS)", Color3.fromRGB(100, 220, 255))
for _, cfg in ipairs(MonetizationConfig.DevProducts) do
	local b = addStoreItem("DevProduct", cfg, Color3.fromRGB(55, 165, 115))
	if cfg.Key == "StarterPack" then
		starterPackStoreBtn = b
	end
end

storeList.CanvasSize = UDim2.new(0, 0, 0, (#MonetizationConfig.GamePasses + #MonetizationConfig.DevProducts) * 65 + 70)

local function refreshStoreButtons()
	for _, cfg in ipairs(MonetizationConfig.GamePasses) do
		local btn = passButtons[cfg.Key]
		if btn then
			if ownedPasses[cfg.Key] then
				btn.Text = "Owned"
				btn.BackgroundColor3 = Color3.fromRGB(65, 85, 105)
			else
				btn.Text = tostring(cfg.Price) .. " R$"
				btn.BackgroundColor3 = Color3.fromRGB(145, 85, 235)
			end
		end
	end
	if starterPackStoreBtn and starterPackClaimed then
		starterPackStoreBtn.Text = "Claimed"
		starterPackStoreBtn.BackgroundColor3 = Color3.fromRGB(65, 85, 105)
	end
end

-- 7. STARTER PACK POPUP (Triggers after 3 minutes for new players)
local starterPopup = makeModal("LIMITED STARTER PACK (500% VALUE!)", 420, 240, Color3.fromRGB(255, 205, 55))
local spDesc = Instance.new("TextLabel")
spDesc.Position = UDim2.new(0, 16, 0, 52)
spDesc.Size = UDim2.new(1, -32, 0, 110)
spDesc.BackgroundTransparency = 1
spDesc.TextWrapped = true
spDesc.Font = Enum.Font.GothamBold
spDesc.TextSize = 15
spDesc.TextColor3 = Color3.fromRGB(240, 242, 255)
spDesc.Text = "• 1x Mythic Void Rift Tree Seed\n• +2,500 Coins\n• Instant Grow All on your plot!"
spDesc.ZIndex = 12
spDesc.Parent = starterPopup

local spBuyBtn = Instance.new("TextButton")
spBuyBtn.AnchorPoint = Vector2.new(0.5, 1)
spBuyBtn.Position = UDim2.new(0.5, 0, 1, -16)
spBuyBtn.Size = UDim2.new(0, 260, 0, 44)
spBuyBtn.BackgroundColor3 = Color3.fromRGB(245, 175, 35)
spBuyBtn.Text = "Claim Now — 49 R$"
spBuyBtn.TextColor3 = Color3.fromRGB(20, 16, 8)
spBuyBtn.Font = Enum.Font.GothamBlack
spBuyBtn.TextSize = 16
spBuyBtn.ZIndex = 12
spBuyBtn.Parent = starterPopup
makeCorner(spBuyBtn, 10)
spBuyBtn.MouseButton1Click:Connect(function()
	PurchaseItemRE:FireServer("DevProduct", "StarterPack")
	starterPopup.Visible = false
end)

PassesSyncRE.OnClientEvent:Connect(function(payload)
	if payload then
		ownedPasses = payload.OwnedPasses or {}
		starterPackClaimed = payload.StarterPackClaimed == true
		refreshStoreButtons()
	end
end)

ShowStarterPackRE.OnClientEvent:Connect(function()
	if not starterPackClaimed then
		starterPopup.Visible = true
	end
end)

-- Modal visibility helper
local function closeAllModals()
	shopPanel.Visible = false
	sellPanel.Visible = false
	tradePickerPanel.Visible = false
	storePanel.Visible = false
end

tradeBtn.MouseButton1Click:Connect(function()
	local wasOpen = tradePickerPanel.Visible
	closeAllModals()
	tradePickerPanel.Visible = not wasOpen
	if tradePickerPanel.Visible then refreshTradePicker() end
end)

storeBtn.MouseButton1Click:Connect(function()
	local wasOpen = storePanel.Visible
	closeAllModals()
	storePanel.Visible = not wasOpen
end)

OpenShopRE.OnClientEvent:Connect(function()
	closeAllModals()
	shopPanel.Visible = true
end)

OpenSellRE.OnClientEvent:Connect(function()
	closeAllModals()
	refreshSellModal()
	sellPanel.Visible = true
end)

-- Remote Listeners
local nextWeatherAt = os.time() + MutationData.WeatherInterval

StateSyncRE.OnClientEvent:Connect(function(state)
	currentCoins = state.Coins or 0
	currentSeeds = state.Seeds or {}
	currentHarvested = state.Harvested or {}
	coinsLabel.Text = "Coins: " .. FormatNumber(currentCoins)
	waterLabel.Text = "Water: " .. tostring(state.WaterCans or 0)
	bagLabel.Text = "Bag: " .. tostring(#currentHarvested)
	refreshHotbar()
	if sellPanel.Visible then refreshSellModal() end
	if tradeWindow.Visible then renderTradeWindow() end
end)

ServerAnnouncementRE.OnClientEvent:Connect(function(payload)
	if payload and payload.Title then
		showBroadcast(payload.Title, payload.Subtitle or "", payload.Color)
	end
end)

ShopUpdatedRE.OnClientEvent:Connect(function(stock, _nextRestockAt)
	for _, seedId in ipairs(SEED_ORDER) do
		local lbl = stockLabels[seedId]
		local cfg = SeedData[seedId]
		if lbl and cfg then
			local count = (stock and stock[seedId]) or 0
			lbl.Text = string.format("Grow: %ds | Base: %s | Stock: %d", cfg.GrowTime, FormatNumber(cfg.BaseValue), count)
		end
	end
end)

WeatherChangedRE.OnClientEvent:Connect(function(payload)
	if payload and payload.NextWeatherAt then
		nextWeatherAt = payload.NextWeatherAt
	end
	if payload and payload.Active then
		weatherTitle.Text = string.format("Storm: %s (%dx)", payload.DisplayName, payload.Multiplier)
		local msg = payload.Summoner
			and string.format("%s summoned %s!", payload.Summoner, payload.DisplayName)
			or (payload.DisplayName .. " has arrived!")
		showToast(msg, Color3.fromRGB(220, 145, 255))
	else
		weatherTitle.Text = "Skies: Clear"
	end
end)

NotifyRE.OnClientEvent:Connect(function(msg: string)
	showToast(msg, Color3.fromRGB(145, 255, 175))
end)

TradeRequestRE.OnClientEvent:Connect(function(payload)
	if payload and payload.FromUserId then
		pendingFromUserId = payload.FromUserId
		incomingText.Text = (payload.FromName or "Someone") .. " wants to trade!"
		incomingFrame.Visible = true
	end
end)

TradeStateRE.OnClientEvent:Connect(function(state)
	currentTradeState = state
	if state and state.Active then
		closeAllModals()
		incomingFrame.Visible = false
		renderTradeWindow()
	else
		tradeWindow.Visible = false
		if state and state.Reason then
			showToast(state.Reason, Color3.fromRGB(255, 210, 120))
		end
	end
end)

-- Countdown timer loop
task.spawn(function()
	while true do
		local rem = math.max(0, nextWeatherAt - os.time())
		local mins = math.floor(rem / 60)
		local secs = rem % 60
		weatherTimer.Text = string.format("Next storm in %02d:%02d", mins, secs)
		task.wait(1)
	end
end)

-- Request initial state & shop stock immediately once UI is mounted
RequestSyncRE:FireServer()
