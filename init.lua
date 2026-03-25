local modname = core.get_current_modname()

local colors = {
    { name = "white", hex = "#FFFFFF" },
    -- {name="grey",       hex="#808080"},
    { name = "black", hex = "#000000" },
    { name = "red", hex = "#FF0000" },
    -- {name="yellow",     hex="#FFFF00"},
    -- {name="green",      hex="#00FF00"},
    -- {name="cyan",       hex="#00FFFF"},
    -- {name="blue",       hex="#0000FF"},
    -- {name="magenta",    hex="#FF00FF"},
    -- {name="orange",     hex="#FFA500"},
    -- {name="violet",     hex="#8A2BE2"},
    -- {name="brown",      hex="#8B4513"},
    { name = "pink", hex = "#FFC0CB" },
    -- {name="dark_grey",  hex="#404040"},
    -- {name="dark_green", hex="#006400"},
}

local function wrap_node(pos, nodename)
    local orig_node = core.get_node(pos)
    local ok, result = pcall(function()
        if orig_node.name == "air" then
            return false
        end
        if orig_node.name:find(modname .. ":gift_") then
            return false
        end

        local meta = core.get_meta(pos)
        local data = {
            name = orig_node.name,
            param1 = orig_node.param1,
            param2 = orig_node.param2,
            meta = meta:to_table(),
        }

        core.set_node(pos, { name = nodename })
        core.get_meta(pos):set_string("gift_data", core.serialize(data))

        return true
    end)

    if not ok then
        -- revert to original node if anything went wrong
        core.set_node(pos, orig_node)
        return false
    end

    return result
end

local drag = vector.new(1, 2, 1)

local function spawn_unwrap_particles(pos)
    core.add_particlespawner({
        amount = 5,
        time = 0.1,
        minpos = { x = pos.x - 0.2, y = pos.y, z = pos.z - 0.2 },
        maxpos = { x = pos.x + 0.2, y = pos.y + 0.2, z = pos.z + 0.2 },
        minvel = { x = -2, y = 2, z = -2 }, -- spread speed
        maxvel = { x = 2, y = 5, z = 2 },
        minacc = { x = 0, y = -0.3, z = 0 }, -- gravity effect
        maxacc = { x = 0, y = -4, z = 0 },
        minexptime = 1,
        maxexptime = 2,
        minsize = 1,
        maxsize = 2,
        collisiondetection = false,
        drag = drag,
        vertical = true,
        texture = {
            name = "heart.png", -- your confetti texture

            scale_tween = {
                { x = 0.4, y = 0.4 },
                { x = 1, y = 1 },
            },
        },
        glow = 5,
    })
end

local function unwrap(pos)
    spawn_unwrap_particles(pos)

    local meta = core.get_meta(pos)
    local data = core.deserialize(meta:get_string("gift_data"))

    -- remove ribbon above, if any
    local above_pos = { x = pos.x, y = pos.y + 1, z = pos.z }
    local above_node = core.get_node(above_pos)
    if above_node.name == modname .. ":gift_ribbon" then
        core.remove_node(above_pos)
    end

    if not data then
        core.remove_node(pos)
        return
    end

    core.set_node(pos, {
        name = data.name,
        param1 = data.param1,
        param2 = data.param2,
    })

    if data.meta then
        core.get_meta(pos):from_table(data.meta)
    end
end

core.register_craft({
    description = "Tied Ribbon (Red)",
    output = modname .. ":tied_ribbon_red 4", -- produces 4 ribbons per craft
    recipe = {
        { "dye:red", "default:wool", "dye:red" },
        { "dye:red", "default:wool", "dye:red" },
    },
})
core.register_node(modname .. ":gift_ribbon", {
    description = "Gift Ribbon",
    drawtype = "plantlike",
    waving = 1,
    paramtype = "light",
    paramtype2 = "degrotate",
    tiles = { "gift_wrapped_ribbon_tied.png" },
    walkable = false,
    groups = { dig_immediate = 3, decorative = 1 },

    after_place_node = function(pos, placer, itemstack)
        local node = core.get_node(pos)
        if placer then
            local yaw = placer:get_look_horizontal()
            local deg = math.deg(yaw)
            if deg < 0 then
                deg = deg + 360
            end
            node.param2 = math.floor(deg / 360 * 240) -- degrotate 0–239
            core.swap_node(pos, node)
        end
    end,
})

for _, c in ipairs(colors) do
    local nodename = modname .. ":gift_" .. c.name
    local itemname = modname .. ":wrapping_paper_" .. c.name

    local base = "gift_wrapped_base.png^[colorize:" .. c.hex .. ":255"

    local top = base .. "^gift_wrapped_ribbon.png" .. "^(gift_wrapped_ribbon.png^[transformR90])"

    local side = base .. "^gift_wrapped_ribbon.png"

    -- wrapping paper item
    core.register_craftitem(itemname, {
        description = "Wrapping Paper (" .. c.name .. ")",
        inventory_image = top,

        on_place = function(itemstack, user, pointed)
            if not user or pointed.type ~= "node" then
                return itemstack
            end

            local pos = pointed.under
            local pname = user:get_player_name()

            if core.is_protected(pos, pname) then
                core.record_protection_violation(pos, pname)
                return itemstack
            end

            if wrap_node(pos, nodename) then
                itemstack:take_item()
            end

            return itemstack
        end,
    })

    core.register_craft({
        output = itemname .. " 2",
        recipe = {
            { "dye:" .. c.name, "", "dye:" .. c.name },
            { "default:paper", "wool:red", "default:paper" },
        },
    })

    -- gift node per color
    core.register_node(nodename, {
        description = "Gift (" .. c.name .. ")",
        drawtype = "nodebox",
        paramtype = "light",

        node_box = {
            type = "fixed",
            fixed = {
                -- base
                { -0.5, -0.5, -0.5, 0.5, 0.10, 0.5 },

                -- lid (LOWERED + still overhang 1px)
                { -0.5625, 0.10, -0.5625, 0.5625, 0.48, 0.5625 },
            },
        },

        tiles = {
            top, -- top
            top, -- bottom (fine reuse)
            side, -- sides
            side,
            side,
            side,
        },

        groups = {
            oddly_breakable_by_hand = 1,
            gift = 1,
            not_in_creative_inventory = 1,
        },

        -- drop = "",
        on_dig = unwrap,
        -- on_rightclick = unwrap,

        preserve_metadata = function(pos, oldnode, oldmeta, drops)
            local stack = drops[1]
            if not stack then
                return
            end

            local stack_meta = stack:get_meta()
            local node_meta = core.get_meta(pos)

            -- safely get gift_data
            local gift_data = node_meta:get_string("gift_data") or ""
            stack_meta:set_string("gift_data", gift_data)
        end,

        after_place_node = function(pos, placer, itemstack)
            local meta = core.get_meta(pos)
            local stack_meta = itemstack:get_meta()

            meta:set_string("gift_data", stack_meta:get_string("gift_data"))
        end,
    })
end
