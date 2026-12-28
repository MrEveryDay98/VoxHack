-- Game time, Superhot style.
--
-- Time runs only as the hero does: standing still it stops (MIN_SCALE,
-- 0 unless the setting nhv_time_min says otherwise), walking at full speed
-- it runs at 1. The rate eases toward its target so it never snaps (and
-- comes to a real stop, not a crawl).
--
-- Actions (attacks, using items) cost the NetHack time they really took
-- (a refused one, "You can't...", costs nothing). That time is paid from
-- what has built up toward the next turn first; the rest becomes "debt",
-- during which time runs at full rate (and no other action can start)
-- until it's paid. So game time never runs ahead of or behind the clock,
-- however fast you act.
--
-- An action that took many turns - an occupation: reading a spellbook,
-- eating a big meal, putting on armour (NetHack plays it out at once) -
-- holds you still while its time plays out, fast, as being helpless does:
-- not a long wait you could walk about in (clock.occupied).
--
-- Options > Time "Real time" (setting nhv_time_mode = realtime) turns the
-- Superhot part off: time always runs at the full rate. (Menus and prompts
-- still pause it, and the action wheel still slows it.)
--
-- Game time is measured in NetHack turns. At full rate RATE turns pass
-- per second, which matches walking one square per turn at speed 12.

local U = nhv.util
local nh = nhv.nh

local clock = {
	scale = 0,     -- current time rate (0..1)
	debt = 0,      -- turns an action still has to play out
	debt_total = 0, -- ... out of this many (for the cooldown bar)
	acc = 0,       -- turns accumulated toward the next tick
	game = 0,      -- total game time passed (turns)
}
nhv.clock = clock

clock.MIN_SCALE = tonumber(core.settings:get("nhv_time_min")) or 0
clock.RATE = 4 / 3          -- turns per second at full rate
clock.WALK = 4.0            -- nodes per second the hero walks at speed 12
clock.WHEEL_SLOW = 0.25     -- with the action wheel open, time runs this x the minimum
clock.FAST = 6              -- searching, helpless or occupied: time runs this x the full rate
clock.TRAVEL = 2            -- travelling (_): you walk this x your speed, and time runs so too
clock.OCCUPIED_TURNS = 3    -- an action owing more than this: you're occupied until it's paid
clock.occupied = false

-- Searching passes time fast: while Search is held (one search after
-- another; hotbar.lua) and while a counted search (Ctrl+X) plays out, time
-- runs FAST x the full rate - the world (monsters walking...) keeps up
-- with NetHack - and you stand still. It drops back to the usual rate the
-- moment it ends. Getting hurt stops a held search (until pressed again);
-- a counted one NetHack stops itself, as it would (each search waits for
-- the clock: nh.repeating).
clock.search_held = false
function clock.searching()
	return clock.search_held or nh.repeating
end

function clock.realtime()
	return core.settings:get("nhv_time_mode") == "realtime"
end

-- NetHack speed of the hero (12 = normal)
function clock.hero_speed()
	local h = nh.snap and nh.snap.hero
	if not h then
		return 12
	end
	local s = 12
	if U.has(h.flags, U.HERO.VFAST) then
		s = 20
	elseif U.has(h.flags, U.HERO.FAST) then
		s = 16
	end
	if U.has(h.flags, U.HERO.POLY) and h.speed and h.speed > 0 then
		s = h.speed
	end
	return s
end

-- NetHack's encumbrance slows you: Burdened 3/4, Stressed 1/2, Strained
-- 1/4, Overtaxed 1/8 of your speed; Overloaded you can't move at all
clock.ENCUMBRANCE = {[0] = 1, 0.75, 0.5, 0.25, 0.125, 0}

-- how fast the hero really moves (12 = normal), carrying what it carries
-- Punished, dragging the heavy iron ball behind you (its chain taut,
-- mobs.lua) costs NetHack a turn more for every step: half speed
clock.DRAG_BALL = 0.5
function clock.move_speed()
	local h = nh.snap and nh.snap.hero
	local s = clock.hero_speed() * (clock.ENCUMBRANCE[h and h.encumbrance or 0] or 1)
	if nhv.mobs and nhv.mobs.dragging then
		s = s * clock.DRAG_BALL
	end
	return s
end

