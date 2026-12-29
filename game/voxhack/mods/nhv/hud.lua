-- HUD: status line, message log and the overhead pixel map.

local U = nhv.util
local nh = nhv.nh
local hud = {
	ids = {},
	messages = {},   -- {text=, t=}
	big_map = false,
	last_map_png = nil,
}
nhv.hud = hud

local MSG_LINES = 6
local MSG_TTL = 12 -- seconds a message stays visible

-- pixel map colours (RGBA bytes)
local COL = {
	unknown = {0, 0, 0, 150},
	floor = {70, 70, 80, 255},
	corridor = {55, 55, 60, 255},
	wall = {150, 150, 160, 255},
	door = {150, 100, 40, 255},
	water = {40, 80, 220, 255},
	lava = {230, 70, 20, 255},
	stairs = {255, 255, 0, 255},
	feature = {0, 200, 200, 255},
	trap = {255, 0, 255, 255},
	object = {60, 200, 60, 255},
	boulder = {200, 200, 200, 255},
	hole = {120, 0, 120, 255},
	monster = {255, 40, 40, 255},
	pet = {255, 110, 210, 255},      -- (pink, as the hearts they give off)
	peaceful = {255, 175, 0, 255},  -- (amber: not out to get you)
	hero = {255, 255, 255, 255},
}

local sleep_shown = nil -- (the helpless overlay shown: "asleep", "frozen")

-- (the squares of the peaceful monsters and pets you see: map_png)
local peaceful_at, pet_at = {}, {}

local function color_for(map, i)
	local gi = nhv.glyph_info(map.glyph[i])
	local k = gi.kind
	if pet_at[i] then
		return COL.pet
	elseif peaceful_at[i] and (k == "mon" or k == "detected" or k == "ridden") then
		return COL.peaceful
	elseif k == "mon" or k == "detected" or k == "ridden" or k == "invis" or k == "warning" then
		return COL.monster
	elseif k == "pet" then
		return COL.pet
	elseif k == "obj" or k == "body" or k == "statue" then
		if core.nh_obj_name(gi.index) == "boulder" then
			return COL.boulder
		end
		return COL.object
	elseif k == "cmap" then
		local n = nhv.cmap_name(gi.index)
		if n == "S_stone" or n == "S_unexplored" then
			return COL.unknown
		elseif n:match("wall") or n:match("corn") or n == "S_tree" or n == "S_bars" then
			return COL.wall
		elseif n:match("door") or n:match("dbridge") then
			return COL.door
		elseif n:match("stair") or n:match("ladder") then
			return COL.stairs
		elseif n == "S_pool" or n == "S_water" then
			return COL.water
		elseif n == "S_lava" or n == "S_lavawall" then
			return COL.lava
		elseif n == "S_hole" or n == "S_trap_door" or n == "S_pit" or n == "S_spiked_pit" then
			return COL.hole
		elseif gi.sym == 94 then
			return COL.trap
		elseif n == "S_corr" or n == "S_litcorr" or n == "S_engrcorr" then
			return COL.corridor
		elseif n == "S_altar" or n == "S_fountain" or n == "S_throne" or n == "S_sink"
				or n == "S_grave" then
			return COL.feature
		elseif n == "S_room" or n == "S_darkroom" or n == "S_engroom" or n == "S_ndoor"
				or n == "S_ice" then
			return COL.floor
		end
		return COL.floor
	end
	return COL.unknown
end

-- the boulders rolling where you can see them (missiles.lua): square -> roll
local function rolling_seen(map)
	local out = {}
	for i, r in pairs(nhv.missiles and nhv.missiles.rolling() or {}) do
		if U.has(map.flags[i] or 0, U.LOC_CANSEE) then
			out[i] = r
		end
	end
	return out
end
hud.rolling_seen = rolling_seen

