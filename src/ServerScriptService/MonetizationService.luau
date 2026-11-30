--!strict
-- MonetizationService.luau
-- Server-authoritative Robux MarketplaceService + PolicyService compliance handler.
-- All Developer Products are deterministic (0% randomized paid items) so they are permitted globally.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

export type PowerGrantCallback = (player: Player, productKey: string) -> boolean

local MonetizationService = {}
local gamepassCache: { [number]: { [string]: boolean } } = {}
local policyCache: { [number]: { ArePaidRandomItemsRestricted: boolean } } = {}
local grantCallback: PowerGrantCallback? = nil

function MonetizationService.SetPowerGrantCallback(cb: PowerGrantCallback)
	grantCallback = cb
end

function MonetizationService.RefreshPlayerAccess(player: Player)
	local passMap: { [string]: boolean } = {}
	for key, gp in pairs(MonetizationConfig.GAMEPASSES) do
		if gp.gamepassId > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gp.gamepassId)
			end)
			passMap[key] = (ok and owns == true)
		else
			passMap[key] = false
		end
	end
	gamepassCache[player.UserId] = passMap

	-- Always query PolicyService on join for regional compliance readiness
	local okPol, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if okPol and type(info) == "table" then
		policyCache[player.UserId] = {
			ArePaidRandomItemsRestricted = info.ArePaidRandomItemsRestricted == true,
		}
	else
		policyCache[player.UserId] = { ArePaidRandomItemsRestricted = true }
	end
end

function MonetizationService.HasGamepass(player: Player, gamepassKey: string): boolean
	local map = gamepassCache[player.UserId]
	return if map then map[gamepassKey] == true else false
end

function MonetizationService.ArePaidRandomItemsRestricted(player: Player): boolean
	local p = policyCache[player.UserId]
	return if p then p.ArePaidRandomItemsRestricted else true
end

local function applyGlobalOrTablePower(player: Player, productKey: string): boolean
	if productKey == "SERVER_2X_VOLTS" then
		PlayerDataService.ActivateServerBoost(player.DisplayName)
		return true
	elseif productKey == "STARTER_PACK" then
		return PlayerDataService.GrantStarterPack(player)
	end
	if grantCallback then
		return grantCallback(player, productKey)
	end
	return false
end

-- Client clicks an OP Power or Survival button -> Server validates & prompts purchase
function MonetizationService.PromptProduct(player: Player, productKey: string)
	local meta = MonetizationConfig.PRODUCTS[productKey]
	if not meta then
		return
	end

	-- Special F2P retention perk: if player has a Free Revive Ticket from Day 1 / Day 7 streak, let them use it!
	if productKey == "EMERGENCY_REVIVE" then
		local profile = PlayerDataService.GetProfile(player)
		if profile.FreeReviveTickets > 0 then
			local applied = applyGlobalOrTablePower(player, productKey)
			if applied then
				profile.FreeReviveTickets -= 1
				Remotes.Get().BannerToast:FireClient(
					player,
					"🎟 USED FREE REVIVE TICKET! BACK IN ACTION!",
					Color3.fromRGB(34, 197, 94)
				)
				return
			end
		end
	end

	-- Studio Test Mode: if Creator hasn't pasted published Product IDs yet (productId == 0), grant immediately in Studio!
	if meta.productId == 0 then
		if RunService:IsStudio() then
			local ok = applyGlobalOrTablePower(player, productKey)
			if ok then
				Remotes.Get().BannerToast:FireClient(
					player,
					"[STUDIO TEST] Granted " .. meta.title .. " (" .. tostring(meta.robuxPrice) .. " R$)",
					meta.accentColor
				)
			end
		else
			Remotes.Get().BannerToast:FireClient(
				player,
				"Creator setup required: Set Developer Product ID for " .. meta.key .. " in MonetizationConfig!",
				Color3.fromRGB(249, 115, 22)
			)
		end
		return
	end

	MarketplaceService:PromptProductPurchase(player, meta.productId)
end

function MonetizationService.PromptGamepass(player: Player, gamepassKey: string)
	local gp = MonetizationConfig.GAMEPASSES[gamepassKey]
	if not gp then
		return
	end
	if gp.gamepassId == 0 then
		if RunService:IsStudio() then
			gamepassCache[player.UserId] = gamepassCache[player.UserId] or {}
			gamepassCache[player.UserId][gamepassKey] = true
			Remotes.Get().BannerToast:FireClient(
				player,
				"[STUDIO TEST] Unlocked " .. gp.title .. "!",
				Color3.fromRGB(234, 179, 8)
			)
		end
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, gp.gamepassId)
end

function MonetizationService.Init()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(MonetizationService.RefreshPlayerAccess, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		gamepassCache[player.UserId] = nil
		policyCache[player.UserId] = nil
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(MonetizationService.RefreshPlayerAccess, player)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if wasPurchased then
			for key, gp in pairs(MonetizationConfig.GAMEPASSES) do
				if gp.gamepassId == passId then
					gamepassCache[player.UserId] = gamepassCache[player.UserId] or {}
					gamepassCache[player.UserId][key] = true
					Remotes.Get().BannerToast:FireClient(player, "👑 UNLOCKED " .. gp.title .. "!", Color3.fromRGB(234, 179, 8))
				end
			end
		end
	end)

	-- Authoritative ProcessReceipt handler (idempotent & crash-safe)
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		if PlayerDataService.HasProcessedReceipt(player, receiptInfo.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local meta = MonetizationConfig.FindProductById(receiptInfo.ProductId)
		if not meta then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local granted = false
		local ok, res = pcall(applyGlobalOrTablePower, player, meta.key)
		granted = (ok and res == true)

		if not granted then
			-- If match ended mid-purchase, refund player in Volts + Free Revive Ticket so they never lose Robux value!
			PlayerDataService.AddVolts(player, meta.robuxPrice * 10, false)
			local profile = PlayerDataService.GetProfile(player)
			profile.FreeReviveTickets += 1
			Remotes.Get().BannerToast:FireClient(
				player,
				"Match ended mid-purchase — credited +1 Free Revive Ticket & Bonus Volts!",
				Color3.fromRGB(234, 179, 8)
			)
		end

		PlayerDataService.MarkReceiptProcessed(player, receiptInfo.PurchaseId)
		PlayerDataService.SavePlayer(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return MonetizationService