-- The Plane of Air: walking in thin air (neither flying nor levitating),
-- NetHack fails three steps in four ("You tumble in place."), each a turn
-- - so a square takes four turns on the whole. The body walks a quarter
-- as fast, time running as it would at a walk (nhcore lets the step itself
-- through: it was walked; hack.c's air_turbulence)
clock.AIR_WALK = 0.25
function clock.walk_speed()
	local s = clock.move_speed()
	local h = nh.snap and nh.snap.hero
	if nhv.terrain and nhv.terrain.sky_floor == "air" and h
			and not U.has(h.flags, U.HERO.LEVITATE) and not U.has(h.flags, U.HERO.FLYING) then
		s = s * clock.AIR_WALK
	end
	return s
end

-- turns one hero action takes
function clock.action_turns()
	-- (carrying more, each action spans more turns, as in NetHack; even
	-- Overloaded, time still passes)
	return 12 / math.max(1.5, clock.move_speed())
end

function clock.busy()
	return clock.debt > 0
end

-- (capped: time owed can never pile up into a long stall)
clock.MAX_DEBT = 25
function clock.add_debt(turns)
	clock.debt = math.min(clock.debt + turns, clock.MAX_DEBT)
	clock.debt_total = clock.debt <= turns and clock.debt or math.max(clock.debt_total, clock.debt)
end

-- how much of the current action is left to play out (1 .. 0)
function clock.cooldown()
	if clock.debt <= 0 or clock.debt_total <= 0 then
		return 0
	end
	return math.min(1, clock.debt / clock.debt_total)
end

-- Advance the clock; returns game turns passed this step.
function clock.update(dtime, player)
	-- prompts, menus and the command line: paused
	local helpless = nh.helpless_wait()
	local travel = nh.travel_wait() or (nhv.player and nhv.player.traveling ~= nil)
	if not (nh.ready() or helpless or nh.travel_wait()) or nhv.ui.open or nhv.screens.chat_open() or nhv.screens.any_modal() then
		return 0
	end
	if nhv.cutscene and nhv.cutscene.active then
		clock.scale = 0 -- (a cutscene: time stands still, and starts again from rest)
		return 0
	end
	local v = player:get_velocity()
	local speed = math.sqrt(v.x * v.x + v.z * v.z)
	-- (walking flat out at the speed you can manage is full speed)
	local walk = math.max(0.1, clock.WALK * clock.walk_speed() / 12)
	local target = clock.MIN_SCALE + (1 - clock.MIN_SCALE) * math.min(1, speed / walk)
	-- (a ray you zapped: time runs until it has flown, or it would hang
	-- in the air until you moved)
	if clock.debt > 0 or clock.realtime() or (nhv.rays and nhv.rays.own_flying()) then
		target = 1
	end
	if nhv.wheel and nhv.wheel.is_open() then
		target = clock.MIN_SCALE * clock.WHEEL_SLOW -- choosing an action: nearly frozen
	end
	-- (searching, or helpless - asleep, frozen... - or occupied: fast
	-- forward, the world keeping up, until it ends)
	local fast = clock.searching() or helpless or clock.occupied
	if travel and not fast then
		-- (travelling: as fast as you walk there, each step its turn)
		target = clock.TRAVEL * math.max(0.1, clock.walk_speed() / 12)
		clock.scale = clock.scale + (target - clock.scale) * math.min(1, dtime * 10)
	elseif fast then
		target = clock.FAST
		clock.scale = clock.scale + (target - clock.scale) * math.min(1, dtime * 10)
	elseif clock.scale > 1 then
		clock.scale = target -- (searching just ended: straight back, no easing)
	else
		clock.scale = clock.scale + (target - clock.scale) * math.min(1, dtime * 10)
	end
	if target == 0 and clock.scale < 0.01 then
		clock.scale = 0 -- (stopped: no endless creeping toward 0)
	end
	local dtg = dtime * clock.scale * clock.RATE
	if clock.debt > 0 then
		clock.debt = clock.debt - dtg
		if clock.debt < 0 then
			clock.acc = clock.acc - clock.debt
			clock.debt = 0
		end
		if clock.debt <= 0 then
			clock.occupied = false
		end
	else
		clock.acc = clock.acc + dtg
	end
	-- (travelling: time that built up while the body caught up - a corner,
	-- a diagonal - isn't kept for afterwards: at most the next step's; once
	-- NetHack's done, the last square's walk takes no turn of its own)
	if travel then
		local step = clock.action_turns()
		clock.acc = math.min(clock.acc, nh.travel_wait() and step or step * 0.99)
	end
	clock.game = clock.game + dtg
	return dtg
end

-- Is a plain "time passes" tick due? (consumes it)
function clock.tick_due()
	local a = clock.action_turns()
	if clock.acc >= a then
		clock.acc = clock.acc - a
		return true
	end
	return false
end

-- Do an action that takes game time (charged when its result arrives).
-- (aimed first: whatever it throws or zaps goes where the crosshair points;
-- see actions.aim)
local NO_AIM = {tick = true, wait = true, attack = true, swing = true, escape = true, jump = true,
	search = true, search_count = true}
-- (zaps and spells fly straight where you look, not to a square; a wand of
-- digging still digs along NetHack's 8 directions, whatever the aim)
-- (a kick too: what's kicked flies on the way you look)
-- (throwing and firing too: what's thrown goes along your crosshair's line,
-- hitting the first body on it - not at the middle of a square)
local FREE_AIM = {zap = true, spell = true, fire = true, throw = true}
local FREE_KEYS = {z = true, Z = true, f = true, t = true}
local function free_aim(keys, info)
	if info and FREE_AIM[info.kind] then
		return true
	end
	local first = type(keys) == "string" and keys:sub(1, 1) or (keys[1] and keys[1].key)
	if FREE_KEYS[first] then
		return true
	end
	if type(keys) == "table" then
		for _, k in ipairs(keys) do
			if k.key == "\4" then
				return true
			end
		end
	end
	return false
end

function clock.act(keys, info)
	local player = nhv.player.get()
	local kick
	if type(keys) == "table" then
		for i, k in ipairs(keys) do
			if k.key == "\4" then
				kick = i
				break
			end
		end
	end
	if kick and player and not (info and NO_AIM[info.kind]) then
		local aim = nhv.actions.aim_keys(player, true, true)
		if aim then
			keys = table.copy(keys)
			for j = #aim, 1, -1 do
				table.insert(keys, kick, aim[j])
			end
		end
		nh.act(keys, info)
		return
	end
	local aim = player and not (info and NO_AIM[info.kind])
		and nhv.actions.aim_keys(player, free_aim(keys, info))
	if aim then
		if type(keys) == "string" then
			for c in keys:gmatch(".") do
				aim[#aim + 1] = {key = c}
			end
		else
			for _, k in ipairs(keys) do
				aim[#aim + 1] = k
			end
		end
		keys = aim
	end
	nh.act(keys, info)
end

-- An action's result: charge the turns it really took (multi-turn ones,
-- eating, digging..., take their full time; refused ones nothing). One
-- that NetHack asks about first ("In what direction?", "What do you want
-- to throw?" - answered by you or for you) comes back as that question,
-- no time passed yet: its time comes with the answer's result, which has
-- no action of its own.
local asked = nil
nh.on_snapshot(function(snap, action)
	if not snap then
		asked = nil
		return
	end
	-- (a redraw meanwhile is neither: still waiting for the answer)
	local redraw = action and action.kind == "refresh"
	if not redraw then
		if not action and asked then
			action = asked
		end
		asked = nil
	end
	local question = not (nh.req and nh.req.kind == "key" and nh.req.for_command)
	local prev = clock.last_moves
	clock.last_moves = snap.hero.moves
	if prev and action and not redraw and action.kind ~= "tick" and action.kind ~= "hmove" and question
			and snap.hero.moves == prev then
		asked = action
		return
	end
	-- (hurt while holding Search: it stops, until pressed again)
	if clock.last_hp and snap.hero.hp < clock.last_hp then
		clock.search_held = false
	end
	clock.last_hp = snap.hero.hp
	if prev and action and action.kind ~= "tick" and action.kind ~= "hmove" then
		local passed = snap.hero.moves - prev
		-- (a blow that took no turn at all: a fast hero's extra move -
		-- NetHack's own: the turn counter flashes, hud.lua, and the blow's
		-- sound echoes)
		if passed == 0 and (action.kind == "attack" or action.kind == "swing" or action.blow) and nhv.hud then
			nhv.hud.extra_move()
			nhv.sound.hook(action.kind == "attack" and "hero_swing" or "hero_swing_miss_air", {echo = true})
		end
		if passed > 0 and passed < 1000 then -- (not a level change's jump)
			local owed = passed * 1.0
			local paid = math.min(clock.acc, owed)
			clock.acc = clock.acc - paid
			clock.add_debt(owed - paid)
			if owed - paid > clock.OCCUPIED_TURNS then
				clock.occupied = true
			end
		end
	end
end)

return clock
