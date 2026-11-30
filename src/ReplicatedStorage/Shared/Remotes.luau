--!strict
-- Remotes.luau
-- Creates and exposes typed RemoteEvent instances in ReplicatedStorage.VoltageRemotes

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "VoltageRemotes"
local REMOTE_NAMES = {
	"PlayerAction", -- Client -> Server: Charge, Lock, UseGadget, SelectTarget, DrainCore, QuickTaunt, RequestPower, SkipPrompt, JoinQueue, LeaveQueue
	"StateUpdate", -- Server -> Client: Full sanitized table match snapshot for viewer
	"SurvivalPrompt", -- Server -> Client: Dramatic "STUCK / ABOUT TO DIE" Robux impulse prompt
	"MatchmakingUpdate", -- Server -> Client: Queue status, countdown, cross-server matchmaking state
	"TableFX", -- Server -> Client: Turret aim, lightning beam VFX, overload sparks, EMP nuke cutscene, speech bubble
	"BannerToast", -- Server -> Client: Big clear top banner message
}

export type RemoteMap = {
	PlayerAction: RemoteEvent,
	StateUpdate: RemoteEvent,
	SurvivalPrompt: RemoteEvent,
	MatchmakingUpdate: RemoteEvent,
	TableFX: RemoteEvent,
	BannerToast: RemoteEvent,
}

local Remotes = {}
local cached: RemoteMap? = nil

function Remotes.Get(): RemoteMap
	if cached then
		return cached
	end

	local folder: Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then
			folder = existing
		else
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end

		for _, name in ipairs(REMOTE_NAMES) do
			if not folder:FindFirstChild(name) then
				local ev = Instance.new("RemoteEvent")
				ev.Name = name
				ev.Parent = folder
			end
		end
	else
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end

	local map: any = {}
	for _, name in ipairs(REMOTE_NAMES) do
		map[name] = folder:WaitForChild(name)
	end

	cached = map :: RemoteMap
	return cached :: RemoteMap
end

return Remotes
