--!strict
-- ArenaBuilder.luau
-- Procedurally constructs the Neon Social Hub, Elevated Spectator Sky-Bridge, 3 Queue Pads,
-- and 3 Multi-Table Voltage Arenas with Future Lighting, Atmosphere, pooled ParticleEmitters,
-- GW-reactive Plasma Cores, and Spatial Reactor Hum (strictly budgeted for 60 FPS mobile!).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local SoundCatalog = require(Shared:WaitForChild("SoundCatalog"))

export type SeatRig = {
	seatIndex: number,
	seat: Seat,
	chairGroup: Model,
	statusLabel: TextLabel,
	heartsLabel: TextLabel,
	chargeLabel: TextLabel,
	ringPart: Part,
	shieldDome: Part,
	targetAttach: Attachment,
	vfxAttach: Attachment,
	worldPos: Vector3,
}

export type ArenaRig = {
	arenaId: number,
	center: Vector3,
	model: Model,
	turretPivot: Part,
	turretBarrel: Part,
	coreOrb: Part,
	coreSound: Sound,
	statusLabel: TextLabel,
	statusLabels: { TextLabel },
	turretOriginAttach: Attachment,
	laserBeam: Beam,
	seats: { SeatRig },
}

export type QueuePadRig = {
	modeId: string,
	pad: Part,
	titleLabel: TextLabel,
	statusLabel: TextLabel,
}

local ArenaBuilder = {}

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?,
	canCollide: boolean?,
	castShadow: boolean?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	if props.shape then
		p.Shape = props.shape
	end
	p.Transparency = props.transparency or 0
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else (props.material ~= Enum.Material.Neon and props.material ~= Enum.Material.ForceField)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.parent
	return p
end

local function makePooledEmitter(
	parent: Attachment,
	name: string,
	color: Color3,
	sizeSeq: NumberSequence,
	speed: NumberRange,
	lifetime: NumberRange,
	spreadDeg: number
): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Name = name
	em.Color = ColorSequence.new(color)
	em.Size = sizeSeq
	em.Speed = speed
	em.Lifetime = lifetime
	em.SpreadAngle = Vector2.new(spreadDeg, spreadDeg)
	em.LightEmission = 1
	em.Drag = 2.5
	em.Rate = 0
	em.Enabled = false -- Triggered exclusively via :Emit(n) for zero runtime allocation churn!
	em.Parent = parent
	return em
end

local function configureFutureLighting()
	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.ClockTime = 0
	Lighting.Brightness = 1.65
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(24, 30, 44)
	Lighting.OutdoorAmbient = Color3.fromRGB(16, 20, 32)
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.65

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.28
	atmo.Offset = 0.12
	atmo.Color = Color3.fromRGB(18, 28, 48)
	atmo.Decay = Color3.fromRGB(10, 14, 26)
	atmo.Glare = 0.22
	atmo.Haze = 1.35
	atmo.Parent = Lighting

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.68
	bloom.Size = 22
	bloom.Threshold = 1.12
	bloom.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Brightness = 0.02
	cc.Contrast = 0.12
	cc.Saturation = 0.15
	cc.TintColor = Color3.fromRGB(238, 246, 255)
	cc.Parent = Lighting

	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect") or Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.08
	dof.FocusDistance = 42
	dof.InFocusRadius = 38
	dof.NearIntensity = 0
	dof.Parent = Lighting
end

