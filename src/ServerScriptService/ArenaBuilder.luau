--!strict
-- ArenaBuilder.luau
-- Procedurally constructs the Neon Social Hub, 3 Auto-Matchmaking Queue Pads, and 3 Multi-Table Voltage Arenas
-- inside Workspace on server startup so the game works immediately on any Roblox Baseplate!

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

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
	worldPos: Vector3,
}

export type ArenaRig = {
	arenaId: number,
	center: Vector3,
	model: Model,
	turretPivot: Part,
	turretBarrel: Part,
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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.parent
	return p
end

local function configureAtmosphere()
	Lighting.ClockTime = 0
	Lighting.Brightness = 1.6
	Lighting.Ambient = Color3.fromRGB(28, 34, 48)
	Lighting.OutdoorAmbient = Color3.fromRGB(18, 22, 34)
	Lighting.FogColor = Color3.fromRGB(10, 14, 24)
	Lighting.FogStart = 60
	Lighting.FogEnd = 240

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.65
	bloom.Size = 20
	bloom.Threshold = 1.15
	bloom.Parent = Lighting
end

local function buildBillboard(parent: BasePart, offset: Vector3, size: UDim2): (BillboardGui, TextLabel, TextLabel, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "SeatStatusGui"
	bb.Size = size
	bb.StudsOffset = offset
	bb.AlwaysOnTop = true
	bb.MaxDistance = 85
	bb.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
	bg.BackgroundTransparency = 0.18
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

	-- Neon Perimeter Trim
	makePart({
		name = "ArenaGlowRing",
		size = Vector3.new(0.4, 34, 34),
		cframe = CFrame.new(center + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(30, 64, 175),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		transparency = 0.55,
		canCollide = false,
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

	-- Overhead Arena Spotlight
	local lamp = makePart({
		name = "ArenaSpotLamp",
		size = Vector3.new(1, 5, 5),
		cframe = CFrame.new(center + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(186, 230, 253),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		canCollide = false,
		parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(186, 230, 253)
	light.Brightness = 3.2
	light.Range = 54
	light.Parent = lamp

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
		cframe = turretPivot.CFrame * CFrame.new(0, 1.0, 0),
		color = Color3.fromRGB(56, 189, 248),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		canCollide = false,
		parent = turretPivot,
	})
	coreOrb.Anchored = true

	local turretBarrel = makePart({
		name = "TurretEmitter",
		size = Vector3.new(0.85, 0.85, 4.4),
		cframe = turretPivot.CFrame * CFrame.new(0, 0.3, -2.4),
		color = Color3.fromRGB(239, 68, 68),
		material = Enum.Material.Neon,
		canCollide = false,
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
	laserBeam.Width0 = 0.25
	laserBeam.Width1 = 0.15
	laserBeam.LightEmission = 1
	laserBeam.Enabled = false
	laserBeam.Parent = turretBarrel

	-- 6 Radial Containment Chairs (R15 Seats around the Reactor Table)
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
		seat.Disabled = true -- Controlled by Matchmaking / TableMatchController
		seat.Parent = chairModel

		makePart({
			name = "ChairBack",
			size = Vector3.new(3.2, 4.4, 0.6),
			cframe = lookCFrame * CFrame.new(0, 2.0, 1.5),
			color = Color3.fromRGB(20, 24, 34),
			material = Enum.Material.Metal,
			parent = chairModel,
		})

		local ringPart = makePart({
			name = "ChairGlowRing",
			size = Vector3.new(0.25, 5.2, 5.2),
			cframe = CFrame.new(pos.X, center.Y + 0.15, pos.Z) * CFrame.Angles(0, 0, math.pi / 2),
			color = Color3.fromRGB(56, 189, 248),
			material = Enum.Material.Neon,
			shape = Enum.PartType.Cylinder,
			canCollide = false,
			parent = chairModel,
		})

		-- Translucent Energy Shield Dome (visible when player equips Energy Shield!)
		local shieldDome = makePart({
			name = "EnergyShieldDome",
			size = Vector3.new(6.8, 6.8, 6.8),
			cframe = lookCFrame * CFrame.new(0, 2.2, 0),
			color = Color3.fromRGB(34, 197, 94),
			material = Enum.Material.ForceField,
			shape = Enum.PartType.Ball,
			transparency = 1,
			canCollide = false,
			parent = chairModel,
		})

		local targetAttach = Instance.new("Attachment")
		targetAttach.Name = "ZapTarget"
		targetAttach.Position = Vector3.new(0, 2.4, 0)
		targetAttach.Parent = seat

		local _, statusLabel, chargeLabel, heartsLabel = buildBillboard(seat, Vector3.new(0, 6.4, 0), UDim2.fromOffset(180, 74))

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
			worldPos = pos,
		})
	end

	return {
		arenaId = arenaId,
		center = center,
		model = model,
		turretPivot = turretPivot,
		turretBarrel = turretBarrel,
		turretOriginAttach = turretOriginAttach,
		laserBeam = laserBeam,
		seats = seats,
	}
end

function ArenaBuilder.BuildWorld(): ({ ArenaRig }, { QueuePadRig }, Vector3)
	configureAtmosphere()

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
	spawnLoc.Parent = root

	-- Welcome Sign Archway
	local signPart = makePart({
		name = "LobbySign",
		size = Vector3.new(28, 6, 1.2),
		cframe = CFrame.new(0, 12, -24),
		color = Color3.fromRGB(17, 24, 39),
		material = Enum.Material.Metal,
		parent = root,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.Parent = signPart
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "⚡ VOLTAGE CIRCLE — REACH 21 GW · SURVIVE THE TURRET ⚡"
	title.TextColor3 = Color3.fromRGB(250, 204, 21)
	title.TextScaled = true
	title.Parent = sg
	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(1, 0.4)
	sub.Position = UDim2.fromScale(0, 0.6)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.Text = "STEP ON A GLOWING QUEUE PAD OR PRESS PLAY NOW FOR INSTANT AUTO-MATCH!"
	sub.TextColor3 = Color3.fromRGB(56, 189, 248)
	sub.TextScaled = true
	sub.Parent = sg

	-- 2. Three Auto-Matchmaking Queue Pads (2P DUEL, 4P CLASSIC, 6P CHAOS)
	local queuePads: { QueuePadRig } = {}
	local modeOrder = { "DUEL", "CLASSIC", "CHAOS" }
	for idx, modeId in ipairs(modeOrder) do
		local meta = (GameConfig.QUEUE_MODES :: any)[modeId]
		local xPos = (idx - 2) * 16
		local pad = makePart({
			name = "QueuePad_" .. modeId,
			size = Vector3.new(11, 0.8, 11),
			cframe = CFrame.new(xPos, 0.4, -10),
			color = meta.color,
			material = Enum.Material.Neon,
			parent = root,
		})

		local _, titleLbl, statusLbl = buildBillboard(pad, Vector3.new(0, 6.2, 0), UDim2.fromOffset(200, 76))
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

	-- 3. Three Multi-Table Voltage Arenas spaced cleanly behind the Lobby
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
