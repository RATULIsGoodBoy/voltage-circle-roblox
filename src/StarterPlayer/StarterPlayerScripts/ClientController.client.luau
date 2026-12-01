--!strict
-- ClientController.client.luau
-- Gold Master v3.0 Client HUD (Gate 4 Hardened): Exact Viewport UIScale (360px Mobile -> 4K Desktop),
-- Full PC + Console Gamepad Bindings with GuiService Focus, Non-Overlapping Modals,
-- Volts Cosmetics Shop, 4-Mode Camera with Focus Cuts, Anticipation Zoom, Hit-Stop & Spatial Tension Audio.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local camera: Camera? = Workspace.CurrentCamera
local viewportConn: RBXScriptConnection? = nil

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticCatalog = require(Shared:WaitForChild("CosmeticCatalog"))
local GadgetCatalog = require(Shared:WaitForChild("GadgetCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SoundCatalog = require(Shared:WaitForChild("SoundCatalog"))

local remotes = Remotes.Get()

-- Camera, Game Feel & Client State
local CAM_MODES = { "3RD PERSON", "1ST PERSON", "ACTION CAM", "TOP-DOWN" }
local camIndex = 1
local camTrauma = 0
local focusSeatIndex: number? = nil
local focusEndsAt = 0
local activeFovTween: Tween? = nil
local fovSeq = 0
local activeFlashTween: Tween? = nil
local activeBannerTween: Tween? = nil
local activeModalTweens: { [Instance]: Tween } = {}
local lastState: { [string]: any } = { inMatch = false, phase = "LOBBY" }
local cosmeticState: { [string]: any } = {
	volts = 0,
	wins = 0,
	rankTitle = "SPARK",
	equippedChair = "CYBER_BLUE",
	equippedBeam = "PLASMA_RED",
	unlockedChairs = { CYBER_BLUE = true },
	unlockedBeams = { PLASMA_RED = true },
}
local survivalDeadline = 0
local survivalDuration = 1
local nextHeartbeatAt = 0
local opButtons: { [string]: TextButton } = {}
local isCompactViewport = false
local tauntDrawerOpen = false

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
	b.Selectable = true
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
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

local function animateModalPop(frame: Frame)
	local scaleObj = frame:FindFirstChildOfClass("UIScale")
	if not scaleObj then
		scaleObj = Instance.new("UIScale")
		scaleObj.Parent = frame
	end
	local prev = activeModalTweens[frame]
	if prev then
		prev:Cancel()
	end
	(scaleObj :: UIScale).Scale = 0.88
	local tw = TweenService:Create(
		scaleObj :: UIScale,
		TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	)
	activeModalTweens[frame] = tw
	tw:Play()
end

local function focusFirstButtonForGamepad(container: Instance)
	if not UserInputService.GamepadEnabled then
		return
	end
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("TextButton") and desc.Visible and desc.Active then
			GuiService.SelectedObject = desc
			return
		end
	end
end

local function tweenCameraFov(targetFov: number, duration: number, style: Enum.EasingStyle?)
	local cam = camera or Workspace.CurrentCamera
	if not cam then
		return
	end
	camera = cam
	if activeFovTween then
		activeFovTween:Cancel()
		activeFovTween = nil
	end
	local tw = TweenService:Create(
		cam,
		TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FieldOfView = targetFov }
	)
	activeFovTween = tw
	tw:Play()
end

local function findArenaModel(arenaId: number?): Model?
	if not arenaId then
		return nil
	end
	local world = Workspace:FindFirstChild("VoltageCircleWorld")
	if not world then
		return nil
	end
	local arena = world:FindFirstChild("VoltageArena_" .. tostring(arenaId))
	if arena and arena:IsA("Model") then
		return arena
	end
	return nil
end

local function emitSeatVfx(arenaId: number?, seatIndex: number?, emitterName: string, count: number, sfxCue: string?)
	local arena = findArenaModel(arenaId)
	if not arena or not seatIndex then
		return
	end
	local chair = arena:FindFirstChild("SeatChair_" .. tostring(seatIndex))
	if not chair then
		return
	end
	local seat = chair:FindFirstChild("ContainmentSeat")
	if not seat or not seat:IsA("BasePart") then
		return
	end
	local attach = seat:FindFirstChild("VFXAttachment")
	if attach then
		local em = attach:FindFirstChild(emitterName)
		if em and em:IsA("ParticleEmitter") then
			em:Emit(count)
		end
	end
	if sfxCue then
		SoundCatalog.Play3DAt(seat, sfxCue)
	end
end

local function emitCoreVfx(arenaId: number?, emitterName: string, count: number, sfxCue: string?)
	local arena = findArenaModel(arenaId)
	if not arena then
		return
	end
	local pivot = arena:FindFirstChild("TurretPivot")
	if not pivot then
		return
	end
	local orb = pivot:FindFirstChild("PlasmaCoreOrb")
	if not orb or not orb:IsA("BasePart") then
		return
	end
	local coreVfx = orb:FindFirstChild("CoreVFX")
	if coreVfx then
		local em = coreVfx:FindFirstChild(emitterName)
		if em and em:IsA("ParticleEmitter") then
			em:Emit(count)
		end
	end
	if sfxCue then
		SoundCatalog.Play3DAt(orb, sfxCue)
	end
end

-- === BUILD MAIN SCREEN GUI ===
local gui = Instance.new("ScreenGui")
gui.Name = "VoltageCircleHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

-- Exact Viewport-Normalized HudRoot + UIScale (fixes UX-01 across 360px phones AND 1080p/4K desktops!)
local hudRoot = Instance.new("Frame")
hudRoot.Name = "HudRoot"
hudRoot.Size = UDim2.fromScale(1, 1)
hudRoot.BackgroundTransparency = 1
hudRoot.Parent = gui

local hudScale = Instance.new("UIScale")
hudScale.Scale = 1
hudScale.Parent = hudRoot

-- Screen-edge EMP / Overload crimson vignette flash
local screenFlash = Instance.new("Frame")
screenFlash.Name = "ScreenFlash"
screenFlash.Size = UDim2.fromScale(1, 1)
screenFlash.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
screenFlash.BackgroundTransparency = 1
screenFlash.BorderSizePixel = 0
screenFlash.ZIndex = 1
screenFlash.Parent = gui

local function triggerScreenFlash(color: Color3, peakAlpha: number)
	if activeFlashTween then
		activeFlashTween:Cancel()
	end
	screenFlash.BackgroundColor3 = color
	screenFlash.BackgroundTransparency = peakAlpha
	local tw = TweenService:Create(screenFlash, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	activeFlashTween = tw
	tw:Play()
end

-- 1. Top Status Bar (Scale-weighted children so it NEVER clips on narrow phones!)
local topBar = makeFrame(hudRoot, "TopBar", UDim2.new(1, -24, 0, 48), UDim2.new(0, 12, 0, 46), Color3.fromRGB(11, 15, 24), 0.16)
local topLayout = Instance.new("UIListLayout")
topLayout.FillDirection = Enum.FillDirection.Horizontal
topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
topLayout.Padding = UDim.new(0, 6)
topLayout.Parent = topBar

local roundChip = Instance.new("TextLabel")
roundChip.Size = UDim2.new(0.27, 0, 0, 34)
roundChip.BackgroundColor3 = Color3.fromRGB(18, 25, 38)
roundChip.Font = Enum.Font.GothamBlack
roundChip.TextColor3 = Color3.fromRGB(250, 204, 21)
roundChip.TextScaled = true
roundChip.Text = "⚡ VOLTAGE CIRCLE"
roundChip.Parent = topBar
Instance.new("UICorner", roundChip).CornerRadius = UDim.new(0, 6)

local statusChip = Instance.new("TextLabel")
statusChip.Size = UDim2.new(0.27, 0, 0, 34)
statusChip.BackgroundColor3 = Color3.fromRGB(18, 25, 38)
statusChip.Font = Enum.Font.GothamBold
statusChip.TextColor3 = Color3.fromRGB(56, 189, 248)
statusChip.TextScaled = true
statusChip.Text = "LOBBY — READY"
statusChip.Parent = topBar
Instance.new("UICorner", statusChip).CornerRadius = UDim.new(0, 6)

local camBtn = makeButton(topBar, "📷 3RD PERSON", UDim2.new(0.16, 0, 0, 34), Color3.fromRGB(22, 34, 52), Color3.fromRGB(56, 189, 248))
local skinsBtn = makeButton(topBar, "🎨 SKINS", UDim2.new(0.13, 0, 0, 34), Color3.fromRGB(20, 48, 46), Color3.fromRGB(34, 197, 94))
local passBtn = makeButton(topBar, "👑 PASSES", UDim2.new(0.13, 0, 0, 34), Color3.fromRGB(66, 46, 10), Color3.fromRGB(234, 179, 8))

-- 2. Center Banner Toast
local bannerToast = Instance.new("TextLabel")
bannerToast.Name = "BannerToast"
bannerToast.Size = UDim2.new(0.78, 0, 0, 42)
bannerToast.Position = UDim2.new(0.11, 0, 0, 102)
bannerToast.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
bannerToast.BackgroundTransparency = 0.14
bannerToast.Font = Enum.Font.GothamBlack
bannerToast.TextColor3 = Color3.fromRGB(250, 204, 21)
bannerToast.TextScaled = true
bannerToast.Text = "STEP ON A QUEUE PAD OR PRESS PLAY NOW FOR INSTANT MATCH!"
bannerToast.Visible = true
bannerToast.Parent = hudRoot
Instance.new("UICorner", bannerToast).CornerRadius = UDim.new(0, 8)

-- 3. Lobby Auto-Matchmaking Dock
local lobbyDock = makeFrame(hudRoot, "LobbyDock", UDim2.new(0, 460, 0, 118), UDim2.new(0.5, -230, 1, -134), Color3.fromRGB(11, 15, 24), 0.12)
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

-- 4. Match Action Dock (Thumb-First Mobile + PC/Gamepad Friendly: Overload Risk Meter + <=2 Primary Charge Buttons)
local matchDock = makeFrame(hudRoot, "MatchDock", UDim2.new(0, 560, 0, 212), UDim2.new(0.5, -280, 1, -224), Color3.fromRGB(11, 15, 24), 0.14)
matchDock.Visible = false

local dangerMeter = Instance.new("TextLabel")
dangerMeter.Size = UDim2.new(1, -16, 0, 32)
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
gadgetRow.Position = UDim2.new(0, 8, 0, 44)
gadgetRow.BackgroundTransparency = 1
gadgetRow.Parent = matchDock
local gadgetLayout = Instance.new("UIListLayout")
gadgetLayout.FillDirection = Enum.FillDirection.Horizontal
gadgetLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
gadgetLayout.Padding = UDim.new(0, 5)
gadgetLayout.Parent = gadgetRow

-- Main Turn Action Row (Charge + Lock OR Turret Target Buttons — dynamically scale-sized for 6P!)
local actionRow = Instance.new("Frame")
actionRow.Size = UDim2.new(1, -16, 0, 60)
actionRow.Position = UDim2.new(0, 8, 0, 88)
actionRow.BackgroundTransparency = 1
actionRow.Parent = matchDock
local actionLayout = Instance.new("UIListLayout")
actionLayout.FillDirection = Enum.FillDirection.Horizontal
actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
actionLayout.Padding = UDim.new(0, 6)
actionLayout.Parent = actionRow

-- Capped OP Robux Powers Bar
local opRow = Instance.new("Frame")
opRow.Size = UDim2.new(1, -16, 0, 36)
opRow.Position = UDim2.new(0, 8, 0, 154)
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
	opButtons[key] = btn
	btn.MouseButton1Click:Connect(function()
		SoundCatalog.Play2D("UI_CLICK", 1.25)
		remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = key })
	end)
