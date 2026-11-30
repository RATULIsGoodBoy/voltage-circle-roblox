--!strict
-- ClientController.client.luau
-- Mobile & PC understandable Roblox HUD, 4-Mode Camera (3rd-Person, 1st-Person, Action, Top-Down),
-- Overload Danger Meter, OP Robux Power Bar, and Impulse Survival / Revive Modals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

-- Crisp Roblox built-in Sound FX helper (zero external asset uploads needed!)
local function playSfx(soundId: string, volume: number?, pitch: number?)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume or 0.55
	s.PlaybackSpeed = pitch or 1.0
	s.Parent = SoundService
	s:Play()
	task.delay(2.5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GadgetCatalog = require(Shared:WaitForChild("GadgetCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local remotes = Remotes.Get()

-- Camera State
local CAM_MODES = { "3RD PERSON", "1ST PERSON", "ACTION CAM", "TOP-DOWN" }
local camIndex = 1
local camTrauma = 0
local lastState: { [string]: any } = { inMatch = false, phase = "LOBBY" }
local survivalDeadline = 0
local survivalDuration = 1

-- Helpers for sleek Roblox UI construction
local function makeFrame(parent: Instance, name: string, size: UDim2, pos: UDim2, bg: Color3, transp: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bg
	f.BackgroundTransparency = transp or 0.12
	f.BorderSizePixel = 0
	f.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = f
	return f
end

local function makeButton(parent: Instance, text: string, size: UDim2, bg: Color3, strokeColor: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.fromRGB(248, 250, 252)
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = b
	if strokeColor then
		local s = Instance.new("UIStroke")
		s.Color = strokeColor
		s.Thickness = 2
		s.Parent = b
	end
	return b
end

-- === BUILD MAIN SCREEN GUI ===
local gui = Instance.new("ScreenGui")
gui.Name = "VoltageCircleHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

-- 1. Top Status Bar
local topBar = makeFrame(gui, "TopBar", UDim2.new(1, -24, 0, 48), UDim2.new(0, 12, 0, 46), Color3.fromRGB(11, 15, 24), 0.18)
local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 8)
topLayout.Parent = topBar

local roundChip = Instance.new("TextLabel")
roundChip.Size = UDim2.new(0, 220, 0, 34)
roundChip.BackgroundColor3 = Color3.fromRGB(18, 25, 38)
roundChip.Font = Enum.Font.GothamBlack
roundChip.TextColor3 = Color3.fromRGB(250, 204, 21)
roundChip.TextScaled = true
roundChip.Text = "⚡ VOLTAGE CIRCLE"
roundChip.Parent = topBar
Instance.new("UICorner", roundChip).CornerRadius = UDim.new(0, 6)

local statusChip = Instance.new("TextLabel")
statusChip.Size = UDim2.new(0, 220, 0, 34)
statusChip.BackgroundColor3 = Color3.fromRGB(18, 25, 38)
statusChip.Font = Enum.Font.GothamBold
statusChip.TextColor3 = Color3.fromRGB(56, 189, 248)
statusChip.TextScaled = true
statusChip.Text = "LOBBY — READY"
statusChip.Parent = topBar
Instance.new("UICorner", statusChip).CornerRadius = UDim.new(0, 6)

local camBtn = makeButton(topBar, "📷 3RD PERSON", UDim2.new(0, 130, 0, 34), Color3.fromRGB(22, 34, 52), Color3.fromRGB(56, 189, 248))
local passBtn = makeButton(topBar, "👑 PASSES", UDim2.new(0, 110, 0, 34), Color3.fromRGB(66, 46, 10), Color3.fromRGB(234, 179, 8))

-- 2. Center Banner Toast
local bannerToast = Instance.new("TextLabel")
bannerToast.Name = "BannerToast"
bannerToast.Size = UDim2.new(0.75, 0, 0, 42)
bannerToast.Position = UDim2.new(0.125, 0, 0, 104)
bannerToast.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
bannerToast.BackgroundTransparency = 0.16
bannerToast.Font = Enum.Font.GothamBlack
bannerToast.TextColor3 = Color3.fromRGB(250, 204, 21)
bannerToast.TextScaled = true
bannerToast.Text = "STEP ON A QUEUE PAD OR PRESS PLAY NOW FOR INSTANT MATCH!"
bannerToast.Visible = true
bannerToast.Parent = gui
Instance.new("UICorner", bannerToast).CornerRadius = UDim.new(0, 8)

-- 3. Lobby Auto-Matchmaking Dock
local lobbyDock = makeFrame(gui, "LobbyDock", UDim2.new(0, 460, 0, 116), UDim2.new(0.5, -230, 1, -134), Color3.fromRGB(11, 15, 24), 0.14)
local lobbyStroke = Instance.new("UIStroke")
lobbyStroke.Color = Color3.fromRGB(56, 189, 248)
lobbyStroke.Thickness = 2
lobbyStroke.Parent = lobbyDock

local playNowBtn = makeButton(lobbyDock, "⚡ PLAY NOW — AUTO-MATCHMAKING", UDim2.new(1, -20, 0, 52), Color3.fromRGB(22, 163, 74), Color3.fromRGB(74, 222, 128))
playNowBtn.Position = UDim2.new(0, 10, 0, 10)

local modeRow = Instance.new("Frame")
modeRow.Size = UDim2.new(1, -20, 0, 38)
modeRow.Position = UDim2.new(0, 10, 0, 70)
modeRow.BackgroundTransparency = 1
modeRow.Parent = lobbyDock
local modeLayout = Instance.new("UIListLayout")
modeLayout.FillDirection = Enum.FillDirection.Horizontal
modeLayout.Padding = UDim.new(0, 8)
modeLayout.Parent = modeRow

local btn2P = makeButton(modeRow, "2P DUEL", UDim2.new(0.32, 0, 1, 0), Color3.fromRGB(14, 42, 66), Color3.fromRGB(56, 189, 248))
local btn4P = makeButton(modeRow, "4P CLASSIC", UDim2.new(0.32, 0, 1, 0), Color3.fromRGB(64, 44, 10), Color3.fromRGB(234, 179, 8))
local btn6P = makeButton(modeRow, "6P CHAOS", UDim2.new(0.32, 0, 1, 0), Color3.fromRGB(74, 16, 20), Color3.fromRGB(239, 68, 68))

local leaveQueueBtn = makeButton(lobbyDock, "❌ CANCEL MATCHMAKING", UDim2.new(1, -20, 0, 38), Color3.fromRGB(153, 27, 27), Color3.fromRGB(239, 68, 68))
leaveQueueBtn.Position = UDim2.new(0, 10, 0, 70)
leaveQueueBtn.Visible = false

-- 4. Match Action Dock (Understandable Danger Meter + 2 Giant Buttons + Gadgets + OP Powers!)
local matchDock = makeFrame(gui, "MatchDock", UDim2.new(0, 560, 0, 210), UDim2.new(0.5, -280, 1, -222), Color3.fromRGB(11, 15, 24), 0.16)
matchDock.Visible = false

local dangerMeter = Instance.new("TextLabel")
dangerMeter.Size = UDim2.new(1, -16, 0, 30)
dangerMeter.Position = UDim2.new(0, 8, 0, 6)
dangerMeter.BackgroundColor3 = Color3.fromRGB(20, 45, 30)
dangerMeter.Font = Enum.Font.GothamBlack
dangerMeter.TextColor3 = Color3.fromRGB(134, 239, 172)
dangerMeter.TextScaled = true
dangerMeter.Text = "⚡ YOUR CHARGE: 0 / 21 GW — SAFE TO CHARGE"
dangerMeter.Parent = matchDock
Instance.new("UICorner", dangerMeter).CornerRadius = UDim.new(0, 6)

-- Gadget Row
local gadgetRow = Instance.new("Frame")
gadgetRow.Size = UDim2.new(1, -16, 0, 38)
gadgetRow.Position = UDim2.new(0, 8, 0, 42)
gadgetRow.BackgroundTransparency = 1
gadgetRow.Parent = matchDock
local gadgetLayout = Instance.new("UIListLayout")
gadgetLayout.FillDirection = Enum.FillDirection.Horizontal
gadgetLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
gadgetLayout.Padding = UDim.new(0, 6)
gadgetLayout.Parent = gadgetRow

-- Main Turn Action Row (Charge + Lock OR Target Buttons)
local actionRow = Instance.new("Frame")
actionRow.Size = UDim2.new(1, -16, 0, 58)
actionRow.Position = UDim2.new(0, 8, 0, 86)
actionRow.BackgroundTransparency = 1
actionRow.Parent = matchDock
local actionLayout = Instance.new("UIListLayout")
actionLayout.FillDirection = Enum.FillDirection.Horizontal
actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
actionLayout.Padding = UDim.new(0, 10)
actionLayout.Parent = actionRow

-- OP Robux Powers Bar (Always accessible when player wants an instant edge!)
local opRow = Instance.new("Frame")
opRow.Size = UDim2.new(1, -16, 0, 36)
opRow.Position = UDim2.new(0, 8, 0, 150)
opRow.BackgroundTransparency = 1
opRow.Parent = matchDock
local opLayout = Instance.new("UIListLayout")
opLayout.FillDirection = Enum.FillDirection.Horizontal
opLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
opLayout.Padding = UDim.new(0, 6)
opLayout.Parent = opRow

local opOrder = { "OP_PERFECT_21", "OP_XRAY_VISION", "OP_EMP_NUKE", "REVENGE_BOUNTY" }
for _, key in ipairs(opOrder) do
	local meta = MonetizationConfig.PRODUCTS[key]
	local btn = makeButton(
		opRow,
		string.format("%s (%d R$)", meta.shortLabel, meta.robuxPrice),
		UDim2.new(0.24, 0, 1, 0),
		Color3.fromRGB(38, 24, 10),
		meta.accentColor
	)
	btn.MouseButton1Click:Connect(function()
		playSfx("rbxasset://sounds/electronicpingshort.wav", 0.45, 1.2)
		remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = key })
	end)
end

-- Quick-Taunt Strip (Left Side)
local tauntBar = makeFrame(gui, "TauntBar", UDim2.new(0, 146, 0, 160), UDim2.new(0, 12, 1, -180), Color3.fromRGB(11, 15, 24), 0.25)
tauntBar.Visible = false
local tauntLayout = Instance.new("UIListLayout")
tauntLayout.Padding = UDim.new(0, 5)
tauntLayout.Parent = tauntBar
for _, line in ipairs({ "IT'S LIVE!", "PURE DUD!", "GOT 21 GW!", "ZAP ME!" }) do
	local tb = makeButton(tauntBar, "💬 " .. line, UDim2.new(1, -8, 0, 34), Color3.fromRGB(20, 28, 42), Color3.fromRGB(100, 116, 139))
	tb.MouseButton1Click:Connect(function()
		remotes.PlayerAction:FireServer({ type = "QUICK_TAUNT", text = line })
	end)
end

-- 5. Dramatic "STUCK / ABOUT TO DIE!" Impulse Survival & Revive Modal
local survivalModal = makeFrame(gui, "SurvivalModal", UDim2.new(0, 440, 0, 250), UDim2.new(0.5, -220, 0.5, -135), Color3.fromRGB(24, 10, 14), 0.05)
survivalModal.Visible = false
local survStroke = Instance.new("UIStroke")
survStroke.Color = Color3.fromRGB(239, 68, 68)
survStroke.Thickness = 4
survStroke.Parent = survivalModal

local survTitle = Instance.new("TextLabel")
survTitle.Size = UDim2.new(1, -20, 0, 40)
survTitle.Position = UDim2.new(0, 10, 0, 10)
survTitle.BackgroundTransparency = 1
survTitle.Font = Enum.Font.GothamBlack
survTitle.TextColor3 = Color3.fromRGB(254, 202, 202)
survTitle.TextScaled = true
survTitle.Text = "⚡ SURVIVE NOW!"
survTitle.Parent = survivalModal

local survTimerBg = makeFrame(survivalModal, "TimerBg", UDim2.new(1, -24, 0, 12), UDim2.new(0, 12, 0, 54), Color3.fromRGB(45, 18, 22), 0)
local survTimerFill = makeFrame(survTimerBg, "Fill", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.fromRGB(239, 68, 68), 0)

local survBtns = Instance.new("Frame")
survBtns.Size = UDim2.new(1, -24, 0, 166)
survBtns.Position = UDim2.new(0, 12, 0, 74)
survBtns.BackgroundTransparency = 1
survBtns.Parent = survivalModal
local survLayout = Instance.new("UIListLayout")
survLayout.Padding = UDim.new(0, 8)
survLayout.Parent = survBtns

-- 6. Gamepass & Bundles Shop Modal (Starter Pack + Server 2X Volts Party + Permanent Passes)
local passModal = makeFrame(gui, "PassModal", UDim2.new(0, 440, 0, 355), UDim2.new(0.5, -220, 0.5, -178), Color3.fromRGB(15, 20, 32), 0.04)
passModal.Visible = false
local passStroke = Instance.new("UIStroke")
passStroke.Color = Color3.fromRGB(234, 179, 8)
passStroke.Thickness = 3
passStroke.Parent = passModal

local passTitle = Instance.new("TextLabel")
passTitle.Size = UDim2.new(1, -20, 0, 34)
passTitle.Position = UDim2.new(0, 10, 0, 8)
passTitle.BackgroundTransparency = 1
passTitle.Font = Enum.Font.GothamBlack
passTitle.TextColor3 = Color3.fromRGB(250, 204, 21)
passTitle.TextScaled = true
passTitle.Text = "👑 VIP PASSES, STARTER PACK & SERVER BOOST"
passTitle.Parent = passModal

local passList = Instance.new("Frame")
passList.Size = UDim2.new(1, -24, 0, 254)
passList.Position = UDim2.new(0, 12, 0, 46)
passList.BackgroundTransparency = 1
passList.Parent = passModal
Instance.new("UIListLayout", passList).Padding = UDim.new(0, 6)

-- High-converting Bundles & Social Server Boost
for _, prodKey in ipairs({ "STARTER_PACK", "SERVER_2X_VOLTS" }) do
	local prod = MonetizationConfig.PRODUCTS[prodKey]
	local b = makeButton(
		passList,
		string.format("%s %s — %d R$", prod.icon, prod.title, prod.robuxPrice),
		UDim2.new(1, 0, 0, 44),
		Color3.fromRGB(22, 46, 36),
		prod.accentColor
	)
	b.MouseButton1Click:Connect(function()
		playSfx("rbxasset://sounds/electronicpingshort.wav", 0.45, 1.15)
		remotes.PlayerAction:FireServer({ type = "BUY_GLOBAL_PRODUCT", productKey = prodKey })
	end)
end

for _, gpKey in ipairs({ "VIP_HIGH_VOLTAGE", "EXTRA_GADGET_SLOT", "POD_ODDS_TRACKER" }) do
	local gp = MonetizationConfig.GAMEPASSES[gpKey]
	local b = makeButton(
		passList,
		string.format("%s %s — %d R$", gp.icon, gp.title, gp.robuxPrice),
		UDim2.new(1, 0, 0, 44),
		Color3.fromRGB(36, 30, 12),
		Color3.fromRGB(234, 179, 8)
	)
	b.MouseButton1Click:Connect(function()
		playSfx("rbxasset://sounds/electronicpingshort.wav", 0.45, 1.15)
		remotes.PlayerAction:FireServer({ type = "BUY_GAMEPASS", gamepassKey = gpKey })
	end)
end

local passClose = makeButton(passModal, "CLOSE", UDim2.new(0, 120, 0, 34), Color3.fromRGB(51, 65, 85))
passClose.Position = UDim2.new(0.5, -60, 1, -44)
passClose.MouseButton1Click:Connect(function()
	passModal.Visible = false
end)

-- === BUTTON CONNECTIONS ===
playNowBtn.MouseButton1Click:Connect(function()
	remotes.PlayerAction:FireServer({ type = "AUTO_MATCH" })
end)
btn2P.MouseButton1Click:Connect(function()
	remotes.PlayerAction:FireServer({ type = "JOIN_QUEUE", modeId = "DUEL" })
end)
btn4P.MouseButton1Click:Connect(function()
	remotes.PlayerAction:FireServer({ type = "JOIN_QUEUE", modeId = "CLASSIC" })
end)
btn6P.MouseButton1Click:Connect(function()
	remotes.PlayerAction:FireServer({ type = "JOIN_QUEUE", modeId = "CHAOS" })
end)
leaveQueueBtn.MouseButton1Click:Connect(function()
	remotes.PlayerAction:FireServer({ type = "LEAVE_QUEUE" })
end)

camBtn.MouseButton1Click:Connect(function()
	camIndex = (camIndex % #CAM_MODES) + 1
	camBtn.Text = "📷 " .. CAM_MODES[camIndex]
end)

passBtn.MouseButton1Click:Connect(function()
	passModal.Visible = not passModal.Visible
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	if input.KeyCode == Enum.KeyCode.C then
		camIndex = (camIndex % #CAM_MODES) + 1
		camBtn.Text = "📷 " .. CAM_MODES[camIndex]
	end
end)

-- === RENDER MATCH HUD FROM SERVER SNAPSHOT ===
local function clearChildrenKeepLayout(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function updateMatchUI(state: { [string]: any })
	lastState = state
	local inMatch = state.inMatch == true
	lobbyDock.Visible = not inMatch
	matchDock.Visible = inMatch
	tauntBar.Visible = inMatch

	if not inMatch then
		roundChip.Text = "⚡ VOLTAGE CIRCLE"
		statusChip.Text = "LOBBY — READY"
		survivalModal.Visible = false
		if camera then
			camera.CameraType = Enum.CameraType.Custom
		end
		return
	end

	local livePods = state.livePods or 0
	local dudPods = state.dudPods or 0
	local modLabel = if state.modifierName and state.modifierId ~= "STANDARD" then (" [" .. state.modifierName .. "]") else ""
	local boostLabel = if state.serverBoostActive then " · 🎉2X" else ""
	if livePods < 0 then
		roundChip.Text = string.format("R%d%s · ?? LIVE · ?? DUD%s", state.round or 1, modLabel, boostLabel)
	else
		local totalPods = math.max(1, livePods + dudPods)
		local oddsSuffix = if state.hasOddsTracker then string.format(" (%d%% LIVE)", math.floor((livePods / totalPods) * 100)) else ""
		roundChip.Text = string.format("R%d%s · 🔴%d LIVE · 🔵%d DUD%s%s", state.round or 1, modLabel, livePods, dudPods, oddsSuffix, boostLabel)
	end

	-- Find local viewer entry
	local viewer: any = nil
	for _, p in ipairs(state.players or {}) do
		if p.id == state.viewerId then
			viewer = p
			break
		end
	end

	if viewer then
		local heartsStr = string.rep("❤️", math.max(0, viewer.hearts)) .. string.rep("🖤", math.max(0, viewer.maxHearts - viewer.hearts))
		local xrayInfo = ""
		if state.xrayPods and #state.xrayPods > 0 then
			xrayInfo = " · 👁️ " .. table.concat(state.xrayPods, ">")
		elseif viewer.knownPod then
			xrayInfo = " · 🔍 " .. viewer.knownPod
		end
		statusChip.Text = string.format("%s · %d/21 GW%s", heartsStr, viewer.charge, xrayInfo)

		-- Color-Coded Overload Risk Meter (instantly understandable for every Roblox player!)
		local chg = viewer.charge or 0
		local riskPct = math.clamp(math.floor(((chg - 11) / 10) * 100), 0, 100)
		if chg <= 11 then
			dangerMeter.BackgroundColor3 = Color3.fromRGB(20, 60, 34)
			dangerMeter.TextColor3 = Color3.fromRGB(134, 239, 172)
			dangerMeter.Text = string.format("⚡ YOUR CHARGE: %d / 21 GW — SAFE (0%% OVERLOAD RISK)", chg)
		elseif chg <= 16 then
			dangerMeter.BackgroundColor3 = Color3.fromRGB(70, 52, 14)
			dangerMeter.TextColor3 = Color3.fromRGB(253, 224, 71)
			dangerMeter.Text = string.format("⚡ YOUR CHARGE: %d / 21 GW — RISKY (%d%% OVERLOAD RISK)", chg, riskPct)
		elseif chg < 21 then
			dangerMeter.BackgroundColor3 = Color3.fromRGB(88, 20, 24)
			dangerMeter.TextColor3 = Color3.fromRGB(254, 202, 202)
			dangerMeter.Text = string.format("⚠ YOUR CHARGE: %d / 21 GW — DANGER! (%d%% OVERLOAD RISK)", chg, riskPct)
		else
			dangerMeter.BackgroundColor3 = Color3.fromRGB(22, 78, 99)
			dangerMeter.TextColor3 = Color3.fromRGB(186, 230, 253)
			dangerMeter.Text = "👑 PERFECT 21 GW — LOCKED FOR TURRET CONTROL!"
		end
	end

	-- Populate Gadgets
	clearChildrenKeepLayout(gadgetRow)
	local isMyTurn = (state.phase == "CHARGE_TURN" and state.activeTurnId == state.viewerId)
	local isMyTurret = (state.phase == "TURRET_AIM" and state.turretControllerId == state.viewerId)
	if viewer and (isMyTurn or isMyTurret) then
		for idx, gId in ipairs(viewer.gadgets or {}) do
			local meta = GadgetCatalog.ITEMS[gId]
			if meta then
				local disabled = isMyTurret and meta.chargePhaseOnly
				local gb = makeButton(
					gadgetRow,
					meta.icon .. " " .. meta.shortCode,
					UDim2.new(0, 104, 1, 0),
					if disabled then Color3.fromRGB(30, 34, 42) else Color3.fromRGB(18, 26, 40),
					meta.color
				)
				gb.Active = not disabled
				gb.MouseButton1Click:Connect(function()
					if not disabled then
						remotes.PlayerAction:FireServer({ type = "USE_GADGET", gadgetIndex = idx })
					end
				end)
			end
		end
	end

	-- Populate Main Action Row
	clearChildrenKeepLayout(actionRow)
	if isMyTurn then
		local chargeBtn = makeButton(actionRow, "⚡ CHARGE (+1..10 GW)", UDim2.new(0.48, 0, 1, 0), Color3.fromRGB(14, 74, 110), Color3.fromRGB(56, 189, 248))
		chargeBtn.MouseButton1Click:Connect(function()
			local pitch = 0.85 + math.clamp((viewer.charge or 0) / 25, 0, 0.75)
			playSfx("rbxasset://sounds/electronicpingshort.wav", 0.5, pitch)
			remotes.PlayerAction:FireServer({ type = "CHARGE" })
		end)

		local lockBtn = makeButton(actionRow, "🔒 LOCK IN (" .. tostring(viewer.charge) .. " GW)", UDim2.new(0.48, 0, 1, 0), Color3.fromRGB(88, 62, 12), Color3.fromRGB(234, 179, 8))
		lockBtn.MouseButton1Click:Connect(function()
			playSfx("rbxasset://sounds/switch.wav", 0.55, 1.0)
			remotes.PlayerAction:FireServer({ type = "LOCK" })
		end)
	elseif isMyTurret then
		if state.canDrainCore then
			local drainBtn = makeButton(actionRow, "🔋 DRAIN CORE (EXTRA SHOT)", UDim2.new(0.32, 0, 1, 0), Color3.fromRGB(88, 62, 12), Color3.fromRGB(234, 179, 8))
			drainBtn.MouseButton1Click:Connect(function()
				playSfx("rbxasset://sounds/switch.wav", 0.6, 1.25)
				remotes.PlayerAction:FireServer({ type = "DRAIN_CORE" })
			end)
		end
		for _, rival in ipairs(state.players or {}) do
			if rival.id ~= state.viewerId and not rival.eliminated then
				local badge = (if rival.bountyActive then " 🎯" else "") .. (if rival.shield then " 🛡" else "") .. (if rival.reflector then " 🧲" else "")
				local fireBtn = makeButton(
					actionRow,
					string.format("🎯 ZAP %s (%d❤️%s)", string.sub(rival.name, 1, 10), rival.hearts, badge),
					UDim2.new(0, 140, 1, 0),
					Color3.fromRGB(127, 29, 29),
					Color3.fromRGB(239, 68, 68)
				)
				fireBtn.MouseButton1Click:Connect(function()
					playSfx("rbxasset://sounds/electronicpingshort.wav", 0.6, 0.7)
					remotes.PlayerAction:FireServer({ type = "FIRE_TARGET", targetId = rival.id })
				end)
			end
		end
	elseif viewer and viewer.eliminated then
		-- Eliminated Spectator Engagement: 100% FREE Round-Winner Prediction (+25 Volts) + Revenge Bounty!
		for _, survivor in ipairs(state.players or {}) do
			if not survivor.eliminated then
				local picked = (state.myPrediction == survivor.id)
				local pBtn = makeButton(
					actionRow,
					string.format("🔮 %s%s", if picked then "✓ " else "", string.sub(survivor.name, 1, 10)),
					UDim2.new(0, 118, 1, 0),
					if picked then Color3.fromRGB(22, 101, 52) else Color3.fromRGB(20, 32, 52),
					Color3.fromRGB(56, 189, 248)
				)
				pBtn.MouseButton1Click:Connect(function()
					playSfx("rbxasset://sounds/electronicpingshort.wav", 0.45, 1.3)
					remotes.PlayerAction:FireServer({ type = "PREDICT_WINNER", targetId = survivor.id })
				end)
			end
		end
	else
		local waitLbl = Instance.new("TextLabel")
		waitLbl.Size = UDim2.fromScale(1, 1)
		waitLbl.BackgroundTransparency = 1
		waitLbl.Font = Enum.Font.GothamBold
		waitLbl.TextColor3 = Color3.fromRGB(148, 163, 184)
		waitLbl.TextScaled = true
		waitLbl.Text = if state.phase == "TURRET_AIM" then "⚡ TURRET AIMING... WATCH THE BEAM!" else "⏳ WAITING FOR OTHER PLAYERS..."
		waitLbl.Parent = actionRow
	end
end

-- === SURVIVAL MODAL HANDLER ===
local function showSurvivalModal(data: { [string]: any })
	if data.kind == "CLOSE" then
		survivalModal.Visible = false
		return
	end
	clearChildrenKeepLayout(survBtns)
	survivalDuration = math.max(1, data.durationSec or 5)
	survivalDeadline = os.clock() + survivalDuration
	survivalModal.Visible = true

	if data.kind == "REVIVE" then
		survTitle.Text = "💀 FLATLINED! JUMP BACK IN FOR REVENGE?"
		local tickets = data.freeReviveTickets or 0
		local meta = MonetizationConfig.PRODUCTS.EMERGENCY_REVIVE
		local label = if tickets > 0
			then "🎟 USE FREE REVIVE TICKET! (+2 ❤️ + SHIELD)"
			else string.format("⚡ DEFIB REVIVE + SHIELD — %d R$", meta.robuxPrice)
		local revBtn = makeButton(survBtns, label, UDim2.new(1, 0, 0, 62), Color3.fromRGB(22, 163, 74), Color3.fromRGB(74, 222, 128))
		revBtn.MouseButton1Click:Connect(function()
			remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = "EMERGENCY_REVIVE" })
		end)
		local skipBtn = makeButton(survBtns, "No Thanks (Watch Match)", UDim2.new(1, 0, 0, 42), Color3.fromRGB(30, 41, 59))
		skipBtn.MouseButton1Click:Connect(function()
			remotes.PlayerAction:FireServer({ type = "SKIP_PROMPT" })
			survivalModal.Visible = false
		end)
	elseif data.kind == "PANIC" then
		survTitle.Text = "⚠ TURRET LOCKED ON YOU! BLOCK IT?"
		local shieldMeta = MonetizationConfig.PRODUCTS.PANIC_TITAN_SHIELD
		local shieldBtn = makeButton(
			survBtns,
			string.format("🛡 INSTANT TITAN SHIELD — %d R$", shieldMeta.robuxPrice),
			UDim2.new(1, 0, 0, 48),
			Color3.fromRGB(14, 74, 110),
			Color3.fromRGB(56, 189, 248)
		)
		shieldBtn.MouseButton1Click:Connect(function()
			remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = "PANIC_TITAN_SHIELD" })
		end)

		if data.canReflect then
			local refMeta = MonetizationConfig.PRODUCTS.PANIC_UNO_REFLECT
			local refBtn = makeButton(
				survBtns,
				string.format("🧲 UNO REFLECT BEAM BACK! — %d R$", refMeta.robuxPrice),
				UDim2.new(1, 0, 0, 48),
				Color3.fromRGB(136, 19, 55),
				Color3.fromRGB(244, 63, 94)
			)
			refBtn.MouseButton1Click:Connect(function()
				remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = "PANIC_UNO_REFLECT" })
			end)
		end

		local skipBtn = makeButton(survBtns, "Take My Chances (Skip)", UDim2.new(1, 0, 0, 38), Color3.fromRGB(30, 41, 59))
		skipBtn.MouseButton1Click:Connect(function()
			remotes.PlayerAction:FireServer({ type = "SKIP_PROMPT" })
			survivalModal.Visible = false
		end)
	end
