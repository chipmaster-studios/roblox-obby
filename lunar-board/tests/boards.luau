--!strict
-- Generate the published board reference from the executable tables.
local Board = require("../ReplicatedStorage/Board")
print("# Lunar Board atlas\n")
print(
	"The circuit runs clockwise from the upper left. Rent columns show the base amount and the amounts for one, two and three habitats. An active set can double the base amount. All prices are in credits.\n"
)
for _, mode in { "Standard", "Long" } do
	local tiles = Board.make(mode)
	print("## " .. mode .. " · " .. #tiles .. " spaces\n")
	print("| # | Space | District | Buy | Build | Rent 0 / 1 / 2 / 3 |")
	print("|---:|---|---|---:|---:|---|")
	for i, t in tiles do
		local fields = if t.price == 0
			then "— | — | — | —"
			else t.district .. " | " .. t.price .. " | " .. t.build .. " | " .. table.concat(
				t.rent,
				" / "
			)
		print("| " .. i .. " | " .. t.name .. " | " .. fields .. " |")
	end
	print("")
end
for _, kind in { "chance", "cache" } do
	print(if kind == "chance" then "## Lunar Chance\n" else "## Cargo Cache\n")
	for _, card in Board.decks[kind] do
		print("- " .. card.text)
	end
	if kind == "chance" then
		print("")
	end
end
