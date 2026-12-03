-- RobuxShop (ModuleScript) · ReplicatedStorage/Shared/RobuxShop
-- Inhalt des "Geschäft"-Fensters (Robux-Shop): Developer Products, Game Passes und das Gratis-Pet.
-- ProductId / GamePassId = die echten IDs aus dem Creator Dashboard (0 = noch nicht angelegt → Knopf zeigt "Bald").
-- Vergeben wird NUR auf dem Server (RobuxShopService); der Client zeigt nur an und öffnet den Kauf-Dialog.

local RobuxShop = {}

RobuxShop.FeaturedEgg = "Rare Egg" -- dieses Ei steht groß oben ("Vorgestellt")
RobuxShop.FreePet = "Cat" -- einmal gratis pro Spieler

-- Kind = "Egg" (Count Eier von Egg öffnen) oder "Cash" (Amount Geld)
RobuxShop.Products = {
	{ Key = "Egg1", Kind = "Egg", Egg = "Rare Egg", Count = 1, Price = 49, ProductId = 3739105988 },
	{ Key = "Egg3", Kind = "Egg", Egg = "Rare Egg", Count = 3, Price = 129, ProductId = 3739106085 },
	{ Key = "Cash1", Kind = "Cash", Amount = 5000, Price = 25, ProductId = 3739106101 },
	{ Key = "Cash2", Kind = "Cash", Amount = 25000, Price = 69, ProductId = 3739106116, Ribbon = "Guter Wert" },
	{ Key = "Cash3", Kind = "Cash", Amount = 100000, Price = 149, ProductId = 3739106192, Ribbon = "Super Wert" },
	{ Key = "Cash4", Kind = "Cash", Amount = 500000, Price = 399, ProductId = 3739106207, Ribbon = "Bester Wert" },
}

-- Key wird in data.GamePasses gespeichert und von Config.GetDerivedStats / ProcessingService / PetService gelesen
RobuxShop.GamePasses = {
	{ Key = "DoubleCash", Name = "x2 Geld", Icon = "💰", Description = "Doppeltes Geld aus der Raffinerie – für immer!", Price = 99, GamePassId = 2109239139 },
	{ Key = "FastMining", Name = "x2 Abbauspeed", Icon = "⛏", Description = "Doppelt so schnell abbauen – für immer!", Price = 149, GamePassId = 2104008599 },
	-- schaltet "Kaufen 3" im Ei-Dialog frei (3 Eier auf einmal, nebeneinander)
	{ Key = "TripleHatch", Name = "3 Eier auf einmal", Icon = "🥚", Description = "Öffne 3 Eier gleichzeitig – für immer!", Price = 99, GamePassId = 2108796033 },
}

function RobuxShop.GetProduct(key: string)
	for _, product in RobuxShop.Products do
		if product.Key == key then
			return product
		end
	end
	return nil
end

function RobuxShop.GetProductById(productId: number)
	for _, product in RobuxShop.Products do
		if product.ProductId ~= 0 and product.ProductId == productId then
			return product
		end
	end
	return nil
end

function RobuxShop.GetPassById(gamePassId: number)
	for _, pass in RobuxShop.GamePasses do
		if pass.GamePassId ~= 0 and pass.GamePassId == gamePassId then
			return pass
		end
	end
	return nil
end

return RobuxShop
