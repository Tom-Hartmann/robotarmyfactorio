local name = "ra-army-remote"
local icon = "__robotarmy__/graphics/icons/selection_tool.png"

local function selection(color)
    return {
        border_color = color,
        mode = {"any-entity", "same-force"},
        entity_type_filters = {"unit"},
        cursor_box_type = "entity"
    }
end

local function destination(color)
    return {
        border_color = color,
        mode = {"nothing"},
        cursor_box_type = "copy"
    }
end

data:extend({
    {
        type = "shortcut",
        name = name,
        action = "lua",
        localised_name = {"shortcut-name." .. name},
        order = "e[army-remote]",
        icon = icon,
        icon_size = 64,
        small_icon = icon,
        small_icon_size = 64
    },
    {
        type = "selection-tool",
        name = name,
        icon = icon,
        icon_size = 64,
        flags = {"only-in-cursor", "spawnable"},
        subgroup = "tool",
        order = "d[droid-control]-r[remote]",
        stack_size = 1,
        stackable = false,
        select = selection({0.15, 0.85, 1}),
        alt_select = selection({0.25, 1, 0.4}),
        reverse_select = destination({1, 0.35, 0.15}),
        alt_reverse_select = destination({1, 0.8, 0.15})
    }
})
