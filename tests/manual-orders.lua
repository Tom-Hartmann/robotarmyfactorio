-- The runner appends this file to a temporary copy of control.lua.
local function spawn(surface)
    local tiles = {}
    for x = -56, 56 do
        for y = -32, 32 do
            tiles[#tiles + 1] = {name = "grass-1", position = {x, y}}
        end
    end
    surface.set_tiles(tiles, true, true, true)
    for _, entity in pairs(surface.find_entities_filtered{
        area = {{-56, -32}, {56, 32}}, type = {"tree", "simple-entity", "cliff", "unit", "unit-spawner"}
    }) do
        entity.destroy()
    end
    local squad
    for i = 1, 40 do
        local unit = assert(surface.create_entity{
            name = "terminator", position = {-30 + i % 8 * 2, math.floor(i / 8) * 2}, force = "player"
        })
        squad = squad or createNewSquad(storage.Squads.player, unit)
        addMemberToSquad(squad, unit)
    end
    return squad
end

local squad, player, destination, intermediate
local laps, lastIndex = 0, 1
function get_test_player(index)
    assert(index == player.index)
    return player
end

local function send(mode, x, y)
    log("TEST command " .. mode)
    assert(ManualOrders.issue(squad, mode, player, x and {x = x, y = y}), "Rejected " .. mode)
end

script.on_nth_tick(11, function(event)
    local t = event.tick
    if t == 0 then return end
    local surface = game.surfaces[1]
    if t == 11 then
        squad = spawn(surface)
        player = {
            index = 1, force = game.forces.player, physical_surface = surface,
            physical_position = {x = -25, y = 5}, connected = true, valid = true
        }
        send("patrol", -28, -20)
        send("append", 25, -20)
        send("append", 0, 25)
    end
    if t <= 3300 then
        local order = squad.manual
        assert(order.mode == "patrol" and #order.points == 3)
        if order.index ~= lastIndex then
            assert(order.index == lastIndex % 3 + 1)
            assert(util.distance(squad.unitGroup.position, order.points[lastIndex]) < 22, "Missed waypoint")
            if order.index == 1 then laps = laps + 1 end
            lastIndex = order.index
        end
    end
    if t == 3300 then
        assert(laps >= 2, "Patrol did not repeat")
        log("TEST laps " .. laps)
        send("hold")
    elseif t == 3520 then
        assert(squad.manual.mode == "hold")
        intermediate = assert(surface.create_entity{name = "biter-spawner", position = {18, 0}, force = "enemy"})
        destination = assert(surface.create_entity{name = "biter-spawner", position = {40, 0}, force = "enemy"})
        send("attack", 40, 0)
    elseif t == 6160 then
        assert(not intermediate.valid, "Intermediate nest survived")
        assert(not destination.valid, "Destination nest survived")
        assert(squad.manual.mode == "hold")
        send("follow")
    elseif t == 6600 then
        assert(util.distance(squad.unitGroup.position, player.physical_position) < 22, "Follow failed")
        player.physical_position = {x = 30, y = 0}
    elseif t == 7040 then
        assert(util.distance(squad.unitGroup.position, player.physical_position) < 22, "Follow did not update")
        send("auto")
        assert(not squad.manual, "Manual orders still active")
        log("TEST completed")
    end
end)
