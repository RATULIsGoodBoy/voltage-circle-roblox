--!strict
-- MonetizationService.luau
-- Server-authoritative Robux MarketplaceService + PolicyService compliance handler.
-- All Developer Products are 100% deterministic (zero paid random items) and Studio test grants
-- are strictly gated behind RunService:IsStudio().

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
export type CanPurchaseCallback = (player: Player, productKey: string) -> (boolean, string?)

local MonetizationService = {}
local gamepassCache: { [number]: { [string]: boolean } } = {}
local policyCache: { [number]: { ArePaidRandomItemsRestricted: boolean, IsSubjectToChinaPolicies: boolean } } = {}
local grantCallback: PowerGrantCallback? = nil
local canPurchaseCallback: CanPurchaseCallback? = nil

function MonetizationService.SetPowerGrantCallback(cb: PowerGrantCallback)
	grantCallback = cb
end

function MonetizationService.SetCanPurchaseCallback(cb: CanPurchaseCallback)
	canPurchaseCallback = cb
end

function MonetizationService.RefreshPlayerAccess(player: Player)
	-- Fail-closed defaults set synchronously before async yields (Mandate GL-TOS-02)
	player:SetAttribute("ArePaidRandomItemsRestricted", true)
	player:SetAttribute("IsSubjectToChinaPolicies", false)
	player:SetAttribute("PolicyLoaded", false)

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
	if not player.Parent then
		return -- Player disconnected mid-fetch: do not leak into cache (fixes DATA-01)
	end
	gamepassCache[player.UserId] = passMap
	player:SetAttribute("IsVIP", passMap.VIP_HIGH_VOLTAGE == true)

	-- Query PolicyService on join and fail-closed on errors (Mandate GL-TOS-02)
	local restricted = true
	local chinaPolicy = false
	local okPol, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if not player.Parent then
		gamepassCache[player.UserId] = nil
		return
	end
	if okPol and type(info) == "table" then
		restricted = info.ArePaidRandomItemsRestricted == true
		chinaPolicy = info.IsSubjectToChinaPolicies == true
	end
	policyCache[player.UserId] = {
		ArePaidRandomItemsRestricted = restricted,
		IsSubjectToChinaPolicies = chinaPolicy,
	}
	player:SetAttribute("ArePaidRandomItemsRestricted", restricted)
	player:SetAttribute("IsSubjectToChinaPolicies", chinaPolicy)
	player:SetAttribute("PolicyLoaded", true)
end

function MonetizationService.HasGamepass(player: Player, gamepassKey: string): boolean
	local map = gamepassCache[player.UserId]
	return if map then map[gamepassKey] == true else false
end

function MonetizationService.ArePaidRandomItemsRestricted(player: Player): boolean
	local p = policyCache[player.UserId]
	return if p then p.ArePaidRandomItemsRestricted else true
end

function MonetizationService.IsGlobalProduct(productKey: string): boolean
	return productKey == "SERVER_2X_VOLTS" or productKey == "STARTER_PACK"
end

local function isGlobalProduct(productKey: string): boolean
	return MonetizationService.IsGlobalProduct(productKey)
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