end

-- Quick-Taunt Toggle Chip (for compact mobile) + Quick-Taunt Strip
local tauntToggleBtn = makeButton(hudRoot, "💬", UDim2.new(0, 44, 0, 44), Color3.fromRGB(20, 28, 42), Color3.fromRGB(56, 189, 248))
tauntToggleBtn.Position = UDim2.new(0, 12, 0.28, 0)
tauntToggleBtn.Visible = false

local tauntBar = makeFrame(hudRoot, "TauntBar", UDim2.new(0, 134, 0, 156), UDim2.new(0, 12, 0.36, 0), Color3.fromRGB(11, 15, 24), 0.22)
tauntBar.Visible = false
local tauntLayout = Instance.new("UIListLayout")
tauntLayout.Padding = UDim.new(0, 5)
tauntLayout.Parent = tauntBar
for _, line in ipairs({ "IT'S LIVE!", "PURE DUD!", "GOT 21 GW!", "ZAP ME!" }) do
	local tb = makeButton(tauntBar, "💬 " .. line, UDim2.new(1, -8, 0, 33), Color3.fromRGB(20, 28, 42), Color3.fromRGB(100, 116, 139))
	tb.MouseButton1Click:Connect(function()
		SoundCatalog.Play2D("UI_CLICK", 1.35)
		remotes.PlayerAction:FireServer({ type = "QUICK_TAUNT", text = line })
		if isCompactViewport then
			tauntDrawerOpen = false
			tauntBar.Visible = false
		end
	end)
