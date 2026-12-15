-- Every screen the game shows (its formspecs), through one place: phase 0 of
-- the menu revamp (docs/menu-revamp.md). Nothing looks different; what it
-- adds:
--   screens.show(player, formname, fs, opts)   core.show_formspec, plus
--       opts.dismiss = "ask": a click beside it doesn't close it (Esc or a
--       button only - the engine's nhv_click_outside)
--   screens.close(player, formname)            core.close_formspec ("" or
--       nil: whatever is on screen)
--   screens.current(player)                    the formname on screen, or nil
--   screens.is_open(player, formname)
--   screens.on(names, fn)                      fn(player, formname, fields)
--       for those formnames (a name or a list; "" is the inventory's and
--       the pause menu's), as core.register_on_player_receive_fields: true
--       when handled. Handlers run in the order they were added.
-- and one guard: what comes back from a screen that has been replaced since
-- (a click on it on its way as another opened) is dropped - only its
-- closing (quit) still gets through, as handlers may tidy up on it.
--
-- (player: a player object or a player's name. The editors keep their own
-- core handlers: they stay as they are.)

local screens = {}
nhv.screens = screens

local current = {} -- player name -> the formname on screen
local shown_at = {} -- player name -> when it was shown (µs)
local handlers = {} -- {names = set of formnames, fn = fn}, in order

local function pname_of(player)
	if type(player) == "string" then
		return player
	end
	return player and player:is_player() and player:get_player_name() or nil
end

-- (what's on screen, kept by core.show_formspec itself - close_formspec is
-- a show of "" - so a show from anywhere, routed here or not, counts: the
-- guard below can trust it)
local raw_show = core.show_formspec
function core.show_formspec(pname, formname, fs)
	if fs == "" then
		-- (the engine closes it only if it's the one on screen; "" any)
		if formname == "" or current[pname] == formname then
			current[pname] = nil
		end
	else
		current[pname] = formname
		shown_at[pname] = core.get_us_time()
	end
	return raw_show(pname, formname, fs)
end

core.register_on_leaveplayer(function(player)
	current[player:get_player_name()] = nil
end)

function screens.show(player, formname, fs, opts)
	local pname = pname_of(player)
	if not pname then
		return
	end
	if opts and opts.dismiss == "ask" then
		fs = fs .. "nhv_click_outside[false]"
	end
	core.show_formspec(pname, formname, fs)
end

function screens.close(player, formname)
	local pname = pname_of(player)
	if pname then
		-- (a screen of that name on the new layer, too)
		if formname and formname ~= "" and screens.ui_is_open then
			screens.ui_close(pname, formname)
		end
		core.close_formspec(pname, formname or "")
	end
end

function screens.current(player)
	local pname = pname_of(player)
	return pname and current[pname]
end

function screens.is_open(player, formname)
	local pname = pname_of(player)
	return pname ~= nil and current[pname] == formname
end

function screens.on(names, fn)
	local set = {}
	for _, n in ipairs(type(names) == "table" and names or {names}) do
		set[n] = true
	end
	handlers[#handlers + 1] = {names = set, fn = fn}
end

core.register_on_player_receive_fields(function(player, formname, fields)
	local mine = false
	for _, h in ipairs(handlers) do
		if h.names[formname] then
			mine = true
			break
		end
	end
	if not mine then
		return false -- (the editors' own, or Luanti's)
	end
	local pname = player:get_player_name()
	if formname ~= "" then
		if fields.quit then
			if current[pname] == formname then
				current[pname] = nil -- (before its handler: it may show another)
			end
		elseif current[pname] ~= formname then
			if core.settings:get_bool("nhv_debug") then
				core.log("action", ("[nhv] screens: dropped %s from %s (on screen: %s)"):format(
					core.write_json(fields), formname, tostring(current[pname])))
			end
			return true
		end
	end
	for _, h in ipairs(handlers) do
		if h.names[formname] and h.fn(player, formname, fields) then
			return true
		end
	end
	return false
end)

-- ------------------------------------------------- the new layer (RmlUi)
-- The menu revamp's proof of concept (docs/menu-revamp.md): screens drawn by
-- the engine's RmlUi, sent as trees of nodes (core.nhv_ui_send). What's done
-- on them comes back to the same handlers as formspecs' (screens.on), as
-- fields - the values of its text fields, sliders, choices and key
-- captures (by id: the text, the number, the place in the list from 1, the
-- key) and what was done: a button or link clicked, its id = "1"; a control
-- changed, its id = its new value (a toggle's "true" or "false", tabs' tab
-- from 1 - only then, as a formspec's checkboxes and tabs); Enter in
-- a text field, key_enter = "true" and key_enter_field = its id (as a
-- formspec's); a key the screen passes on, key = its setting value
-- ("SYSTEM_SCANCODE_59"), key_name, key_char; Esc (or a close key, or a
-- click beside it if dismiss = "local"), quit = "true" (the screen closed
-- first, as a formspec is).
--   screens.ui_enabled()                        the new menus on (the
--       setting nhv_new_menus: /nhvui on, /nhvui off)
--   screens.ui_open(player, name, tree, opts)   opts: layer ("modal", or
--       "panel": part of the HUD, behind), capture (default true: takes the
--       mouse and keys - the game paused, the cursor freed), keys ({y =
--       "yes", Enter = "ok"}: a key works a control), fade_in (seconds),
--       pause (the game paused under it, as the pause menu does - the
--       server's steps stop: only what's done on it runs), dismiss ("ask",
--       the default: a click beside it does nothing; "local": it closes it),
--       close_keys ({"keymap_nhv_wiki", "KEY_F2"}: keys closing it - a key
--       setting's, whatever it's bound to, or a key's own name), pass_keys
--       (keys it has no use for come back, as above)
--   screens.ui_patch(player, name, id, changes) changes: text, class,
--       texture, color, checked, value, options, key, disabled, children
--       (all made again)
--   screens.ui_close(player, name, opts)        opts.fade_out (seconds)
--   screens.ui_is_open(player, name)
--   screens.ui_theme(player)                    the stylesheet sent again
--   screens.tile(tile)                          NetHack's tile's picture
-- A node: {type = ..., id = ..., class = "a b", text = ..., color =
-- "#rrggbb", width = / height = / left = / top = (dp), disabled = true,
-- children = {...}}, its type one of
--   containers: panel, row, column, stack, scroll, list, grid (columns = n:
--       its children across, n a row)
--   text and pictures: label, span, link, image (texture = a texture
--       string), tile (tile = NetHack's tile: its picture), bar (value = 0
--       ... 1), spacer
--   controls: button; toggle (checked; its text after a box); textinput
--       (value; max_length; live: every change sent as it's typed);
--       slider (value, min, max, step); choice (options = {"a", "b"},
--       value = 1...); tabs (children = {{type = "tab", title = "Game",
--       id = ..., children = {...}}, ...}, value = the tab shown, 1...:
--       switched in the engine at once, LB / RB too - then said);
--       keycapture (key = its setting value; text = its name: pressed, the
--       next key is its new one)
-- Text is only ever text, never markup; looks are the stylesheets': where
-- things go (ui/layout.rcss), then the menu style's (ui/retro.rcss or
-- ui/modern.rcss), in dp - a dp the text size (theme.ui_scale).
-- Every open and patch is a new revision: something done on an older one,
-- or on a screen since closed, is dropped (as for formspecs above).

local RCSS = core.get_modpath("nhv") .. DIR_DELIM .. "ui" .. DIR_DELIM
-- player name -> {themed = bool, rev = n, open = {name -> rev}, modal =
-- {name -> {rev = n, at = µs}} (those taking the mouse and keys)}
local ui = {}

local function ui_state(pname)
	local st = ui[pname]
	if not st then
		st = {rev = 0, open = {}, modal = {}}
		ui[pname] = st
	end
	return st
end

local function ui_send(pname, ops)
	core.nhv_ui_send(pname, core.write_json({v = 1, ops = ops}))
end

local function read_sheet(name)
	local f = io.open(RCSS .. name, "r")
	local rcss = f and f:read("*a") or ""
	if f then
		f:close()
	end
	return rcss
end

-- (read each time: an edited stylesheet shows with /nhvui reload)
local function theme_op()
	local retro = nhv.theme.retro()
	return {op = "theme", scale = nhv.theme.text_scale(), smooth = not retro,
		rcss = read_sheet("layout.rcss") .. "\n" .. read_sheet(retro and "retro.rcss" or "modern.rcss")}
end

function screens.ui_enabled()
	return core.settings:get_bool("nhv_new_menus", false)
end

function screens.tile(tile)
	local def = core.registered_items[nhv_tiles.item(tile)]
	return def and def.inventory_image or "blank.png"
end

function screens.ui_theme(player)
	local pname = pname_of(player)
	if pname then
		ui_state(pname).themed = true
		ui_send(pname, {theme_op()})
	end
end

-- the menu style or the text size changed (theme.apply): sent again, if
-- they have one - else it goes with their first screen
function screens.ui_restyle(player)
	local pname = pname_of(player)
	if pname and ui[pname] and ui[pname].themed then
		screens.ui_theme(player)
	end
end

-- (what the engine has no type for, made of what it has: a tile, its
-- picture; a toggle's text, after its box - the tree changed in place)
local function lower(node)
	if type(node) ~= "table" then
		return node
	end
	if node.type == "tile" then
		node.type = "image"
		node.texture = node.texture or screens.tile(node.tile)
		node.tile = nil
	elseif node.type == "toggle" and node.text and not node.children then
		node.children = {{type = "span", class = "check"}, {type = "span", class = "toggle-text", text = node.text}}
		node.text = nil
	end
	for _, child in ipairs(node.children or {}) do
		lower(child)
	end
	return node
end

function screens.ui_open(player, name, tree, opts)
	local pname = pname_of(player)
	if not pname then
		return
	end
	opts = opts or {}
	lower(tree)
	if current[pname] == name then
		core.close_formspec(pname, name) -- (the formspec of that name gives way)
	end
	local st = ui_state(pname)
	local ops = {}
	if not st.themed then
		st.themed = true
		ops[1] = theme_op()
	end
	st.rev = st.rev + 1
	st.open[name] = st.rev
	st.modal[name] = opts.capture ~= false and {rev = st.rev, at = core.get_us_time()} or nil
	ops[#ops + 1] = {op = "open", screen = name, rev = st.rev, layer = opts.layer or "modal",
		capture = opts.capture ~= false, keys = opts.keys, fade_in = opts.fade_in, tree = tree,
		pause = opts.pause or nil, dismiss = opts.dismiss, close_keys = opts.close_keys,
		pass_keys = opts.pass_keys or nil}
	ui_send(pname, ops)
end

function screens.ui_patch(player, name, id, changes)
	local pname = pname_of(player)
	local st = pname and ui[pname]
	if not st or not st.open[name] then
		return
	end
	st.rev = st.rev + 1
	st.open[name] = st.rev
	local op = {op = "patch", screen = name, rev = st.rev, id = id}
	for k, v in pairs(changes) do
		op[k] = v
	end
	for _, child in ipairs(op.children or {}) do
		lower(child)
	end
	ui_send(pname, {op})
end

function screens.ui_close(player, name, opts)
	local pname = pname_of(player)
	local st = pname and ui[pname]
	if st and st.open[name] then
		st.open[name] = nil
		st.modal[name] = nil
		ui_send(pname, {{op = "close", screen = name, fade_out = opts and opts.fade_out}})
	end
end

function screens.ui_is_open(player, name)
	local pname = pname_of(player)
	return pname ~= nil and ui[pname] ~= nil and ui[pname].open[name] ~= nil
end

core.register_on_leaveplayer(function(player)
	ui[player:get_player_name()] = nil
end)

core.register_on_nhv_ui_event(function(player, json)
	local pname = player:get_player_name()
	local ev = core.parse_json(json)
	if type(ev) ~= "table" or ev.v ~= 1 or type(ev.screen) ~= "string" then
		return
	end
	local st = ui[pname]
	local rev = st and st.open[ev.screen]
	if not rev or ev.rev ~= rev then
		if core.settings:get_bool("nhv_debug") then
			core.log("action", ("[nhv] screens: dropped %s (revision %s; now %s)"):format(
				json, tostring(ev.rev), tostring(rev)))
		end
		return true
	end
	-- (every control's value, as a formspec's fields)
	local fields = {}
	if type(ev.values) == "table" then
		for k, v in pairs(ev.values) do
			if type(k) == "string" and type(v) == "string" then
				fields[k] = v
			end
		end
	end
	local id = type(ev.id) == "string" and ev.id ~= "" and ev.id or nil
	local value = type(ev.value) == "string" and ev.value or ""
	if ev.type == "click" and id then
		fields[id] = "1"
	elseif ev.type == "change" and id then
		fields[id] = value
	elseif ev.type == "submit" and id then
		fields[id] = value
		fields.key_enter, fields.key_enter_field = "true", id
	elseif ev.type == "key" and type(ev.key) == "string" then
		fields.key, fields.key_name = ev.key, value
		fields.key_char = type(ev.char) == "string" and ev.char or nil
	elseif ev.type == "close_request" then
		screens.ui_close(player, ev.screen)
		fields.quit = "true"
	else
		return true
	end
	for _, h in ipairs(handlers) do
		if h.names[ev.screen] and h.fn(player, ev.screen, fields) then
			return true
		end
	end
	return true
end)

-- ---------------------------------------- what takes the game's place
-- One answer to "is something up that the game waits behind?" (the menu
-- revamp's stack): a formspec (one at a time) and the new layer's screens
-- that take the mouse and keys (the newest on top), known here the moment
-- Lua shows them; the engine's own menus (the pause menu, the inventory,
-- Luanti's dialogs) and the chat prompt, as the engine says (/nhvmenu: its
-- menu stack filled or emptied; /nhvchat). What Lua thinks is up when the
-- engine's menus have been empty a second (closed under it: the pause menu
-- takes a formspec's place without a word) is forgotten.
--   screens.top(player)         the newest: a new-layer screen's name, else
--       the formspec's; else "engine" (one of its own), "chat"; nil: none
--   screens.any_modal(player)   a screen up, or one of the engine's menus
--       (player nil: anyone's - there's one player)
--   screens.chat_open()         the chat prompt (NetHack's command line)
--   screens.set_chat(open)      (a line sent: it's gone)
local engine_menu, chat = false, false
local engine_closed_at = 0 -- (when its menus emptied, µs)

local function ui_top(pname)
	local st = ui[pname]
	local best, rev
	for name, m in pairs(st and st.modal or {}) do
		if not rev or m.rev > rev then
			best, rev = name, m.rev
		end
	end
	return best
end

function screens.top(player)
	local pname = pname_of(player)
	local top = pname and (ui_top(pname) or current[pname])
	if top then
		return top
	end
	return engine_menu and "engine" or chat and "chat" or nil
end

function screens.any_modal(player)
	if engine_menu then
		return true
	end
	if player then
		local pname = pname_of(player)
		return pname ~= nil and (current[pname] ~= nil or (ui[pname] ~= nil and next(ui[pname].modal) ~= nil))
	end
	if next(current) then
		return true
	end
	for _, st in pairs(ui) do
		if next(st.modal) then
			return true
		end
	end
	return false
end

function screens.chat_open()
	return chat
end

function screens.set_chat(open)
	chat = open and true or false
end

core.register_chatcommand("nhvmenu", {
	description = "(VoxHack) the engine's menus: open (one up) or close (none)",
	func = function(pname, param)
		engine_menu = param == "open"
		if not engine_menu then
			engine_closed_at = core.get_us_time()
		end
		if engine_menu and nhv.cutscene and nhv.cutscene.active and not nhv.cutscene.menus_ok then
			screens.close(pname, "") -- (no inventory during a cutscene; the
			-- ascension's questions once it lets them: cutscene.lua)
		end
		return true
	end,
})

core.register_chatcommand("nhvchat", {
	description = "(VoxHack) the chat prompt opened/closed",
	func = function(_, param)
		chat = param == "open"
		return true
	end,
})

-- (what's thought up but isn't: the engine's menus empty a second, and it
-- shown more than a second ago - not one on its way, its menu not yet up)
core.register_globalstep(function()
	if engine_menu or engine_closed_at == 0 then
		return
	end
	local now = core.get_us_time()
	if now - engine_closed_at < 1e6 then
		return
	end
	for pname, name in pairs(current) do
		if now - (shown_at[pname] or 0) >= 1e6 then
			core.log("action", ("[nhv] screens: %s isn't on screen any more (the engine's menus are empty): forgotten"):format(name))
			current[pname] = nil
		end
	end
	for pname, st in pairs(ui) do
		for name, m in pairs(st.modal) do
			if now - m.at >= 1e6 then
				core.log("action", ("[nhv] screens: %s isn't taking the keys (the engine's menus are empty): closed"):format(name))
				screens.ui_close(pname, name)
			end
		end
	end
end)
