--!strict
-- SoundCatalog.luau
-- Centralized 2D & 3D spatial audio catalog for VOLTAGE CIRCLE (zero external uploads needed).
-- All transient Sound instances clean up automatically via Debris:AddItem for zero memory leaks.

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

export type SoundCue = {
	soundId: string,
	volume: number,
	pitch: number,
	maxDistance: number,
	lifetime: number,
}

local SoundCatalog = {}
local MAX_ACTIVE_SOUNDS = 12
local CUE_DEBOUNCE_SEC = 0.04
local activeSounds = 0
local lastCuePlayedAt: { [string]: number } = {}

local function canSpawnSound(cueKey: string): boolean
	if activeSounds >= MAX_ACTIVE_SOUNDS then
		return false
	end
	local now = os.clock()
	local prev = lastCuePlayedAt[cueKey]
	if prev and (now - prev) < CUE_DEBOUNCE_SEC then
		return false
	end
	lastCuePlayedAt[cueKey] = now
	return true
end

local function trackTransientSound(s: Sound, lifetime: number)
	activeSounds += 1
	local released = false
	local function release()
		if not released then
			released = true
			activeSounds = math.max(0, activeSounds - 1)
		end
	end
	s.Destroying:Connect(release)
	Debris:AddItem(s, math.max(0.8, lifetime))
end

SoundCatalog.CUES = {
	UI_CLICK = {
		soundId = "rbxasset://sounds/switch.wav",
		volume = 0.42,
		pitch = 1.18,
		maxDistance = 40,
		lifetime = 1.2,
	},
	UI_HOVER = {
		soundId = "rbxasset://sounds/switch.wav",
		volume = 0.16,
		pitch = 1.65,
		maxDistance = 40,
		lifetime = 0.8,
	},
	CELL_CHARGE = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.5,
		pitch = 0.85,
		maxDistance = 55,
		lifetime = 1.6,
	},
	LOCK_IN = {
		soundId = "rbxasset://sounds/switch.wav",
		volume = 0.56,
		pitch = 0.94,
		maxDistance = 55,
		lifetime = 1.5,
	},
	OVERLOAD_ALARM = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.72,
		pitch = 0.52,
		maxDistance = 68,
		lifetime = 2.0,
	},
	ANTICIPATION_HUM = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.52,
		pitch = 0.62,
		maxDistance = 65,
		lifetime = 1.4,
	},
	PLASMA_ZAP = {
		soundId = "rbxasset://sounds/uuhhh.mp3",
		volume = 0.78,
		pitch = 0.72,
		maxDistance = 75,
		lifetime = 2.4,
	},
	DUD_CLICK = {
		soundId = "rbxasset://sounds/switch.wav",
		volume = 0.54,
		pitch = 1.38,
		maxDistance = 60,
		lifetime = 1.4,
	},
	SHIELD_BLOCK = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.68,
		pitch = 1.45,
		maxDistance = 68,
		lifetime = 1.8,
	},
	UNO_REFLECT = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.76,
		pitch = 1.78,
		maxDistance = 72,
		lifetime = 1.8,
	},
	EMP_THUNDER = {
		soundId = "rbxasset://sounds/uuhhh.mp3",
		volume = 0.85,
		pitch = 0.46,
		maxDistance = 90,
		lifetime = 2.6,
	},
	HEARTBEAT_PULSE = {
		soundId = "rbxasset://sounds/switch.wav",
		volume = 0.46,
		pitch = 0.42,
		maxDistance = 35,
		lifetime = 0.9,
	},
	VICTORY_FANFARE = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.68,
		pitch = 1.62,
		maxDistance = 75,
		lifetime = 2.2,
	},
	MODIFIER_SIREN = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.56,
		pitch = 0.78,
		maxDistance = 75,
		lifetime = 2.0,
	},
	REACTOR_AMBIENT_LOOP = {
		soundId = "rbxasset://sounds/electronicpingshort.wav",
		volume = 0.06,
		pitch = 0.36,
		maxDistance = 42,
		lifetime = 0,
	},
} :: { [string]: SoundCue }

function SoundCatalog.Play2D(cueKey: string, pitchOverride: number?, volumeOverride: number?)
	local cue = SoundCatalog.CUES[cueKey]
	if not cue or not canSpawnSound(cueKey) then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "SFX_" .. cueKey
	s.SoundId = cue.soundId
	s.Volume = volumeOverride or cue.volume
	s.PlaybackSpeed = pitchOverride or cue.pitch
	s.Parent = SoundService
	s:Play()
	trackTransientSound(s, cue.lifetime)
end

function SoundCatalog.Play3DAt(part: BasePart, cueKey: string, pitchOverride: number?, volumeOverride: number?)
	local cue = SoundCatalog.CUES[cueKey]
	if not cue or not part.Parent or not canSpawnSound(cueKey) then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "SFX3D_" .. cueKey
	s.SoundId = cue.soundId
	s.Volume = volumeOverride or cue.volume
	s.PlaybackSpeed = pitchOverride or cue.pitch
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = cue.maxDistance
	s.Parent = part
	s:Play()
	trackTransientSound(s, cue.lifetime)
end

function SoundCatalog.CreateReactorLoop(corePart: BasePart): Sound
	local cue = SoundCatalog.CUES.REACTOR_AMBIENT_LOOP
	local s = Instance.new("Sound")
	s.Name = "ReactorCoreHum"
	s.SoundId = cue.soundId
	s.Volume = cue.volume
	s.PlaybackSpeed = cue.pitch
	s.Looped = true
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = cue.maxDistance
	s.Parent = corePart
	s:Play()
	return s
end

return SoundCatalog