end

-- 5. Dramatic "STUCK / ABOUT TO DIE!" Impulse Survival & Revive Modal (Highest Priority)
local survivalModal = makeFrame(hudRoot, "SurvivalModal", UDim2.new(0, 444, 0, 256), UDim2.new(0.5, -222, 0.5, -138), Color3.fromRGB(24, 10, 14), 0.04)
survivalModal.Visible = false
survivalModal.ZIndex = 20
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
survBtns.Size = UDim2.new(1, -24, 0, 172)
survBtns.Position = UDim2.new(0, 12, 0, 74)
survBtns.BackgroundTransparency = 1
survBtns.Parent = survivalModal
local survLayout = Instance.new("UIListLayout")
survLayout.Padding = UDim.new(0, 8)
survLayout.Parent = survBtns

-- 6. Gamepass & Bundles Shop Modal
local passModal = makeFrame(hudRoot, "PassModal", UDim2.new(0, 444, 0, 360), UDim2.new(0.5, -222, 0.5, -180), Color3.fromRGB(15, 20, 32), 0.04)
passModal.Visible = false
passModal.ZIndex = 12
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
passList.Size = UDim2.new(1, -24, 0, 256)
passList.Position = UDim2.new(0, 12, 0, 46)
passList.BackgroundTransparency = 1
passList.Parent = passModal
Instance.new("UIListLayout", passList).Padding = UDim.new(0, 6)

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
		SoundCatalog.Play2D("UI_CLICK", 1.15)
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
		SoundCatalog.Play2D("UI_CLICK", 1.15)
		remotes.PlayerAction:FireServer({ type = "BUY_GAMEPASS", gamepassKey = gpKey })
	end)
end

local passClose = makeButton(passModal, "CLOSE", UDim2.new(0, 120, 0, 34), Color3.fromRGB(51, 65, 85))
passClose.Position = UDim2.new(0.5, -60, 1, -44)
passClose.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 0.9)
	passModal.Visible = false
	GuiService.SelectedObject = nil
end)

-- 7. F2P Volts Cosmetics Shop Modal (Chair Skins + Laser Beam Skins — Mandate GL-MON-05)
local cosmeticModal = makeFrame(hudRoot, "CosmeticModal", UDim2.new(0, 464, 0, 390), UDim2.new(0.5, -232, 0.5, -195), Color3.fromRGB(14, 20, 32), 0.04)
cosmeticModal.Visible = false
cosmeticModal.ZIndex = 12
local cosmStroke = Instance.new("UIStroke")
cosmStroke.Color = Color3.fromRGB(34, 197, 94)
cosmStroke.Thickness = 3
cosmStroke.Parent = cosmeticModal

local cosmTitle = Instance.new("TextLabel")
cosmTitle.Size = UDim2.new(1, -20, 0, 36)
cosmTitle.Position = UDim2.new(0, 10, 0, 8)
cosmTitle.BackgroundTransparency = 1
cosmTitle.Font = Enum.Font.GothamBlack
cosmTitle.TextColor3 = Color3.fromRGB(134, 239, 172)
cosmTitle.TextScaled = true
cosmTitle.Text = "🎨 VOLTS COSMETICS SHOP — ⚡ 0 VOLTS"
cosmTitle.Parent = cosmeticModal

local cosmScroll = Instance.new("ScrollingFrame")
cosmScroll.Size = UDim2.new(1, -24, 0, 286)
cosmScroll.Position = UDim2.new(0, 12, 0, 48)
cosmScroll.BackgroundTransparency = 1
cosmScroll.ScrollBarThickness = 6
cosmScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
cosmScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
cosmScroll.Parent = cosmeticModal
local cosmLayout = Instance.new("UIListLayout")
cosmLayout.Padding = UDim.new(0, 6)
cosmLayout.Parent = cosmScroll

local cosmClose = makeButton(cosmeticModal, "CLOSE", UDim2.new(0, 120, 0, 34), Color3.fromRGB(51, 65, 85))
cosmClose.Position = UDim2.new(0.5, -60, 1, -44)
cosmClose.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 0.9)
	cosmeticModal.Visible = false
	GuiService.SelectedObject = nil
end)

-- Viewport Scaling + Camera Re-Bind (keeps hudRoot exactly 100% viewport on EVERY device!)
local function syncTauntVisibility()
	local inMatch = lastState.inMatch == true
	if not inMatch or survivalModal.Visible then
		tauntToggleBtn.Visible = false
		tauntBar.Visible = false
		return
	end
	if isCompactViewport then
		tauntToggleBtn.Visible = true
		tauntBar.Visible = tauntDrawerOpen
	else
		tauntToggleBtn.Visible = false
		tauntBar.Visible = true
	end
end

local function refreshViewportScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	camera = cam
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end
	local scale = math.clamp(math.min(vp.X / 840, vp.Y / 560), 0.45, 1.0)
	hudScale.Scale = scale
	hudRoot.Size = UDim2.fromScale(1 / scale, 1 / scale)
	isCompactViewport = (vp.X < 900)
	syncTauntVisibility()
end

local function bindCurrentCamera()
	if viewportConn then
		viewportConn:Disconnect()
		viewportConn = nil
	end
	camera = Workspace.CurrentCamera
	if camera then
		viewportConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshViewportScale)
		refreshViewportScale()
	end
end

bindCurrentCamera()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCurrentCamera)

tauntToggleBtn.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 1.2)
	tauntDrawerOpen = not tauntDrawerOpen
	syncTauntVisibility()
end)

local function closeSecondaryModals()
	passModal.Visible = false
	cosmeticModal.Visible = false
	if not survivalModal.Visible then
		GuiService.SelectedObject = nil
	end
