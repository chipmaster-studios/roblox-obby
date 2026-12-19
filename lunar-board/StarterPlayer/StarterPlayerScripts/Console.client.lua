--!strict
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Lunar")
local Command = Shared:WaitForChild("Command") :: RemoteEvent
local Snapshot = Shared:WaitForChild("Snapshot") :: RemoteEvent
local Board = require(Shared:WaitForChild("Board"))
local Rules = require(Shared:WaitForChild("HouseRules"))
local Orbit = require(script.Parent:WaitForChild("Orbit"))
local me = Players.LocalPlayer
local rgb = Color3.fromHex
local ink = "0C172C"
local card = "192D49"
local muted = "B1C6E2"
local white = "F0F7FF"
local mint = "65E9D2"
local gold = "FFCC76"
local pink = "FF9FAD"
local gui = Instance.new("ScreenGui")
gui.Name = "LunarConsole"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.Parent = me:WaitForChild("PlayerGui")

local function round(obj: GuiObject, px: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, px)
	corner.Parent = obj
end
local shell = Instance.new("Frame")
shell.BackgroundColor3 = rgb(ink)
shell.BorderSizePixel = 0
shell.Parent = gui
round(shell, 18)
local edge = Instance.new("UIStroke")
edge.Color = rgb("344E71")
edge.Thickness = 1.4
edge.Parent = shell
local scale = Instance.new("UIScale")
scale.Parent = shell
local function label(parent: Instance, name: string, size: number, color: string, bold: boolean): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = name
	textLabel.BackgroundTransparency = 1
	textLabel.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	textLabel.TextSize = size
	textLabel.TextColor3 = rgb(color)
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.TextWrapped = true
	textLabel.Text = name
	textLabel.Parent = parent
	return textLabel
end
local title = label(shell, "LUNAR  /  BOARD", 21, white, true)
title.Position = UDim2.fromOffset(18, 9)
title.Size = UDim2.fromOffset(221, 36)
local timer = label(shell, "", 13, mint, true)
timer.Size = UDim2.fromOffset(124, 32)
timer.Position = UDim2.fromOffset(238, 10)
timer.TextXAlignment = Enum.TextXAlignment.Right
local body = Instance.new("ScrollingFrame")
body.Name = "Controls"
body.Position = UDim2.fromOffset(16, 50)
body.Size = UDim2.new(1, -26, 1, -61)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.ScrollBarThickness = 4
body.ScrollBarImageColor3 = rgb("526F97")
body.CanvasSize = UDim2.new()
body.Parent = shell

local function resize()
	local screen = gui.AbsoluteSize
	local w, h = screen.X, screen.Y
	local compact = w < h * 1.12
	local factor = if compact
		then math.min(1, (w - 20) / 380)
		else math.clamp(math.min(w / 1060, h / 690), 0.68, 1.12)
	scale.Scale = math.max(factor, 0.1)
	local width = 380 * factor
	local height = if compact then h * 0.54 else h - 24
	local left = if compact then (w - width) / 2 else w - width - 12
	local top = if compact then h - height - 8 else 12
	shell.Position = UDim2.fromOffset(left, top)
	shell.Size = UDim2.fromOffset(380, height / factor)
	local space = if compact then Vector2.new(w, top) else Vector2.new(left, h)
	Orbit.frame(gui.AbsolutePosition + space / 2, space)
end
resize()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(resize)

local packet: any = nil
local tiles: { any } = {}
local scene = ""
local tab = "Turn"
local selected = 0
local y = 0
local mine = 0
local draft = { target = 0, pay = 0, ask = 0, give = 0, want = 0 }
local render: () -> ()
local function go(nextTab: string)
	tab = nextTab
	body.CanvasPosition = Vector2.zero
	render()
end
local function send(kind: string, fields: any?)
	local a = fields or {}
	a.kind = kind
	Command:FireServer(if packet then packet.serial else -1, a)
