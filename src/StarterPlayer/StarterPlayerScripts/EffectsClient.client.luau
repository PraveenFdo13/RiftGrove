-- EffectsClient.client.luau
-- Placed in StarterPlayer.StarterPlayerScripts.EffectsClient
-- High-dopamine SFX, 3D particle bursts, floating +Coins popups, screen flashes, and camera micro-shake.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local VFXEventRE = Remotes:WaitForChild("VFXEvent") :: RemoteEvent
local ServerAnnouncementRE = Remotes:WaitForChild("ServerAnnouncement") :: RemoteEvent

-- Verified classic Roblox SFX IDs
local SFX = {
	Plant = { Id = "rbxassetid://12221967", Volume = 0.65, Pitch = 1.15 },
	Water = { Id = "rbxassetid://9114222045", Volume = 0.75, Pitch = 1.1 },
	Harvest = { Id = "rbxassetid://4612375233", Volume = 0.8, Pitch = 1.0 },
	Sell = { Id = "rbxassetid://131886985", Volume = 0.9, Pitch = 1.05 },
	Buy = { Id = "rbxassetid://6026984224", Volume = 0.65, Pitch = 1.05 },
	Mutation = { Id = "rbxassetid://5852470908", Volume = 0.9, Pitch = 1.0 },
	RarePull = { Id = "rbxassetid://1843529634", Volume = 0.95, Pitch = 1.0 },
	Broadcast = { Id = "rbxassetid://4590662766", Volume = 0.85, Pitch = 1.0 },
}

local streakCount = 0
local lastActionTime = 0

local function playSfx(key: string, pitchBoost: number?)
	local cfg = SFX[key]
	if not cfg then return end
	local s = Instance.new("Sound")
	s.SoundId = cfg.Id
	s.Volume = cfg.Volume
	s.PlaybackSpeed = cfg.Pitch + (pitchBoost or 0)
	s.Parent = SoundService
	s:Play()
	task.delay(4, function()
		if s.Parent then s:Destroy() end
	end)
end

-- Overlay ScreenGui for screen flashes & floating dopamine popups
local fxGui = Instance.new("ScreenGui")
fxGui.Name = "RiftGroveFX"
fxGui.ResetOnSpawn = false
fxGui.IgnoreGuiInset = true
fxGui.DisplayOrder = 15
fxGui.Parent = playerGui

local flashFrame = Instance.new("Frame")
flashFrame.Size = UDim2.fromScale(1, 1)
flashFrame.BackgroundColor3 = Color3.new(1, 1, 1)
flashFrame.BackgroundTransparency = 1
flashFrame.ZIndex = 1
flashFrame.Parent = fxGui

local function screenFlash(color: Color3, peakAlpha: number)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = 1 - peakAlpha
	TweenService:Create(flashFrame, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
end

local function spawnFloatingPopup(text: string, color: Color3, scale: number?)
	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.new(0.5 + (math.random(-12, 12) / 100), 0, 0.48, 0)
	lbl.Size = UDim2.new(0, 380, 0, 48)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = math.floor(28 * (scale or 1))
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.2
	lbl.TextStrokeColor3 = Color3.fromRGB(12, 10, 24)
	lbl.Text = text
	lbl.ZIndex = 5
	lbl.Parent = fxGui

	TweenService:Create(lbl, TweenInfo.new(1.15, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = lbl.Position + UDim2.new(0, 0, -0.14, 0),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(1.2, function()
		if lbl.Parent then lbl:Destroy() end
	end)
end

local function cameraShake(intensity: number, duration: number)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	task.spawn(function()
		local t0 = os.clock()
		while (os.clock() - t0) < duration do
			local alpha = 1 - ((os.clock() - t0) / duration)
			local dx = (math.random() - 0.5) * intensity * alpha
			local dy = (math.random() - 0.5) * intensity * alpha
			cam.CFrame = cam.CFrame * CFrame.new(dx, dy, 0)
			task.wait(0.02)
		end
	end)
end

local function spawnWorldBurst(pos: Vector3?, color: Color3, count: number)
	if not pos then return end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(pos)
	p.Parent = Workspace

	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Lifetime = NumberRange.new(0.45, 0.9)
	pe.Speed = NumberRange.new(6, 15)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.LightEmission = 1
	pe.Rate = 0
	pe.Parent = p
	pe:Emit(count)

	task.delay(1.2, function()
		if p.Parent then p:Destroy() end
	end)
end

VFXEventRE.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	local kind = payload.Type
	local color = payload.Color or Color3.fromRGB(255, 225, 90)

	local now = os.clock()
	if (now - lastActionTime) < 2.2 then
		streakCount = math.min(8, streakCount + 1)
	else
		streakCount = 0
	end
	lastActionTime = now
	local pitchBoost = streakCount * 0.05

	if kind == "Plant" then
		playSfx("Plant", pitchBoost)
		spawnWorldBurst(payload.Pos, color, 20)
	elseif kind == "Water" then
		playSfx("Water", pitchBoost)
		spawnWorldBurst(payload.Pos, Color3.fromRGB(70, 220, 255), 30)
		spawnFloatingPopup("+20% GROWTH!", Color3.fromRGB(95, 230, 255), 0.85)
	elseif kind == "Harvest" then
		playSfx("Harvest", pitchBoost)
		spawnWorldBurst(payload.Pos, color, 40)
		screenFlash(color, 0.14)
		cameraShake(0.18, 0.15)
		if payload.Text then
			spawnFloatingPopup(payload.Text, color, 1.0)
		end
	elseif kind == "Sell" then
		playSfx("Sell", 0)
		screenFlash(Color3.fromRGB(255, 220, 80), 0.22)
		cameraShake(0.32, 0.22)
		if payload.Text then
			spawnFloatingPopup(payload.Text, Color3.fromRGB(255, 225, 85), 1.25)
		end
	elseif kind == "Buy" then
		playSfx("Buy", pitchBoost)
	elseif kind == "Mutation" then
		playSfx("Mutation", 0)
		screenFlash(color, 0.30)
		cameraShake(0.45, 0.30)
		if payload.Text then
			spawnFloatingPopup("⚡ " .. payload.Text, color, 1.3)
		end
	elseif kind == "RarePull" then
		playSfx("RarePull", 0)
		screenFlash(color, 0.32)
		cameraShake(0.4, 0.28)
		spawnFloatingPopup("💎 RARE PULL!", color, 1.35)
	end
end)

ServerAnnouncementRE.OnClientEvent:Connect(function(payload)
	playSfx("Broadcast", 0)
	if payload and payload.Color then
		screenFlash(payload.Color, 0.18)
	end
end)