end

local function clearChildrenKeepLayout(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function renderCosmeticShop()
	clearChildrenKeepLayout(cosmScroll)
	local volts = cosmeticState.volts or (localPlayer:GetAttribute("Volts") or 0)
	local rankTitle = cosmeticState.rankTitle or (localPlayer:GetAttribute("RankTitle") or "SPARK")
	cosmTitle.Text = string.format("🎨 VOLTS SKINS — ⚡ %d VOLTS · [%s]", volts, tostring(rankTitle))

	local chairHeader = Instance.new("TextLabel")
	chairHeader.Size = UDim2.new(1, 0, 0, 24)
	chairHeader.BackgroundTransparency = 1
	chairHeader.Font = Enum.Font.GothamBlack
	chairHeader.TextColor3 = Color3.fromRGB(56, 189, 248)
	chairHeader.TextScaled = true
	chairHeader.Text = "— CONTAINMENT CHAIR SKINS —"
	chairHeader.Parent = cosmScroll

	local chairOrder = { "CYBER_BLUE", "MOLTEN_CORE", "EMERALD_MATRIX", "VOID_MONARCH", "SOLAR_VIP" }
	local isVip = localPlayer:GetAttribute("IsVIP") == true
	for _, id in ipairs(chairOrder) do
		local meta = CosmeticCatalog.CHAIRS[id]
		if meta then
			local owned = (cosmeticState.unlockedChairs and cosmeticState.unlockedChairs[id] == true) or (meta.vipFree and isVip)
			local equipped = (cosmeticState.equippedChair == id)
			local tag = if equipped then "✓ EQUIPPED" elseif owned then "EQUIP" elseif meta.vipFree then (tostring(meta.voltsCost) .. " ⚡ (VIP FREE)") else (tostring(meta.voltsCost) .. " ⚡ VOLTS")
			local bg = if equipped then Color3.fromRGB(22, 78, 48) elseif owned then Color3.fromRGB(24, 38, 56) else Color3.fromRGB(26, 28, 38)
			local btn = makeButton(cosmScroll, string.format("💺 %s  —  %s", meta.name, tag), UDim2.new(1, -6, 0, 40), bg, meta.ringColor)
			btn.MouseButton1Click:Connect(function()
				SoundCatalog.Play2D("UI_CLICK", 1.2)
				remotes.PlayerAction:FireServer({ type = "BUY_EQUIP_COSMETIC", category = "CHAIR", itemId = id })
			end)
		end
	end

	local beamHeader = Instance.new("TextLabel")
	beamHeader.Size = UDim2.new(1, 0, 0, 24)
	beamHeader.BackgroundTransparency = 1
	beamHeader.Font = Enum.Font.GothamBlack
	beamHeader.TextColor3 = Color3.fromRGB(250, 204, 21)
	beamHeader.TextScaled = true
	beamHeader.Text = "— TESLA LASER BEAM SKINS —"
	beamHeader.Parent = cosmScroll

	local beamOrder = { "PLASMA_RED", "ARC_CYAN", "VENOM_GREEN", "GOLD_OVERDRIVE" }
	for _, id in ipairs(beamOrder) do
		local meta = CosmeticCatalog.BEAMS[id]
		if meta then
			local owned = (cosmeticState.unlockedBeams and cosmeticState.unlockedBeams[id] == true)
			local equipped = (cosmeticState.equippedBeam == id)
			local tag = if equipped then "✓ EQUIPPED" elseif owned then "EQUIP" else (tostring(meta.voltsCost) .. " ⚡ VOLTS")
			local bg = if equipped then Color3.fromRGB(22, 78, 48) elseif owned then Color3.fromRGB(24, 38, 56) else Color3.fromRGB(26, 28, 38)
			local btn = makeButton(cosmScroll, string.format("⚡ %s  —  %s", meta.name, tag), UDim2.new(1, -6, 0, 40), bg, meta.beamColor)
			btn.MouseButton1Click:Connect(function()
				SoundCatalog.Play2D("UI_CLICK", 1.2)
				remotes.PlayerAction:FireServer({ type = "BUY_EQUIP_COSMETIC", category = "BEAM", itemId = id })
			end)
		end
	end
end

-- === BUTTON CONNECTIONS ===
playNowBtn.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 1.15)
	remotes.PlayerAction:FireServer({ type = "AUTO_MATCH" })
end)
btn2P.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 1.1)
	remotes.PlayerAction:FireServer({ type = "JOIN_QUEUE", modeId = "DUEL" })
end)
btn4P.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 1.1)
	remotes.PlayerAction:FireServer({ type = "JOIN_QUEUE", modeId = "CLASSIC" })
end)
btn6P.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 1.1)
	remotes.PlayerAction:FireServer({ type = "JOIN_QUEUE", modeId = "CHAOS" })
end)
leaveQueueBtn.MouseButton1Click:Connect(function()
	SoundCatalog.Play2D("UI_CLICK", 0.85)
	remotes.PlayerAction:FireServer({ type = "LEAVE_QUEUE" })
end)

local function cycleCameraMode()
	camIndex = (camIndex % #CAM_MODES) + 1
	camBtn.Text = "📷 " .. CAM_MODES[camIndex]
	SoundCatalog.Play2D("UI_CLICK", 1.3)
end

camBtn.MouseButton1Click:Connect(cycleCameraMode)

passBtn.MouseButton1Click:Connect(function()
	if survivalModal.Visible then
		return -- Lock out secondary modals during urgent survival countdown!
	end
	SoundCatalog.Play2D("UI_CLICK", 1.1)
	local opening = not passModal.Visible
	cosmeticModal.Visible = false
	passModal.Visible = opening
	if opening then
		animateModalPop(passModal)
		focusFirstButtonForGamepad(passModal)
	else
		GuiService.SelectedObject = nil
	end
end)

skinsBtn.MouseButton1Click:Connect(function()
	if survivalModal.Visible then
		return
	end
	SoundCatalog.Play2D("UI_CLICK", 1.15)
	local opening = not cosmeticModal.Visible
	passModal.Visible = false
	cosmeticModal.Visible = opening
	if opening then
		remotes.PlayerAction:FireServer({ type = "REQUEST_COSMETICS" })
		renderCosmeticShop()
		animateModalPop(cosmeticModal)
		focusFirstButtonForGamepad(cosmeticModal)
	else
		GuiService.SelectedObject = nil
	end
end)

-- Full PC Keyboard + Console Gamepad Bindings (Mandate GL-UX-04 — fixes UX-02)
local GADGET_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}

