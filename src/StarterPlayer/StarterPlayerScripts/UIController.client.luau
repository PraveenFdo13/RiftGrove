-- UIController.client.luau
-- Placed in StarterPlayer.StarterPlayerScripts.UIController
-- Builds and drives MainHUD, SeedShopUI, StoreUI, Seed Hotbar, and Toast Notifications procedurally.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeedData = require(Modules:WaitForChild("SeedData"))
local MutationData = require(Modules:WaitForChild("MutationData"))
local FormatNumber = require(Modules:WaitForChild("FormatNumber"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BuySeedRE = Remotes:WaitForChild("BuySeed") :: RemoteEvent
local SellAllRE = Remotes:WaitForChild("SellAll") :: RemoteEvent
local ShopUpdatedRE = Remotes:WaitForChild("ShopUpdated") :: RemoteEvent
local WeatherChangedRE = Remotes:WaitForChild("WeatherChanged") :: RemoteEvent
local StateSyncRE = Remotes:WaitForChild("StateSync") :: RemoteEvent
local NotifyRE = Remotes:WaitForChild("Notify") :: RemoteEvent
local OpenShopRE = Remotes:WaitForChild("OpenShop") :: RemoteEvent

-- Shared client selection exposed via _G for FarmClient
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

-- Root ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RiftGroveHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Toast Notification Banner
local toastLabel = Instance.new("TextLabel")
toastLabel.Name = "Toast"
toastLabel.AnchorPoint = Vector2.new(0.5, 0)
toastLabel.Position = UDim2.new(0.5, 0, 0, 88)
toastLabel.Size = UDim2.new(0, 420, 0, 38)
toastLabel.BackgroundColor3 = Color3.fromRGB(22, 24, 38)
toastLabel.BackgroundTransparency = 1
toastLabel.TextTransparency = 1
toastLabel.TextColor3 = Color3.fromRGB(255, 245, 200)
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 16
toastLabel.Text = ""
toastLabel.Parent = screenGui
makeCorner(toastLabel, 10)

local function showToast(msg: string, color: Color3?)
	toastLabel.Text = msg
	toastLabel.TextColor3 = color or Color3.fromRGB(255, 245, 200)
	toastLabel.BackgroundTransparency = 0.15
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

-- Top Left: Coins & Bag
local statsFrame = Instance.new("Frame")
statsFrame.Position = UDim2.new(0, 18, 0, 18)
statsFrame.Size = UDim2.new(0, 210, 0, 74)
statsFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
statsFrame.BackgroundTransparency = 0.15
statsFrame.Parent = screenGui
makeCorner(statsFrame, 12)
makeStroke(statsFrame, Color3.fromRGB(90, 120, 190), 2)

local coinsLabel = Instance.new("TextLabel")
coinsLabel.Position = UDim2.new(0, 14, 0, 8)
coinsLabel.Size = UDim2.new(1, -28, 0, 30)
coinsLabel.BackgroundTransparency = 1
coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
coinsLabel.Font = Enum.Font.GothamBlack
coinsLabel.TextSize = 22
coinsLabel.TextColor3 = Color3.fromRGB(255, 220, 75)
coinsLabel.Text = "Coins: 100"
coinsLabel.Parent = statsFrame

local bagLabel = Instance.new("TextLabel")
bagLabel.Position = UDim2.new(0, 14, 0, 40)
bagLabel.Size = UDim2.new(1, -28, 0, 24)
bagLabel.BackgroundTransparency = 1
bagLabel.TextXAlignment = Enum.TextXAlignment.Left
bagLabel.Font = Enum.Font.GothamBold
bagLabel.TextSize = 14
bagLabel.TextColor3 = Color3.fromRGB(185, 215, 255)
bagLabel.Text = "Bag: 0 harvested"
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

-- Top Right: Action Buttons
local actionsFrame = Instance.new("Frame")
actionsFrame.AnchorPoint = Vector2.new(1, 0)
actionsFrame.Position = UDim2.new(1, -18, 0, 18)
actionsFrame.Size = UDim2.new(0, 270, 0, 44)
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

local shopBtn = makeTopBtn("Shop", Color3.fromRGB(55, 140, 225))
local sellBtn = makeTopBtn("Sell", Color3.fromRGB(60, 185, 105))
local storeBtn = makeTopBtn("Store", Color3.fromRGB(165, 85, 235))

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
local currentSeeds: { [string]: number } = {}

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

-- Seed Shop Modal
local shopPanel = Instance.new("Frame")
shopPanel.AnchorPoint = Vector2.new(0.5, 0.5)
shopPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
shopPanel.Size = UDim2.new(0, 480, 0, 410)
shopPanel.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
shopPanel.Visible = false
shopPanel.Parent = screenGui
makeCorner(shopPanel, 14)
makeStroke(shopPanel, Color3.fromRGB(80, 150, 245), 2)

local shopHeader = Instance.new("TextLabel")
shopHeader.Position = UDim2.new(0, 16, 0, 10)
shopHeader.Size = UDim2.new(1, -80, 0, 32)
shopHeader.BackgroundTransparency = 1
shopHeader.TextXAlignment = Enum.TextXAlignment.Left
shopHeader.Font = Enum.Font.GothamBlack
shopHeader.TextSize = 20
shopHeader.TextColor3 = Color3.new(1, 1, 1)
shopHeader.Text = "Seed Shop"
shopHeader.Parent = shopPanel

local shopClose = Instance.new("TextButton")
shopClose.AnchorPoint = Vector2.new(1, 0)
shopClose.Position = UDim2.new(1, -12, 0, 10)
shopClose.Size = UDim2.new(0, 34, 0, 32)
shopClose.BackgroundColor3 = Color3.fromRGB(200, 65, 75)
shopClose.Text = "X"
shopClose.TextColor3 = Color3.new(1, 1, 1)
shopClose.Font = Enum.Font.GothamBold
shopClose.TextSize = 15
shopClose.Parent = shopPanel
makeCorner(shopClose, 8)
shopClose.MouseButton1Click:Connect(function() shopPanel.Visible = false end)

local shopList = Instance.new("ScrollingFrame")
shopList.Position = UDim2.new(0, 14, 0, 52)
shopList.Size = UDim2.new(1, -28, 1, -66)
shopList.BackgroundTransparency = 1
shopList.ScrollBarThickness = 6
shopList.CanvasSize = UDim2.new(0, 0, 0, #SEED_ORDER * 58)
shopList.Parent = shopPanel

local shopListLayout = Instance.new("UIListLayout")
shopListLayout.Padding = UDim.new(0, 6)
shopListLayout.Parent = shopList

local stockLabels: { [string]: TextLabel } = {}

for _, seedId in ipairs(SEED_ORDER) do
	local cfg = SeedData[seedId]
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -10, 0, 52)
	row.BackgroundColor3 = Color3.fromRGB(30, 35, 54)
	row.Parent = shopList
	makeCorner(row, 8)
	makeStroke(row, RARITY_COLORS[cfg.Rarity], 1.2)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.new(0, 12, 0, 4)
	nameLbl.Size = UDim2.new(0.55, 0, 0, 22)
	nameLbl.BackgroundTransparency = 1
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 14
	nameLbl.TextColor3 = RARITY_COLORS[cfg.Rarity]
	nameLbl.Text = string.format("%s (%s)", cfg.DisplayName, cfg.Rarity)
	nameLbl.Parent = row

	local infoLbl = Instance.new("TextLabel")
	infoLbl.Position = UDim2.new(0, 12, 0, 26)
	infoLbl.Size = UDim2.new(0.6, 0, 0, 20)
	infoLbl.BackgroundTransparency = 1
	infoLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoLbl.Font = Enum.Font.Gotham
	infoLbl.TextSize = 12
	infoLbl.TextColor3 = Color3.fromRGB(190, 205, 225)
	infoLbl.Text = string.format("Grow: %ds | Base: %s | Stock: 0", cfg.GrowTime, FormatNumber(cfg.BaseValue))
	infoLbl.Parent = row
	stockLabels[seedId] = infoLbl

	local buyBtn = Instance.new("TextButton")
	buyBtn.AnchorPoint = Vector2.new(1, 0.5)
	buyBtn.Position = UDim2.new(1, -10, 0.5, 0)
	buyBtn.Size = UDim2.new(0, 108, 0, 34)
	buyBtn.BackgroundColor3 = Color3.fromRGB(55, 175, 100)
	buyBtn.Text = "Buy " .. FormatNumber(cfg.Cost)
	buyBtn.TextColor3 = Color3.new(1, 1, 1)
	buyBtn.Font = Enum.Font.GothamBold
	buyBtn.TextSize = 13
	buyBtn.Parent = row
	makeCorner(buyBtn, 8)
	buyBtn.MouseButton1Click:Connect(function()
		BuySeedRE:FireServer(seedId)
	end)
end

-- Store Modal (Robux passes & dev products placeholder)
local storePanel = Instance.new("Frame")
storePanel.AnchorPoint = Vector2.new(0.5, 0.5)
storePanel.Position = UDim2.new(0.5, 0, 0.5, 0)
storePanel.Size = UDim2.new(0, 420, 0, 310)
storePanel.BackgroundColor3 = Color3.fromRGB(24, 18, 38)
storePanel.Visible = false
storePanel.Parent = screenGui
makeCorner(storePanel, 14)
makeStroke(storePanel, Color3.fromRGB(175, 95, 255), 2)

local storeHeader = Instance.new("TextLabel")
storeHeader.Position = UDim2.new(0, 16, 0, 10)
storeHeader.Size = UDim2.new(1, -80, 0, 32)
storeHeader.BackgroundTransparency = 1
storeHeader.TextXAlignment = Enum.TextXAlignment.Left
storeHeader.Font = Enum.Font.GothamBlack
storeHeader.TextSize = 20
storeHeader.TextColor3 = Color3.new(1, 1, 1)
storeHeader.Text = "Rift Store (Robux)"
storeHeader.Parent = storePanel

local storeClose = Instance.new("TextButton")
storeClose.AnchorPoint = Vector2.new(1, 0)
storeClose.Position = UDim2.new(1, -12, 0, 10)
storeClose.Size = UDim2.new(0, 34, 0, 32)
storeClose.BackgroundColor3 = Color3.fromRGB(200, 65, 75)
storeClose.Text = "X"
storeClose.TextColor3 = Color3.new(1, 1, 1)
storeClose.Font = Enum.Font.GothamBold
storeClose.TextSize = 15
storeClose.Parent = storePanel
makeCorner(storeClose, 8)
storeClose.MouseButton1Click:Connect(function() storePanel.Visible = false end)

local storeNote = Instance.new("TextLabel")
storeNote.Position = UDim2.new(0, 16, 0, 52)
storeNote.Size = UDim2.new(1, -32, 0, 220)
storeNote.BackgroundTransparency = 1
storeNote.TextXAlignment = Enum.TextXAlignment.Left
storeNote.TextYAlignment = Enum.TextYAlignment.Top
storeNote.TextWrapped = true
storeNote.Font = Enum.Font.GothamMedium
storeNote.TextSize = 14
storeNote.TextColor3 = Color3.fromRGB(220, 210, 245)
storeNote.Text = [[Game Passes:
• Auto-Harvest & Sell — 199 R$
• 2x Mutation Luck — 349 R$
• +50% Grow Speed — 249 R$
• VIP Plot Expansion — 299 R$

Developer Products:
• Summon Sunburst — 79 R$
• Summon Void Eclipse — 249 R$
• Instant Restock Shop — 49 R$
• Instant Grow All — 39 R$
• Starter Pack — 49 R$

(Add your published IDs in StoreHandler.server.luau to enable purchases.)]]
storeNote.Parent = storePanel

-- Wire top buttons
shopBtn.MouseButton1Click:Connect(function()
	storePanel.Visible = false
	shopPanel.Visible = not shopPanel.Visible
end)
storeBtn.MouseButton1Click:Connect(function()
	shopPanel.Visible = false
	storePanel.Visible = not storePanel.Visible
end)
sellBtn.MouseButton1Click:Connect(function()
	SellAllRE:FireServer()
end)

OpenShopRE.OnClientEvent:Connect(function()
	storePanel.Visible = false
	shopPanel.Visible = true
end)

-- Remote Listeners
local nextWeatherAt = os.time() + MutationData.WeatherInterval

StateSyncRE.OnClientEvent:Connect(function(state)
	coinsLabel.Text = "Coins: " .. FormatNumber(state.Coins or 0)
	bagLabel.Text = string.format("Bag: %d harvested", state.HarvestedCount or 0)
	currentSeeds = state.Seeds or {}
	refreshHotbar()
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
	showToast("Seed Shop restocked!", Color3.fromRGB(110, 215, 255))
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
