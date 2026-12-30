-- MonetizationConfig.luau
-- Placed in ReplicatedStorage.Modules.MonetizationConfig
-- Single source of truth for Game Passes & Developer Products.
-- Replace Id = 0 with your published Roblox Creator Hub IDs before releasing!

local MonetizationConfig = {}

MonetizationConfig.GamePasses = {
	{
		Key = "AutoHarvest",
		Name = "Auto-Harvest & Sell",
		Price = 199,
		Id = 0,
		Description = "Automatically harvests grown unlocked plants & sells them for Coins.",
	},
	{
		Key = "DoubleLuck",
		Name = "2x Mutation Luck",
		Price = 349,
		Id = 0,
		Description = "Doubles your chance to absorb rare Weather Storm mutations.",
	},
	{
		Key = "FastGrow",
		Name = "+50% Grow Speed",
		Price = 249,
		Id = 0,
		Description = "Cuts plant growth time in half on all soil slots.",
	},
	{
		Key = "VIPPlot",
		Name = "VIP Gold Plot",
		Price = 299,
		Id = 0,
		Description = "Glowing gold plot border + permanent +25% bonus Coins on every sale.",
	},
}

MonetizationConfig.DevProducts = {
	{
		Key = "WaterPack",
		Name = "Water Refill (+25 Cans)",
		Price = 29,
		Id = 0,
		Description = "Instantly adds 25 Water Cans to supercharge your crystal growth!",
	},
	{
		Key = "InstantGrowAll",
		Name = "Instant Grow All",
		Price = 39,
		Id = 0,
		Description = "Instantly finishes all currently growing crystal trees on your plot.",
	},
	{
		Key = "InstantRestock",
		Name = "Instant Restock Shop",
		Price = 49,
		Id = 0,
		Description = "Immediately rerolls the Seed Shop stock for the entire server.",
	},
	{
		Key = "StarterPack",
		Name = "Starter Pack (One-Time)",
		Price = 49,
		Id = 0,
		Description = "500% Value: 1x Mythic Void Rift Seed + 2,500 Coins + Instant Grow All!",
	},
	{
		Key = "SummonSunburst",
		Name = "Summon Sunburst (2x)",
		Price = 79,
		Id = 0,
		Description = "Summons a server-wide Sunburst storm with your name announced!",
	},
	{
		Key = "SummonVoidEclipse",
		Name = "Summon Void Eclipse (100x)",
		Price = 249,
		Id = 0,
		Description = "Summons a Mythic Void Eclipse (100x mutation) across the whole server!",
	},
}

MonetizationConfig.PassByKey = {}
for _, p in ipairs(MonetizationConfig.GamePasses) do
	MonetizationConfig.PassByKey[p.Key] = p
end

MonetizationConfig.ProductByKey = {}
for _, p in ipairs(MonetizationConfig.DevProducts) do
	MonetizationConfig.ProductByKey[p.Key] = p
end

return MonetizationConfig
