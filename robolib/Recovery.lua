local Recovery = {}

-- Units cannot receive native deconstruction orders. Return one matching
-- item per survivor, either to the player or to a construction bot job.
local function recover(unit, player)
    local stack = {name = unit.name, count = 1, quality = unit.quality,
        health = math.min(1, unit.health / unit.max_health)}
    if player then
        local inventory = player.get_main_inventory()
        if not inventory or inventory.insert(stack) ~= 1 then return false end
    else
        local drops = unit.surface.spill_item_stack{
            position = unit.position, stack = stack, force = unit.force,
            allow_belts = false, max_radius = 12, use_start_position_on_failure = false
        }
        if not drops or #drops == 0 then return false end
        if not drops[1].to_be_deconstructed() then
            drops[1].destroy()
            return false
        end
    end
    local id = unit.unit_number
    unit.destroy()
    if storage.units then storage.units[id] = nil end
    return true
end

function Recovery.collect(squads, player, area)
    local count, left = 0, 0
    for _, squad in pairs(squads) do
        local changed = false
        for _, unit in pairs(squad.members or {}) do
            if unit.valid and unit.force == squad.force and unit.surface == squad.surface
                and table.contains(spawnable, unit.name) and (not area or area[unit.unit_number]) then
                if recover(unit, player) then
                    count = count + 1
                    changed = true
                else
                    left = left + 1
                end
            end
        end
        if changed then trimSquad(squad, true) end
    end
    return count, left
end

function Recovery.planner(event)
    if event.alt or event.item ~= "deconstruction-planner" or script.active_mods["Unit_Controll"] then return end
    local record = event.record
    if record and (not record.valid or record.trees_and_rocks_only
        or record.tile_selection_mode == defines.deconstruction_item.tile_selection_mode.only
        or next(record.entity_filters) or next(record.tile_filters)) then return end

    local player = game.get_player(event.player_index)
    local hits = {}
    for _, unit in pairs(event.surface.find_entities_filtered{
        area = event.area, type = "unit", force = player.force
    }) do
        hits[unit.unit_number] = true
    end
    if not next(hits) then return end
    local stopped = {}
    for _, squad in pairs(storage.Squads[player.force.name] or {}) do
        if squad.surface == event.surface and squad.manual and squad.manual.mode == "hold" then
            stopped[#stopped + 1] = squad
        end
    end
    local count, left = Recovery.collect(stopped, nil, hits)
    if count + left > 0 then player.print({"army-remote.mark-result", count, left}) end
end

return Recovery
