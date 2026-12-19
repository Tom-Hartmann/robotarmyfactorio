local QRF = {}

-- A group can disband when a command changes its membership.
local function send(group, command)
    local ok, started = pcall(function()
        group.set_command(command)
        if not group.valid then return false end
        group.start_moving()
        return group.valid
    end)
    if not ok and group.valid then error(started) end
    return ok and started
end

function QRF.start(squad, surface, target, range, respect_size)
    local group = squad.unitGroup
    if squad.manual or squad.qrf_active or squad.qrf_return_in_progress
        or not group or not group.valid or group.surface ~= surface
        or not squad.command or not squad.command.dest or (squad.numMembers or 0) == 0 then
        return false
    end
    local origin = group.position
    if util.distance(origin, target) > range then return false end
    if respect_size and squad.numMembers < getSquadHuntSize(squad.force) then return false end

    local original = table.deepcopy(squad.command)
    if not send(group, {
        type = defines.command.attack_area, destination = target,
        radius = 5, distraction = defines.distraction.by_anything
    }) then return false end

    squad.qrf_original_state = {command = original}
    squad.qrf_activation_position = origin
    squad.qrf_active = true
    squad.qrf_return_in_progress = false
    squad.command = makeCommandTable(commands.hunt, origin, target)
    squad.command.tick = game.tick
    squad.command.state_changed_since_last_command = false
    return true
end

function QRF.restore(squad)
    local saved = squad.qrf_original_state
    if saved and saved.command then
        squad.command = saved.command
    elseif saved and saved.command_type then
        -- Saves made before 2.4.30 only stored a few fields.
        squad.command = makeCommandTable(saved.command_type, squad.qrf_activation_position, saved.dest)
        squad.command.tick = saved.tick or game.tick
        squad.command.state_changed_since_last_command = saved.state_changed
    end
    squad.qrf_original_state = nil
    squad.qrf_activation_position = nil
    squad.qrf_active = nil
    squad.qrf_return_in_progress = nil
end

-- Return true when this update belongs to the emergency response.
function QRF.update(squad)
    if not squad.qrf_active and not squad.qrf_return_in_progress then return false end
    local group = squad.unitGroup
    local origin = squad.qrf_activation_position
    if not group or not group.valid or not origin or not squad.qrf_original_state
        or (squad.numMembers or 0) == 0 then
        QRF.restore(squad)
        return false
    end

    -- Gathering is part of movement. Never restart a return trip on completion.
    if group.has_command and group.state ~= defines.group_state.finished then return true end
    if not squad.qrf_return_in_progress then
        if send(group, {
            type = defines.command.go_to_location, destination = origin,
            radius = 1, distraction = defines.distraction.by_enemy
        }) then
            squad.qrf_return_in_progress = true
            return true
        end
    end
    QRF.restore(squad)
    -- Guards stay at their post. Other squads need a fresh engine command.
    if squad.command.type ~= commands.guard then
        squad.command.state_changed_since_last_command = true
    end
    return true
end

return QRF
