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
local post, alarm, sawAttack, sawReturn

-- A real death raises on_entity_died and calls handleOnEntityDied.
local function destroyBuilding(surface, x, y)
    local chest = assert(surface.create_entity{name = "wooden-chest", position = {x, y}, force = "player"})
    local position = chest.position
    assert(chest.die(game.forces.enemy))
    return position
end

local function exerciseWarnings(surface)
    local unit = assert(surface.create_entity{name = "terminator", position = {45, 25}, force = "player"})
    local second = createNewSquad(storage.Squads.player, unit)
    addMemberToSquad(second, unit)
    local count, original = 0, Game.print_force
    Game.print_force = function(force, msg)
        if type(msg) == "table" and msg[1] == "army-remote.no-assembler" then count = count + 1 end
    end
    orderSquadToRetreat(squad)
    orderSquadToRetreat(second)
    orderSquadToRetreat(squad)
    assert(count == 1, "Repeated warning across squads")
    local assembler = assert(surface.create_entity{
        name = "droid-assembling-machine", position = {40, -20}, force = "player", raise_built = true
    })
    assembler.destroy()
    settings.global["robotarmy-no-assembler-warning"] = {value = false}
    orderSquadToRetreat(second)
    assert(count == 1, "Muted warning appeared")
    settings.global["robotarmy-no-assembler-warning"] = {value = true}
    orderSquadToRetreat(second)
    assert(count == 2, "Building an assembler did not reset the warning")
    Game.print_force = original
    log("TEST retreat warnings passed")
end

local function exerciseGuard(surface)
    -- #201. A lost LuaCommandable must not cost us its surviving members.
    squad.unitGroup.destroy()
    assert(squadStillExists(squad) == squad, "Lost squad during group recreation")
    assert(squad.unitGroup.valid and #squad.unitGroup.members == squad.numMembers, "Incomplete group")
    post = squad.unitGroup.position
    squad.home = post
    squad.command = makeCommandTable(commands.guard, post, post)
    squad.command.tick = game.tick
    squad.command.extra = {route = {{tag = "original"}}}

    -- #203 and #207. Overlapping alarms must preserve the first response and the guard post.
    local original = squad.command
    alarm = destroyBuilding(surface, -45, 0)
    assert(squad.qrf_active, "No response to building death")
    original.extra.route[1].tag = "changed after activation"
    local saved = squad.qrf_original_state.command
    assert(saved.extra.route[1].tag == "original", "Guard backup shares nested fields")
    destroyBuilding(surface, 45, 20)
    assert(squad.qrf_original_state.command == saved, "Second alarm replaced the guard backup")
    assert(util.distance(squad.command.dest, alarm) < 1, "Second alarm redirected the squad")
end

function get_test_player(index)
    assert(index == player.index)
    return player
end

local Recovery = require("robolib.Recovery")
local survivors, port, chest
local function exerciseRecovery(surface)
    local inventory = game.create_inventory(1)
    inventory.insert{name = "iron-plate", count = 1}
    player.get_main_inventory = function() return inventory end
    local count, left = Recovery.collect({squad}, player)
    assert(count == 0 and left == squad.numMembers and left > 0, "Full inventory lost units")
    inventory.destroy()
    survivors = squad.numMembers
    local target = {x = -35, y = 10}
    destination = assert(surface.create_entity{name = "biter-spawner", position = target, force = "enemy"})
    assert(ManualOrders.issue(squad, "attack", player, target, true))
    assert(not squad.deleted, "Packed before attack finished")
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
        -- Initialise the force map on a distant chunk, outside the test arena.
        -- Brand-new benchmark surfaces otherwise have no map to update.
        game.forces.player.chart(surface, {{110,110},{115,115}})
        squad = spawn(surface)
        player = {
            index = 1, force = game.forces.player, physical_surface = surface,
            physical_position = {x = -25, y = 5}, connected = true, valid = true
        }
        send("patrol", -28, -20)
        send("append", 25, -20)
        send("append", 0, 25)
    end
    if testNoRadar and t < 14300 then
        local force = game.forces.player
        for x = -2, 1 do
            for y = -1, 0 do
                assert(not force.is_chunk_visible(surface, {x, y}), "Unexpected radar coverage")
            end
        end
    elseif not testNoRadar and #game.connected_players > 0 and t == 3300 then
        local pos = squad.unitGroup.position
        assert(game.forces.player.is_chunk_visible(surface, {math.floor(pos.x/32), math.floor(pos.y/32)}),
            "Droids did not provide local visibility")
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
        destroyBuilding(surface, -45, 0)
        assert(not squad.qrf_active and squad.manual.mode == "hold", "Alarm overrode manual control")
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
        exerciseGuard(surface)
    elseif t > 7040 and t <= 11000 then
        local position = squad.unitGroup.position
        if util.distance(position, alarm) < 24 then sawAttack = true end
        if squad.qrf_return_in_progress and not sawReturn then
            sawReturn = true
            destroyBuilding(surface, 45, -20)
            assert(squad.qrf_return_in_progress, "Alarm interrupted return")
        end
    end
    if t == 11000 then
        assert(sawAttack and sawReturn, "Guard missed the alarm or return phase")
        assert(not squad.qrf_active and not squad.qrf_return_in_progress, "Guard response did not end")
        assert(not squad.qrf_original_state and not squad.qrf_activation_position, "Stale guard state")
        assert(util.distance(squad.unitGroup.position, post) < 24, "Guard did not return to post")
        assert(squad.command.type == commands.guard, "Guard role lost")
        assert(squad.command.extra.route[1].tag == "original", "Nested guard command changed")
        exerciseWarnings(surface)
        exerciseRecovery(surface)
    elseif t == 14300 then
        assert(not destination.valid and squad.deleted, "Attack recovery did not finish")
        local packed = 0
        for _, item in pairs(surface.find_entities_filtered{type = "item-entity"}) do
            if item.stack.name == "terminator" then
                assert(item.to_be_deconstructed(), "Missing bot job")
                packed = packed + item.stack.count
            end
        end
        assert(packed == survivors, "Unexpected number of packed droids")
        if testNoRadar then log("TEST patrol, combat and recovery passed without radar") end
        log("TEST recovered " .. packed .. " droids")
        local pos = assert(surface.find_non_colliding_position("roboport", {-35, 10}, 15, 1))
        port = assert(surface.create_entity{name = "roboport", position = pos, force = "player"})
        port.energy = 100000000
        port.insert{name = "construction-robot", count = 4}
        local storagePos = assert(surface.find_non_colliding_position("storage-chest", pos, 12, 1))
        chest = assert(surface.create_entity{name = "storage-chest", position = storagePos, force = "player"})
    elseif t > 14300 then
        port.energy = 100000000
    end
    if t == 16500 then
        local inventory = chest.get_inventory(defines.inventory.chest)
        assert(inventory.get_item_count("terminator") > 0, "Bots did not deliver any droids")
        log("TEST bot delivery passed")
        log("TEST completed")
    end
end)