local function cycleRowSelection(delta: number)
	local buttons: { TextButton } = {}
	for _, container in ipairs({ actionRow, gadgetRow }) do
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("TextButton") and child.Visible and child.Active then
				table.insert(buttons, child)
			end
		end
	end
	if #buttons == 0 then
		return
	end
	local curIdx = 0
	for i, b in ipairs(buttons) do
		if GuiService.SelectedObject == b then
			curIdx = i
			break
		end
	end
	local nextIdx = ((curIdx - 1 + delta) % #buttons) + 1
	GuiService.SelectedObject = buttons[nextIdx]
	SoundCatalog.Play2D("UI_HOVER")
end

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	local kc = input.KeyCode

	-- Close secondary shop modals with Escape or Gamepad ButtonB
	if (kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.ButtonB) and (passModal.Visible or cosmeticModal.Visible) then
		SoundCatalog.Play2D("UI_CLICK", 0.9)
		closeSecondaryModals()
		return
	end

	-- Camera Cycle: C / ButtonY / ButtonR3
	if kc == Enum.KeyCode.C or kc == Enum.KeyCode.ButtonY or kc == Enum.KeyCode.ButtonR3 then
		cycleCameraMode()
		return
	end

	-- Block ALL combat hotkeys while any modal is open or outside a match!
	if not lastState.inMatch or survivalModal.Visible or passModal.Visible or cosmeticModal.Visible then
		return
	end

	local isMyTurn = (lastState.phase == "CHARGE_TURN" and lastState.activeTurnId == lastState.viewerId)
	local isMyTurret = (lastState.phase == "TURRET_AIM" and lastState.turretControllerId == lastState.viewerId)

	if kc == Enum.KeyCode.ButtonL1 and (isMyTurn or isMyTurret) then
		cycleRowSelection(-1)
		return
	elseif kc == Enum.KeyCode.ButtonR1 and (isMyTurn or isMyTurret) then
		cycleRowSelection(1)
		return
	end

	if isMyTurn and (kc == Enum.KeyCode.E or kc == Enum.KeyCode.Space or kc == Enum.KeyCode.ButtonX) then
		SoundCatalog.Play2D("CELL_CHARGE", 1.05)
		remotes.PlayerAction:FireServer({ type = "CHARGE" })
		return
	elseif isMyTurn and (kc == Enum.KeyCode.Q or kc == Enum.KeyCode.ButtonB) then
		SoundCatalog.Play2D("LOCK_IN")
		remotes.PlayerAction:FireServer({ type = "LOCK" })
		return
	elseif isMyTurret and lastState.canDrainCore and kc == Enum.KeyCode.ButtonX then
		SoundCatalog.Play2D("LOCK_IN", 1.25)
		remotes.PlayerAction:FireServer({ type = "DRAIN_CORE" })
		return
	end

	local gSlot = GADGET_KEYS[kc]
	if gSlot and (isMyTurn or isMyTurret) then
		SoundCatalog.Play2D("UI_CLICK", 1.2)
		remotes.PlayerAction:FireServer({ type = "USE_GADGET", gadgetIndex = gSlot })
	end
end)

-- === RENDER MATCH HUD FROM SERVER SNAPSHOT ===
local function findViewerInState(state: { [string]: any }): any
	for _, p in ipairs(state.players or {}) do
		if p.id == state.viewerId then
			return p
		end
	end
	return nil
end

local function updateOpButtonLabels(state: { [string]: any })
	local opLeft = if state.opRemainingThisRound ~= nil then state.opRemainingThisRound else 1
	local empLeft = if state.empRemaining ~= nil then state.empRemaining else 1
	local p21Left = if state.perfect21Remaining ~= nil then state.perfect21Remaining else 2

	for _, key in ipairs(opOrder) do
		local btn = opButtons[key]
		local meta = MonetizationConfig.PRODUCTS[key]
		if btn and meta then
			local blocked = false
			local suffix = string.format("(%d R$)", meta.robuxPrice)
			if key == "OP_EMP_NUKE" and (empLeft <= 0 or opLeft <= 0) then
				blocked = true
				suffix = "[CAP]"
			elseif key == "OP_PERFECT_21" and (p21Left <= 0 or opLeft <= 0) then
				blocked = true
				suffix = "[CAP]"
			elseif (key == "OP_XRAY_VISION" or key == "REVENGE_BOUNTY") and opLeft <= 0 then
				blocked = true
				suffix = "[CAP]"
			end
			btn.Text = string.format("%s %s", meta.shortLabel, suffix)
			btn.BackgroundColor3 = if blocked then Color3.fromRGB(28, 30, 38) else Color3.fromRGB(38, 24, 10)
			btn.TextTransparency = if blocked then 0.45 else 0
		end
	end
end

