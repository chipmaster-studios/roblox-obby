-- Shared display and tuning data. The server performs all rolls and transactions.
return {
	PlotCount = 8,
	Slots = 8,
	StartingCash = 120,
	OfferInterval = 4,
	OfferLifetime = 20,
	SpawnProtection = 120,
	LockDuration = 45,
	LockCooldown = 90,
	StealCooldown = 30,
	StealHold = 1.5,
	CarrySpeed = 0.8,
	-- Numeric mesh ID for a combined skin, or material names mapped to { Id, Size, Offset }.
	MeshIds = {
		Common = nil,
		Rare = nil,
		Epic = nil,
		Legendary = nil,
		Pedestal = nil,
		FoundryFrame = nil,
	},
	Rarities = {
		{ Name = "Common", Odds = 65, Price = 25, Income = 1, Color = Color3.fromRGB(167, 192, 199) },
		{ Name = "Rare", Odds = 25, Price = 85, Income = 3, Color = Color3.fromRGB(100, 190, 253) },
		{ Name = "Epic", Odds = 8, Price = 200, Income = 8, Color = Color3.fromRGB(203, 141, 250) },
		{ Name = "Legendary", Odds = 2, Price = 550, Income = 22, Color = Color3.fromRGB(255, 195, 82) },
	},
}
