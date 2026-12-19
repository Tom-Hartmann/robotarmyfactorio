local ManualOrders = require("robolib.ManualOrders")
local Recovery = require("robolib.Recovery")
local ArmyRemote = {}
local tool = "ra-army-remote"
local teal = {r=0.25, g=1, b=0.8}
local orange = {r=1, g=0.55, b=0.17}

local function holding(player)
    local stack = player.cursor_stack
    return stack and stack.valid_for_read and stack.name == tool
end

local function close(player, state)
    local frame = player and player.gui.left[tool]
    if frame then frame.destroy() end
    for _, object in pairs(state.drawings) do
        if object.valid then object.destroy() end
    end
    state.drawings = {}
    for _, ring in pairs(state.rings or {}) do
        if ring.valid then ring.destroy() end
    end
    state.rings = nil
    state.open = false
end

function ArmyRemote.reset(event)
    local index = event.player_index
    local state = storage.armyRemote and storage.armyRemote[index]
    if not state then return end
    local player = game.get_player(index)
    close(player, state)
    storage.armyRemote[index] = nil
end

local function getState(player)
    storage.armyRemote = storage.armyRemote or {}
    local state = storage.armyRemote[player.index]
    if not state or state.force ~= player.force.index or state.surface ~= player.surface.index then
        if state then close(player, state) end
        state = {ids={}, mode="attack", drawings={}, force=player.force.index, surface=player.surface.index}
        storage.armyRemote[player.index] = state
    end
    return state
end

local function panel(player)
    local frame = player.gui.left.add{type="frame", name=tool, direction="vertical", caption={"item-name."..tool}}
    frame.add{type="label", name="summary", style="bold_label"}
    frame.add{type="label", caption={"army-remote.select"}}
    local function buttons(name, actions)
        local row = frame.add{type="flow", name=name}
        for _, action in ipairs(actions) do
            local button = row.add{type="button", name=action, caption={"army-remote."..action},
                tooltip={"army-remote."..action.."-tip"}}
            button.style.horizontally_stretchable = true
            button.style.minimal_width = 85
        end
    end
    buttons("direct", {"follow", "hold", "auto"})
    frame.add{type="line"}
    buttons("target", {"attack", "patrol"})
    frame.add{type="label", name="hint"}
    frame.add{type="label", caption={"army-remote.extend"}}
    frame.add{type="line"}
    buttons("collect", {"pickup", "mark"})
    frame.add{type="checkbox", name="after_attack", state=false,
        caption={"army-remote.after-attack"}, tooltip={"army-remote.after-attack-tip"}}
    return frame
end