end
local function line(value: string, h: number, color: string?, size: number?, bold: boolean?)
	local l = label(body, value, size or 14, color or muted, bold == true)
	l.Size = UDim2.fromOffset(344, h)
	l.Position = UDim2.fromOffset(2, y)
	y += h + 5
end
type Choice = { text: string, action: () -> (), color: string? }
local function choice(value: string, action: () -> (), color: string?): Choice
	return { text = value, action = action, color = color }
end
local function row(items: { Choice }, height: number?)
	local h = height or 39
	local w = (348 - (#items - 1) * 6) / #items
	for i, item in items do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(w, h)
		b.Position = UDim2.fromOffset((i - 1) * (w + 6), y)
		b.BackgroundColor3 = rgb(item.color or card)
		b.TextColor3 = rgb(if item.color then ink else white)
		b.Font = Enum.Font.GothamBold
		b.TextSize = if #items >= 3 then 13 else 14
		b.TextWrapped = true
		b.Text = item.text
		b.AutoButtonColor = true
		b.Activated:Connect(item.action)
		b.Parent = body
		round(b, 9)
	end
	y += h + 7
end
local function cmd(text: string, k: string, color: string?, tile: number?): Choice
	return choice(text, function()
		send(k, { tile = tile })
	end, color)
end
local function lobby()
	local leader = packet.host == me.UserId
	local long = packet.mode == "Long"
	local names = {}
	for _, person in packet.roster do
		table.insert(names, person.name)
	end
	line("FLIGHT CREW   /   " .. #names .. " OF 4", 18, mint, 12, true)
	line(table.concat(names, "   ·   "), 38, white, 16, true)
	if not packet.ready then
		line("Loading host settings…", 28)
		return
	end
	if leader then
		row({
			choice("Standard   /   32", function()
				send("Mode", { mode = "Standard" })
			end, if not long then mint else nil),
			choice("Long   /   48", function()
				send("Mode", { mode = "Long" })
			end, if long then mint else nil),
		})
	else
		line(packet.mode .. "   /   Host is choosing the rules", 32, white, 16, true)
	end
	line(
		if long
			then "One die. Collect all 32 sites. Cross Launch for 3 purchase permits. No elimination."
			else "Two dice. Buy sites, complete districts and build habitats. Last solvent pilot wins.",
		49
	)
	if leader then
		if packet.resume then
			row({ cmd("Resume saved " .. packet.resume .. " match", "Resume", gold) })
		end
		row({
			cmd(
				if #names == 1 then "Practice with Rover" else "Launch with " .. #names .. " pilots",
				"Start",
				mint
			),
		}, 46)
		if packet.resume then
			line("Starting a new match replaces your save.", 22, gold, 13)
		end
	end
	line("HOUSE RULES    /    " .. string.upper(packet.mode), 22, mint, 12, true)
	for _, spec in Rules.labels do
		local key = spec[1]
		local enabled = packet.rules[key]
		if leader then
			row({
				choice((if enabled then "[ x ]    " else "[    ]    ") .. spec[2], function()
					send("Toggle", { key = key })
				end, if enabled then "A9DCD9" else nil),
			}, 34)
		else
			line((if enabled then "ON    " else "OFF   ") .. spec[2], 27, if enabled then mint else muted)
		end
	end
	if leader then
		row({ cmd("Restore mode defaults", "Reset") }, 33)
	end
	line(packet.storage .. "   /   First four pilots play. Others observe.", 34, muted, 13)
end

local function siteName(i: number): string
	return if i == 0 then "No site" else tiles[i].name
end
local function deal(s: any)
	local o = s.offer
	line("TRADE REQUEST", 25, gold, 14, true)
	line(
		s.players[s.current].name .. " offers " .. siteName(o.give) .. " + " .. o.pay .. " cr",
		43,
		white,
		16,
		true
	)
	line("For " .. s.players[o.target].name .. "'s " .. siteName(o.want) .. " + " .. o.ask .. " cr", 42)
	if o.target == mine then
		row({ cmd("Accept", "Accept", mint), cmd("Decline", "Decline") })
	elseif mine == s.current then
		row({ cmd("Withdraw offer", "Cancel") })
	end
end
local function turn(s: any)
	local p = s.players[s.current]
	local t = tiles[p.pos]
	local active = mine == s.current
	local dice = if #s.dice > 0 then "   /   " .. table.concat(s.dice, " + ") else ""
	line((if active then "YOUR TURN" else p.name .. "'s turn") .. dice, 26, mint, 16, true)
	line(t.name, 32, white, 24, true)
	if t.price > 0 then
		local lot = s.lots[p.pos]
		line(
			t.district
				.. "   /   "
				.. (if lot.owner == 0 then t.price .. " cr" else s.players[lot.owner].name)
				.. "   /   Rent "
				.. table.concat(t.rent, " · "),
			32,
			t.color,
			13
		)
	end
	if p.jail > 0 then
		line("Quarantine   /   " .. p.jail .. " turns left   /   " .. p.passes .. " passes", 28, gold)
	end
	if active then
		if s.phase == "roll" then
			if p.jail > 0 then
				local fee = if s.rules.freeRelease
					then "Free release"
					elseif p.passes > 0 then "Use pass"
					else "Release  ·  60 cr"
				row({
					cmd(fee, "Release"),
					cmd(if s.mode == "Long" then "Roll a six" else "Roll doubles", "Roll", mint),
				})
			else
				row({ cmd(if s.mode == "Long" then "Roll one die" else "Roll dice", "Roll", mint) }, 47)
			end
		elseif s.phase == "buy" then
			row({ cmd("Buy   /   " .. t.price .. " cr", "Buy", mint), cmd("Pass & end", "End") }, 45)
		elseif s.phase == "end" then
			row({ cmd("End turn", "End", mint) }, 45)
		elseif s.phase == "debt" then
			row({
				choice("Raise funds", function()
					selected = 0
					go("Sites")
				end, mint),
				choice("Bankruptcy", function()
					go("Confirm")
				end, pink),
			})
		end
	end
	line("MISSION LOG", 22, muted, 12, true)
	for i = 1, math.min(3, #s.log) do
		line(s.log[i], 36, if i == 1 then white else muted, 14, i == 1)
	end
	if s.mode == "Long" then
		line("Launch   +480 cr and 3 permits. One premium purchase per turn under Sites.", 47, gold)
		if s.priority > 0 then
			line("Priority   /   " .. s.players[s.priority].name, 26, mint)
		end
	else
		line("Launch   +180 cr. Station upkeep starts in round 21.", 36, muted, 13)
	end
end
local function sites(s: any)
	if selected == 0 then
		line("Select a site for rent, loans and construction.", 32)
		for pass = 1, 2 do
			for i, t in tiles do
				local owner = s.lots[i].owner
				if t.price == 0 or ((owner == mine) ~= (pass == 1)) then
					continue
				end
				local mark = if owner == 0
					then t.price .. " cr"
					else "P" .. owner .. (if s.lots[i].pledged
						then "   LOAN"
						else "   H" .. s.lots[i].level)
				row({
					choice(
						string.format("%02d    %s   /   %s    •    %s", i, t.district, t.name, mark),
						function()
							selected = i
							go("Sites")
						end,
						t.color
					),
				}, 36)
			end
		end
		return
	end
	local i = selected
	local t, l = tiles[i], s.lots[i]
	row({ choice("‹   All sites", function()
		selected = 0
		go("Sites")
	end) })
	line(t.name .. "   /   " .. t.district, 32, t.color, 20, true)
	line(
		(if l.owner > 0 then s.players[l.owner].name else "Unclaimed")
			.. "   •   "
			.. t.price
			.. " cr   /   "
			.. l.level
			.. " habitats",
		34,
		white,
		15,
		true
	)
	line("Rent   /   " .. table.concat(t.rent, "   ·   ") .. " cr", 24)
	local cost = t.price * 2
	for j, site in tiles do
		if site.district ~= t.district then
			continue
		end
		local lot = s.lots[j]
		cost += site.build * lot.level
		line(
			site.name
				.. "    /    "
				.. (if lot.owner > 0 then "P" .. lot.owner else "Open")
				.. "    /    "
				.. (if lot.pledged then "Mortgaged" else "H" .. lot.level),
			21,
			muted,
			13
		)
	end
	if mine ~= s.current then
		return
	end
	local loan = math.floor(t.price / 2)
	if l.owner == mine then
		row({
			cmd("Build  −" .. t.build, "Build", mint, i),
			cmd("Sell  +" .. math.floor(t.build / 2), "Sell", nil, i),
		})
		if l.pledged then
			row({
				cmd(
					"Recover   /   "
						.. (loan + (if s.rules.cheapRecovery then 0 else math.ceil(loan / 10)))
						.. " cr",
					"Recover",
					gold,
					i
				),
			})
		else
			row({ cmd("Mortgage   /   +" .. loan .. " cr", "Mortgage", nil, i) })
		end
		line(
			"Own every site in a district and clear its loans to build. Sell all its habitats before mortgaging.",
			56
		)
	elseif s.mode == "Long" then
		row({ cmd("Acquire   /   " .. cost .. " cr + 1 permit", "Acquire", gold, i) })
		line(
			"Pays the owner for all habitats in this district and removes those habitats. One acquisition per turn.",
			62
		)
	end
end
local function trade(s: any)
	if mine ~= s.current or s.phase == "debt" then
		line("Make an offer on your turn while solvent.", 42)
		return
	end
	local function nextPartner()
		repeat
			draft.target = draft.target % #s.players + 1
		until draft.target ~= mine and not s.players[draft.target].out
		draft.want = 0
	end
	if draft.target == 0 or draft.target == mine or s.players[draft.target].out then
		nextPartner()
	end
	local target = draft.target
	row({
		choice("To   /   " .. s.players[target].name .. "    ›", function()
			nextPartner()
			render()
		end, gold),
	})
	if s.players[target].bot then
		line("Rover declines trade offers in practice.", 30, gold)
	end
	local function terms(give: boolean)
		local owner = if give then mine else target
		local i = if give then draft.give else draft.want
		local credits = if give then draft.pay else draft.ask
		line(if give then "YOU OFFER" else "YOU REQUEST", 22, mint, 12, true)
		row({
			choice(siteName(i) .. "   ›", function()
				repeat
					i = (i + 1) % (#tiles + 1)
				until i == 0 or (s.lots[i].owner == owner and not s.lots[i].pledged)
				if give then
					draft.give = i
				else
					draft.want = i
				end
				render()
			end),
		})
		local function change(amount: number)
			local value = math.clamp(credits + amount, 0, math.max(0, s.players[owner].cash))
			if give then
				draft.pay = value
			else
				draft.ask = value
			end
			render()
		end
		row({
			choice("−25", function()
				change(-25)
			end),
			choice(credits .. " cr", function()
				change(-credits)
			end),
			choice("+25", function()
				change(25)
			end),
			choice("+100", function()
				change(100)
			end),
		})
	end
	terms(true)
	terms(false)
	row({ choice("Send offer", function()
		send("Offer", { offer = draft })
	end, mint) })
	line("Tap a site to cycle. Include at least one site. Clear loans and sell district habitats first.", 49)
end
local function info(s: any)
	line("ROUND " .. s.round .. "   /   LOUNGE POT " .. s.pot .. " cr", 26, mint, 14, true)
	line(
		if s.mode == "Standard"
			then "Last solvent pilot wins. After round 20, upkeep rises by 15 cr per round to 450 cr."
			else "Own all 32 sites. From round 61 the leading owner gets 40 rounds of exclusive acquisition rights, +850 cr and a permit each turn. Priority then rotates.",
		84
	)
	for _, spec in Rules.labels do
		local on = s.rules[spec[1]]
		line((if on then "ON    " else "OFF   ") .. spec[2], 23, if on then mint else muted)
	end
	line("HOST SAVE   /   " .. packet.storage, 24, gold, 13, true)
	if me.UserId == s.players[1].id then
		row({ cmd("Save checkpoint", "Save") })
	end
	for _, msg in s.log do
		line(msg, 36)
	end
end

render = function()
	local scroll = body.CanvasPosition
	body:ClearAllChildren()
	y = 0
	if not packet then
		line("Connecting to flight control…", 40)
		return
	end
	local s = packet.state
	if packet.error then
		line(packet.error, 41, pink, 14, true)
		scroll = Vector2.zero
	end
	if not s then
		lobby()
	else
		line(
			string.upper(s.mode)
				.. "  /  ROUND "
				.. s.round
				.. (if mine == 0 then "    •    OBSERVING" else "    •    YOU ARE P" .. mine),
			20,
			muted,
			12,
			true
		)
		for n, p in s.players do
			local credits = if p.out then "OUT" else p.cash .. " cr"
			local suffix = if s.mode == "Long"
				then "   /   " .. p.permits .. " permits"
				elseif p.jail > 0 then "   /   Q"
				else ""
			line(
				(if n == s.current then "› " else "  ")
					.. "P"
					.. n
					.. "  "
					.. p.name
					.. "    "
					.. credits
					.. suffix,
				23,
				Orbit.pilots[n],
				14,
				n == s.current
			)
		end
		y += 5
		if s.winner > 0 then
			line("MISSION COMPLETE", 26, mint, 14, true)
			line(s.players[s.winner].name .. " wins!", 60, white, 24, true)
			if packet.host == me.UserId then
				row({ cmd("Return to lobby", "Lobby", mint) })
			end
		elseif s.offer then
			deal(s)
		elseif tab == "Confirm" then
			line("Forfeit your sites and leave this match?", 52, pink, 17, true)
			row({
				cmd("Declare bankruptcy", "Bankrupt", pink),
				choice("Go back", function()
					go("Turn")
				end),
			})
		else
			local buttons: { Choice } = {}
			for _, key in { "Turn", "Sites", "Trade", "Info" } do
				table.insert(
					buttons,
					choice(key, function()
						selected = 0
						go(key)
					end, if key == tab then mint else nil)
				)
			end
			row(buttons, 34)
			if tab == "Turn" then
				turn(s)
			elseif tab == "Sites" then
				sites(s)
			elseif tab == "Trade" then
				trade(s)
			else
				info(s)
			end
		end
	end
	body.CanvasSize = UDim2.fromOffset(0, y + 5)
	body.CanvasPosition = scroll
end
Snapshot.OnClientEvent:Connect(function(nextPacket: any)
	local s = nextPacket.state
	local key = nextPacket.mode .. (if s then "match" else "lobby")
	local old = if packet then packet.state else nil
	if key ~= scene then
		scene = key
		tiles = Board.make(nextPacket.mode)
		Orbit.build(tiles)
	end
	if
		not old
		or not s
		or old.turn ~= s.turn
		or (old.offer ~= nil) ~= (s.offer ~= nil)
		or (old.phase == "debt" and s.phase ~= "debt")
	then
		tab = "Turn"
		selected = 0
		draft = { target = 0, pay = 0, ask = 0, give = 0, want = 0 }
		body.CanvasPosition = Vector2.zero
	end
	packet = nextPacket
	mine = 0
	if s then
		for n, p in s.players do
			if p.id == me.UserId then
				mine = n
			end
		end
		Orbit.update(s, tiles)
	end
	render()
end)
render()
send("Sync")
while gui.Parent do
	if not packet then
		send("Sync")
	elseif packet.state and packet.state.winner == 0 then
		timer.Text = math.max(0, math.ceil(packet.deadline - workspace:GetServerTimeNow())) .. " s"
	else
		timer.Text = packet.mode
	end
	task.wait(1)
end