local function buildBillboard(parent: BasePart, offset: Vector3, size: UDim2): (BillboardGui, TextLabel, TextLabel, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "SeatStatusGui"
	bb.Size = size
	bb.StudsOffset = offset
	bb.AlwaysOnTop = true
	bb.MaxDistance = 90
	bb.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
	bg.BackgroundTransparency = 0.16
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(56, 189, 248)
	stroke.Thickness = 2
	stroke.Parent = bg

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -8, 0.3, 0)
	statusLabel.Position = UDim2.new(0, 4, 0, 2)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.TextColor3 = Color3.fromRGB(226, 232, 240)
	statusLabel.TextScaled = true
	statusLabel.Text = "EMPTY SEAT"
	statusLabel.Parent = bg

	local chargeLabel = Instance.new("TextLabel")
	chargeLabel.Size = UDim2.new(1, -8, 0.38, 0)
	chargeLabel.Position = UDim2.new(0, 4, 0.3, 0)
	chargeLabel.BackgroundTransparency = 1
	chargeLabel.Font = Enum.Font.GothamBlack
	chargeLabel.TextColor3 = Color3.fromRGB(250, 204, 21)
	chargeLabel.TextScaled = true
	chargeLabel.Text = "0 GW"
	chargeLabel.Parent = bg

	local heartsLabel = Instance.new("TextLabel")
	heartsLabel.Size = UDim2.new(1, -8, 0.3, 0)
	heartsLabel.Position = UDim2.new(0, 4, 0.68, 0)
	heartsLabel.BackgroundTransparency = 1
	heartsLabel.Font = Enum.Font.GothamBold
	heartsLabel.TextColor3 = Color3.fromRGB(239, 68, 68)
	heartsLabel.TextScaled = true
	heartsLabel.Text = "❤️❤️❤️"
	heartsLabel.Parent = bg

	return bb, statusLabel, chargeLabel, heartsLabel
end