local function selected(player, state)
    local squads = storage.Squads[player.force.name] or {}
    local result = {}
    for id in pairs(state.ids) do
        local squad = squads[id]
        if squad and squad.surface == player.surface and squad.force == player.force then
            result[#result+1] = squad
        else
            state.ids[id] = nil
        end
    end
    return result
end

-- Entity targets follow their droids automatically. Only add or remove
-- selection rings when the set of selected droids changes.
local function refresh(player, state)
    local frame = player.gui.left[tool]
    if frame and not frame.collect then frame.destroy() frame = nil end
    frame = frame or panel(player)
    state.open = true
    local squads = selected(player, state)
    local units = 0
    local previous = state.drawings
    local oldRings = state.rings or {}
    local rings = {}
    state.rings = rings
    state.drawings = {}
    local function draw(method, args)
        args.players = {player}
        args.surface = player.surface
        args.time_to_live = 61
        state.drawings[#state.drawings+1] = method(args)
    end
    local routes = {}
    local status
    for _, squad in ipairs(squads) do
        for _, unit in pairs(squad.members) do
            if unit.valid and unit.surface == player.surface and unit.force == player.force then
                units = units + 1
                local id = unit.unit_number
                local ring = oldRings[id]
                if not ring or not ring.valid then
                    ring = rendering.draw_circle{target=unit, radius=0.65, color=teal, width=2,
                        draw_on_ground=true, players={player}, surface=player.surface}
                end
                rings[id] = ring
                oldRings[id] = nil
            end
        end
        local manual = squad.manual
        local mode = manual and manual.mode or "auto"
        status = status and status ~= mode and "mixed" or mode
        if manual and manual.points and (mode == "patrol" or mode == "attack") then
            local color = mode == "patrol" and teal or orange
            local points = manual.points
            for i, point in ipairs(points) do
                local prev = points[i-1] or points[#points]
                local key = table.concat({mode, i, prev.x, prev.y, point.x, point.y}, "/")
                if not routes[key] then
                    routes[key] = true
                    if i > 1 or #points > 2 then
                        draw(rendering.draw_line, {from=prev, to=point, color=color, width=2, dash_length=0.7, gap_length=0.35})
                    end
                    draw(rendering.draw_circle, {target=point, radius=0.8, color=color, width=3})
                    draw(rendering.draw_text, {target=point, text=mode == "patrol" and tostring(i) or "X",
                        color=color, alignment="center", vertical_alignment="middle", scale=1.5})
                end
            end
        end
    end
    for _, ring in pairs(oldRings) do
        if ring.valid then ring.destroy() end
    end
    for _, object in pairs(previous) do
        if object.valid then object.destroy() end
    end
    frame.summary.caption = {"army-remote.summary", #squads, units, {"army-remote."..(status or "none")}}
    for _, button in pairs(frame.direct.children) do button.enabled = #squads > 0 end
    frame.collect.pickup.enabled = units > 0 and player.physical_surface == player.surface
    frame.collect.mark.enabled = units > 0
    frame.target.attack.toggled = state.mode == "attack"
    frame.target.patrol.toggled = state.mode == "patrol"
    frame.hint.caption = {"army-remote."..state.mode.."-hint"}
end

function ArmyRemote.cursor(event)
    local player = game.get_player(event.player_index)
    local state = storage.armyRemote and storage.armyRemote[player.index]
    if holding(player) and not script.active_mods["Unit_Controll"] then
        refresh(player, getState(player))
    elseif state and state.open then
        close(player, state)
    end
end

function ArmyRemote.shortcut(event)
    if event.prototype_name ~= tool then return end
    local player = game.get_player(event.player_index)
    if script.active_mods["Unit_Controll"] then
        player.print({"army-remote.unit-control"})
        return
    end
    local wasHolding = holding(player)
    if player.clear_cursor() and not wasHolding and player.cursor_stack then
        if player.cursor_stack.set_stack{name=tool, count=1} then ArmyRemote.cursor(event) end
    end
end

function ArmyRemote.select(event)
    if event.item ~= tool or script.active_mods["Unit_Controll"] then return end
    local player = game.get_player(event.player_index)
    if player.surface ~= event.surface then return end
    local state = getState(player)
    if event.name == defines.events.on_player_selected_area then state.ids = {} end
    local hits = {}
    for _, unit in pairs(event.entities) do
        if unit.valid and unit.force == player.force and unit.unit_number then
            hits[unit.unit_number] = true
        end
    end
    for id, squad in pairs(storage.Squads[player.force.name] or {}) do
        if squad.surface == event.surface then
            for _, unit in pairs(squad.members) do
                if unit.valid and hits[unit.unit_number] then
                    state.ids[id] = true
                    break
                end
            end
        end
    end
    refresh(player, state)
end

local function issue(player, state, mode, point)
    local squads = selected(player, state)
    local count = 0
    local frame = player.gui.left[tool]
    local recover = frame and frame.after_attack and frame.after_attack.state
    for _, squad in ipairs(squads) do
        if ManualOrders.issue(squad, mode, player, point, recover) then count = count + 1 end
    end
    local message = {"army-remote.sent", {"army-remote."..mode}, count, #squads}
    if #squads == 0 then message = {"army-remote.empty"}
    elseif mode == "follow" and player.physical_surface ~= player.surface then
        message = {"army-remote.surface"}
    end
    player.create_local_flying_text{text=message, create_at_cursor=true}
    refresh(player, state)
end

function ArmyRemote.order(event)
    if event.item ~= tool or script.active_mods["Unit_Controll"] then return end
    local player = game.get_player(event.player_index)
    if player.surface ~= event.surface then return end
    local state = getState(player)
    local area = event.area
    local point = {x=(area.left_top.x+area.right_bottom.x)/2, y=(area.left_top.y+area.right_bottom.y)/2}
    local append = event.name == defines.events.on_player_alt_reverse_selected_area
    if append then state.mode = "patrol" end
    issue(player, state, append and "append" or state.mode, point)
end

function ArmyRemote.click(event)
    local button = event.element
    if not button or not button.valid or button.type ~= "button" then return end
    local player = game.get_player(event.player_index)
    local frame = player.gui.left[tool]
    if not frame or not holding(player) or script.active_mods["Unit_Controll"] then return end
    local state = getState(player)
    if button.parent == frame.target then
        state.mode = button.name
        refresh(player, state)
    elseif button.parent == frame.direct then
        issue(player, state, button.name)
    elseif button.parent == frame.collect then
        local pickup = button.name == "pickup"
        if pickup and player.physical_surface ~= player.surface then return end
        local count, left = Recovery.collect(selected(player, state), pickup and player or nil)
        player.print({"army-remote."..button.name.."-result", count, left})
        refresh(player, state)
    end
end

function ArmyRemote.tick()
    for index, state in pairs(storage.armyRemote or {}) do
        local player = game.get_player(index)
        if player and player.connected and holding(player) and not script.active_mods["Unit_Controll"] then
            refresh(player, getState(player))
        elseif player and state.open then
            close(player, state)
        end
    end
end

return ArmyRemote