local function map_png(snap)
	local map, h = snap.map, snap.hero
	local data = {}
	local rolling = rolling_seen(map)
	-- (monsters shown by their side: pets pink, the peaceful amber, the
	-- rest red - NetHack's monster list says which)
	peaceful_at, pet_at = {}, {}
	for _, m in ipairs(snap.monsters or {}) do
		if m.x and m.y and U.in_map(m.x, m.y) then
			if U.has(m.flags or 0, U.MON_PET) then
				pet_at[U.idx(m.x, m.y)] = true
			elseif U.has(m.flags or 0, U.MON_PEACEFUL) then
				peaceful_at[U.idx(m.x, m.y)] = true
			end
		end
	end
	-- (worms' bodies NetHack doesn't know of - a purple worm's: worms.lua)
	local bodies = nhv.worms and nhv.worms.squares or {}
	for y = 0, U.ROWNO - 1 do
		for x = 0, U.COLNO - 1 do
			local c
			if x == h.x and y == h.y then
				c = COL.hero
			elseif rolling[U.idx(x, y)] then
				c = COL.boulder
			elseif bodies[U.idx(x, y)] then
				c = COL[bodies[U.idx(x, y)].side]
			elseif x == 0 then
				c = COL.unknown
			else
				c = color_for(map, U.idx(x, y))
			end
			data[#data + 1] = string.char(c[1], c[2], c[3], c[4])
		end
	end
	local png = core.encode_png(U.COLNO, U.ROWNO, table.concat(data))
	return "[png:" .. core.encode_base64(png)
end

local HUNGER = {[0] = "", "", "Hungry", "Weak", "Fainting", "Fainted", "Starved"}
local ENCUMBRANCE = {[0] = "", "Burdened", "Stressed", "Strained", "Overtaxed", "Overloaded"}

-- How bad each condition on the status line is: its colour, and how hard
-- it shakes (pixels, at box scale 1). 4: it kills you soon; 3: it's
-- dangerous; 2: it gets in your way; 1: a nuisance; 0: not a trouble at all
-- (levitating, flying, riding).
local SEVERITY = {
	[4] = {color = 0xFF3030, shake = 3},
	[3] = {color = 0xFF8C1A, shake = 2},
	[2] = {color = 0xFFD640, shake = 1},
	[1] = {color = 0xE8DDA8, shake = 0},
	[0] = {color = 0x90D0FF, shake = 0},
}
local HUNGER_SEVERITY = {[2] = 1, [3] = 3, [4] = 4, [5] = 4, [6] = 4}
local ENCUMBRANCE_SEVERITY = {1, 2, 3, 3, 3}

-- the stats, in the side bars' lines (sidebars.lua), in columns across
-- the bar: a list of the lines
local function stat_lines(h, g)
	local str = h.str > 18 and (h.str <= 118 and ("18/" .. (h.str - 18)) or tostring(h.str - 100)) or tostring(h.str)
	local n, columns = nhv.sidebars.stat_chars(g), nhv.sidebars.columns
	return {
		columns({"St:" .. str, "Dx:" .. h.dex, "Co:" .. h.con}, n),
		columns({"In:" .. h.int, "Wi:" .. h.wis, "Ch:" .. h.cha}, n),
		columns({h.align or "", "", "T:" .. h.moves}, n),
	}
end

-- the status line: its numbers, and its conditions ({text=, severity=},
-- worst first)
local function status_text(h)
	local conds = {}
	local function add(on, txt, severity)
		if on then
			conds[#conds + 1] = {text = txt, severity = severity, n = #conds}
		end
	end
	local f, c = h.flags, h.conds or 0
	add(U.has(c, U.COND.STONE), "Stone", 4)
	add(U.has(c, U.COND.SLIME), "Slime", 4)
	add(U.has(c, U.COND.STRANGLED), "Strangled", 4)
	add(U.has(c, U.COND.FOODPOIS), "FoodPois", 4)
	add(U.has(c, U.COND.TERMILL), "TermIll", 4)
	add(U.has(c, U.COND.LAVA), "InLava", 4)
	add(HUNGER_SEVERITY[h.hunger] and HUNGER_SEVERITY[h.hunger] >= 4, HUNGER[h.hunger], 4)
	add(U.has(f, U.HERO.STUN), "Stun", 3)
	add(U.has(f, U.HERO.HELD), "Held", 3)
	add(h.hunger == 3, HUNGER[3], 3)
	add(U.has(f, U.HERO.BLIND), "Blind", 2)
	add(U.has(f, U.HERO.CONF), "Conf", 2)
	add(U.has(f, U.HERO.HALLU), "Hallu", 2)
	add(U.has(c, U.COND.LEGS), "Legs", 2)
	add(U.has(c, U.COND.GLIB), "Slippery", 2)
	add(U.has(f, U.HERO.TRAPPED) and not U.has(c, U.COND.LAVA), "Trapped", 2)
	add(h.hunger == 2, HUNGER[2], 1)
	add(U.has(c, U.COND.DEAF), "Deaf", 1)
	local enc = ENCUMBRANCE_SEVERITY[h.encumbrance]
	add(enc, ENCUMBRANCE[h.encumbrance], enc)
	table.sort(conds, function(a, b)
		return a.severity > b.severity or (a.severity == b.severity and a.n < b.n)
	end)
	add(U.has(f, U.HERO.LEVITATE), "Lev", 0)
	add(U.has(f, U.HERO.FLYING), "Fly", 0)
	add(U.has(f, U.HERO.RIDING), "Ride", 0)
	-- (name and title, HP and Pw, level, gold, AC and experience are top
	-- left, hud.info_text)
	return string.format("St:%s Dx:%d Co:%d In:%d Wi:%d Ch:%d   %s   T:%d",
		h.str > 18 and (h.str <= 118 and ("18/" .. (h.str - 18)) or tostring(h.str - 100)) or tostring(h.str),
		h.dex, h.con, h.int, h.wis, h.cha, h.align, h.moves), conds
end

-- The conditions are drawn each in its own colour, and shaking, as HUD
-- texts of their own over the status line: every one of them (and the
-- status line) is the whole line, the rest of it spaces, so in the
-- monospace font each word lands where it would in the one line.
local cond_ids = {}  -- HUD ids, made as they're needed
local cond_shown = {} -- {text=, severity=} drawn by each
local status_above = 90

-- (a condition's place: over the status line, or - the side bars - a line
-- of its own in the ailments' box)
local function cond_base(g, i)
	if g then
		return {x = g.ailments.x + g.inset, y = g.ailments.y + g.inset + g.title + (i - 1) * g.line_h}
	end
	return {x = 0, y = -status_above}
end

local function show_status(player, h)
	local stats, conds = status_text(h)
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	if g then
		-- the side bars: the stats under the bars, the ailments in their box
		-- (a text of its own each, a line apart: one text's lines in the
		-- small font are closer than the bars' lines)
		player:hud_change(hud.ids.status, "text", "")
		nhv.sidebars.set_stats(player, stat_lines(h, g))
		for i = 1, math.max(#conds, #cond_ids) do
			local cd = i <= nhv.sidebars.AILMENT_LINES and conds[i] or nil
			if cd and not cond_ids[i] then
				local base = cond_base(g, i)
				cond_ids[i] = player:hud_add({
					type = "text", position = {x = 0, y = 0}, alignment = {x = 1, y = 1},
					offset = base, number = 0xFFFFFF, text = "", style = hud.status_style(),
					size = hud.status_size(),
				})
			end
			if cond_ids[i] then
				local text = cd and cd.text or ""
				local was = cond_shown[i]
				if not was or was.text ~= text or was.severity ~= (cd and cd.severity) then
					player:hud_change(cond_ids[i], "text", text)
					if cd then
						player:hud_change(cond_ids[i], "number", SEVERITY[cd.severity].color)
					end
					cond_shown[i] = {text = text, severity = cd and cd.severity, base = cond_base(g, i)}
				end
			end
		end
		return
	end
	local words = {stats}
	for _, cd in ipairs(conds) do
		words[#words + 1] = cd.text
	end
	local line = table.concat(words, "   ", 1, math.min(2, #words))
		.. (#words > 2 and " " .. table.concat(words, " ", 3) or "")
	local function only(from, len)
		return (" "):rep(from - 1) .. line:sub(from, from + len - 1) .. (" "):rep(#line - from - len + 1)
	end
	player:hud_change(hud.ids.status, "text", only(1, #stats))
	local at = #stats + 4
	for i = 1, math.max(#conds, #cond_ids) do
		local cd = conds[i]
		if cd and not cond_ids[i] then
			cond_ids[i] = player:hud_add({
				type = "text", position = {x = 0.5, y = 1}, alignment = {x = 0, y = -1},
				offset = {x = 0, y = -status_above}, number = 0xFFFFFF, text = "",
				style = hud.status_style(),
			})
		end
		local text = cd and only(at, #cd.text) or ""
		if cond_ids[i] then
			local was = cond_shown[i]
			if not was or was.text ~= text or was.severity ~= (cd and cd.severity) then
				player:hud_change(cond_ids[i], "text", text)
				if cd then
					player:hud_change(cond_ids[i], "number", SEVERITY[cd.severity].color)
				end
				cond_shown[i] = {text = text, severity = cd and cd.severity, base = cond_base(nil, i)}
			end
		end
		if cd then
			at = at + #cd.text + 1
		end
	end
end

-- each frame or so: the conditions shake, the worse the harder
local shake_t = 0
local function shake_conditions(player, dtime)
	shake_t = shake_t + dtime
	if shake_t < 1 / 30 then
		return
	end
	shake_t = 0
	local k = nhv.theme and nhv.theme.box_scale() or 1
	for i, id in ipairs(cond_ids) do
		local cd = cond_shown[i]
		local amp = cd and cd.severity and SEVERITY[cd.severity].shake or 0
		local x, y = 0, 0
		if amp > 0 then
			x = math.floor((math.random() * 2 - 1) * amp * k + 0.5)
			y = math.floor((math.random() * 2 - 1) * amp * k + 0.5)
		end
		if cd and (amp > 0 or cd.still ~= true) then
			cd.still = amp == 0
			local base = cd.base or {x = 0, y = -status_above}
			player:hud_change(id, "offset", {x = base.x + x, y = base.y + y})
		end
	end
end

-- under the bars, top left: the numbers you check most (the level is under
-- the corner map: hud.level_text) (also: the text before the gold, and the
-- gold, for its flash)
function hud.info_text(h)
	local before = ""
	local gold = ("$:%d"):format(h.gold or 0)
	-- (the side bars: in the stats' columns under it)
	local g = nhv.sidebars and nhv.sidebars.geometry(nhv.player.get())
	if g then
		local n = nhv.sidebars.stat_chars(g)
		local ac, xl = ("AC:%d"):format(h.ac or 0), ("XL:%d/%d"):format(h.xlvl or 0, h.xp or 0)
		local text = nhv.sidebars.columns({gold, ac, xl}, n)
		if #text > n then -- (no room for the points: the level alone)
			text = nhv.sidebars.columns({gold, ac, ("XL:%d"):format(h.xlvl or 0)}, n)
		end
		return text, before, gold
	end
	return before .. gold .. ("   AC:%d   XL:%d/%d"):format(h.ac or 0, h.xlvl or 0, h.xp or 0),
		before, gold
end

local msg_shown

-- The things on your square, listed down the left side while you stand
-- there (instead of NetHack's "Things that are here:" window, which ui.lua
-- leaves out). Hidden under the inventory and other menus.
local HERE_MAX = 12
local KEY_LIT = 0xFFD040 -- (a key's hint: F, Q)
hud.KEY_OFF = 0xFF505058 -- (a key's hint while it would do nothing: the side bars)
local here_shown
local invoke_shown
local fade_shown = nil -- (the fade layer's texture now)
local function update_here(player, snap)
	if not hud.ids.here then
		return
	end
	local h = snap and snap.hero
	local covered = nhv.screens.any_modal() or nhv.screens.chat_open() or (nhv.title and nhv.title.open)
		or hud.big_map
	local lines = {}
	-- (in the side bars: in their box, as many as fit, cut to its width)
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	local most = g and math.max(1, g.here_max - 1) or HERE_MAX
	if h and h.x and not covered and not U.has(h.flags, U.HERO.SWALLOWED) then
		local items = nhv.mobs.floor_items(h.x, h.y)
		if #items > 0 then
			lines[1] = U.has(h.flags, U.HERO.BLIND) and "Things that you feel here:"
				or "Things that are here:"
			for k, o in ipairs(items) do
				if k > most then
					lines[#lines + 1] = ("  ...and %d more"):format(#items - most)
					break
				end
				lines[#lines + 1] = "  " .. o.name
			end
			if g then
				-- (the box has its name: "On the ground")
				table.remove(lines, 1)
				for k, line in ipairs(lines) do
					if #line > g.box_chars then
						lines[k] = line:sub(1, g.box_chars - 2) .. ".."
					end
				end
			end
		end
	end
	local text = table.concat(lines, "\n")
	-- (the side bars show the keys always - grey while they'd do nothing)
	local always = g ~= nil
	if text ~= here_shown then
		here_shown = text
		player:hud_change(hud.ids.here, "text", text)
		player:hud_change(hud.ids.here_shadow, "text", text)
		-- (and the key to pick it up, under the list)
		local key = (text ~= "" or always) and "F  Pick up" or ""
		player:hud_change(hud.ids.here_key, "text", key)
		player:hud_change(hud.ids.here_key_shadow, "text", key)
		player:hud_change(hud.ids.here_key, "number", text ~= "" and KEY_LIT or hud.KEY_OFF)
	end
	-- (and what Q does under it: your form's special ability, or invoking
	-- what you wield, while there is one)
	local q = h and not covered and (nhv.actions.monster_ability()
		or (nhv.actions.invokable() and "Invoke"))
	local inv = q and "Q  " .. q or (always and "Q  Invoke") or ""
	if inv .. tostring(q) ~= invoke_shown then
		invoke_shown = inv .. tostring(q)
		player:hud_change(hud.ids.invoke_key, "text", inv)
		player:hud_change(hud.ids.invoke_key_shadow, "text", inv)
		player:hud_change(hud.ids.invoke_key, "number", q and KEY_LIT or hud.KEY_OFF)
	end
end

-- The fonts of the status line (columns: monospace) and the messages. In
-- retro mode Luanti's "mono" font is the small one, for the messages
-- (theme.small_messages); the status line is in the retro font then, as
-- monospace as it.
local MONO = 4 -- (HUD text style: Luanti's mono font)
function hud.status_style()
	if nhv.sidebars and nhv.sidebars.on() then
		return nhv.sidebars.text_style() -- (the side bars' words)
	end
	return nhv.theme.small_messages() and 0 or MONO
end
-- (and its size: the side bars' own)
function hud.status_size()
	if nhv.sidebars and nhv.sidebars.on() then
		return nhv.sidebars.text_size()
	end
	return {x = 0, y = 0}
end
function hud.message_style()
	return nhv.theme.small_messages() and MONO or 0
end
function hud.text_styles(player)
	if hud.ids.msg then
		player:hud_change(hud.ids.msg, "style", hud.message_style())
	end
	if hud.ids.status then
		player:hud_change(hud.ids.status, "style", hud.status_style())
		player:hud_change(hud.ids.status, "size", hud.status_size())
	end
	for _, id in pairs(cond_ids) do
		player:hud_change(id, "style", hud.status_style())
		player:hud_change(id, "size", hud.status_size())
	end
end

-- (text cut into lines of at most width characters, at the spaces)
local function wrap(text, width)
	local lines, line = {}, ""
	for word in text:gmatch("%S+") do
		if line ~= "" and #line + 1 + #word > width then
			lines[#lines + 1] = line
			line = word
		else
			line = line == "" and word or line .. " " .. word
		end
	end
	if line ~= "" then
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end

local function update_messages(player)
	local now = core.get_us_time() / 1e6
	-- (while a prompt is up the messages stay: they're often what it's
	-- about, e.g. the hint of what a scroll did when you're asked to name it)
	if nhv.ui.open or nhv.screens.any_modal() then
		for _, m in ipairs(hud.messages) do
			m.t = math.max(m.t, now - MSG_TTL + 2)
		end
	end
	while #hud.messages > 0 and now - hud.messages[1].t > MSG_TTL do
		table.remove(hud.messages, 1)
	end
	local lines = {}
	-- (above NetHack's questions only: not over other menus - the pause
	-- menu, the inventory, Options -, the title screen or the guide; the
	-- chat console shows the whole log meanwhile)
	local covered = nhv.screens.chat_open() or (nhv.guide and nhv.guide.open)
		or (nhv.title and nhv.title.open) or (nhv.screens.any_modal() and not nhv.ui.open)
	if not covered then
		-- (with the side bars: wrapped to the view between them)
		local most = nhv.sidebars and nhv.sidebars.view_chars(player)
		most = most and math.max(20, most)
		for _, m in ipairs(hud.messages) do
			lines[#lines + 1] = most and wrap(m.text, most) or m.text
		end
	end
	local text = table.concat(lines, "\n")
	if text ~= msg_shown then
		msg_shown = text
		player:hud_change(hud.ids.msg, "text", text)
	end
end

-- (where the message lines start - set as the HUD's laid out - and end,
-- from the top of the screen: what goes under them, the artifact's name
-- in its cutscene - cutscene.lua)
hud.msg_y = 60
function hud.messages_bottom()
	local n = 0
	if msg_shown and msg_shown ~= "" then
		n = select(2, msg_shown:gsub("\n", "")) + 1
	end
	return hud.msg_y + n * nhv.sidebars.text_metrics()
end

-- A blow - an attack, a kick - that took no time: NetHack gave a fast hero
-- an extra move (clock.lua). The turn counter flashes light blue, three
-- times, quickly: the same line over it, all but "T:<n>" blanked (the
-- fonts' letters are all one width, so it lines up) - the side bars' stats
-- line it's on, or the status line.
local TURN_FLASH = 0x90D8FF
local turn_flash = nil -- {id, of (the HUD element it's over)}
local turn_seq = 0
function hud.extra_move()
	local player = nhv.player.get()
	if not player then
		return
	end
	local of, line
	if nhv.sidebars and nhv.sidebars.geometry(player) then
		of, line = nhv.sidebars.turns_line()
	else
		of = hud.ids.status
		local def = of and player:hud_get(of)
		line = def and def.text
	end
	local from, to
	if line then
		from, to = line:find("T:%d+")
	end
	if not (of and from) then
		return
	end
	-- (made again over it each time: where it is now, as it's drawn now)
	if turn_flash then
		player:hud_remove(turn_flash.id)
	end
	local def = table.copy(player:hud_get(of))
	def.number, def.text, def.z_index = TURN_FLASH, "", (def.z_index or 0) + 1
	turn_flash = {id = player:hud_add(def), of = of}
	local text = (" "):rep(from - 1) .. line:sub(from, to) .. (" "):rep(#line - to)
	turn_seq = turn_seq + 1
	local mine = turn_seq
	local function set(on)
		if mine == turn_seq and turn_flash and player:is_player() then
			player:hud_change(turn_flash.id, "text", on and text or "")
		end
	end
	for i = 0, 5 do
		core.after(i * 0.07, set, i % 2 == 0)
	end
end

-- Inscriptions on the floor (engravings, graffiti, headstones...) are shown
-- low in the middle of the screen in gold, not with the messages (NetHack's
-- "Something is written here in the dust." line before them still is).
-- They stay until you step off the square (or a while has passed), and
-- still go to the message log (T).
local INSCR_TTL = 15
local inscr = nil -- {square = "x,y", t = seconds} while one is shown

local function hero_square()
	local h = nh.snap and nh.snap.hero
	return h and h.x and (h.x .. "," .. h.y) or nil
end

local function show_inscription(player, text)
	if not hud.ids.inscr then
		return
	end
	local body = text and wrap(text, 44) or ""
	player:hud_change(hud.ids.inscr, "text", body)
	player:hud_change(hud.ids.inscr_shadow, "text", body)
end

local function clear_inscription(player)
	inscr = nil
	show_inscription(player, nil)
end

-- true if the message was an inscription's words (shown in the middle,
-- not with the messages)
function hud.inscription(text)
	local said = text:match('^You read: "(.*)"[.]?$')
		or text:match('^You feel the words: "(.*)"[.]?$')
	if not said then
		return false
	end
	local player = nhv.player.get()
	if player then
		show_inscription(player, said)
		inscr = {square = hero_square(), t = core.get_us_time() / 1e6}
	end
	return true
end

function hud.message(text)
	if not text or text == "" then
		return
	end
	table.insert(hud.messages, {text = text, t = core.get_us_time() / 1e6})
	while #hud.messages > MSG_LINES do
		table.remove(hud.messages, 1)
	end
	local player = nhv.player.get()
	if player and hud.ids.msg then
		update_messages(player)
	end
	-- every message also goes to the chat log: the chat console (T) shows
	-- them all (the chat itself isn't drawn on screen)
	if player then
		core.chat_send_player(player:get_player_name(), text)
	end
end

-- the big map: its squares the tiles' own 16 pixels times a whole number
-- (32, 48...), as big as the window takes - its width, most of its height
-- - so the tiles are drawn sharp, every pixel the same size, with no gaps
-- between them. A screen too narrow for 16 (retro mode's) has them at 16
-- anyway, the map wider than the screen: it follows you across as you go,
-- and the mouse wheel scrolls it while you stand still (hud.map_scroll -
-- the VoxHack engine moves its pictures there smoothly, every frame:
-- core.nhv_map_scroll, HUD style MAP_SCROLLS); one too small even for
-- that, 8, half a tile. In HUD units (times the HUD's scaling: pixels); and
-- whether it scrolls.
hud.map_scroll = 0 -- (squares the map is moved left: its middle shown off-centre)
local MAP_SCROLLS = 256 -- (HUD style: moved across with the map, by the engine)
-- (HUD style: drawn only while the big map's open - the HUD flag
-- nhv_big_map. Its squares are kept while it's closed, and only the ones
-- that changed sent when it opens again, not all of them each time: they
-- were much of what a demo was)
local BIG_MAP_ONLY = 512

-- one of the big map's squares, hidden already - the map's closed: not to
-- be moved off the screen with the rest of the HUD (showroom.lua,
-- intro_play.lua), all 1600 of them
function hud.hidden_square(player, def)
	return math.floor((def.style or 0) / BIG_MAP_ONLY) % 2 == 1 and not player:hud_get_flags().nhv_big_map
end
local function big_map_scale(player)
	local info = core.get_player_window_information(player:get_player_name())
	if not info or not info.size or not info.real_hud_scaling then
		return 10, false
	end
	local room_w, room_h = info.size.x / U.COLNO, 0.8 * info.size.y / U.ROWNO
	local px, scrolls = nil, false
	if room_w >= 16 and room_h >= 16 then
		px = math.floor(math.min(room_w, room_h) / 16) * 16
	elseif room_h >= 16 then
		px, scrolls = 16, true
	elseif math.min(room_w, room_h) >= 8 then
		px = 8
	else
		px = math.max(2, math.floor(math.min(room_w, room_h)))
	end
	return px / info.real_hud_scaling, scrolls
end

-- how far the map can scroll each way (squares), 0 if it fits
local function scroll_room(player)
	local s, scrolls = big_map_scale(player)
	local info = core.get_player_window_information(player:get_player_name())
	if not scrolls or not info then
		return 0
	end
	local seen = info.size.x / (s * info.real_hud_scaling) -- (squares across the screen)
	return math.max(0, math.floor((U.COLNO - seen) / 2 + 0.5))
end

-- The big map is drawn with the NetHack tiles: one HUD picture per known
-- square, changed only when that square changes. (Not one generated
-- picture of the whole map: the engine keeps every generated texture for
-- good, and a new one on every step would pile up.) The pixel map's
-- element is its dark backdrop meanwhile.
local TILE_PX = 16
local BACKDROP = "[fill:16x16:#000000^[opacity:200"
-- (with the side bars it hides them: there's no 3D view behind them to see)
local BACKDROP_SOLID = "[fill:16x16:#000000"
-- The big map is drawn over the rest of the HUD - the side bars, the
-- hotbar, the wheel (wheel.lua) - its squares from BIG_Z up; a white
-- border round it
local BIG_Z = 200
local BORDER = 2 -- (pixels)
local tiles = {ids = {}, shown = {}, scale = nil}

-- the picture for map square (x, y) as the big map shows it: what you
-- remember there (terrain, a trap, objects) with you or a monster (or pet,
-- or a remembered unseen one) you know is there on top; nil unknown.
-- Sprites with see-through backgrounds (objects, monsters, traps, stairs,
-- fountains, trees...) are drawn over the floor that's under them - the
-- room's (lit or dark) or the corridor's - and over the square's terrain
-- feature, not over black.
local FLOORS = {S_room = true, S_darkroom = true, S_corr = true, S_litcorr = true,
	S_engroom = true, S_engrcorr = true, S_pool = true, S_water = true, S_lava = true,
	S_lavawall = true, S_ice = true, S_air = true, S_cloud = true, S_ndoor = true}
local cmap_ids -- name -> index
local function cmap_tile(name)
	if not cmap_ids then
		cmap_ids = {}
		for k = 0, 255 do
			local n = nhv.cmap_name(k)
			if n ~= "" then
				cmap_ids[n] = k
			end
		end
	end
	local k = cmap_ids[name]
	local t = k and core.nh_cmap_tile and core.nh_cmap_tile(k)
	return t and t >= 0 and t or nil
end

local function floor_under(map, i)
	local typ = map.typ[i]
	local lit = U.has(map.flags[i] or 0, U.LOC_LIT)
	if typ == U.TYP.CORR then
		return cmap_tile(lit and "S_litcorr" or "S_corr")
	end
	return cmap_tile(lit and "S_room" or "S_darkroom")
end

-- a tile's picture on the map: in ASCII mode (ascii.lua) its character,
-- on black, the size of a tile's picture
local function map_texture(tile)
	if nhv.ascii and nhv.ascii.on then
		return ("[fill:%dx%d:#000000^(%s^[resize:%dx%d)"):format(TILE_PX, TILE_PX,
			nhv_tiles.texture(tile), TILE_PX, TILE_PX)
	end
	return nhv_tiles.texture(tile)
end

-- (bare: leave you and the monsters off it - the big map draws them where
-- they really are instead: Options > Map icons)
function hud.square_tex(map, h, x, y, bare, rolling)
	local i = U.idx(x, y)
	local top -- (you, a monster or a boulder rolling)
	if bare then -- luacheck: ignore 542
		-- (nothing on top)
	elseif x == h.x and y == h.y then
		top = h.tile
	elseif rolling and rolling[i] then
		top = rolling[i].tile
	else
		local c = color_for(map, i)
		if (c == COL.monster or c == COL.pet) and (map.tile[i] or -1) >= 0 then
			top = map.tile[i]
		end
	end
	-- (a worm's body: drawn where it really is, worms.lua - not on squares)
	if top and nhv.worms and nhv.worms.covered[i] then
		top = nil
	end
	-- ASCII mode: just the top character, as on NetHack's own screen
	if nhv.ascii and nhv.ascii.on then
		if top then
			return map_texture(top)
		end
		-- (an object remembered there: its character; else the ground's)
		local mt = map.mem_tile[i] or -1
		if mt >= 0 and nhv.glyph_info(map.mem[i]).kind ~= "cmap" then
			return map_texture(mt)
		end
		local code, color = nhv.ascii.square(map, i)
		if code == 32 then
			return nil
		end
		return ("[fill:%dx%d:#000000^(%s^[resize:%dx%d)"):format(TILE_PX, TILE_PX,
			nhv_tiles.ascii_texture(code, color), TILE_PX, TILE_PX)
	end
	local mem = map.mem_tile[i] or -1
	local mgi = nhv.glyph_info(map.mem[i])
	local mname = mgi.kind == "cmap" and nhv.cmap_name(mgi.index) or nil
	-- (the Plane of Air: NetHack shows every square you can't see as cloud -
	-- the map shows the clouds where they really are, as the world does)
	local rtyp = map.typ[i]
	if nhv.terrain.sky_floor == "air" and (mname == "S_cloud" or mname == "S_air")
			and (rtyp == U.TYP.CLOUD or rtyp == U.TYP.AIR) then
		mname = rtyp == U.TYP.CLOUD and "S_cloud" or "S_air"
		mem = cmap_tile(mname)
	elseif nhv.terrain.sky_floor == "water" and (mem < 0 or mgi.kind == "cmap")
			and (rtyp == U.TYP.WATER or rtyp == U.TYP.AIR) then
		-- (the Plane of Water likewise: its bubbles - air - where the 3D
		-- world has them, its spheres - what says you're in one - as
		-- NetHack's own tiles, in the water)
		local air = nhv.bubbles and nhv.bubbles.air_at(x, y)
		if air == nil then
			air = rtyp == U.TYP.AIR
		end
		mname = air and "S_air" or "S_water"
		mem = cmap_tile(mname)
	end
	local known = mem >= 0 and mname ~= "S_stone" and mname ~= "S_unexplored"
	if not known then
		return top and nhv_tiles.texture(top) or nil
	end
	local layers = {}
	local typ = map.typ[i] or 0
	local open = typ >= U.TYP.POOL or typ == U.TYP.TREE
	if open and not (mname and FLOORS[mname]) then
		-- (the ground, then the terrain feature that's really there)
		local back = map.back and map.back[i]
		local bname = back and back ~= 255 and nhv.cmap_name(back) or nil
		if bname and FLOORS[bname] then
			layers[#layers + 1] = bname == "S_room" and floor_under(map, i) or cmap_tile(bname)
		else
			layers[#layers + 1] = floor_under(map, i)
			if bname and bname ~= "S_stone" then
				layers[#layers + 1] = cmap_tile(bname)
			end
		end
	end
	if layers[#layers] ~= mem then
		layers[#layers + 1] = mem
	end
	if top then
		layers[#layers + 1] = top
	end
	local parts = {}
	for _, t in ipairs(layers) do
		parts[#parts + 1] = "(" .. nhv_tiles.texture(t) .. ")"
	end
	if #parts == 1 then
		return nhv_tiles.texture(layers[1])
	end
	return table.concat(parts, "^")
end

local function clear_tiles(player)
	for i, id in pairs(tiles.ids) do
		player:hud_remove(id)
		tiles.ids[i] = nil
	end
	tiles.shown, tiles.scale = {}, nil
end

local function update_tiles(player, snap)
	if not (hud.big_map and snap and snap.map) then
		return -- (closed: they're kept, hidden, till it opens)
	end
	local s = big_map_scale(player)
	if s ~= tiles.scale then
		clear_tiles(player) -- (the window changed size: place them all again)
		tiles.scale = s
	end
	local map, h = snap.map, snap.hero
	-- (with the icons where they really are, the squares they're drawn
	-- for - yours, the monsters' you see - leave them off)
	local bare = {}
	-- (boulders rolling: on their squares - or, with the icons where things
	-- really are, as icons of their own)
	local rolling = not hud.exact_icons() and rolling_seen(map) or nil
	if hud.exact_icons() then
		bare[U.idx(h.x, h.y)] = true
		for _, e in pairs(nhv.mobs.mons) do
			if e.x and e.tile and not e.silhouette then
				bare[U.idx(e.x, e.y)] = true
			end
		end
	end
	for y = 0, U.ROWNO - 1 do
		for x = 1, U.COLNO - 1 do
			local i = U.idx(x, y)
			local tex = hud.square_tex(map, h, x, y, bare[i], rolling)
			if tex ~= tiles.shown[i] then
				tiles.shown[i] = tex
				local id = tiles.ids[i]
				if not tex then
					player:hud_remove(id)
					tiles.ids[i] = nil
				elseif id then
					player:hud_change(id, "text", tex)
				else
					tiles.ids[i] = player:hud_add({
						type = "image", position = {x = 0.5, y = 0.45}, alignment = {x = 0, y = 0},
						offset = {x = (x + 0.5 - U.COLNO / 2) * s, y = (y + 0.5 - U.ROWNO / 2) * s},
						scale = {x = s / TILE_PX, y = s / TILE_PX}, text = tex, z_index = BIG_Z + 1,
						style = MAP_SCROLLS + BIG_MAP_ONLY,
					})
				end
			end
		end
	end
end

-- Options > Map icons "Where they are": on the big map you and the monsters
-- you see are drawn where they really are (where the 3D view shows them),
-- not on their squares
function hud.exact_icons()
	return core.settings:get_bool("nhv_map_exact", false)
end

-- a world position on the map, in squares (x east, y south; a square's
-- middle is +0.5)
local function map_pos(p)
	return (p.x + 0.5) / U.TILE, (U.ROWNO - 1) - (p.z - (U.TILE - 0.5)) / U.TILE
end

local icons = {} -- key -> {id, tex, x, y, s}
local function clear_icons(player)
	for key, ic in pairs(icons) do
		player:hud_remove(ic.id)
		icons[key] = nil
	end
end

-- the icons a map shows over its squares: key -> {tile or tex, p = where
-- it really is, z, size}
local function icons_wanted(player, h)
	local want = {}
	if hud.exact_icons() then
		for key, e in pairs(nhv.mobs.mons) do
			-- (not one only seen in the dark: NetHack says you don't see
			-- it; nor a worm's tail square: its segments are drawn)
			local p = e.tile and not e.silhouette and not e.tail_hidden and e.obj and e.obj:get_pos()
			if p then
				want[key] = {tile = e.tile, p = p, z = 3}
			end
		end
		for _, r in pairs(nh.snap.map and rolling_seen(nh.snap.map) or {}) do
			want["roll" .. r.pid] = {tile = r.tile, p = r.pos, z = 3}
		end
		want.hero = {tile = h.tile, p = player:get_pos(), z = 4} -- (you on top)
	end
	-- (worms' bodies: every segment where it is, its size - on either map -
	-- and their heads over them)
	for _, seg in ipairs(nhv.worms and nhv.worms.segments or {}) do
		if seg.tex then
			want[seg.key] = {tex = seg.tex, p = seg.pos, z = 2, size = seg.w / U.TILE}
		end
	end
	for _, hd in ipairs(nhv.worms and nhv.worms.heads or {}) do
		want[hd.key] = {tile = hd.tile, p = hd.pos, z = 3}
	end
	return want
end

local function update_map_icons(player)
	local h = nh.snap and nh.snap.hero
	if not (hud.big_map and h and h.x) then
		if next(icons) then
			clear_icons(player)
		end
		return
	end
	local s = big_map_scale(player)
	local want = icons_wanted(player, h)
	for key, w in pairs(want) do
		local fx, fy = map_pos(w.p)
		-- (the picture's own middle where they are, not its cell's: most
		-- stand at the bottom of theirs)
		local cx, cy = 0, 0
		if w.tile then
			cx, cy = nhv_tiles.picture_center(w.tile)
		end
		local k = s * (w.size or 1) -- (its size on the map: a square's, or less)
		local x = (fx - U.COLNO / 2) * s - cx * k / TILE_PX
		local y = (fy - U.ROWNO / 2) * s - cy * k / TILE_PX
		local tex = w.tex or map_texture(w.tile)
		local ic = icons[key]
		if not ic then
			icons[key] = {id = player:hud_add({
				type = "image", position = {x = 0.5, y = 0.45}, alignment = {x = 0, y = 0},
				offset = {x = x, y = y}, scale = {x = k / TILE_PX, y = k / TILE_PX},
				text = tex, z_index = BIG_Z + w.z, style = MAP_SCROLLS,
			}), tex = tex, x = x, y = y, s = k}
		else
			if tex ~= ic.tex then
				ic.tex = tex
				player:hud_change(ic.id, "text", tex)
			end
			if x ~= ic.x or y ~= ic.y then
				ic.x, ic.y = x, y
				player:hud_change(ic.id, "offset", {x = x, y = y})
			end
			if k ~= ic.s then
				ic.s = k
				player:hud_change(ic.id, "scale", {x = k / TILE_PX, y = k / TILE_PX})
			end
		end
	end
	for key, ic in pairs(icons) do
		if not want[key] then
			player:hud_remove(ic.id)
			icons[key] = nil
		end
	end
end

-- On the big map, an arrow beside you points the way you look, going round
-- you as you turn: one of ARROW_STEPS pictures (tools/make_map_arrow.py),
-- the one nearest your heading, ARROW_OUT squares out from where you
-- stand (where in your square, too: it moves as you walk).
local ARROW_STEPS, ARROW_OUT, ARROW_SIZE = 32, 1.05, 1.2 -- (squares)
local arrow_shown = {}
local function update_map_arrow(player)
	if not hud.ids.map_arrow then
		return
	end
	if hud.big_map then
		hud.follow_map(player) -- (and the map kept on you as you go)
	else
		hud.follow_near(player) -- (the zoomed corner map too)
	end
	local h = nh.snap and nh.snap.hero
	local tex, offset, sc = "", nil, nil
	if hud.big_map and h and h.x then
		local s = big_map_scale(player)
		local fx, fy = map_pos(player:get_pos()) -- (where you are, in squares)
		-- (clockwise from north: looking along -sin(yaw), cos(yaw))
		local a = (-player:get_look_horizontal()) % (2 * math.pi)
		local k = math.floor(a / (2 * math.pi) * ARROW_STEPS + 0.5) % ARROW_STEPS
		tex = ("nhv_map_arrow_%02d.png"):format(k)
		offset = {x = (fx + math.sin(a) * ARROW_OUT - U.COLNO / 2) * s,
			y = (fy - math.cos(a) * ARROW_OUT - U.ROWNO / 2) * s}
		sc = {x = s * ARROW_SIZE / 24, y = s * ARROW_SIZE / 24}
	end
	if tex ~= arrow_shown.tex then
		arrow_shown.tex = tex
		player:hud_change(hud.ids.map_arrow, "text", tex)
	end
	if offset and (not arrow_shown.offset or offset.x ~= arrow_shown.offset.x
			or offset.y ~= arrow_shown.offset.y) then
		arrow_shown.offset = offset
		player:hud_change(hud.ids.map_arrow, "offset", offset)
	end
	if sc and (not arrow_shown.scale or sc.x ~= arrow_shown.scale.x) then
		arrow_shown.scale = sc
		player:hud_change(hud.ids.map_arrow, "scale", sc)
	end
end

-- the corner map's pixels per square (Graphics > Map size; 0 hides it), in
-- HUD units: whole pixels on the screen, whatever the HUD's scaling is
-- (retro mode's isn't whole) - every square the same size, sharp - and
-- its distance from the screen's corner, whole pixels too
local function hud_px(player, units)
	local info = player and core.get_player_window_information(player:get_player_name())
	local k = info and info.real_hud_scaling
	if not k or k <= 0 then
		return units
	end
	local px = math.floor(units * k + 0.5)
	if units > 0 then
		px = math.max(1, px)
	end
	return (px + 0.001) / k -- (a hair over: the engine rounds the sizes down)
end
local function corner_scale(player)
	return hud_px(player, tonumber(core.settings:get("nhv_map_scale")) or 3)
end
local function corner_offset(player)
	return hud_px(player, 10)
end
hud.hud_px, hud.corner_scale = hud_px, corner_scale

-- the corner map's box: a square's size (pixels a square of the pixel
-- map), its right edge and its top - or the side bars' place for it
local function corner_box(player)
	local s, off = corner_scale(player), corner_offset(player)
	local ox, oy = -off, off
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	if g then
		s, ox, oy = g.map_s, g.map.x, g.map.y
	end
	return s, ox, oy
end

-- Shift+Z: the corner map's box (or the side bar's) shows the map round
-- you with the tiles, as the big map does - zoomed in, every pixel of a
-- tile the same whole number of screen pixels: about ZOOM_ROWS squares
-- down the box (retro mode's small screen, at half the tiles' size, the
-- same) - and follows you as the big map does: from where you really are,
-- you in the middle of the box, the engine easing it there every frame
-- (core.nhv_near_map: HUD style NEAR_MAP), the squares cut off at the
-- box's edges. Again, the pixel map. (Kept through restarts:
-- nhv_map_near.) Each square's picture is placed once, where it is on the
-- map, and changed only when what's shown there changes; only the squares
-- near you are kept.
function hud.near_map()
	return core.settings:get_bool("nhv_map_near", false)
end
local NEAR_MAP = 2048 -- (HUD style: moved with the zoomed map, cut off at its box)
local ZOOM_ROWS = 7
local near = {ids = {}, shown = {}, key = nil, lay = nil, sent = nil}
local near_icons = {} -- key -> {id, tex, x, y, s}: as the big map's (icons)
local near_arrow = nil -- {id, tex, x, y}
local function clear_near(player)
	for _, id in pairs(near.ids) do
		player:hud_remove(id)
	end
	near.ids, near.shown, near.key, near.lay, near.sent = {}, {}, nil, nil, nil
	for key, ic in pairs(near_icons) do
		player:hud_remove(ic.id)
		near_icons[key] = nil
	end
	if near_arrow then
		player:hud_remove(near_arrow.id)
		near_arrow = nil
	end
end

-- where it goes, in whole screen pixels (from the screen's top right
-- corner): a square's size, the box, its middle; nil: not shown
local function near_layout(player, snap)
	local info = core.get_player_window_information(player:get_player_name())
	local k = info and info.real_hud_scaling
	local s, ox, oy = corner_box(player)
	local h = snap and snap.hero
	if hud.big_map or not hud.near_map() or not (snap and snap.map and h and h.x) or not k or k <= 0
			or s <= 0 then
		return nil
	end
	local wp, hp = math.floor(U.COLNO * s * k + 0.5), math.floor(U.ROWNO * s * k + 0.5)
	local px = math.floor(hp / ZOOM_ROWS / TILE_PX) * TILE_PX
	if px == 0 then
		px = core.settings:get_bool("nhv_retro", false) and TILE_PX / 2 or TILE_PX
	end
	local right, top = math.floor(ox * k + 0.5), math.floor(oy * k + 0.5)
	return {k = k, px = px, left = right - wp, top = top, right = right, bottom = top + hp,
		cx = right - math.floor(wp / 2), cy = top + math.floor(hp / 2),
		reach_x = math.ceil(wp / px / 2) + 2, reach_y = math.ceil(hp / px / 2) + 2}
end

-- the map moved under the box: where you really are in its middle (eased
-- there by the engine; instant: at once)
local function follow_near(player, instant)
	local lay = near.lay
	if not (lay and core.nhv_near_map) then
		return
	end
	local fx, fy = map_pos(player:get_pos())
	local sx, sy = fx * lay.px, fy * lay.px
	local was = near.sent
	if was and not instant and math.abs(sx - was.x) < 0.01 and math.abs(sy - was.y) < 0.01 then
		return
	end
	-- (a jump - a level's start, a teleport - not glided across)
	instant = instant or not was or math.abs(sx - was.x) + math.abs(sy - was.y) > 4 * lay.px
	near.sent = {x = sx, y = sy}
	core.nhv_near_map(sx, sy, instant, lay.left, lay.top, lay.right, lay.bottom)
end
hud.follow_near = function(player)
	follow_near(player, false)
end

-- (a picture on the zoomed map: placed in whole pixels on the map, the
-- engine moving it with the rest)
local function near_put(player, ic, tex, xp, yp, size_px, z)
	local lay = near.lay
	local x, y, sc = xp / lay.k, yp / lay.k, (size_px + 0.001) / lay.k / TILE_PX
	if not ic then
		return {id = player:hud_add({
			type = "image", position = {x = 1, y = 0}, alignment = {x = 0, y = 0},
			offset = {x = x, y = y}, scale = {x = sc, y = sc}, text = tex, z_index = z, style = NEAR_MAP,
		}), tex = tex, x = x, y = y, s = sc}
	end
	if tex ~= ic.tex then
		ic.tex = tex
		player:hud_change(ic.id, "text", tex)
	end
	if x ~= ic.x or y ~= ic.y then
		ic.x, ic.y = x, y
		player:hud_change(ic.id, "offset", {x = x, y = y})
	end
	if sc ~= ic.s then
		ic.s = sc
		player:hud_change(ic.id, "scale", {x = sc, y = sc})
	end
	return ic
end

-- the zoomed map's icons (you and the monsters where they really are,
-- worms' bodies...) and the arrow the way you look, as the big map has
-- them (update_map_icons, update_map_arrow)
function hud.update_near_icons(player)
	local h = nh.snap and nh.snap.hero
	local lay = near.lay
	if not (lay and h and h.x) then
		return
	end
	local px = lay.px
	local want = icons_wanted(player, h)
	for key, w in pairs(want) do
		local fx, fy = map_pos(w.p)
		local cx, cy = 0, 0
		if w.tile then
			cx, cy = nhv_tiles.picture_center(w.tile)
		end
		local k = px * (w.size or 1)
		local xp = math.floor(lay.cx + fx * px - cx * k / TILE_PX + 0.5)
		local yp = math.floor(lay.cy + fy * px - cy * k / TILE_PX + 0.5)
		near_icons[key] = near_put(player, near_icons[key], w.tex or map_texture(w.tile), xp, yp, k, 1 + w.z)
	end
	for key, ic in pairs(near_icons) do
		if not want[key] then
			player:hud_remove(ic.id)
			near_icons[key] = nil
		end
	end
	local fx, fy = map_pos(player:get_pos())
	local a = (-player:get_look_horizontal()) % (2 * math.pi)
	local n = math.floor(a / (2 * math.pi) * ARROW_STEPS + 0.5) % ARROW_STEPS
	local tex = ("nhv_map_arrow_%02d.png"):format(n)
	local xp = math.floor(lay.cx + (fx + math.sin(a) * ARROW_OUT) * px + 0.5)
	local yp = math.floor(lay.cy + (fy - math.cos(a) * ARROW_OUT) * px + 0.5)
	-- (its pictures are 24 pixels: a 16's size of it)
	near_arrow = near_put(player, near_arrow, tex, xp, yp, px * ARROW_SIZE * TILE_PX / 24, 6)
end

local function update_near(player, snap)
	local lay = near_layout(player, snap)
	if not lay then
		if next(near.ids) or near.lay then
			clear_near(player)
		end
		return
	end
	local key = table.concat({lay.px, lay.left, lay.top, lay.right, lay.bottom, lay.k}, ",")
	local fresh = key ~= near.key
	if fresh then
		clear_near(player) -- (the box moved or changed size: placed again)
		near.key, near.lay = key, lay
	end
	local map, h = snap.map, snap.hero
	-- (with the icons where they really are, as on the big map: the
	-- squares they're drawn for - yours, the monsters' you see - left
	-- bare, and boulders rolling icons of their own)
	local bare = {}
	local rolling = not hud.exact_icons() and rolling_seen(map) or nil
	if hud.exact_icons() then
		bare[U.idx(h.x, h.y)] = true
		for _, e in pairs(nhv.mobs.mons) do
			if e.x and e.tile and not e.silhouette then
				bare[U.idx(e.x, e.y)] = true
			end
		end
	end
	local t = (lay.px + 0.001) / lay.k -- (a square, in HUD units; a hair over: the engine rounds down)
	local want = {}
	for y = math.max(0, h.y - lay.reach_y), math.min(U.ROWNO - 1, h.y + lay.reach_y) do
		for x = math.max(1, h.x - lay.reach_x), math.min(U.COLNO - 1, h.x + lay.reach_x) do
			local i = U.idx(x, y)
			local tex = hud.square_tex(map, h, x, y, bare[i], rolling)
			if tex then
				want[i] = true
				if tex ~= near.shown[i] then
					near.shown[i] = tex
					local id = near.ids[i]
					if id then
						player:hud_change(id, "text", tex)
					else
						-- (its place on the map; the engine moves them all)
						near.ids[i] = player:hud_add({
							type = "image", position = {x = 1, y = 0}, alignment = {x = 1, y = 1},
							offset = {x = (lay.cx + x * lay.px) / lay.k, y = (lay.cy + y * lay.px) / lay.k},
							scale = {x = t / TILE_PX, y = t / TILE_PX}, text = tex, z_index = 1,
							style = NEAR_MAP,
						})
					end
				end
			end
		end
	end
	for i, id in pairs(near.ids) do
		if not want[i] then
			player:hud_remove(id)
			near.ids[i], near.shown[i] = nil, nil
		end
	end
	follow_near(player, fresh)
end

-- under the corner map: the dungeon level ("Dlvl:3"), and the branch when
-- it isn't the main dungeon
function hud.level_text(h)
	local t = h.level_desc or ""
	if h.dungeon_name and h.dungeon_name ~= "" and h.dungeon_name ~= "The Dungeons of Doom" then
		t = t .. "  (" .. h.dungeon_name .. ")"
	end
	return t
end
local level_shown = nil

-- the level's line under the corner map (not over the big map; at the top
-- when the corner map is hidden)
local function place_level(player)
	if not hud.ids.level then
		return
	end
	local text = (not hud.big_map and nh.snap and nh.snap.hero) and hud.level_text(nh.snap.hero) or ""
	if text ~= level_shown then
		level_shown = text
		player:hud_change(hud.ids.level, "text", text)
	end
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	if g then
		player:hud_change(hud.ids.level, "offset", {x = g.level_x, y = g.level_y})
		player:hud_change(hud.ids.level, "style", nhv.sidebars.text_style())
		player:hud_change(hud.ids.level, "size", nhv.sidebars.text_size(player))
		return
	end
	local off = corner_offset(player)
	player:hud_change(hud.ids.level, "offset", {x = -off, y = off + U.ROWNO * corner_scale(player) + 6})
	player:hud_change(hud.ids.level, "style", 0)
	player:hud_change(hud.ids.level, "size", {x = 0, y = 0})
end

local function place_map(player)
	if not hud.ids.map then
		return
	end
	place_level(player)
	if hud.big_map then
		local s = big_map_scale(player)
		player:hud_change(hud.ids.map, "position", {x = 0.5, y = 0.45})
		player:hud_change(hud.ids.map, "alignment", {x = 0, y = 0})
		-- (the backdrop: a 16x16 fill the size of the map)
		player:hud_change(hud.ids.map, "scale", {x = s * U.COLNO / 16, y = s * U.ROWNO / 16})
		player:hud_change(hud.ids.map, "offset", {x = 0, y = 0})
		player:hud_change(hud.ids.map, "style", MAP_SCROLLS) -- (the backdrop goes across with it)
		player:hud_change(hud.ids.map, "text", nhv.sidebars and nhv.sidebars.on() and BACKDROP_SOLID or BACKDROP)
		player:hud_change(hud.ids.map, "z_index", BIG_Z)
		local b = hud_px(player, BORDER)
		player:hud_change(hud.ids.map_border, "scale", {x = s * U.COLNO + 2 * b, y = s * U.ROWNO + 2 * b})
		player:hud_change(hud.ids.map_border, "text", "[fill:1x1:#FFFFFF")
		update_tiles(player, nh.snap)
		update_near(player, nh.snap) -- (the zoomed corner map's squares: gone meanwhile)
		player:hud_set_flags({nhv_big_map = true})
	else
		-- (the side bars: at the top of the right one, as big as fits)
		local s, ox, oy = corner_box(player)
		local zoomed = hud.near_map()
		player:hud_change(hud.ids.map, "position", {x = 1, y = 0})
		player:hud_change(hud.ids.map, "alignment", {x = -1, y = 1})
		-- (a hidden map is scaled to nothing; zoomed in, it's the squares'
		-- black backdrop - a 16x16 fill the size of the box)
		if zoomed then
			player:hud_change(hud.ids.map, "scale", {x = s * U.COLNO / 16, y = s * U.ROWNO / 16})
		else
			player:hud_change(hud.ids.map, "scale", {x = s, y = s})
		end
		player:hud_change(hud.ids.map, "offset", {x = ox, y = oy})
		player:hud_change(hud.ids.map, "style", 0)
		player:hud_change(hud.ids.map, "z_index", 0)
		player:hud_change(hud.ids.map_border, "text", "blank.png")
		player:hud_set_flags({nhv_big_map = false}) -- (its squares hidden, kept)
		if zoomed then
			player:hud_change(hud.ids.map, "text", BACKDROP_SOLID)
		elseif nh.snap and nh.snap.map then
			player:hud_change(hud.ids.map, "text", map_png(nh.snap))
		end
		update_near(player, nh.snap)
	end
end
hud.place_map = place_map

-- the map drawn again between NetHack's snapshots (a boulder rolling into
-- another square, or done: missiles.lua)
function hud.redraw_map()
	local player = nhv.player.get()
	if not (player and hud.ids.map and nh.snap and nh.snap.map) then
		return
	end
	if hud.big_map then
		update_tiles(player, nh.snap)
	elseif hud.near_map() then
		update_near(player, nh.snap)
	else
		player:hud_change(hud.ids.map, "text", map_png(nh.snap))
	end
end

-- the map's scroll to the engine, in pixels (it eases the pictures there)
local scroll_sent
local function send_scroll(player, instant)
	local s = big_map_scale(player)
	local info = core.get_player_window_information(player:get_player_name())
	local px = info and info.real_hud_scaling and hud.map_scroll * s * info.real_hud_scaling or 0
	if px ~= scroll_sent or instant then
		scroll_sent = px
		if core.nhv_map_scroll then
			core.nhv_map_scroll(px, instant)
		end
	end
end

-- the mouse wheel on the big map, when it's wider than the screen: across
-- it (notches: up/away, left)
local SCROLL_STEP = 4 -- (squares a notch)
function hud.scroll_map(notches)
	local player = nhv.player.get()
	if not (hud.big_map and player) then
		return false
	end
	local room = scroll_room(player)
	if room == 0 then
		return false
	end
	hud.map_scroll = math.max(-room, math.min(room, hud.map_scroll - notches * SCROLL_STEP))
	send_scroll(player, false)
	return true
end

-- the big map, wider than the screen, kept on you as you go (from where
-- you really are, not your square: smooth), and left where it is while you
-- stand still (the wheel's); instant: there at once
local followed_at
function hud.follow_map(player, instant)
	local room = hud.big_map and scroll_room(player) or 0
	if room == 0 then
		hud.map_scroll, followed_at = 0, nil
		send_scroll(player, true)
		return
	end
	local p = player:get_pos()
	if instant or not followed_at or vector.distance(p, followed_at) > 0.01 then
		followed_at = p
		local fx = map_pos(p)
		hud.map_scroll = math.max(-room, math.min(room, fx - U.COLNO / 2))
		send_scroll(player, instant)
	end
end

-- the status line's distance from the bottom of the screen (above the
-- hotbar) - or, with the side bars, the stats under the HP and Pw bars and
-- the conditions in the ailments' box (made again where they go now)
function hud.place_status(player, above)
	status_above = above
	for _, id in ipairs(cond_ids) do
		player:hud_remove(id)
	end
	cond_ids, cond_shown = {}, {}
	if hud.ids.status then
		local g = nhv.sidebars and nhv.sidebars.geometry(player)
		if g then
			player:hud_change(hud.ids.status, "position", {x = 0, y = 0})
			player:hud_change(hud.ids.status, "alignment", {x = 1, y = 1})
			player:hud_change(hud.ids.status, "offset", {x = g.stats_x, y = g.stats_y})
		else
			player:hud_change(hud.ids.status, "position", {x = 0.5, y = 1})
			player:hud_change(hud.ids.status, "alignment", {x = 0, y = -1})
			player:hud_change(hud.ids.status, "offset", {x = 0, y = -above})
		end
	end
	if nh.snap and nh.snap.hero and hud.ids.status then
		show_status(player, nh.snap.hero)
	end
end

function hud.toggle_map()
	hud.big_map = not hud.big_map
	local player = nhv.player.get()
	if player then
		-- (opened: wider than the screen, you in the middle of it - at once)
		hud.follow_map(player, true)
		place_map(player)
	end
end

-- (Shift+Z: the corner map zoomed in, or not - the big map closed, to show it)
function hud.toggle_near_map()
	core.settings:set_bool("nhv_map_near", not hud.near_map())
	if hud.big_map then
		hud.toggle_map()
	else
		local player = nhv.player.get()
		if player then
			place_map(player)
		end
	end
end

-- what lies on your square, and the keys under it: down the left (low), or
-- in the side bars' box for it, the keys under the box
local HERE_Y = 0.72
function hud.place_here(player)
	if not hud.ids.here then
		return
	end
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	local style = g and nhv.sidebars.text_style() or 0 -- (the side bars' words)
	local size = g and nhv.sidebars.text_size(player) or {x = 0, y = 0}
	local function put(id, pos, align, off)
		player:hud_change(id, "position", pos)
		player:hud_change(id, "alignment", align)
		player:hud_change(id, "offset", off)
		player:hud_change(id, "style", style)
		player:hud_change(id, "size", size)
	end
	if g then
		-- (the list at the top of its box, "F  Pick up" at the bottom; "Q
		-- ..." with the keys' hints under the box, the second line)
		local R, x = {x = 1, y = 0}, g.here.x + g.inset
		local down = {x = 1, y = 1}
		local ky = g.here.y + g.here.h - g.inset - g.line_h
		local qy = g.hints_y + g.line_h
		put(hud.ids.here_shadow, R, down, {x = x + 2, y = g.here.y + g.inset + g.title + 2})
		put(hud.ids.here, R, down, {x = x, y = g.here.y + g.inset + g.title})
		put(hud.ids.here_key_shadow, R, down, {x = x + 2, y = ky + 2})
		put(hud.ids.here_key, R, down, {x = x, y = ky})
		put(hud.ids.invoke_key_shadow, R, down, {x = g.hints_x + 2, y = qy + 2})
		put(hud.ids.invoke_key, R, down, {x = g.hints_x, y = qy})
	else
		local L, up = {x = 0, y = HERE_Y}, {x = 1, y = -1}
		put(hud.ids.here_shadow, L, up, {x = 22, y = -28})
		put(hud.ids.here, L, up, {x = 20, y = -30})
		put(hud.ids.here_key_shadow, L, up, {x = 22, y = 2})
		put(hud.ids.here_key, L, up, {x = 20, y = 0})
		put(hud.ids.invoke_key_shadow, L, up, {x = 22, y = 28})
		put(hud.ids.invoke_key, L, up, {x = 20, y = 26})
	end
	here_shown, invoke_shown = nil, nil
end

-- Picking a place on the map (ui.lua's place picker): the big map itself is
-- shown meanwhile (and put back as it was after), and this tells where its
-- squares are on the screen: square size and the map's top-left corner, in
-- pixels, and the window's size.
local picking_was = nil
function hud.picking(on)
	local player = nhv.player.get()
	if on and picking_was == nil then
		picking_was = hud.big_map or false
		hud.big_map = true
	elseif not on and picking_was ~= nil then
		hud.big_map = picking_was
		picking_was = nil
	else
		return
	end
	if player then
		place_map(player)
	end
end

function hud.big_map_geometry(player)
	local info = core.get_player_window_information(player:get_player_name())
	if not (info and info.size and info.real_hud_scaling and info.max_formspec_size) then
		return nil
	end
	local px = big_map_scale(player) * info.real_hud_scaling -- (a square)
	return {
		info = info, square = px,
		left = 0.5 * info.size.x - (U.COLNO / 2 + hud.map_scroll) * px,
		top = 0.45 * info.size.y - U.ROWNO / 2 * px,
	}
end

core.register_on_joinplayer(function(player)
	tiles.ids, tiles.shown, tiles.scale = {}, {}, nil -- (a new player object: none drawn yet)
	icons = {}
	cond_ids, cond_shown = {}, {}
	-- right-click doesn't swing the arm by itself (actions.run swings it)
	-- (clicking doesn't swing the arm by itself: actions.swing does, when an
	-- attack really happens)
	player:hud_set_flags({nhv_no_place_swing = true, nhv_no_dig_swing = true})
	player:hud_set_flags({minimap = false, minimap_radar = false, healthbar = false,
		breathbar = false, basic_debug = false})
	-- (no outline round what you point at: the game's a game - but in
	-- wizard mode's world, built and taken apart, it's there; the editor
	-- worlds don't hide it)
	player:hud_set_flags({nhv_no_selection = not (nhv.wizard and nhv.wizard.on)})
	-- (the big map's squares: none yet, for this player's HUD)
	tiles.ids, tiles.shown, tiles.scale = {}, {}, nil
	hud.ids.status = player:hud_add({
		type = "text", position = {x = 0.5, y = 1}, alignment = {x = 0, y = -1},
		offset = {x = 0, y = -90}, number = 0xFFFFFF, text = "",
		style = hud.status_style(),
	})
	-- (z_index 1000 and up: the VoxHack build of Luanti draws it
	-- above menus and prompts, so it can be read while answering them)
	hud.ids.msg = player:hud_add({
		type = "text", position = {x = 0.5, y = 0}, alignment = {x = 0, y = 1},
		offset = {x = 0, y = 60}, number = 0xFFFFE0, text = "", z_index = 1000,
		style = hud.message_style(),
	})
	msg_shown = nil
	-- an inscription you're standing on: centred, in the lower part of the
	-- screen (under the crosshair, clear of the status line and hotbar),
	-- gold with a black shadow
	local function centre(shadow)
		return player:hud_add({
			type = "text", position = {x = 0.5, y = 0.66}, alignment = {x = 0, y = 1},
			offset = {x = shadow and 2 or 0, y = shadow and 2 or 0},
			number = shadow and 0x000000 or 0xFFD25A, text = "",
			z_index = shadow and 20 or 21, size = {x = 2, y = 0},
		})
	end
	hud.ids.inscr_shadow = centre(true)
	hud.ids.inscr = centre(false)
	inscr = nil

	-- what lies on your square, down the left side: no box, a black shadow
	-- (the same text again, a little down and right, behind it). "F  Pick up"
	-- sits at a fixed place low on the left, the list above it, growing up
	-- (clear of the messages coming down from the top)
	hud.ids.here_shadow = player:hud_add({
		type = "text", position = {x = 0, y = HERE_Y}, alignment = {x = 1, y = -1},
		offset = {x = 22, y = -28}, number = 0x000000, text = "", z_index = 10,
	})
	hud.ids.here = player:hud_add({
		type = "text", position = {x = 0, y = HERE_Y}, alignment = {x = 1, y = -1},
		offset = {x = 20, y = -30}, number = 0xFFFFFF, text = "", z_index = 11,
	})
	hud.ids.here_key_shadow = player:hud_add({
		type = "text", position = {x = 0, y = HERE_Y}, alignment = {x = 1, y = -1},
		offset = {x = 22, y = 2}, number = 0x000000, text = "", z_index = 10,
	})
	hud.ids.here_key = player:hud_add({
		type = "text", position = {x = 0, y = HERE_Y}, alignment = {x = 1, y = -1},
		offset = {x = 20, y = 0}, number = 0xFFD040, text = "", z_index = 11,
	})
	hud.ids.invoke_key_shadow = player:hud_add({
		type = "text", position = {x = 0, y = HERE_Y}, alignment = {x = 1, y = -1},
		offset = {x = 22, y = 28}, number = 0x000000, text = "", z_index = 10,
	})
	hud.ids.invoke_key = player:hud_add({
		type = "text", position = {x = 0, y = HERE_Y}, alignment = {x = 1, y = -1},
		offset = {x = 20, y = 26}, number = 0xFFD040, text = "", z_index = 11,
	})
	here_shown, invoke_shown = nil, nil
	hud.place_here(player)
	-- the big map's facing arrow (over its squares and icons; update_map_arrow)
	hud.ids.map_arrow = player:hud_add({
		type = "image", position = {x = 0.5, y = 0.45}, alignment = {x = 0, y = 0},
		offset = {x = 0, y = 0}, scale = {x = 1, y = 1}, text = "", z_index = BIG_Z + 5, style = MAP_SCROLLS,
	})
	arrow_shown = {}
	-- (the big map's white border: under its backdrop, a little bigger)
	hud.ids.map_border = player:hud_add({
		type = "image", position = {x = 0.5, y = 0.45}, alignment = {x = 0, y = 0},
		offset = {x = 0, y = 0}, scale = {x = 1, y = 1}, text = "blank.png", z_index = BIG_Z - 1,
		style = MAP_SCROLLS,
	})
	hud.ids.map = player:hud_add({
		type = "image", position = {x = 1, y = 0}, alignment = {x = -1, y = 1},
		offset = {x = -10, y = 10}, scale = {x = 3, y = 3}, text = "blank.png",
	})
	hud.ids.level = player:hud_add({
		type = "text", position = {x = 1, y = 0}, alignment = {x = -1, y = 1},
		offset = {x = -10, y = 10 + U.ROWNO * 3 + 6}, number = 0xFFFFFF, z_index = 42, text = "",
	})
	level_shown = nil
	hud.ids.flash = player:hud_add({
		type = "image", position = {x = 0.5, y = 0.5}, alignment = {x = 0, y = 0},
		scale = {x = -100, y = -100}, text = "blank.png",
	})
	-- the fade to black (level changes: hud.fade), over everything else
	hud.ids.fade = player:hud_add({
		type = "image", position = {x = 0.5, y = 0.5}, alignment = {x = 0, y = 0},
		scale = {x = -100, y = -100}, text = "blank.png", z_index = 1000,
		nhv_show = true, -- (over the title and the opening too: showroom.lua)
	})
	fade_shown = nil
	-- the compass at the top middle (Skyrim style): a strip of directions
	-- that slides as you turn - the engine moves it every frame, from the
	-- camera (textures from tools/make_compass.py; NetHack's north is +z)
	hud.ids.compass_frame = player:hud_add({
		type = "image", position = {x = 0.5, y = 0}, alignment = {x = 0, y = 1},
		offset = {x = 0, y = 8}, scale = {x = 1, y = 1}, text = "nhv_compass_frame.png",
	})
	hud.ids.compass = player:hud_add({
		type = "compass", position = {x = 0.5, y = 0}, alignment = {x = 0, y = 1},
		offset = {x = 0, y = 8}, size = {x = 480, y = 48}, scale = {x = 1, y = 1},
		text = "nhv_compass.png", dir = 2,
	})
	hud.ids.compass_mark = player:hud_add({
		type = "image", position = {x = 0.5, y = 0}, alignment = {x = 0, y = 1},
		offset = {x = 0, y = 2}, scale = {x = 1, y = 1}, text = "nhv_compass_mark.png",
	})
	hud.place_compass(player)
	-- helpless: asleep or fainted, your eyes are shut (nearly black);
	-- awake but frozen (a floating eye's gaze, paralysis), a cold grey-blue
	-- you can still see through. (The messages show over both.)
	hud.ids.sleep = player:hud_add({
		type = "image", position = {x = 0.5, y = 0.5}, alignment = {x = 0, y = 0},
		scale = {x = -100, y = -100}, text = "blank.png", z_index = 500,
	})
	sleep_shown = nil
	place_map(player)
	hud.build_meters(player)
	hud.apply_fog(player)
end)

-- ---------------------------------------------------------------- fog
-- black fog in the distance (blindness brings it right in)
-- how far you see (nodes): the fog
function hud.fog_distance()
	return hud.blind and 5 or 90
end

function hud.apply_fog(player)
	local fog = {fog_distance = hud.fog_distance(), fog_start = hud.blind and 0.1 or 0.3}
	-- (the sky's: black, or a sky over the level - see sky.lua)
	if nhv.sky and nhv.sky.apply then
		nhv.sky.apply(player, fog)
		return
	end
	player:set_sky({type = "plain", base_color = "#000000", clouds = false, fog = fog})
end

-- ---------------------------------------------------------------- meters
-- HP and Pw bars in the top-left corner, sized for Graphics > Text size
local METERS = {
	{key = "hp", label = "HP", cur = "hp", max = "hpmax", color = "#C02020", low = "#FF5555"},
	{key = "pw", label = "Pw", cur = "pw", max = "pwmax", color = "#2040C0", low = "#5555FF"},
}
local meter_ids = {}
local meter_last = {} -- key -> "cur/max" shown

local function meter_size()
	-- (the side bars: as wide as the left one has room for)
	local g = nhv.sidebars and nhv.sidebars.geometry(nhv.player.get())
	if g then
		return g.bars.w, g.bars.h
	end
	local k = nhv.theme and nhv.theme.box_scale() or 1
	return math.floor(200 * k), 14 * k + 6 -- width, height (HUD pixels)
end

-- (row 0 is your name and title; the bars are rows 1 and 2)
local info_shown -- (the level, gold, AC... line under the bars)
local gold_last  -- (the gold last shown: a change flashes it)
local GOLD_FLASH = 0xFFD040
local flash_seq = 0

-- on, off, on: the money in gold over the white (with the modern font,
-- whose letters aren't all one width, the whole line flashes)
local function flash_gold(player, before, gold)
	if not meter_ids.info_flash then
		return
	end
	flash_seq = flash_seq + 1
	local mine = flash_seq
	local text = nhv.theme.retro() and ((" "):rep(#before) .. gold) or info_shown
	local function set(on)
		if mine == flash_seq and meter_ids.info_flash and player:is_player() then
			player:hud_change(meter_ids.info_flash, "text", on and text or "")
		end
	end
	set(true)
	core.after(0.25, set, false)
	core.after(0.4, set, true)
	core.after(0.8, set, false)
end
local function meter_y(row)
	local _, h = meter_size()
	return 12 + row * (h + 6)
end

-- your portrait (your NetHack sprite) to the left of the name and bars
local TILE_PX = 16 -- (NetHack's tiles)
local function portrait_size()
	local _, h = meter_size()
	return 3 * h + 2 * 6
end
local function meters_x()
	return 12 + portrait_size() + 8
end
local portrait_shown, name_shown
local S_GRAVE = 34 -- (NetHack's map symbol for a grave)
local STONE = "^[hsl:0:-100:-12" -- (a statue's grey)

-- turned to stone: your portrait goes grey when you die (NetHack's last
-- words for it; a new game, or saved by life saving, clears it)
nh.on_event(function(evs)
	for _, ev in ipairs(evs) do
		if ev.kind == "message" and (ev.text:find("You turn to stone") or ev.text:find("You are a statue")) then
			hud.petrified = true
		end
	end
end)
nh.on_snapshot(function(snap)
	if snap and snap.hero and not U.has(snap.hero.flags, U.HERO.DEAD) then
		hud.petrified = nil
	end
end)

-- ---------------------------------------------------------------- crowd
-- In the side bars, the monsters in the squares next to you crowd round
-- your portrait: those on your left (as you face) at its left, on your
-- right at its right - one straight ahead or behind on whichever side has
-- fewer -, nearest you first, then further out, then a row higher up
-- behind; all behind you in the picture, never over you. Each dithers in
-- as it comes and out as it goes (the retro darkening's patterns:
-- nhv_dither_<n>.png).
local CROWD_SIDE = 4    -- (places a side)
local CROWD_STEP_S = 0.07 -- (a dither step)
local crowd = {}        -- place -> {id=, side=, key=, tex=, step=0..4, shown=}
local crowd_t = 0

function hud.build_crowd(player, p, inner, base)
	crowd = {}
	local m = math.floor(inner * 0.72)
	local cx, cy = p.x + p.w / 2, p.y + p.h / 2
	-- (feet level with yours; the second row a little higher, behind)
	local low = cy + inner / 2 - m / 2
	local high = low - inner * 0.2
	local most = p.w / 2 - nhv.skin.INSET - m / 2 - 2
	local near = math.min(most, inner * 0.42 + m * 0.3)
	local far = math.min(most, near + m * 0.5)
	local places = {{near, low, 40}, {far, low, 40}, {near * 0.9, high, 39}, {far * 0.9, high, 39}}
	for _, side in ipairs({-1, 1}) do
		for k, pl in ipairs(places) do
			local id = player:hud_add({
				type = "image", position = base.position, alignment = {x = 0, y = 0},
				offset = {x = cx + side * pl[1], y = pl[2]}, scale = {x = m / TILE_PX, y = m / TILE_PX},
				z_index = pl[3], text = "blank.png",
			})
			meter_ids["crowd" .. side .. k] = id
			crowd[#crowd + 1] = {id = id, side = side, order = k, step = 0}
		end
	end
end

-- the monsters next to you now: key -> {tex=, side=}
local function crowd_wanted(player)
	local h = nh.snap and nh.snap.hero
	local out = {}
	if not (h and h.x) or U.has(h.flags, U.HERO.DEAD) then
		return out
	end
	local yaw = player:get_look_horizontal()
	local rx, rz = math.cos(yaw), math.sin(yaw) -- (your right)
	for key, e in pairs(nhv.mobs.mons) do
		-- (not a long worm's tail squares: its head's there if it's near)
		if e.x and e.tile and e.tile >= 0 and not e.silhouette and not e.tail_of
				and math.max(math.abs(e.x - h.x), math.abs(e.y - h.y)) == 1 then
			local dx, dz = (e.x - h.x) * U.TILE, -(e.y - h.y) * U.TILE
			local s = dx * rx + dz * rz
			out[key] = {tex = nhv_tiles.texture(e.tile), side = s > 0.5 and 1 or (s < -0.5 and -1 or 0)}
		end
	end
	return out
end

core.register_globalstep(function(dtime)
	crowd_t = crowd_t + dtime
	if crowd_t < CROWD_STEP_S or #crowd == 0 then
		return
	end
	crowd_t = 0
	local player = nhv.player.get()
	if not player then
		return
	end
	local want = crowd_wanted(player)
	-- (those still here keep their place while on its side; the gone go)
	local placed = {}
	for _, c in ipairs(crowd) do
		local w = c.key and want[c.key]
		if w and (w.side == c.side or w.side == 0) and not c.leaving then
			placed[c.key] = true
			c.tex = w.tex
		elseif c.key and not c.leaving then
			c.leaving = true
		end
	end
	-- (the new ones: the first free place on their side, nearest first -
	-- else the other side's)
	local function free_on(side)
		for k = 1, CROWD_SIDE do
			for _, c in ipairs(crowd) do
				if c.side == side and c.order == k and not c.key then
					return c
				end
			end
		end
	end
	local function count(side)
		local n = 0
		for _, c in ipairs(crowd) do
			if c.side == side and c.key then
				n = n + 1
			end
		end
		return n
	end
	local keys = {}
	for key in pairs(want) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		if not placed[key] then
			local w = want[key]
			local side = w.side ~= 0 and w.side or (count(-1) <= count(1) and -1 or 1)
			local c = free_on(side) or free_on(-side)
			if c then
				c.key, c.tex, c.step, c.leaving = key, w.tex, 0, nil
			end
		end
	end
	-- (dithering in and out, a step at a time)
	for _, c in ipairs(crowd) do
		if c.key then
			if c.leaving then
				c.step = c.step - 1
				if c.step <= 0 then
					c.key, c.leaving, c.step = nil, nil, 0
				end
			elseif c.step < 4 then
				c.step = c.step + 1
			end
		end
		local tex = "blank.png"
		if c.key and c.step > 0 then
			tex = c.step >= 4 and c.tex or (c.tex .. "^[mask:nhv_dither_" .. c.step .. ".png")
		end
		if tex ~= c.shown then
			c.shown = tex
			player:hud_change(c.id, "text", tex)
		end
	end
end)

function hud.build_meters(player)
	for _, id in pairs(meter_ids) do
		player:hud_remove(id)
	end
	meter_ids, meter_last = {}, {}
	portrait_shown, name_shown = nil, nil
	crowd = {}
	local w, h = meter_size()
	local frame = nhv.theme and nhv.theme.retro() and "#AAAAAA" or "#000000"
	local base = {position = {x = 0, y = 0}, alignment = {x = 1, y = 1}}
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	if g then
		hud.build_side_meters(player, g, w, h, frame, base)
		return
	end
	local mx = meters_x()
	-- your portrait in a framed box, as tall as the name and both bars
	local ps = portrait_size()
	meter_ids.portrait_bg = player:hud_add({
		type = "image", position = base.position, alignment = base.alignment,
		offset = {x = 12, y = 12}, scale = {x = 1, y = 1}, z_index = 40,
		text = nhv.skin.box(ps, ps),
	})
	local inner = ps - 8
	meter_ids.portrait = player:hud_add({
		type = "image", position = base.position, alignment = base.alignment,
		offset = {x = 16, y = 16}, scale = {x = inner / TILE_PX, y = inner / TILE_PX}, z_index = 41,
		text = "blank.png",
	})
	-- your name and title
	meter_ids.name = player:hud_add({
		type = "text", position = base.position, alignment = {x = 1, y = 0},
		offset = {x = mx + 2, y = 12 + h / 2}, number = 0xFFFFFF, z_index = 42, text = "",
	})
	for row, m in ipairs(METERS) do
		local y = meter_y(row)
		meter_ids[m.key .. "_bg"] = player:hud_add({
			type = "image", position = base.position, alignment = base.alignment,
			offset = {x = mx, y = y}, scale = {x = 1, y = 1}, z_index = 40,
			text = ("[fill:%dx%d:%s^[fill:%dx%d:2,2:#141418"):format(w, h, frame, w - 4, h - 4),
		})
		meter_ids[m.key .. "_fill"] = player:hud_add({
			type = "image", position = base.position, alignment = base.alignment,
			offset = {x = mx + 2, y = y + 2}, scale = {x = 0, y = 0}, z_index = 41,
			text = "[fill:1x1:" .. m.color,
		})
		meter_ids[m.key .. "_text"] = player:hud_add({
			type = "text", position = base.position, alignment = {x = 0, y = 0},
			offset = {x = mx + w / 2, y = y + h / 2}, number = 0xFFFFFF, z_index = 42, text = "",
		})
	end
	-- the level, gold, AC and experience line under them (from the
	-- portrait's left edge)
	meter_ids.info = player:hud_add({
		type = "text", position = base.position, alignment = {x = 1, y = 0},
		offset = {x = 14, y = meter_y(#METERS) + h + 6 + h / 2}, number = 0xFFFFFF, z_index = 42, text = "",
	})
	-- the gold's flash: the same line over it, all but the gold blanked
	-- (the pixel font's letters are all one width, so it lines up)
	meter_ids.info_flash = player:hud_add({
		type = "text", position = base.position, alignment = {x = 1, y = 0},
		offset = {x = 14, y = meter_y(#METERS) + h + 6 + h / 2}, number = GOLD_FLASH, z_index = 43, text = "",
	})
	info_shown = nil
	-- (the message lines start below all that: long ones don't run over it)
	if hud.ids.msg then
		hud.msg_y = meter_y(#METERS) + 2 * h + 14
		player:hud_change(hud.ids.msg, "offset", {x = 0, y = hud.msg_y})
	end
end

local function update_meters(player, h)
	if not next(meter_ids) then
		return
	end
	local info, before, gold = hud.info_text(h)
	if meter_ids.info and info ~= info_shown then
		info_shown = info
		player:hud_change(meter_ids.info, "text", info)
	end
	-- gold picked up or lost: the money flashes gold
	if gold_last and h.gold ~= gold_last then
		flash_gold(player, before, gold)
	end
	gold_last = h.gold
	-- your sprite (polymorphed: what you've become) and "name the title" -
	-- dead, your gravestone; turned to stone, you in stone
	local tex = h.tile and h.tile >= 0 and nhv_tiles.texture(h.tile) or "blank.png"
	if U.has(h.flags, U.HERO.DEAD) then
		local grave = core.nh_cmap_tile and core.nh_cmap_tile(S_GRAVE) or -1
		if hud.petrified then
			tex = tex .. STONE
		elseif grave >= 0 then
			tex = nhv_tiles.texture(grave)
		end
	end
	if tex ~= portrait_shown then
		portrait_shown = tex
		player:hud_change(meter_ids.portrait, "text", tex)
	end
	local name = ((h.name or "") .. (h.rank and h.rank ~= "" and (" the " .. h.rank) or ""))
	-- (the side bars: under your portrait, cut to the bar's width)
	local g = nhv.sidebars and nhv.sidebars.geometry(player)
	local most = g and math.floor((g.w - 2 * g.pad) / g.char_w)
	if most and #name > most then
		name = name:sub(1, most - 2) .. ".."
	end
	if meter_ids.name and name ~= name_shown then
		name_shown = name
		player:hud_change(meter_ids.name, "text", name)
		if meter_ids.name_shadow then
			player:hud_change(meter_ids.name_shadow, "text", name)
		end
	end
	local w, ht = meter_size()
	for _, m in ipairs(METERS) do
		local cur, max = h[m.cur] or 0, h[m.max] or 0
		local shown = cur .. "/" .. max
		if meter_last[m.key] ~= shown then
			meter_last[m.key] = shown
			local frac = max > 0 and math.max(0, math.min(1, cur / max)) or 0
			-- (a 1-pixel texture stretched to the filled part; low = brighter)
			player:hud_change(meter_ids[m.key .. "_fill"], "scale",
				{x = (w - 4) * frac, y = frac > 0 and (ht - 4) or 0})
			player:hud_change(meter_ids[m.key .. "_fill"], "text",
				"[fill:1x1:" .. (frac <= 1 / 3 and m.low or m.color))
			player:hud_change(meter_ids[m.key .. "_text"], "text",
				("%s %d/%d"):format(m.label, cur, max))
		end
	end
end

-- In the side bars: your portrait at the top of the left one, as wide as it
-- (your sprite in the middle), the bars under it, the level/gold/AC line
-- under them; no name (the bar has no room for a long one). The messages
-- along the top of the view.
function hud.build_side_meters(player, g, w, h, frame, base)
	local p = g.portrait
	meter_ids.portrait_bg = player:hud_add({
		type = "image", position = base.position, alignment = base.alignment,
		offset = {x = p.x, y = p.y}, scale = {x = 1, y = 1}, z_index = 38,
		text = nhv.skin.box(p.w, p.h),
	})
	local inner = math.min(p.w, p.h) - 2 * nhv.skin.INSET - 4
	hud.build_crowd(player, p, inner, base)
	meter_ids.portrait = player:hud_add({
		type = "image", position = base.position, alignment = {x = 0, y = 0},
		offset = {x = p.x + p.w / 2, y = p.y + p.h / 2}, scale = {x = inner / TILE_PX, y = inner / TILE_PX},
		z_index = 41, text = "blank.png",
	})
	for row, m in ipairs(METERS) do
		local y = g.bars.y[row]
		meter_ids[m.key .. "_bg"] = player:hud_add({
			type = "image", position = base.position, alignment = base.alignment,
			offset = {x = g.bars.x, y = y}, scale = {x = 1, y = 1}, z_index = 40,
			text = ("[fill:%dx%d:%s^[fill:%dx%d:2,2:#141418"):format(w, h, frame, w - 4, h - 4),
		})
		meter_ids[m.key .. "_fill"] = player:hud_add({
			type = "image", position = base.position, alignment = base.alignment,
			offset = {x = g.bars.x + 2, y = y + 2}, scale = {x = 0, y = 0}, z_index = 41,
			text = "[fill:1x1:" .. m.color,
		})
		meter_ids[m.key .. "_text"] = player:hud_add({
			type = "text", position = base.position, alignment = {x = 0, y = 0},
			offset = {x = g.bars.x + w / 2, y = y + h / 2}, number = 0xFFFFFF, z_index = 42, text = "",
			size = nhv.sidebars.text_size(player, true), -- (the regular font)
		})
	end
	-- your name under the portrait, in gold (a black shadow: it's on the
	-- bricks)
	meter_ids.name_shadow = player:hud_add({
		type = "text", position = base.position, alignment = {x = 0, y = 0},
		offset = {x = g.name.x + 2, y = g.name.y + 2}, number = 0x000000, z_index = 41, text = "",
		style = nhv.sidebars.text_style(), size = nhv.sidebars.text_size(player),
	})
	meter_ids.name = player:hud_add({
		type = "text", position = base.position, alignment = {x = 0, y = 0},
		offset = {x = g.name.x, y = g.name.y}, number = GOLD_FLASH, z_index = 42, text = "",
		style = nhv.sidebars.text_style(), size = nhv.sidebars.text_size(player),
	})
	for _, key in ipairs({"info", "info_flash"}) do
		meter_ids[key] = player:hud_add({
			type = "text", position = base.position, alignment = {x = 1, y = 0},
			offset = {x = g.stats_x, y = g.info_y}, number = key == "info" and 0xFFFFFF or GOLD_FLASH,
			z_index = key == "info" and 42 or 43, text = "", style = nhv.sidebars.text_style(),
			size = nhv.sidebars.text_size(player),
		})
	end
	info_shown = nil
	if hud.ids.msg then
		hud.msg_y = 60
		player:hud_change(hud.ids.msg, "offset", {x = 0, y = hud.msg_y})
	end
end

-- redraw at a new size (Graphics > Text size / Interface)
function hud.rebuild_meters(player)
	if next(meter_ids) then
		hud.build_meters(player)
		if nh.snap then
			update_meters(player, nh.snap.hero)
		end
	end
end

-- A coloured vignette (the screen's edges) that flashes and fades: red
-- when hurt (stronger for bigger hits), green when healed a good amount.
-- full = the whole screen (a flash of light), not just the edges.
local FLASH_S = 0.6
local flash = nil -- {color=, t0=, strength=, full=}
local flash_shown = nil
-- Fading the whole screen to black and back (level changes, player.lua):
-- hud.fade(1, s) to black over s seconds, hud.fade(0, s) back.
-- the compass as the screen wants it: retro mode's small screens a small
-- one (a pixel a degree, the font at its own size), else the big one
local COMPASS = {
	big = {strip = "nhv_compass.png", frame = "nhv_compass_frame.png", mark = "nhv_compass_mark.png",
		size = {x = 480, y = 48}, y = 8, mark_y = 2},
	small = {strip = "nhv_compass_small.png", frame = "nhv_compass_small_frame.png",
		mark = "nhv_compass_small_mark.png", size = {x = 160, y = 24}, y = 4, mark_y = 1},
}
-- (with the side bars outside retro mode: as it is in retro mode, at the
-- bars' scale - not grown with the HUD size)
function hud.place_compass(player)
	if not hud.ids.compass then
		return
	end
	local small = core.settings:get_bool("nhv_retro", false)
	local f = 1
	local info = core.get_player_window_information(player:get_player_name())
	local real = info and info.real_hud_scaling and info.real_hud_scaling > 0 and info.real_hud_scaling or 1
	local bar = nhv.sidebars and nhv.sidebars.bar_scale(player)
	if bar then
		small, f = true, bar / real
	end
	local c = small and COMPASS.small or COMPASS.big
	-- (the engine draws the strip at its size in screen pixels, not HUD
	-- units, and moves it by the HUD size without the screen's density:
	-- made the frame's own size and place, which do grow with them)
	local hud_size = tonumber(core.settings:get("hud_scaling")) or 1
	local density = real / math.max(0.01, hud_size)
	player:hud_change(hud.ids.compass, "text", c.strip)
	player:hud_change(hud.ids.compass, "size", {x = c.size.x * f * real, y = c.size.y * f * real})
	player:hud_change(hud.ids.compass, "offset", {x = 0, y = c.y * f * density})
	player:hud_change(hud.ids.compass_frame, "text", c.frame)
	player:hud_change(hud.ids.compass_frame, "offset", {x = 0, y = c.y * f})
	player:hud_change(hud.ids.compass_frame, "scale", {x = f, y = f})
	player:hud_change(hud.ids.compass_mark, "text", c.mark)
	player:hud_change(hud.ids.compass_mark, "offset", {x = 0, y = c.mark_y * f})
	player:hud_change(hud.ids.compass_mark, "scale", {x = f, y = f})
end

local fade = {from = 0, to = 0, t0 = 0, dur = 0, c0 = {0, 0, 0}, c1 = {0, 0, 0}}
local function fade_t()
	local t = fade.dur > 0 and (core.get_us_time() - fade.t0) / 1e6 / fade.dur or 1
	return math.max(0, math.min(1, t))
end
function hud.fade_level()
	return fade.from + (fade.to - fade.from) * fade_t()
end
-- color ("#RRGGBB", black if not given): the fade's colour; from_color:
-- the colour it turns from as it goes (white to black...)
local function rgb(c)
	return {tonumber(c:sub(2, 3), 16), tonumber(c:sub(4, 5), 16), tonumber(c:sub(6, 7), 16)}
end
function hud.fade(to, seconds, color, from_color)
	local c1 = rgb(color or "#000000")
	fade = {from = hud.fade_level(), to = to, t0 = core.get_us_time(), dur = seconds or 0,
		c0 = from_color and rgb(from_color) or c1, c1 = c1}
	-- (at once: drawn now, not at the next step - nothing under it shows a
	-- frame first)
	local player = nhv.player.get()
	if (seconds or 0) <= 0 and player then
		hud.update_fade(player)
	end
end
local function fade_color()
	-- (in 16 steps: few different textures)
	local t = math.floor(fade_t() * 16 + 0.5) / 16
	local c = {}
	for i = 1, 3 do
		c[i] = math.floor(fade.c0[i] + (fade.c1[i] - fade.c0[i]) * t + 0.5)
	end
	return ("#%02X%02X%02X"):format(c[1], c[2], c[3])
end

-- the fade's layer as it is now
function hud.update_fade(player)
	if hud.ids.fade then
		-- (steps of 8 keep the number of different textures small)
		local a = math.floor(hud.fade_level() * 255 / 8 + 0.5) * 8
		local tex = nhv.theme.veil(player, fade_color(), a)
		if tex ~= fade_shown then
			fade_shown = tex
			player:hud_change(hud.ids.fade, "text", tex)
		end
	end
end

-- a flash of colour over the screen (full: all of it, else at its edges);
-- seconds: a long one (an exploding light) starts fully opaque and fades
-- away slowly
function hud.flash(color, strength, full, seconds)
	flash = {color = color or "#FF2020", t0 = core.get_us_time(),
		strength = math.max(0.2, math.min(1, strength or 1)), full = full, seconds = seconds}
end

-- A white flash for lightning and a camera going off (not while you're
-- blind): their hooks (sound.hook), and a lightning ray fired (rays.lua)
local WHITE_FLASH = {
	lightning = {0.85, 0.45},
	camera = {0.7, 0.3},
}
local FLASH_HOOKS = {
	artifact_lightning = "lightning", -- (Mjollnir)
	bolt_of_lightning = "lightning",  -- (a monster's spell)
	lightning_flash = "lightning",    -- (a wand of lightning: at yourself, up or
	                                  -- down, engraving, broken)
	camera_flash = "camera",
}
function hud.white_flash(kind)
	local h = nh.snap and nh.snap.hero
	local f = WHITE_FLASH[kind]
	if f and not (h and U.has(h.flags, U.HERO.BLIND)) then
		hud.flash("#FFFFFF", f[1], true, f[2])
	end
end

function hud.hook_flash(id)
	if FLASH_HOOKS[id] then
		hud.white_flash(FLASH_HOOKS[id])
	end
end

local tick = 0
core.register_globalstep(function(dtime)
	tick = tick + dtime
	local player = nhv.player.get()
	if not player or not hud.ids.msg then
		return
	end
	shake_conditions(player, dtime)
	update_map_arrow(player)
	update_map_icons(player)
	hud.update_near_icons(player)
	hud.update_fade(player)
	if flash then
		local t = (core.get_us_time() - flash.t0) / 1e6 / (flash.seconds or FLASH_S)
		local tex = "blank.png"
		if t < 1 then
			-- (steps of 16 keep the number of different textures small)
			local k = flash.seconds and (1 - t) ^ 1.5 * 255 or (1 - t) * 230
			local a = math.min(255, math.floor(k * flash.strength / 16 + (flash.seconds and 0.999 or 0)) * 16)
			if flash.full then
				tex = nhv.theme.veil(player, flash.color, a)
			else
				tex = ("nhv_vignette.png^[multiply:%s^[opacity:%d"):format(flash.color, a)
			end
		else
			flash = nil
		end
		if tex ~= flash_shown then
			flash_shown = tex
			player:hud_change(hud.ids.flash, "text", tex)
		end
	end
	if tick > 0.2 then
		tick = 0
		update_messages(player)
		-- (a menu opened or closed over it; the square's things changed)
		update_here(player, nh.snap)
		-- (the message can come before the hero's new square - after a
		-- level change, say -: the square it's on settles for a second)
		local age = inscr and core.get_us_time() / 1e6 - inscr.t
		if inscr and age < 1 then
			inscr.square = hero_square()
		elseif inscr and (hero_square() ~= inscr.square or age > INSCR_TTL
				or (nhv.title and nhv.title.open) or hud.big_map or nhv.screens.chat_open()) then
			clear_inscription(player)
		end
	end
end)

-- Messages about bumping into things make no sense with free movement:
-- your body just collides. Lua patterns, matched against the message.
-- (pushing a boulder only happens when you walk into it on purpose, so why
-- it won't move - "in vain", a monster behind it - is always shown)
local SILENCED = {
	"^You stop%.", "in your way", "^You move right into", "^Pardon me",
	"^There is a boulder in your way", "^You cannot pass",
	"^You don't have enough room to maneuver", "^You can't move diagonally",
	"^Your body is too large to fit", "^You try to squeeze",
	"^There is an obstacle there", "^You harmlessly attack thin air",
	"^You already found a monster", "^There's a .* in the way",
	"blocks your way", "blocks your path",
	"^You can.t move past", "in the way%.$", "^You swap places with",
	-- (the game's NetHack options are applied quietly at every start)
	"^Fruit is now ", "option toggled o[nf]f?%.$",
}

function hud.silenced(text)
	for _, pat in ipairs(SILENCED) do
		if text:find(pat) then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- the Amulet
-- Wearing or wielding the Amulet of Yendor, now and then it feels warm,
-- very warm or hot: how near the magic portal is (wizard.c's amulet). That
-- has a line of its own, at the bottom in the middle, coloured by how near
-- - warm yellow, very warm orange, hot red - fading slowly away a second
-- after it shows; it's in the log too, not with the other messages.
local AMULET = {
	{pat = "feels? hot!$", color = 0xFF3A28},
	{pat = "feels? very warm%.$", color = 0xFF9A30},
	{pat = "feels? warm%.$", color = 0xFFE070},
}
local AMULET_HOLD, AMULET_FADE = 3.0, 4.0 -- (seconds)
local amulet_line = nil -- {id=, color=, t=} while shown

function hud.amulet_feel(text)
	if not text:find("Amulet of Yendor") then
		return false
	end
	local color
	for _, a in ipairs(AMULET) do
		if text:find(a.pat) then
			color = a.color
			break
		end
	end
	if not color then
		return false
	end
	local player = nhv.player.get()
	if not player then
		return true
	end
	core.chat_send_player(player:get_player_name(), text) -- (the log)
	-- (a line over the status line, wherever the HUD's layout has put it)
	local st = hud.ids.status and player:hud_get(hud.ids.status)
	local y = (st and st.offset and st.offset.y or -90) - 48
	if not amulet_line then
		amulet_line = {id = player:hud_add({
			type = "text", position = {x = 0.5, y = 1}, alignment = {x = 0, y = -1},
			offset = {x = 0, y = y}, size = {x = 1.5, y = 0}, number = color, text = text,
			z_index = 30,
		})}
	else
		player:hud_change(amulet_line.id, "text", text)
		player:hud_change(amulet_line.id, "offset", {x = 0, y = y})
	end
	amulet_line.color, amulet_line.t = color, core.get_us_time() / 1e6
	player:hud_change(amulet_line.id, "number", color)
	return true
end

core.register_globalstep(function()
	local line = amulet_line
	if not line then
		return
	end
	local player = nhv.player.get()
	local age = core.get_us_time() / 1e6 - line.t
	if not player or age > AMULET_HOLD + AMULET_FADE then
		if player then
			player:hud_remove(line.id)
		end
		amulet_line = nil
		return
	end
	if age > AMULET_HOLD then
		-- (fading: the colour's alpha, from solid down to nearly clear - 0
		-- would be solid again)
		local a = math.max(1, math.floor(255 * (1 - (age - AMULET_HOLD) / AMULET_FADE)))
		player:hud_change(line.id, "number", a * 0x1000000 + line.color)
	end
end)

core.register_on_leaveplayer(function()
	amulet_line = nil
end)

nh.on_event(function(evs)
	-- (offering the Amulet on your own high altar: the ascension's scene,
	-- its lines said there: cutscene.lua)
	nhv.cutscene.ascension_check(evs)
	for i, ev in ipairs(evs) do
		if (ev.kind == "message" or ev.kind == "raw") and not hud.silenced(ev.text) then
			if hud.amulet_feel(ev.text) then -- luacheck: ignore 542
				-- (its own line: above)
			elseif nhv.cutscene.ascension_line(ev.text) then
				local player = nhv.player.get()
				if player then
					core.chat_send_player(player:get_player_name(), ev.text)
				end
			elseif hud.inscription(ev.text) or (nhv.speech and nhv.speech.take(evs, i)) then
				-- (not with the messages - an inscription, or a spoken line:
				-- over the speaker's head or in its own box, speech.lua -
				-- but still in the log)
				local player = nhv.player.get()
				if player then
					core.chat_send_player(player:get_player_name(), ev.text)
				end
			else
				hud.message(ev.text)
			end
		end
	end
end)

local last_hp
nh.on_snapshot(function(snap)
	local player = nhv.player.get()
	if not snap or not player or not hud.ids.status then
		return
	end
	local h = snap.hero
	show_status(player, h)
	update_meters(player, h)
	update_here(player, snap)
	if hud.big_map then
		update_tiles(player, snap)
	elseif hud.near_map() then
		update_near(player, snap)
	else
		player:hud_change(hud.ids.map, "text", map_png(snap))
	end
	place_level(player)
	if last_hp and h.hp < last_hp then
		hud.flash("#FF2020", 0.5 + (last_hp - h.hp) / math.max(1, h.hpmax) * 2.5)
	elseif last_hp and h.hp >= last_hp + math.max(3, h.hpmax / 5) then
		hud.flash("#30FF60", 0.7) -- (healed a good chunk; not each point regained)
	end
	last_hp = h.hp
	local look = U.has(h.flags, U.HERO.ASLEEP) and "asleep"
		or U.has(h.flags, U.HERO.HELPLESS) and "frozen" or nil
	if look ~= sleep_shown and hud.ids.sleep then
		sleep_shown = look
		player:hud_change(hud.ids.sleep, "text", look == "asleep" and "[fill:16x16:#000010^[opacity:150"
			or look == "frozen" and "[fill:16x16:#5070A0^[opacity:90" or "blank.png")
	end
	-- blindness (or inside a worm): black fog that hides everything beyond
	-- arm's reach
	local blind = U.sees_blind(nh.snap)
	if blind ~= hud.blind then
		hud.blind = blind
		hud.apply_fog(player)
	end
end)

return hud
