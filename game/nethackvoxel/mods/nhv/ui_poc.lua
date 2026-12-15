-- The menu revamp's proof of concept (docs/menu-revamp.md): a screen on the
-- new layer (RmlUi), built in Lua, its clicks handled as a formspec's; and,
-- with the new menus on (/nhvui on - the setting nhv_new_menus; /nhvui off),
-- a status panel on the HUD's layer, kept up to date by patches. (NetHack's
-- questions and menus, the death scene's question and the wiki go on the
-- new layer too then: ui.lua, death.lua, wiki.lua.) /nhvui opens the test
-- screen; /nhvui reload sends the stylesheet again (after editing
-- ui/retro.rcss). (Goes when the proof of concept is done.)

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
	local dp = math.max(1, math.floor(nhv.theme.text_scale() + 0.5))
	return math.floor(g.w * g.k / dp) + 8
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

core.register_chatcommand("nhvui", {
	description = "(VoxHack) the new menu layer: its test screen; on, off: the new menus; "
		.. "reload: its stylesheet again",
	func = function(pname, param)
		local player = core.get_player_by_name(pname)
		if not player then
			return true
		end
		if param == "reload" then
			screens.ui_theme(player)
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