local function updateMatchUI(state: { [string]: any })
	lastState = state
	local inMatch = state.inMatch == true
	lobbyDock.Visible = not inMatch
	matchDock.Visible = inMatch
	syncTauntVisibility()

	if not inMatch then
		roundChip.Text = "⚡ VOLTAGE CIRCLE"
		local voltsAttr = localPlayer:GetAttribute("Volts") or 0
		statusChip.Text = string.format("LOBBY · ⚡ %d VOLTS", tonumber(voltsAttr) or 0)
		survivalModal.Visible = false
		focusSeatIndex = nil
		if activeFovTween then
			activeFovTween:Cancel()
			activeFovTween = nil
		end
		if camera then
			camera.FieldOfView = 70
			camera.CameraType = Enum.CameraType.Custom
		end
		return
	end

	updateOpButtonLabels(state)

	local livePods = state.livePods or 0
	local dudPods = state.dudPods or 0
	local modLabel = if state.modifierName and state.modifierId ~= "STANDARD" then (" [" .. state.modifierName .. "]") else ""
	local boostLabel = if state.serverBoostActive then " · 🎉2X" else ""
	local roundTag = if state.overtime then "👑BOSS" else ("R" .. tostring(state.round or 1))
	if livePods < 0 then
		roundChip.Text = string.format("%s%s · ?? LIVE · ?? DUD%s", roundTag, modLabel, boostLabel)
	else
		local totalPods = math.max(1, livePods + dudPods)
		local oddsSuffix = if state.hasOddsTracker then string.format(" (%d%% LIVE)", math.floor((livePods / totalPods) * 100)) else ""
		roundChip.Text = string.format("%s%s · 🔴%d LIVE · 🔵%d DUD%s%s", roundTag, modLabel, livePods, dudPods, oddsSuffix, boostLabel)
	end

	local viewer = findViewerInState(state)
	if viewer then
		local heartsStr = string.rep("❤️", math.max(0, viewer.hearts)) .. string.rep("🖤", math.max(0, viewer.maxHearts - viewer.hearts))
		local xrayInfo = ""
		if state.xrayPods and #state.xrayPods > 0 then
			xrayInfo = " · 👁️ " .. table.concat(state.xrayPods, ">")
		elseif viewer.knownPod then
			xrayInfo = " · 🔍 " .. viewer.knownPod
		end
		statusChip.Text = string.format("%s · %d/21 GW%s", heartsStr, viewer.charge, xrayInfo)

		-- Color-Coded Overload Risk Meter (Green <=11, Yellow 12-16, Red 17-20, Gold/Cyan 21)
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

	-- Populate Gadgets (dynamically scale-sized so 5 slots fit cleanly inside MatchDock!)
	clearChildrenKeepLayout(gadgetRow)
	local isMyTurn = (state.phase == "CHARGE_TURN" and state.activeTurnId == state.viewerId)
	local isMyTurret = (state.phase == "TURRET_AIM" and state.turretControllerId == state.viewerId)
	if viewer and (isMyTurn or isMyTurret) then
		local gList = viewer.gadgets or {}
		local gCount = math.max(1, #gList)
		local gWidth = math.min(0.24, (1 / gCount) - 0.015)
		for idx, gId in ipairs(gList) do
			local meta = GadgetCatalog.ITEMS[gId]
			if meta then
				local disabled = isMyTurret and meta.chargePhaseOnly
				local gb = makeButton(
					gadgetRow,
					string.format("[%d] %s %s", idx, meta.icon, meta.shortCode),
					UDim2.new(gWidth, 0, 1, 0),
					if disabled then Color3.fromRGB(30, 34, 42) else Color3.fromRGB(18, 26, 40),
					meta.color
				)
				gb.Active = not disabled
				gb.MouseButton1Click:Connect(function()
					if not disabled then
						SoundCatalog.Play2D("UI_CLICK", 1.25)
						remotes.PlayerAction:FireServer({ type = "USE_GADGET", gadgetIndex = idx })
					end
				end)
			end
		end
	end

	-- Populate Main Action Row (Strictly <= 2 Primary Buttons on Charge Turn; scale-fitted for 6P Turret Aim!)
	clearChildrenKeepLayout(actionRow)
	if isMyTurn and viewer then
		local chargeBtn = makeButton(actionRow, "⚡ CHARGE [E]", UDim2.new(0.48, 0, 1, 0), Color3.fromRGB(14, 74, 110), Color3.fromRGB(56, 189, 248))
		chargeBtn.MouseButton1Click:Connect(function()
			local pitch = 0.85 + math.clamp((viewer.charge or 0) / 21 * 0.65, 0, 0.65)
			SoundCatalog.Play2D("CELL_CHARGE", pitch)
			remotes.PlayerAction:FireServer({ type = "CHARGE" })
		end)

		local lockBtn = makeButton(actionRow, "🔒 LOCK IN (" .. tostring(viewer.charge) .. " GW) [Q]", UDim2.new(0.48, 0, 1, 0), Color3.fromRGB(88, 62, 12), Color3.fromRGB(234, 179, 8))
		lockBtn.MouseButton1Click:Connect(function()
			SoundCatalog.Play2D("LOCK_IN")
			remotes.PlayerAction:FireServer({ type = "LOCK" })
		end)
	elseif isMyTurret then
		local rivals: { any } = {}
		for _, rival in ipairs(state.players or {}) do
			if rival.id ~= state.viewerId and not rival.eliminated then
				table.insert(rivals, rival)
			end
		end
		local totalBtns = #rivals + (if state.canDrainCore then 1 else 0)
		local btnScaleW = math.min(0.32, (1 / math.max(1, totalBtns)) - 0.015)

		if state.canDrainCore then
			local drainBtn = makeButton(actionRow, "🔋 DRAIN (+SHOT)", UDim2.new(btnScaleW, 0, 1, 0), Color3.fromRGB(88, 62, 12), Color3.fromRGB(234, 179, 8))
			drainBtn.MouseButton1Click:Connect(function()
				SoundCatalog.Play2D("LOCK_IN", 1.25)
				remotes.PlayerAction:FireServer({ type = "DRAIN_CORE" })
			end)
		end
		for _, rival in ipairs(rivals) do
			local badge = (if rival.isBoss then " 👑" else "") .. (if rival.bountyActive then " 🎯" else "") .. (if rival.shield then " 🛡" else "") .. (if rival.reflector then " 🧲" else "")
			local fireBtn = makeButton(
				actionRow,
				string.format("🎯 %s (%d❤️%s)", string.sub(rival.name, 1, 8), rival.hearts, badge),
				UDim2.new(btnScaleW, 0, 1, 0),
				Color3.fromRGB(127, 29, 29),
				Color3.fromRGB(239, 68, 68)
			)
			fireBtn.MouseButton1Click:Connect(function()
				SoundCatalog.Play2D("CELL_CHARGE", 0.72)
				remotes.PlayerAction:FireServer({ type = "FIRE_TARGET", targetId = rival.id })
			end)
		end
	elseif viewer and viewer.eliminated and (state.phase == "POD_LOAD" or state.phase == "CHARGE_TURN") and not state.cellsRevealed then
		-- Eliminated Spectator Engagement: 100% FREE Round-Winner Prediction (+25 Volts) before reveal!
		local survivors: { any } = {}
		for _, s in ipairs(state.players or {}) do
			if not s.eliminated then
				table.insert(survivors, s)
			end
		end
		local pWidth = math.min(0.24, (1 / math.max(1, #survivors)) - 0.015)
		for _, survivor in ipairs(survivors) do
			local picked = (state.myPrediction == survivor.id)
			local pBtn = makeButton(
				actionRow,
				string.format("🔮 %s%s", if picked then "✓ " else "", string.sub(survivor.name, 1, 8)),
				UDim2.new(pWidth, 0, 1, 0),
				if picked then Color3.fromRGB(22, 101, 52) else Color3.fromRGB(20, 32, 52),
				Color3.fromRGB(56, 189, 248)
			)
			pBtn.MouseButton1Click:Connect(function()
				SoundCatalog.Play2D("UI_CLICK", 1.35)
				remotes.PlayerAction:FireServer({ type = "PREDICT_WINNER", targetId = survivor.id })
			end)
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

-- === SURVIVAL MODAL HANDLER (Auto-Closes Shop Modals & Focuses Gamepad — GL-UX-03/04) ===
local function showSurvivalModal(data: { [string]: any })
	if data.kind == "CLOSE" then
		survivalModal.Visible = false
		GuiService.SelectedObject = nil
		syncTauntVisibility()
		return
	end
	closeSecondaryModals()
	clearChildrenKeepLayout(survBtns)
	survivalDuration = math.max(1, data.durationSec or 5)
	survivalDeadline = os.clock() + survivalDuration
	survivalModal.Visible = true
	syncTauntVisibility()
	animateModalPop(survivalModal)
	SoundCatalog.Play2D("HEARTBEAT_PULSE")

	if data.kind == "REVIVE" then
		survTitle.Text = "💀 FLATLINED! JUMP BACK IN FOR REVENGE?"
		local tickets = data.freeReviveTickets or 0
		local meta = MonetizationConfig.PRODUCTS.EMERGENCY_REVIVE
		local label = if tickets > 0
			then "🎟 USE FREE REVIVE TICKET! (+2 ❤️ + SHIELD)"
			else string.format("⚡ DEFIB REVIVE + SHIELD — %d R$", meta.robuxPrice)
		local revBtn = makeButton(survBtns, label, UDim2.new(1, 0, 0, 62), Color3.fromRGB(22, 163, 74), Color3.fromRGB(74, 222, 128))
		revBtn.MouseButton1Click:Connect(function()
			SoundCatalog.Play2D("UI_CLICK", 1.3)
			remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = "EMERGENCY_REVIVE" })
		end)
		local skipBtn = makeButton(survBtns, "No Thanks (Watch Match)", UDim2.new(1, 0, 0, 42), Color3.fromRGB(30, 41, 59))
		skipBtn.MouseButton1Click:Connect(function()
			SoundCatalog.Play2D("UI_CLICK", 0.85)
			remotes.PlayerAction:FireServer({ type = "SKIP_PROMPT" })
			survivalModal.Visible = false
			GuiService.SelectedObject = nil
			syncTauntVisibility()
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
			SoundCatalog.Play2D("UI_CLICK", 1.25)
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
				SoundCatalog.Play2D("UI_CLICK", 1.35)
				remotes.PlayerAction:FireServer({ type = "BUY_OP_POWER", productKey = "PANIC_UNO_REFLECT" })
			end)
		end

		local skipBtn = makeButton(survBtns, "Take My Chances (Skip)", UDim2.new(1, 0, 0, 38), Color3.fromRGB(30, 41, 59))
		skipBtn.MouseButton1Click:Connect(function()
			SoundCatalog.Play2D("UI_CLICK", 0.85)
			remotes.PlayerAction:FireServer({ type = "SKIP_PROMPT" })
			survivalModal.Visible = false
			GuiService.SelectedObject = nil
			syncTauntVisibility()
		end)
	end

	focusFirstButtonForGamepad(survBtns)
end

-- === REMOTE EVENT LISTENERS ===
remotes.StateUpdate.OnClientEvent:Connect(updateMatchUI)
remotes.SurvivalPrompt.OnClientEvent:Connect(showSurvivalModal)

remotes.MatchmakingUpdate.OnClientEvent:Connect(function(info)
	if info.cosmeticSync and type(info.cosmetics) == "table" then
		cosmeticState = info.cosmetics
		if cosmeticModal.Visible then
			renderCosmeticShop()
		end
		if not lastState.inMatch then
			statusChip.Text = string.format("LOBBY · ⚡ %d VOLTS", cosmeticState.volts or 0)
		end
		return
	end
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
	if activeBannerTween then
		activeBannerTween:Cancel()
	end
	bannerToast.Text = text
	bannerToast.TextColor3 = color or Color3.fromRGB(250, 204, 21)
	bannerToast.Visible = true
	bannerToast.TextTransparency = 0.25
	local tw = TweenService:Create(bannerToast, TweenInfo.new(0.18), { TextTransparency = 0 })
	activeBannerTween = tw
	tw:Play()
end)

-- === GAME FEEL, CAMERA FOCUS CUTS, HIT-STOP & POOLED VFX ===
remotes.TableFX.OnClientEvent:Connect(function(fx)
	local aId = fx.arenaId or lastState.arenaId
	if fx.kind == "AIM" then
		focusSeatIndex = fx.seatIndex
		focusEndsAt = os.clock() + 2.2
	elseif fx.kind == "ANTICIPATION" then
		focusSeatIndex = fx.seatIndex
		focusEndsAt = os.clock() + (fx.duration or 0.55) + 0.55
		SoundCatalog.Play2D("ANTICIPATION_HUM")
		fovSeq += 1
		tweenCameraFov(63, math.max(0.25, (fx.duration or 0.55) - 0.05), Enum.EasingStyle.Sine)
	elseif fx.kind == "LIVE_ZAP" or fx.kind == "OVERLOAD" or fx.kind == "UNO_REFLECT" then
		camTrauma = 1.05
		focusSeatIndex = fx.seatIndex
		focusEndsAt = os.clock() + 1.0
		fovSeq += 1
		local mySeq = fovSeq
		tweenCameraFov(77, 0.08, Enum.EasingStyle.Quad)
		task.delay(0.11, function()
			if lastState.inMatch and fovSeq == mySeq then
				tweenCameraFov(70, 0.28, Enum.EasingStyle.Quad)
			end
		end)
		if fx.kind == "UNO_REFLECT" then
			emitSeatVfx(aId, fx.seatIndex, "SparkBurst", 22, "UNO_REFLECT")
			triggerScreenFlash(Color3.fromRGB(244, 63, 94), 0.78)
		elseif fx.kind == "OVERLOAD" then
			emitSeatVfx(aId, fx.seatIndex, "OverloadSmoke", 14, "OVERLOAD_ALARM")
			triggerScreenFlash(Color3.fromRGB(239, 68, 68), 0.78)
		else
			emitSeatVfx(aId, fx.seatIndex, "SparkBurst", 20, "PLASMA_ZAP")
			triggerScreenFlash(Color3.fromRGB(239, 68, 68), 0.82)
		end
	elseif fx.kind == "EMP_NUKE" then
		camTrauma = 1.25
		fovSeq += 1
		local mySeq = fovSeq
		tweenCameraFov(79, 0.1, Enum.EasingStyle.Quad)
		task.delay(0.14, function()
			if lastState.inMatch and fovSeq == mySeq then
				tweenCameraFov(70, 0.35, Enum.EasingStyle.Quad)
			end
		end)
		emitCoreVfx(aId, "EmpWave", 28, "EMP_THUNDER")
		for seatI = 1, 6 do
			emitSeatVfx(aId, seatI, "SparkBurst", 10, nil)
		end
		triggerScreenFlash(Color3.fromRGB(239, 68, 68), 0.65)
	elseif fx.kind == "SHIELD_BLOCK" or fx.kind == "REVIVE" then
		camTrauma = 0.42
		fovSeq += 1
		tweenCameraFov(70, 0.22)
		emitSeatVfx(aId, fx.seatIndex, "ShieldMist", 16, "SHIELD_BLOCK")
		triggerScreenFlash(Color3.fromRGB(56, 189, 248), 0.85)
	elseif fx.kind == "DUD_CLICK" then
		fovSeq += 1
		tweenCameraFov(70, 0.22)
		emitSeatVfx(aId, fx.seatIndex, "ShieldMist", 6, "DUD_CLICK")
	elseif fx.kind == "BOUNTY" then
		emitSeatVfx(aId, fx.seatIndex, "SparkBurst", 12, "MODIFIER_SIREN")
	elseif fx.kind == "OVERTIME_BOSS" or fx.kind == "MODIFIER_ALERT" then
		camTrauma = 0.55
		emitCoreVfx(aId, "CoreSparks", 22, "MODIFIER_SIREN")
		triggerScreenFlash(Color3.fromRGB(250, 204, 21), 0.82)
	elseif fx.kind == "VICTORY" then
		emitCoreVfx(aId, "CoreSparks", 30, "VICTORY_FANFARE")
		emitSeatVfx(aId, fx.seatIndex, "ShieldMist", 20, nil)
	elseif fx.kind == "SPEECH" then
		bannerToast.Text = string.format("💬 %s: \"%s\"", fx.name or "PLAYER", fx.text or "")
		bannerToast.TextColor3 = Color3.fromRGB(186, 230, 253)
	end
end)

-- === 4-MODE CAMERA + FOCUS CUTS + HEARTBEAT TENSION LOOP ===
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	if survivalModal.Visible then
		local frac = math.clamp((survivalDeadline - now) / survivalDuration, 0, 1)
		survTimerFill.Size = UDim2.fromScale(frac, 1)
		if now >= nextHeartbeatAt then
			SoundCatalog.Play2D("HEARTBEAT_PULSE", 0.44 + (1 - frac) * 0.22)
			nextHeartbeatAt = now + math.clamp(0.38 + frac * 0.3, 0.36, 0.68)
		end
	elseif lastState.inMatch then
		local viewer = findViewerInState(lastState)
		if viewer and not viewer.eliminated and viewer.hearts == 1 and now >= nextHeartbeatAt then
			SoundCatalog.Play2D("HEARTBEAT_PULSE", 0.4, 0.28)
			nextHeartbeatAt = now + 1.05
		end
	end

	camTrauma = math.max(0, camTrauma - dt * 2.2)

	local cam = camera or Workspace.CurrentCamera
	if lastState.inMatch and cam and lastState.arenaCenter and lastState.viewerSeatIndex then
		camera = cam
		local center: Vector3 = lastState.arenaCenter
		local seatIdx: number = lastState.viewerSeatIndex
		local angle = ((seatIdx - 1) / 6) * math.pi * 2
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local right = Vector3.new(math.sin(angle), 0, -math.cos(angle))

		local mode = CAM_MODES[camIndex]
		local desiredPos: Vector3
		local desiredLook: Vector3
		local focusingTarget = (focusSeatIndex ~= nil and now < focusEndsAt and (mode == "3RD PERSON" or mode == "ACTION CAM"))

		if focusingTarget and focusSeatIndex then
			local tAngle = ((focusSeatIndex - 1) / 6) * math.pi * 2
			local tPos = center + Vector3.new(math.cos(tAngle) * 11.2, 4.2, math.sin(tAngle) * 11.2)
			local sideAngle = tAngle + 0.82
			desiredPos = center + Vector3.new(math.cos(sideAngle) * 15.8, 8.6, math.sin(sideAngle) * 15.8)
			desiredLook = center:Lerp(tPos, 0.55) + Vector3.new(0, 1.5, 0)
		elseif mode == "3RD PERSON" then
			desiredPos = center + radial * 18.5 + right * 4.5 + Vector3.new(0, 10.5, 0)
			desiredLook = center + Vector3.new(0, 4.2, 0)
		elseif mode == "1ST PERSON" then
			desiredPos = center + radial * 10.2 + Vector3.new(0, 6.2, 0)
			desiredLook = center + Vector3.new(0, 4.0, 0)
		elseif mode == "ACTION CAM" then
			local t = now * 0.35
			local a = angle + 0.7 + math.sin(t) * 0.45
			desiredPos = center + Vector3.new(math.cos(a) * 16.5, 8.2, math.sin(a) * 16.5)
			desiredLook = center + Vector3.new(0, 4.3, 0)
		else
			-- TOP-DOWN
			desiredPos = center + radial * 6.0 + Vector3.new(0, 25.0, 0)
			desiredLook = center + Vector3.new(0, 2.5, 0)
		end

		if camTrauma > 0.01 then
			local mag = camTrauma * camTrauma * 1.45
			desiredPos += Vector3.new((math.random() - 0.5) * mag, (math.random() - 0.5) * mag, (math.random() - 0.5) * mag)
		end

		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(desiredPos, desiredLook), math.min(1, dt * 6.5))
	end
end)
