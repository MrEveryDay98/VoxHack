-- The menu revamp's proof of concept (docs/menu-revamp.md): a screen on the
-- new layer (RmlUi), built in Lua, its clicks handled as a formspec's.
-- With the new menus on (/nhvui on - the setting nhv_new_menus; /nhvui off)
-- NetHack's questions and menus, the death scene's question and the wiki go
-- on the new layer too: ui.lua, death.lua, wiki.lua. /nhvui opens the test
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
			return true, "The new menus: " .. param
		else
			open(player)
		end
		return true
	end,
})
