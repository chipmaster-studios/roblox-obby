-- Story (ModuleScript) -> put in ReplicatedStorage
-- One beat per level, shown when you reach that level's checkpoint.
-- Arc: a lone runner climbs through neon districts to face The Chipmaster.

return {
	Beats = {
		"The city's lights flicker. Somewhere at the top, The Chipmaster is hoarding every spark of power. Time to climb.",
		"The streets hum under your feet. Every step up is a step closer to the tower.",
		"A small figure waves from the plaza fountain. Pixel has been waiting for someone brave enough to try.",
		"Cargo drones drift over the docks. Ride them across, and don't look down.",
		"The air crackles here. Touch the wrong wire and you're back at your last checkpoint.",
		"Volt fixes generators for a living and wants the lights back on as much as you do.",
		"Half these platforms are holograms. The spinning beams are definitely real.",
		"The bridge rebuilds itself every night. Tonight it's missing a few pieces.",
		"Byte cracked the firewall's code and slips into line behind you.",
		"Everything here moves fast, and in the wrong direction. Keep running.",
		"Neon flowers bloom and fade. The ground can't decide where it wants to be.",
		"Glitch steps out of a flickering hedge, grinning. \"Shortcut? No. But I'm coming anyway.\"",
		"The canyon walls glow red. One slip and the city swallows you whole.",
		"The vault's treasure is mostly old coins. You grab a few and keep moving.",
		"Cache has mapped every spire in the city and points the way up. Your squad is complete.",
		"The heat rises. The Chipmaster knows you're coming.",
		"Alarms blare across the mainframe. Every light in the tower turns toward you.",
		"There he is: The Chipmaster, jaw swinging like a vault door. Time your jump.",
	},
	Finale = "You made it into the mouth of the machine. The city's lights are yours again.",

	-- Who joins your squad, and at which stage (in this order)
	Companions = {
		{ Stage = 3, Name = "Pixel" },
		{ Stage = 6, Name = "Volt" },
		{ Stage = 9, Name = "Byte" },
		{ Stage = 12, Name = "Glitch" },
		{ Stage = 15, Name = "Cache" },
	},
}