end

-- === REMOTE EVENT LISTENERS ===
remotes.StateUpdate.OnClientEvent:Connect(updateMatchUI)
remotes.SurvivalPrompt.OnClientEvent:Connect(showSurvivalModal)

remotes.MatchmakingUpdate.OnClientEvent:Connect(function(info)
	if info.queued then
		playNowBtn.Text = string.format("⏳ %s (%d/%d) — STARTING IN %ds!", info.label, info.count, info.needed, info.countdown)
		modeRow.Visible = false
		leaveQueueBtn.Visible = true
	else
		playNowBtn.Text = "⚡ PLAY NOW — AUTO-MATCHMAKING"
		modeRow.Visible = true
		leaveQueueBtn.Visible = false
	end
end)

remotes.BannerToast.OnClientEvent:Connect(function(text: string, color: Color3?)
	bannerToast.Text = text
	bannerToast.TextColor3 = color or Color3.fromRGB(250, 204, 21)
	bannerToast.Visible = true
	TweenService:Create(bannerToast, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
end)

remotes.TableFX.OnClientEvent:Connect(function(fx)
	if fx.kind == "LIVE_ZAP" or fx.kind == "EMP_NUKE" then
		camTrauma = 1.0
		playSfx("rbxasset://sounds/uuhhh.mp3", 0.75, 0.72)
	elseif fx.kind == "SHIELD_BLOCK" or fx.kind == "REVIVE" then
		camTrauma = 0.45
		playSfx("rbxasset://sounds/electronicpingshort.wav", 0.65, 1.45)
	elseif fx.kind == "DUD_CLICK" then
		playSfx("rbxasset://sounds/switch.wav", 0.5, 1.35)
	elseif fx.kind == "BOUNTY" then
		playSfx("rbxasset://sounds/electronicpingshort.wav", 0.6, 0.85)
	elseif fx.kind == "SPEECH" then
		bannerToast.Text = string.format("💬 %s: \"%s\"", fx.name or "PLAYER", fx.text or "")
		bannerToast.TextColor3 = Color3.fromRGB(186, 230, 253)
	end
end)

-- === 4-MODE CAMERA + COUNTDOWN LOOP ===
RunService.RenderStepped:Connect(function(dt)
	if survivalModal.Visible then
		local frac = math.clamp((survivalDeadline - os.clock()) / survivalDuration, 0, 1)
		survTimerFill.Size = UDim2.fromScale(frac, 1)
	end

	camTrauma = math.max(0, camTrauma - dt * 2.2)

	if lastState.inMatch and camera and lastState.arenaCenter and lastState.viewerSeatIndex then
		local center: Vector3 = lastState.arenaCenter
		local seatIdx: number = lastState.viewerSeatIndex
		local angle = ((seatIdx - 1) / 6) * math.pi * 2
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local right = Vector3.new(math.sin(angle), 0, -math.cos(angle))

		local mode = CAM_MODES[camIndex]
		local desiredPos: Vector3
		local desiredLook: Vector3
		if mode == "3RD PERSON" then
			desiredPos = center + radial * 18.5 + right * 4.5 + Vector3.new(0, 10.5, 0)
			desiredLook = center + Vector3.new(0, 4.2, 0)
		elseif mode == "1ST PERSON" then
			desiredPos = center + radial * 10.2 + Vector3.new(0, 6.2, 0)
			desiredLook = center + Vector3.new(0, 4.0, 0)
		elseif mode == "ACTION CAM" then
			local t = os.clock() * 0.35
			local a = angle + 0.7 + math.sin(t) * 0.45
			desiredPos = center + Vector3.new(math.cos(a) * 16.5, 8.2, math.sin(a) * 16.5)
			desiredLook = center + Vector3.new(0, 4.3, 0)
		else
			-- TOP-DOWN
			desiredPos = center + radial * 6.0 + Vector3.new(0, 25.0, 0)
			desiredLook = center + Vector3.new(0, 2.5, 0)
		end

		if camTrauma > 0.01 then
			local mag = camTrauma * camTrauma * 1.4
			desiredPos += Vector3.new((math.random() - 0.5) * mag, (math.random() - 0.5) * mag, (math.random() - 0.5) * mag)
		end

		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(desiredPos, desiredLook), math.min(1, dt * 6))
	end
end)
