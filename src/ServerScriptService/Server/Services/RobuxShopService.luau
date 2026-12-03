-- RobuxShopService (ModuleScript) · ServerScriptService/Server/Services
-- Vergibt Robux-Käufe aus dem "Geschäft" (ReplicatedStorage.Shared.RobuxShop):
--   • Developer Products (Eier, Geld) über MarketplaceService.ProcessReceipt – jeder Kauf genau einmal
--   • Game Passes (x2 Geld, x2 Abbauspeed) → data.GamePasses
--   • Gratis-Pet (einmal pro Spieler)
-- Wichtig: ProcessReceipt darf es im ganzen Spiel nur EINMAL geben (nur hier setzen).

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RobuxShop = require(Shared:WaitForChild("RobuxShop"))
local PetConfig = require(Shared:WaitForChild("PetConfig"))

local Services = script.Parent
local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local PetService = require(Services:WaitForChild("PetService"))

local RobuxShopService = {}

local MAX_RECEIPTS = 50 -- so viele PurchaseIds merken wir uns pro Spieler
local PET_NAMES = { Cat = "Katze", Dog = "Hund", Frog = "Frosch", Bunny = "Hase", Cow = "Kuh", Ostrich = "Strauß" }

local function hasReceipt(data, purchaseId: string): boolean
	return table.find(data.Receipts, purchaseId) ~= nil
end

local function rememberReceipt(data, purchaseId: string)
	table.insert(data.Receipts, purchaseId)
	while #data.Receipts > MAX_RECEIPTS do
		table.remove(data.Receipts, 1)
	end
end

local function grantProduct(player: Player, data, product)
	if product.Kind == "Cash" then
		data.Cash += product.Amount
		PlayerDataService.Sync(player)
		Remotes.Notify:FireClient(player, `+{Config.FormatCash(product.Amount)} gekauft! Danke!`, "Cash")
	elseif product.Kind == "Egg" then
		for _ = 1, product.Count do
			PetService.GiveEgg(player, product.Egg, true) -- bezahlt → auch über dem Inventar-Limit
		end
	end
end

local function processReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	local data = player and PlayerDataService.GetData(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Spieler weg/noch nicht geladen → Roblox versucht es später
	end
	local purchaseId = tostring(receiptInfo.PurchaseId)

	if not hasReceipt(data, purchaseId) then
		local product = RobuxShop.GetProductById(receiptInfo.ProductId)
		if not product then
			warn(`[RobuxShop] Unbekanntes Produkt {receiptInfo.ProductId} – in RobuxShop eintragen!`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, err = pcall(grantProduct, player, data, product)
		if not ok then
			warn(`[RobuxShop] Vergeben fehlgeschlagen ({product.Key}): {err}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		rememberReceipt(data, purchaseId) -- ab jetzt nie wieder vergeben, auch wenn das Speichern unten scheitert
	end

	-- Erst bestätigen, wenn der Kauf wirklich gespeichert ist
	if PlayerDataService.SaveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function setPass(player: Player, pass, owned: boolean)
	local data = PlayerDataService.GetData(player)
	if not data then
		return
	end
	data.GamePasses[pass.Key] = owned or nil
	PlayerDataService.Sync(player)
end

-- Beim Betreten: Besitz aller Pässe bei Roblox nachfragen
local function checkPasses(player: Player)
	for _, pass in RobuxShop.GamePasses do
		if pass.GamePassId ~= 0 then
			local ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.GamePassId)
			if ok then
				setPass(player, pass, owned) -- bei Fehler bleibt der gespeicherte Stand
			end
		end
	end
end

local function claimFreePet(player: Player)
	local data = PlayerDataService.GetData(player)
	if not data then
		return false, "Daten noch nicht geladen."
	end
	if data.FreePetClaimed then
		return false, "Schon abgeholt!"
	end
	local petName = RobuxShop.FreePet
	if not PetConfig.Pets[petName] then
		return false, "Gratis-Pet nicht verfügbar."
	end
	data.FreePetClaimed = true
	PetService.GivePet(player, petName, "Starter Egg")
	return true, `{PET_NAMES[petName] or petName} abgeholt!`
end

-- Nur für Tests (ProcessReceipt selbst kann man nicht auslesen)
RobuxShopService.ProcessReceiptForTest = processReceipt

function RobuxShopService.Init()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, purchased)
		local pass = RobuxShop.GetPassById(gamePassId)
		if pass and purchased then
			setPass(player, pass, true)
			Remotes.Notify:FireClient(player, `{pass.Icon} Spielpass "{pass.Name}" freigeschaltet!`, "Success")
		end
	end)

	Remotes.ClaimFreePet.OnServerInvoke = claimFreePet
	PlayerDataService.OnPlayerLoaded(function(player)
		checkPasses(player)
	end)
end

return RobuxShopService
