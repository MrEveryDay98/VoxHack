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