local function buildArenaStatusSign(parent: Model, arenaId: number, center: Vector3): { TextLabel }
	local signPart = makePart({
		name = "ArenaOverheadSign",
		size = Vector3.new(26, 4.2, 0.8),
		cframe = CFrame.new(center + Vector3.new(0, 16.5, 0)),
		color = Color3.fromRGB(14, 20, 32),
		material = Enum.Material.Metal,
		canCollide = false,
		castShadow = false,
		parent = parent,
	})

	local statusList: { TextLabel } = {}
	for _, face in ipairs({ Enum.NormalId.Back, Enum.NormalId.Front }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = signPart

		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(10, 15, 26)
		frame.BackgroundTransparency = 0.08
		frame.Parent = sg

		local header = Instance.new("TextLabel")
		header.Size = UDim2.fromScale(1, 0.45)
		header.BackgroundTransparency = 1
		header.Font = Enum.Font.GothamBlack
		header.Text = "⚡ VOLTAGE ARENA #" .. tostring(arenaId)
		header.TextColor3 = Color3.fromRGB(56, 189, 248)
		header.TextScaled = true
		header.Parent = frame

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Name = "LiveStatus"
		statusLbl.Size = UDim2.fromScale(1, 0.55)
		statusLbl.Position = UDim2.fromScale(0, 0.45)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Font = Enum.Font.GothamBold
		statusLbl.Text = "ARENA READY · STEP ON A QUEUE PAD TO PLAY!"
		statusLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
		statusLbl.TextScaled = true
		statusLbl.Parent = frame

		table.insert(statusList, statusLbl)
	end

	return statusList
end

local function buildSingleArena(root: Folder, arenaId: number, center: Vector3): ArenaRig
	local model = Instance.new("Model")
	model.Name = "VoltageArena_" .. tostring(arenaId)
	model.Parent = root

	-- Arena Floor Deck
	makePart({
		name = "ArenaDeck",
		size = Vector3.new(44, 1.5, 44),
		cframe = CFrame.new(center + Vector3.new(0, -0.75, 0)),
		color = Color3.fromRGB(16, 20, 30),
		material = Enum.Material.Metal,
		parent = model,
	})

	-- Neon Perimeter Trim (no shadow casting for 60 FPS mobile budget)
	makePart({
		name = "ArenaGlowRing",
		size = Vector3.new(0.4, 34, 34),
		cframe = CFrame.new(center + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(30, 64, 175),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		transparency = 0.52,
		canCollide = false,
		castShadow = false,
		parent = model,
	})

	-- Center Octagonal Reactor Table
	local tableY = center.Y + 3.2
	makePart({
		name = "TablePedestal",
		size = Vector3.new(3.0, 5.5, 5.5),
		cframe = CFrame.new(center + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(22, 26, 36),
		material = Enum.Material.Metal,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})

	makePart({
		name = "TableSurface",
		size = Vector3.new(0.8, 16, 16),
		cframe = CFrame.new(center + Vector3.new(0, 3.1, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(13, 32, 34),
		material = Enum.Material.Glass,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})

	-- Table Rim Neon Conduit
	makePart({
		name = "TableRimGlow",
		size = Vector3.new(0.22, 16.4, 16.4),
		cframe = CFrame.new(center + Vector3.new(0, 3.55, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(56, 189, 248),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		transparency = 0.35,
		canCollide = false,
		castShadow = false,
		parent = model,
	})

	-- Overhead Arena Spotlight (strictly 1 shadow-casting light per Arena!)
	local lamp = makePart({
		name = "ArenaSpotLamp",
		size = Vector3.new(1, 5, 5),
		cframe = CFrame.new(center + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(186, 230, 253),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		castShadow = false,
		parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(186, 230, 253)
	light.Brightness = 3.4
	light.Range = 56
	light.Shadows = true
	light.Parent = lamp

	-- Overhead Live Status Sign (both Front & Back faces readable from Lobby Sky-Bridge & Arena!)
	local statusLabels = buildArenaStatusSign(model, arenaId, center)
	local statusLabel = statusLabels[1]

	-- Center Automated Tesla Plasma Turret
	local turretPivot = makePart({
		name = "TurretPivot",
		size = Vector3.new(2.2, 1.6, 2.2),
		cframe = CFrame.new(center.X, tableY + 1.1, center.Z),
		color = Color3.fromRGB(30, 36, 48),
		material = Enum.Material.Metal,
		parent = model,
	})

	local coreOrb = makePart({
		name = "PlasmaCoreOrb",
		size = Vector3.new(1.5, 1.5, 1.5),
		cframe = turretPivot.CFrame * CFrame.new(0, 1.15, 0),
		color = Color3.fromRGB(56, 189, 248),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		canCollide = false,
		castShadow = false,
		parent = turretPivot,
	})
	coreOrb.Anchored = true

	-- Pre-allocated pooled Core ParticleEmitters + Spatial Reactor Hum Loop
	local coreVfx = Instance.new("Attachment")
	coreVfx.Name = "CoreVFX"
	coreVfx.Parent = coreOrb
	makePooledEmitter(coreVfx, "CoreSparks", Color3.fromRGB(56, 189, 248), NumberSequence.new(0.45, 0), NumberRange.new(8, 18), NumberRange.new(0.25, 0.55), 180)
	makePooledEmitter(coreVfx, "EmpWave", Color3.fromRGB(239, 68, 68), NumberSequence.new(0.9, 0.1), NumberRange.new(18, 32), NumberRange.new(0.35, 0.7), 180)
	local coreSound = SoundCatalog.CreateReactorLoop(coreOrb)

	local turretBarrel = makePart({
		name = "TurretEmitter",
		size = Vector3.new(0.85, 0.85, 4.4),
		cframe = turretPivot.CFrame * CFrame.new(0, 0.3, -2.4),
		color = Color3.fromRGB(239, 68, 68),
		material = Enum.Material.Neon,
		canCollide = false,
		castShadow = false,
		parent = turretPivot,
	})

	local turretOriginAttach = Instance.new("Attachment")
	turretOriginAttach.Name = "BeamOrigin"
	turretOriginAttach.Position = Vector3.new(0, 0, -2.2)
	turretOriginAttach.Parent = turretBarrel

	local laserBeam = Instance.new("Beam")
	laserBeam.Name = "TeslaLaserBeam"
	laserBeam.Attachment0 = turretOriginAttach
	laserBeam.Color = ColorSequence.new(Color3.fromRGB(239, 68, 68))
	laserBeam.Width0 = 0.3
	laserBeam.Width1 = 0.18
	laserBeam.LightEmission = 1
	laserBeam.Enabled = false
	laserBeam.Parent = turretBarrel

	-- 6 Radial Containment Chairs (R15 Seats with conduits + pooled ParticleEmitters)
	local seats: { SeatRig } = {}
	local seatRadius = 11.2
	for i = 1, 6 do
		local angle = ((i - 1) / 6) * math.pi * 2
		local pos = Vector3.new(center.X + math.cos(angle) * seatRadius, center.Y + 2.2, center.Z + math.sin(angle) * seatRadius)
		local lookCFrame = CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z))

		local chairModel = Instance.new("Model")
		chairModel.Name = "SeatChair_" .. tostring(i)
		chairModel.Parent = model

		local seat = Instance.new("Seat")
		seat.Name = "ContainmentSeat"
		seat.Size = Vector3.new(3.2, 0.8, 3.2)
		seat.CFrame = lookCFrame
		seat.Color = Color3.fromRGB(30, 35, 46)
		seat.Material = Enum.Material.Metal
		seat.Anchored = true
		seat.Disabled = true
		seat.Parent = chairModel

		makePart({
			name = "ChairBack",
			size = Vector3.new(3.2, 4.4, 0.6),
			cframe = lookCFrame * CFrame.new(0, 2.0, 1.5),
			color = Color3.fromRGB(20, 24, 34),
			material = Enum.Material.Metal,
			parent = chairModel,
		})

		-- Side armrests & neon energy backrest rails (low-part, CastShadow = false)
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = if side == -1 then "ArmRestL" else "ArmRestR",
				size = Vector3.new(0.4, 0.45, 2.8),
				cframe = lookCFrame * CFrame.new(side * 1.55, 0.9, 0.1),
				color = Color3.fromRGB(30, 38, 52),
				material = Enum.Material.Metal,
				canCollide = false,
				castShadow = false,
				parent = chairModel,
			})
			makePart({
				name = if side == -1 then "ConduitL" else "ConduitR",
				size = Vector3.new(0.18, 3.8, 0.18),
				cframe = lookCFrame * CFrame.new(side * 1.4, 2.1, 1.25),
				color = Color3.fromRGB(56, 189, 248),
				material = Enum.Material.Neon,
				canCollide = false,
				castShadow = false,
				parent = chairModel,
			})
		end

		local ringPart = makePart({
			name = "ChairGlowRing",
			size = Vector3.new(0.25, 5.2, 5.2),
			cframe = CFrame.new(pos.X, center.Y + 0.15, pos.Z) * CFrame.Angles(0, 0, math.pi / 2),
			color = Color3.fromRGB(56, 189, 248),
			material = Enum.Material.Neon,
			shape = Enum.PartType.Cylinder,
			canCollide = false,
			castShadow = false,
			parent = chairModel,
		})

		-- Translucent Energy Shield Dome
		local shieldDome = makePart({
			name = "EnergyShieldDome",
			size = Vector3.new(6.8, 6.8, 6.8),
			cframe = lookCFrame * CFrame.new(0, 2.2, 0),
			color = Color3.fromRGB(34, 197, 94),
			material = Enum.Material.ForceField,
			shape = Enum.PartType.Ball,
			transparency = 1,
			canCollide = false,
			castShadow = false,
			parent = chairModel,
		})

		local targetAttach = Instance.new("Attachment")
		targetAttach.Name = "ZapTarget"
		targetAttach.Position = Vector3.new(0, 2.4, 0)
		targetAttach.Parent = seat

		-- Pre-allocated pooled Chair ParticleEmitters (zero runtime allocations!)
		local vfxAttach = Instance.new("Attachment")
		vfxAttach.Name = "VFXAttachment"
		vfxAttach.Position = Vector3.new(0, 2.6, 0)
		vfxAttach.Parent = seat
		makePooledEmitter(vfxAttach, "SparkBurst", Color3.fromRGB(249, 115, 22), NumberSequence.new(0.55, 0), NumberRange.new(10, 22), NumberRange.new(0.25, 0.55), 140)
		makePooledEmitter(vfxAttach, "ShieldMist", Color3.fromRGB(56, 189, 248), NumberSequence.new(0.8, 0.1), NumberRange.new(6, 14), NumberRange.new(0.3, 0.65), 180)
		makePooledEmitter(vfxAttach, "OverloadSmoke", Color3.fromRGB(239, 68, 68), NumberSequence.new(0.7, 0.15), NumberRange.new(5, 11), NumberRange.new(0.35, 0.75), 90)

		local _, statusLabel, chargeLabel, heartsLabel = buildBillboard(seat, Vector3.new(0, 6.4, 0), UDim2.fromOffset(184, 76))

		table.insert(seats, {
			seatIndex = i,
			seat = seat,
			chairGroup = chairModel,
			statusLabel = statusLabel,
			heartsLabel = heartsLabel,
			chargeLabel = chargeLabel,
			ringPart = ringPart,
			shieldDome = shieldDome,
			targetAttach = targetAttach,
			vfxAttach = vfxAttach,
			worldPos = pos,
		})
	end

	return {
		arenaId = arenaId,
		center = center,
		model = model,
		turretPivot = turretPivot,
		turretBarrel = turretBarrel,
		coreOrb = coreOrb,
		coreSound = coreSound,
		statusLabel = statusLabel,
		statusLabels = statusLabels,
		turretOriginAttach = turretOriginAttach,
		laserBeam = laserBeam,
		seats = seats,
	}
end

-- Dynamically scales Plasma Core color, size, and spatial Reactor Hum with active table GW!
function ArenaBuilder.UpdateCoreIntensity(arena: ArenaRig, maxCharge: number, isOvertime: boolean)
	local ratio = math.clamp(maxCharge / GameConfig.MAX_CHARGE, 0, 1)
	local orbSize = 1.45 + ratio * 0.85
	arena.coreOrb.Size = Vector3.new(orbSize, orbSize, orbSize)

	if isOvertime then
		arena.coreOrb.Color = Color3.fromRGB(250, 204, 21)
	elseif maxCharge >= 17 then
		arena.coreOrb.Color = Color3.fromRGB(239, 68, 68)
	elseif maxCharge >= 12 then
		arena.coreOrb.Color = Color3.fromRGB(249, 115, 22)
	else
		arena.coreOrb.Color = Color3.fromRGB(56, 189, 248)
	end

	arena.coreSound.PlaybackSpeed = 0.36 + ratio * 0.52 + (if isOvertime then 0.12 else 0)
	arena.coreSound.Volume = 0.05 + ratio * 0.16
end

local function buildSpectatorSkyBridge(root: Folder)
	local bridgeModel = Instance.new("Model")
	bridgeModel.Name = "SpectatorSkyBridge"
	bridgeModel.Parent = root

	-- Elevated glass observation deck spanning all 3 Voltage Arenas
	makePart({
		name = "SkyBridgeDeck",
		size = Vector3.new(152, 1.0, 10),
		cframe = CFrame.new(0, 9.5, -34),
		color = Color3.fromRGB(20, 32, 48),
		material = Enum.Material.Glass,
		transparency = 0.28,
		castShadow = false,
		parent = bridgeModel,
	})
	makePart({
		name = "SkyBridgeRailFront",
		size = Vector3.new(152, 2.8, 0.35),
		cframe = CFrame.new(0, 11.4, -38.8),
		color = Color3.fromRGB(56, 189, 248),
		material = Enum.Material.Neon,
		transparency = 0.55,
		castShadow = false,
		parent = bridgeModel,
	})

	-- Dual Neon Access Ramps from Neon Social Lobby up to Sky-Bridge
	for _, side in ipairs({ -24, 24 }) do
		makePart({
			name = if side < 0 then "RampLeft" else "RampRight",
			size = Vector3.new(8, 0.8, 22),
			cframe = CFrame.new(side, 4.8, -21) * CFrame.Angles(math.rad(25), 0, 0),
			color = Color3.fromRGB(24, 38, 62),
			material = Enum.Material.Metal,
			castShadow = false,
			parent = bridgeModel,
		})
	end
end

function ArenaBuilder.BuildWorld(): ({ ArenaRig }, { QueuePadRig }, Vector3)
	configureFutureLighting()

	local existing = Workspace:FindFirstChild("VoltageCircleWorld")
	if existing then
		existing:Destroy()
	end

	local root = Instance.new("Folder")
	root.Name = "VoltageCircleWorld"
	root.Parent = Workspace

	-- 1. Neon Social Lobby Hub at origin (0, 0, 0)
	local lobbyCenter = Vector3.new(0, 0, 0)
	makePart({
		name = "LobbyFloor",
		size = Vector3.new(76, 2, 76),
		cframe = CFrame.new(0, -1, 0),
		color = Color3.fromRGB(15, 20, 32),
		material = Enum.Material.SmoothPlastic,
		parent = root,
	})

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "LobbySpawn"
	spawnLoc.Size = Vector3.new(12, 1, 12)
	spawnLoc.CFrame = CFrame.new(0, 0.5, 18)
	spawnLoc.Color = Color3.fromRGB(30, 58, 138)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.CastShadow = false
	spawnLoc.Parent = root

	-- Welcome Sign Archway
	local signPart = makePart({
		name = "LobbySign",
		size = Vector3.new(30, 6.2, 1.2),
		cframe = CFrame.new(0, 16, -24),
		color = Color3.fromRGB(17, 24, 39),
		material = Enum.Material.Metal,
		castShadow = false,
		parent = root,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.Parent = signPart
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.58)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "⚡ VOLTAGE CIRCLE — REACH 21 GW · SURVIVE THE TURRET ⚡"
	title.TextColor3 = Color3.fromRGB(250, 204, 21)
	title.TextScaled = true
	title.Parent = sg
	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(1, 0.42)
	sub.Position = UDim2.fromScale(0, 0.58)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.Text = "STEP ON A QUEUE PAD, TAP PLAY NOW, OR WATCH LIVE FROM THE SKY-BRIDGE!"
	sub.TextColor3 = Color3.fromRGB(56, 189, 248)
	sub.TextScaled = true
	sub.Parent = sg

	-- Spectator Sky-Bridge overlooking all 3 Voltage Arenas
	buildSpectatorSkyBridge(root)

	-- 2. Three Auto-Matchmaking Queue Pads (2P DUEL, 4P CLASSIC, 6P CHAOS)
	local queuePads: { QueuePadRig } = {}
	local modeOrder = { "DUEL", "CLASSIC", "CHAOS" }
	for idx, modeId in ipairs(modeOrder) do
		local meta = (GameConfig.QUEUE_MODES :: any)[modeId]
		local xPos = (idx - 2) * 16
		local pad = makePart({
			name = "QueuePad_" .. modeId,
			size = Vector3.new(11, 0.8, 11),
			cframe = CFrame.new(xPos, 0.4, -8),
			color = meta.color,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = root,
		})

		local _, titleLbl, statusLbl = buildBillboard(pad, Vector3.new(0, 6.2, 0), UDim2.fromOffset(204, 76))
		titleLbl.Text = "⚡ " .. meta.label
		titleLbl.TextColor3 = meta.color
		statusLbl.Text = "0 / " .. tostring(meta.seats) .. " READY"

		table.insert(queuePads, {
			modeId = modeId,
			pad = pad,
			titleLabel = titleLbl,
			statusLabel = statusLbl,
		})
	end

	-- 3. Three Multi-Table Voltage Arenas spaced cleanly behind the Sky-Bridge
	local arenas: { ArenaRig } = {}
	for i = 1, GameConfig.ARENA_COUNT do
		local ax = (i - 2) * 66
		local az = -82
		local arena = buildSingleArena(root, i, Vector3.new(ax, 0, az))
		table.insert(arenas, arena)
	end

	return arenas, queuePads, lobbyCenter + Vector3.new(0, 4, 18)
end

return ArenaBuilder