-- Client clicks an OP Power or Survival button -> Server validates eligibility BEFORE prompting Robux!
function MonetizationService.PromptProduct(player: Player, productKey: string)
	local meta = MonetizationConfig.PRODUCTS[productKey]
	if not meta then
		return
	end

	-- One-time Starter Pack guard BEFORE prompting Robux (fixes SEC-03 / GL-MON-03)
	if productKey == "STARTER_PACK" and PlayerDataService.GetProfile(player).BoughtStarterPack then
		Remotes.Get().BannerToast:FireClient(
			player,
			"✓ You already unlocked the High-Voltage Starter Pack!",
			Color3.fromRGB(34, 197, 94)
		)
		return
	end

	-- Pre-purchase eligibility gate (prevents charging Robux if cap hit or not in active match)
	if not isGlobalProduct(productKey) and canPurchaseCallback then
		local allowed, reason = canPurchaseCallback(player, productKey)
		if not allowed then
			Remotes.Get().BannerToast:FireClient(
				player,
				reason or "That power cannot be activated right now!",
				Color3.fromRGB(249, 115, 22)
			)
			return
		end
	end

	-- F2P Retention Perk: consume Free Revive Ticket (Day 1 / Day 7 streak) before charging Robux!
	if productKey == "EMERGENCY_REVIVE" then
		local profile = PlayerDataService.GetProfile(player)
		if profile.FreeReviveTickets > 0 then
			local applied = applyGlobalOrTablePower(player, productKey)
			if applied then
				PlayerDataService.ConsumeFreeReviveTicket(player)
				Remotes.Get().BannerToast:FireClient(
					player,
					"🎟 USED FREE REVIVE TICKET! BACK IN ACTION!",
					Color3.fromRGB(34, 197, 94)
				)
				return
			end
		end
	end

	-- Strictly gate unpublished productId == 0 grants behind RunService:IsStudio() (Mandate GL-MON-04)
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
	if MonetizationService.HasGamepass(player, gamepassKey) then
		Remotes.Get().BannerToast:FireClient(
			player,
			"✓ You already own " .. gp.title .. "!",
			Color3.fromRGB(34, 197, 94)
		)
		return
	end

	-- Strictly gate unpublished gamepassId == 0 grants behind RunService:IsStudio()
	if gp.gamepassId == 0 then
		if RunService:IsStudio() then
			gamepassCache[player.UserId] = gamepassCache[player.UserId] or {}
			gamepassCache[player.UserId][gamepassKey] = true
			if gamepassKey == "VIP_HIGH_VOLTAGE" then
				player:SetAttribute("IsVIP", true)
			end
			Remotes.Get().BannerToast:FireClient(
				player,
				"[STUDIO TEST] Unlocked " .. gp.title .. "!",
				Color3.fromRGB(234, 179, 8)
			)
		else
			Remotes.Get().BannerToast:FireClient(
				player,
				"Creator setup required: Set Gamepass ID for " .. gp.key .. " in MonetizationConfig!",
				Color3.fromRGB(249, 115, 22)
			)
		end
		return
	end

	MarketplaceService:PromptGamePassPurchase(player, gp.gamepassId)
end

function MonetizationService.Init()
	if not RunService:IsStudio() then
		local unconfigured = 0
		for _, meta in pairs(MonetizationConfig.PRODUCTS) do
			if meta.productId == 0 then
				unconfigured += 1
			end
		end
		for _, gp in pairs(MonetizationConfig.GAMEPASSES) do
			if gp.gamepassId == 0 then
				unconfigured += 1
			end
		end
		if unconfigured > 0 then
			warn("[VOLTAGE CIRCLE] " .. tostring(unconfigured) .. " MonetizationConfig IDs are still 0; set real Creator Dashboard IDs before live launch.")
		end
	end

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
				if gp.gamepassId > 0 and gp.gamepassId == passId then
					gamepassCache[player.UserId] = gamepassCache[player.UserId] or {}
					gamepassCache[player.UserId][key] = true
					if key == "VIP_HIGH_VOLTAGE" then
						player:SetAttribute("IsVIP", true)
					end
					Remotes.Get().BannerToast:FireClient(player, "👑 UNLOCKED " .. gp.title .. "!", Color3.fromRGB(234, 179, 8))
				end
			end
		end
	end)

	-- Authoritative ProcessReceipt handler (idempotent, double-grant proof, & crash-safe)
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

		local ok, res = pcall(applyGlobalOrTablePower, player, meta.key)
		local granted = (ok and res == true)

		if not granted then
			-- If round ended or cap hit mid-checkout, credit guaranteed fallback value so players never lose Robux!
			PlayerDataService.AddVolts(player, meta.robuxPrice * 10, false)
			PlayerDataService.AddFreeReviveTickets(player, 1)
			Remotes.Get().BannerToast:FireClient(
				player,
				"Match state changed mid-checkout — credited +1 Free Revive Ticket & Bonus Volts!",
				Color3.fromRGB(234, 179, 8)
			)
		end

		PlayerDataService.MarkReceiptProcessed(player, receiptInfo.PurchaseId)
		PlayerDataService.SavePlayer(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return MonetizationService
