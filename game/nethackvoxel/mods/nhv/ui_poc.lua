-- The menu revamp's proof of concept (docs/menu-revamp.md), step 3: a screen
-- on the new layer (RmlUi), built in Lua, its clicks handled as a
-- formspec's. /nhvui opens it; /nhvui reload sends the stylesheet again
-- (after editing ui/retro.rcss). (Goes when the proof of concept is done.)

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
	description = "(VoxHack) the new menu layer's test screen (reload: its stylesheet again)",
	func = function(pname, param)
		local player = core.get_player_by_name(pname)
		if not player then
			return true
		end
		if param == "reload" then
			screens.ui_theme(player)
		else
			open(player)
		end
		return true
	end,
})
