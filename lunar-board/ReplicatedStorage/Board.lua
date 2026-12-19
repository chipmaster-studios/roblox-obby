--!strict
export type Tile = {
	name: string,
	kind: string,
	district: string,
	color: string,
	price: number,
	build: number,
	rent: { number },
}
export type Card = { text: string, cash: number?, move: number?, pass: boolean? }

local Board = {}
-- District name, marker color, first deed cost, habitat cost, opening rent, site names.
type District = { name: string, color: string, cost: number, build: number, base: number, sites: { string } }
local districts: { District } = {
	{
		name = "Frost",
		color = "67E8F9",
		cost = 90,
		build = 55,
		base = 12,
		sites = { "Rime Port", "Ice Vein" },
	},
	{
		name = "Echo",
		color = "AB94FF",
		cost = 140,
		build = 70,
		base = 18,
		sites = {
			"Relay 9",
			"Quiet Arc",
			"Dish Row",
		},
	},
	{
		name = "Copper",
		color = "FFA369",
		cost = 170,
		build = 80,
		base = 22,
		sites = {
			"Wire Mill",
			"Coil Yard",
		},
	},
	{
		name = "Bloom",
		color = "93ED94",
		cost = 200,
		build = 95,
		base = 25,
		sites = {
			"Moss Lab",
			"Fern Dome",
			"Seed Bank",
		},
	},
	{
		name = "Flare",
		color = "FF829A",
		cost = 240,
		build = 115,
		base = 32,
		sites = {
			"Pulse Pier",
			"Ion Works",
		},
	},
	{
		name = "Tide",
		color = "68A5FF",
		cost = 265,
		build = 125,
		base = 36,
		sites = {
			"Mare Bay",
			"Blue Well",
			"Deep Lock",
		},
	},
	{
		name = "Halo",
		color = "FDE379",
		cost = 300,
		build = 145,
		base = 40,
		sites = { "Ring Loft", "Gold Deck" },
	},
	{
		name = "Zenith",
		color = "F599F6",
		cost = 355,
		build = 160,
		base = 46,
		sites = { "Star Rail", "Skyhook", "High Spire" },
	},
	{
		name = "Slate",
		color = "95BCD4",
		cost = 115,
		build = 60,
		base = 15,
		sites = {
			"Dust Pier",
			"Basalt 6",
			"Rock Cut",
		},
	},
	{
		name = "Mint",
		color = "38D8AB",
		cost = 205,
		build = 100,
		base = 26,
		sites = {
			"Fresh Air",
			"Oxy Row",
			"Mist Vent",
		},
	},
	{
		name = "Ember",
		color = "FF7049",
		cost = 280,
		build = 135,
		base = 37,
		sites = { "Heat Sink", "Kiln One", "Lava Tube" },
	},
	{
		name = "Aurora",
		color = "CCDA54",
		cost = 370,
		build = 175,
		base = 48,
		sites = { "Sunless", "Pole Gate", "North Rim" },
	},
}
local special: { [string]: { string } } = {
	launch = { "Launch Pad", "72F5C7" },
	jail = { "Quarantine Bay", "FFB970" },
	lounge = { "Crater Lounge", "C8ADFF" },
	breach = { "Airlock Breach", "FF7B86" },
	chance = { "Lunar Chance", "8BD5FF" },
	cache = { "Cargo Cache", "FFE295" },
	levy = { "Oxygen Levy", "E59ED5" },
	grant = { "Survey Grant", "8BFFD3" },
}
function Board.make(mode: string): { Tile }
	local tiles: { Tile } = {}
	local function event(kind: string)
		local info = special[kind]
		table.insert(
			tiles,
			{
				kind = kind,
				name = info[1],
				color = info[2],
				district = "",
				price = 0,
				build = 0,
				rent = { 0 },
			}
		)
	end
	local function site(id: number, n: number)
		local d = districts[id]
		local rent = d.base + 3 * (n - 1)
		table.insert(tiles, {
			kind = "site",
			name = d.sites[n],
			district = d.name,
			color = d.color,
			price = d.cost + 20 * (n - 1),
			build = d.build,
			rent = { rent, rent * 3 + 8, rent * 6 + 12, rent * 10 + 20 },
		})
	end
	for side, corner in { "launch", "jail", "lounge", "breach" } do
		local a, b = side * 2 - 1, side * 2
		event(corner)
		site(a, 1)
		site(b, 1)
		event(if side % 2 == 1 then "chance" else "cache")
		if mode == "Long" then
			site(8 + side, 1)
			site(8 + side, 2)
			event(if side % 2 == 1 then "cache" else "chance")
			site(8 + side, 3)
		end
		site(a, 2)
		event(if side % 2 == 1 then "levy" else "grant")
		site(b, 2)
		site(b, 3)
	end
	return tiles
end

Board.decks = {
	chance = {
		{ text = "Ride a gravity slingshot. Advance four sectors.", move = 4 },
		{ text = "Missed a beacon. Drift back two sectors.", move = -2 },
		{ text = "Sell a rare impact sample. Collect 120 cr.", cash = 120 },
		{ text = "Repair a punctured suit. Pay 65 cr.", cash = -65 },
		{ text = "Test a prototype hopper. Advance one sector.", move = 1 },
		{ text = "Medical clearance. Keep a release pass.", pass = true },
	},
	cache = {
		{ text = "Your ice shipment arrived early. Collect 95 cr.", cash = 95 },
		{ text = "Recycle the booster shell. Collect 70 cr.", cash = 70 },
		{ text = "Replace a cracked air filter. Pay 40 cr.", cash = -40 },
		{ text = "Deliver a radio array. Collect 155 cr.", cash = 155 },
		{ text = "Emergency shuttle. Keep a release pass.", pass = true },
		{ text = "Cargo sled overshot its dock. Advance three sectors.", move = 3 },
	},
} :: { [string]: { Card } }
return Board
