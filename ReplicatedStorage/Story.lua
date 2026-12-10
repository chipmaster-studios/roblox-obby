-- Story (ModuleScript) -> put in ReplicatedStorage
-- One short line per tower, shown only when you reach that tower's start.

return {
	Towers = {
		"Floor 1: Factory. The Chipmaster has stolen the city's light, so start climbing.",
		"Floor 1: Server Room. The tower fights back now, so time every jump.",
		"Floor 1: Core. One mistake here sends you back to the start of this section.",
	},
	Boss = "The Chipmaster's mouth is shut tight. Reach the last tile and it opens.",
	Finale = "You made it into the mouth of the machine. The city's lights are yours again.",

	-- Companions stand at tower starts as rewards. Tower 4 = the boss arena.
	Companions = {
		{ Tower = 2, Name = "Pixel" },
		{ Tower = 2, Name = "Volt" },
		{ Tower = 3, Name = "Byte" },
		{ Tower = 3, Name = "Glitch" },
		{ Tower = 4, Name = "Cache" },
	},
}
