local Recovery = require("robolib.Recovery")
local QRF = require("robolib.QRF")
local ManualOrders = {}

local FOLLOW_RADIUS = 6
local WAYPOINT_RADIUS = 1
local ATTACK_RADIUS = 16
local RETRY_TICKS = 180

-- Script-controlled groups can disappear while their droids are still alive.
-- Rebuild the group without invoking the normal retreat or disband logic.
local function ensureGroup(squad)
    local group = squad.unitGroup
    if not group or not group.valid then
        if not trimSquad(squad) then return nil end
        group = recreateUnitGroupForSquad(squad, getFirstValidSoldier(squad).position)
        if not group then return nil end
        squad.unitGroup = group
        if squad.manual then
            squad.manual.sent = nil
            squad.manual.destination = nil
        end
    elseif squad.manual and game.tick < (squad.manual.check or 0) then
        return group
    elseif not trimSquad(squad) then
        return nil
    end

    for _, unit in pairs(squad.members) do
        if unit.force == group.force and unit.surface == group.surface
            and unit.commandable and unit.commandable.parent_group ~= group then
            group.add_member(unit)
            if not group.valid then return nil end
        end
    end
    if squad.manual then squad.manual.check = game.tick + 180 end
    return group
end

local function send(group, order, command)
    command.distraction = defines.distraction.by_enemy
    group.set_command(command)
    if not group.valid then return end
    group.start_moving()
    order.sent = game.tick
    order.destination = command.destination
end

local function stop(group, order)
    if not order.sent or order.destination or not group.has_command then
        send(group, order, {type = defines.command.stop})
    end
end

local function update(squad)
    local order = squad.manual
    local group = ensureGroup(squad)
    if not group then return end
    local idle = group.state == defines.group_state.finished or not group.has_command
    local retry = idle and order.sent and game.tick >= order.sent + RETRY_TICKS
    -- Factorio stops when the edge of the formation reaches the destination.
    -- Allow for the formation size when a move completes, but retry distant failures.
    local margin = idle and math.max(10, 3 * math.sqrt(squad.numMembers)) or 0

    if order.mode == "hold" then
        stop(group, order)
    elseif order.mode == "follow" then
        local player = game.get_player(order.player_index)
        if not player or not player.connected or player.force ~= squad.force
            or player.physical_surface ~= group.surface then
            stop(group, order)
            return
        end
        local target = player.physical_position
        local close = math.max(FOLLOW_RADIUS, 3 * math.sqrt(squad.numMembers))
        if util.distance(group.position, target) <= close then
            stop(group, order)
        elseif not order.destination or retry or
            (not isAttacking(squad) and util.distance(order.destination, target) >= 4) then
            send(group, order, {type = defines.command.go_to_location,
                destination = target, radius = WAYPOINT_RADIUS})
        end
    elseif order.mode == "attack" then
        local target = order.points[1]
        if order.sent and idle and util.distance(group.position, target) <= ATTACK_RADIUS + margin then
            order.mode = "hold"
            stop(group, order)
            if order.recover then
                order.recover = nil
                local _, left = Recovery.collect({squad})
                local player = game.get_player(order.player_index)
                if left > 0 and player then player.print({"army-remote.unpacked", left}) end
            end
        elseif not order.sent or retry then
            send(group, order, {type = defines.command.attack_area,
                destination = target, radius = ATTACK_RADIUS})
        end
    elseif order.mode == "patrol" then
        local points = order.points
        local distance = util.distance(group.position, points[order.index])
        if distance <= 3 or (order.destination and distance <= WAYPOINT_RADIUS + margin)
            or (order.sent and not order.destination) then
            if #points == 1 then
                stop(group, order)
                return
            end
            if order.sent and isAttacking(squad) then return end
            order.index = order.index % #points + 1
            order.sent = nil
        end
        if not order.sent or retry then
            send(group, order, {type = defines.command.go_to_location,
                destination = points[order.index], radius = WAYPOINT_RADIUS})
        end
    end
end

function ManualOrders.issue(squad, mode, player, position, recover)
    if not squad or squad.deleted or squad.force ~= player.force then return false end
    if mode == "follow" and player.physical_surface ~= getSquadSurface(squad) then return false end
    if mode == "append" or mode == "patrol" or mode == "attack" then
        if not position then return false end
    elseif mode ~= "hold" and mode ~= "follow" and mode ~= "auto" then
        return false
    end
    local group = ensureGroup(squad)
    if not group then return false end
    if mode == "append" then
        local current = squad.manual
        if current and current.mode == "patrol" then
            table.insert(current.points, position)
            current.player_index = player.index
            return true
        end
        mode = "patrol"
    end

    QRF.restore(squad)

    if mode == "auto" then
        squad.manual = nil
        local guard = squad.command.type == commands.guard
        orderSquadToWander(squad, guard and squad.home or group.position, guard)
        squad.command.state_changed_since_last_command = true
    else
        squad.manual = {
            recover = mode == "attack" and recover or nil,
            mode = mode, player_index = player.index, index = 1,
            points = (mode == "patrol" or mode == "attack") and {position} or {}
        }
        update(squad)
    end
    return true
end

function ManualOrders.tick()
    for _, squads in pairs(storage.Squads or {}) do
        for _, squad in pairs(squads) do
            if squad.manual then update(squad) end
        end
    end
end

return ManualOrders
