-- The menu revamp's proof of concept (docs/menu-revamp.md): a screen on the
-- new layer (RmlUi), built in Lua, its clicks handled as a formspec's; and,
-- with the new menus on (/nhvui on - the setting nhv_new_menus; /nhvui off),
-- a status panel on the HUD's layer, kept up to date by patches. (NetHack's
-- questions and menus, the death scene's question and the wiki go on the
-- new layer too then: ui.lua, death.lua, wiki.lua.) /nhvui opens the test
-- screen; /nhvui widgets, one with every control (what each sends, said in
-- the chat); /nhvui reload sends the stylesheet again (after editing
-- one: ui/*.rcss). (Goes when the proof of concept is done.)

local screens = nhv.screens
local NAME = "nhv:ui_poc"
local counts = {} -- player name -> {yes = n, no = n}

local function status(c)
	return ("You clicked Yes %d and No %d times."):format(c.yes, c.no)
end

local function open(player)
	local c = {yes = 0, no = 0}
	counts[player:get_player_name()] = c
	screens.ui_open(player, NAME, {type = "panel", class = "dialog", children = {
		{type = "label", class = "title", text = "The new menu layer"},
		{type = "row", children = {
			{type = "image", texture = "nhv_ui_slot.png"},
			{type = "label", text = "Sent from Lua as a tree of nodes. Click a button, or press y or n; Esc closes."},
		}},
		{type = "label", id = "status", text = status(c)},
		{type = "row", children = {
			{type = "button", id = "yes", text = "Yes"},
			{type = "button", id = "no", text = "No"},
			{type = "spacer"},
			{type = "button", id = "close", text = "Close"},
		}},
	}}, {keys = {y = "yes", n = "no"}})
end

-- every control, for trying them: what's done on them said in the chat
local WIDGETS = "nhv:ui_widgets"

local function open_widgets(player)
	local cells = {}
	for i = 1, 6 do
		cells[i] = {type = "button", id = "cell" .. i, text = "Cell " .. i}
	end
	screens.ui_open(player, WIDGETS, {type = "panel", class = "dialog", width = 460, children = {
		{type = "label", class = "title", text = "Every control"},
		{type = "tabs", id = "tabs", children = {
			{type = "tab", title = "Controls", children = {
				{type = "row", children = {{type = "label", text = "Name (live)"},
					{type = "textinput", id = "name", value = "Agnes", live = true, max_length = 20}}},
				{type = "row", children = {{type = "label", text = "Note"},
					{type = "textinput", id = "note", value = ""}}},
				{type = "row", children = {{type = "label", text = "Volume"},
					{type = "slider", id = "vol", min = 0, max = 100, step = 5, value = 60}}},
				{type = "row", children = {{type = "label", text = "Time"},
					{type = "choice", id = "time", options = {"Real time", "Turn based", "Off"}, value = 2}}},
				{type = "toggle", id = "flat", text = "Flat sprites", checked = true},
				{type = "toggle", id = "shadows", text = "Shadows"},
				{type = "row", children = {{type = "label", text = "Search key"},
					{type = "keycapture", id = "k_search", key = "", text = "(press)"}}},
				{type = "row", children = {{type = "label", text = "A tile"}, {type = "tile", tile = 0}}},
			}},
			{type = "tab", title = "Grid", children = {
				{type = "grid", columns = 3, children = cells},
			}},
			{type = "tab", title = "Disabled", children = {
				{type = "row", children = {{type = "label", text = "Locked"},
					{type = "textinput", id = "locked", value = "can't edit", disabled = true}}},
				{type = "toggle", id = "off", text = "Greyed out", disabled = true},
			}},
		}},
		{type = "label", text = "Esc, F2 or a click beside it closes it; other keys are said."},
		{type = "row", class = "buttons", children = {
			{type = "button", id = "done", class = "default", text = "Done"},
		}},
	}}, {dismiss = "local", close_keys = {"keymap_nhv_wiki"}, pass_keys = true})
end

screens.on(WIDGETS, function(player, _, fields)
	core.chat_send_player(player:get_player_name(), "[widgets] " .. core.write_json(fields))
	if fields.done then
		screens.ui_close(player, WIDGETS)
	end
	return true
end)

screens.on(NAME, function(player, _, fields)
	local c = counts[player:get_player_name()]
	if not c then
		return true
	end
	if fields.yes or fields.no then
		c[fields.yes and "yes" or "no"] = c[fields.yes and "yes" or "no"] + 1
		screens.ui_patch(player, NAME, "status", {text = status(c)})
	elseif fields.close then
		screens.ui_close(player, NAME)
	end
	return true
end)

-- ---------------------------------------------------------------- status panel
-- Your name, HP and Pw as bars, your numbers: opened on the panel layer (it
-- doesn't take the mouse or keys), then only what changed is patched.
local PANEL = "nhv:status_panel"
local shown = {} -- player name -> id -> what it shows

-- where the panel goes (dp): past the left side bar, if they're on - as wide
-- as the window makes it now - else at the screen's left
local function panel_left(player)
	local g = nhv.sidebars.geometry(player)
	if not g then
		return 8
	end
	return math.floor(g.w * g.k / nhv.theme.ui_scale(player)) + 8
end

local function stat_values(player, h)
	local str = h.str > 18 and (h.str <= 118 and ("18/" .. (h.str - 18)) or tostring(h.str - 100))
		or tostring(h.str)
	local function frac(a, b)
		return b and b > 0 and math.max(0, math.min(1, a / b)) or 0
	end
	return {
		name = {text = player:get_player_name()},
		hp = {value = frac(h.hp, h.hpmax), text = ("HP %d(%d)"):format(h.hp or 0, h.hpmax or 0)},
		pw = {value = frac(h.pw, h.pwmax), text = ("Pw %d(%d)"):format(h.pw or 0, h.pwmax or 0)},
		stats1 = {text = ("St:%s Dx:%d Co:%d"):format(str, h.dex or 0, h.con or 0)},
		stats2 = {text = ("In:%d Wi:%d Ch:%d"):format(h.int or 0, h.wis or 0, h.cha or 0)},
		stats3 = {text = ("AC:%d Xp:%d $:%d"):format(h.ac or 0, h.xlvl or 0, h.gold or 0)},
		stats4 = {text = ("T:%d"):format(h.moves or 0)},
		panel = {left = panel_left(player)},
	}
end

local function same(a, b)
	return a and b and a.text == b.text and a.value == b.value and a.left == b.left
end

nhv.nh.on_snapshot(function(snap)
	local player = nhv.player.get()
	if not player then
		return
	end
	local pname = player:get_player_name()
	local h = snap and snap.hero
	if not (screens.ui_enabled() and h and h.hpmax) then
		if screens.ui_is_open(player, PANEL) then
			screens.ui_close(player, PANEL)
		end
		shown[pname] = nil
		return
	end
	local v = stat_values(player, h)
	if not screens.ui_is_open(player, PANEL) then
		local function bar(id, cls)
			return {type = "bar", id = id, class = cls, value = v[id].value, text = v[id].text}
		end
		local function label(id, cls)
			return {type = "label", id = id, class = cls, text = v[id].text}
		end
		screens.ui_open(player, PANEL, {type = "panel", id = "panel", class = "status-panel",
			left = v.panel.left, children = {
			label("name", "title"), bar("hp", "hp"), bar("pw", "pw"),
			label("stats1"), label("stats2"), label("stats3"), label("stats4"),
		}}, {layer = "panel", capture = false})
		shown[pname] = v
		return
	end
	local old = shown[pname] or {}
	for id, now in pairs(v) do
		if not same(old[id], now) then
			screens.ui_patch(player, PANEL, id, now)
		end
	end
	shown[pname] = v
end)

-- (the menu style, the sizes or the window changed between turns: the panel
-- beside the side bar still)
local since = 0
core.register_globalstep(function(dtime)
	since = since + dtime
	if since < 0.5 then
		return
	end
	since = 0
	for pname, v in pairs(shown) do
		local player = core.get_player_by_name(pname)
		if player and screens.ui_is_open(player, PANEL) then
			local left = panel_left(player)
			if left ~= v.panel.left then
				v.panel = {left = left}
				screens.ui_patch(player, PANEL, "panel", v.panel)
			end
		end
	end
end)

core.register_chatcommand("nhvui", {
	description = "(VoxHack) the new menu layer: its test screen; widgets: every control; "
		.. "on, off: the new menus; reload: its stylesheet again",
	func = function(pname, param)
		local player = core.get_player_by_name(pname)
		if not player then
			return true
		end
		if param == "reload" then
			screens.ui_theme(player)
		elseif param == "widgets" then
			open_widgets(player)
		elseif param == "on" or param == "off" then
			core.settings:set_bool("nhv_new_menus", param == "on")
			if param == "off" and screens.ui_is_open(player, PANEL) then
				screens.ui_close(player, PANEL)
			end
			return true, "The new menus: " .. param .. " (the status panel shows from the next turn)"
		else
			open(player)
		end
		return true
	end,
})
