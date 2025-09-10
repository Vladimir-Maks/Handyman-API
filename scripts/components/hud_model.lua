-- итем моделс придумал псих
local item_models = require "core:item_models"
local cam = cameras.get("base:first-person")

local tsf = entity.transform
local rig = entity.skeleton

local NONE_ANIM = "None"
local PUNCH = "vms_punch"
local BLOCK_PLACE = "vms_block_place"
local USE = "vms_use"

local get_pos = function () return cam:get_pos() end


--заделка для будущего если добавят кастомные настройки для паков
local bobbing = true


if bobbing then
    --бля это нереальный костыль ребята, если брать айди у худа то при первом запуске мода все взрывается
    get_pos = function () return vec3.add({player.get_pos(0)}, {0, 0.7, 0}) end
else
    get_pos = function () return cam:get_pos() end
end


local default_rot_block = {-5.0, 145.0, 0.0}
local default_pos_block = {0.3, -0.25, 0.5}

local default_rot_item = {-80.0, 5.0, 90.0}
local default_pos_item = {0.3,-0.2,0.5}

local hud_rot = {0.0, 0.0, 0.0}
local hud_pos = default_pos_item

local item_visual_data = {}

local animation_data = {}

local anim_name = NONE_ANIM
local anim_key = 0
local anim_time = 1.0
local anim_start_time = 0.0
local anim_alpha = 1.0
local anim_type = "linear"
local lmb_anim_manual = false
local rmb_anim_manual

local anim_pos_add = {0.0,0.0,0.0}
local anim_rot_add = {0.0,0.0,0.0}
local anim_scale_add = {0.0,0.0,0.0}

local anim_target_pos = {0.0,0.0,0.0}
local anim_target_rot = {0.0,0.0,0.0}
local anim_target_scale = {0.0,0.0,0.0}

local lmb_anim = PUNCH
local lmb_anim_breakable = false
local rmb_anim = BLOCK_PLACE
local rmb_anim_breakable = false


local lmb_was_pressed = false
local rmb_was_pressed = false

local function reset_anim()
    _G.VMS_IN_ANIMATION = false
    _G.VMS_CURRENT_ANIMATION_NAME = NONE_ANIM
    anim_target_pos = {0.0,0.0,0.0}
    anim_target_rot = {0.0,0.0,0.0}
    anim_pos_add = {0.0,0.0,0.0}
    anim_rot_add = {0.0,0.0,0.0}
    anim_time = 1.0
end

local function get_alpha_by_time()
    local d_time_current = time.uptime() - anim_start_time 
    
    --if d_time_end gonna be zero, i will turn myself into femboy
    return anim_time ~= 0.0 and d_time_current/anim_time or 0.0
end

local function extract_next_anim()
    if animation_data[anim_name][anim_key + 1] then
        local anim = animation_data[anim_name][anim_key + 1]
        anim_start_time = time.uptime()
        anim_key = anim_key + 1

        anim_pos_add = anim_target_pos
        anim_rot_add = anim_target_rot

        anim_target_pos = anim.frame_pos_offset
        anim_target_rot = anim.frame_rot_offset

        anim_type = anim.frame_type
        anim_time = anim.frame_time
    else
        reset_anim()
    end
end

local function lerp_vec(start, goal, alpha)
    local result = {0.0, 0.0, 0.0}

    result[1] = start[1] + (goal[1] - start[1]) * alpha
    result[2] = start[2] + (goal[2] - start[2]) * alpha
    result[3] = start[3] + (goal[3] - start[3]) * alpha

    return result
end

do
    for k,v in pairs(pack.get_installed()) do
        local transform_preset = {}
        local config_path = v..":".."vms_hud.json"
        if file.isfile(config_path) then
            local config_file = file.read(config_path)
            local config_table = json.parse(config_file)
            
            if config_table.transforms then
                for ik, iv in pairs(config_table.transforms) do
                    transform_preset[iv.transform_name] = {
                        item_position = iv.item_position,
                        item_rotation = iv.item_rotation,
                        item_scale = iv.item_scale
                    }
                end
            end

            for ik, iv in pairs(config_table.items) do
                if iv.transform_preset then
                    local tmp = transform_preset[iv.transform_preset]
                    item_visual_data[iv.item_name] = {
                        model_name = iv.model_name,
                        item_position = tmp.item_position,
                        item_rotation = tmp.item_rotation,
                        item_scale = tmp.item_scale,
                        lmb_manual_animation = iv.lmb_manual_animation,
                        rmb_manual_animation = iv.rmb_manual_animation,
                        lmb_animation = iv.lmb_animation,
                        rmb_animation = iv.rmb_animation
                    }
                else
                    item_visual_data[iv.item_name] = {
                        model_name = iv.model_name,
                        item_position = iv.item_position,
                        item_rotation = iv.item_rotation,
                        item_scale = iv.item_scale,
                        lmb_manual_animation = iv.lmb_manual_animation,
                        rmb_manual_animation = iv.rmb_manual_animation,
                        lmb_animation = iv.lmb_animation,
                        rmb_animation = iv.rmb_animation
                    }
                end
            end
            if config_table.animations then
                for ik, iv in pairs(config_table.animations) do
                    animation_data[iv.animation_name] = iv.animation_frame_data
                end
            end
        end
    end

    
    _G.VMS_HUD_ENABLED = true
    _G.VMS_IN_ANIMATION = false
    _G.VMS_START_ANIMATION = false
    _G.VMS_CURRENT_ANIMATION_NAME = NONE_ANIM

    _G.VMS_PLAY_ANIMATION = function(anim_name, is_force)
        is_force = is_force or false
        if (not _G.VMS_IN_ANIMATION) or (is_force == true) then
            _G.VMS_CURRENT_ANIMATION_NAME = anim_name
            _G.VMS_START_ANIMATION = true
        end
    end
end

local function refresh_model(id)
    itemid = id
    if id == 0 then
        rig:set_model(0, "")
    else
        local scale = item_models.setup(itemid, rig, 0)
        rig:set_matrix(0, mat4.scale(scale))
        local icon = item.icon(id)
        if icon:find("^block%-previews%:") then
            --block
            rmb_anim = BLOCK_PLACE
            hud_rot = default_rot_block
            hud_pos = default_pos_block
        else
            --itemdefault          
            rmb_anim = USE
            hud_rot = default_rot_item
            hud_pos = default_pos_item
        end
    end

    lmb_anim = PUNCH
    lmb_anim_manual = false
    rmb_anim_manual = false

    if item_visual_data[item.name(itemid)] then
        local item_visual = item_visual_data[item.name(id)]

        if item_visual.model_name then
            rig:set_model(0, item_visual.model_name)
        end
        if item_visual.item_position then
            hud_pos = item_visual.item_position
        end
        if item_visual.item_rotation then
            hud_rot = item_visual.item_rotation
        end
        if item_visual.item_scale then
            rig:set_matrix(0, mat4.scale(item_visual.item_scale))
        end
        if item_visual.lmb_manual_animation then
            lmb_anim_manual = item_visual.lmb_manual_animation
        end
        if item_visual.rmb_manual_animation then
            rmb_anim_manual = item_visual.rmb_manual_animation
        end
        if item_visual.lmb_animation then
            rmb_anim = item_visual.lmb_animation
        end
        if item_visual.rmb_animation then
            rmb_anim = item_visual.rmb_animation
        end
    end
end


function on_render()
    local invid, slotid = player.get_inventory()
    local id, _ = inventory.get(invid, slotid)
    if id ~= itemid then
        refresh_model(id)
    end

    if input.is_pressed("mouse:left") then
        if (not lmb_was_pressed) and ((not _G.VMS_IN_ANIMATION) or lmb_anim_breakable) and (not lmb_anim_manual) then
            lmb_was_pressed = true
            _G.VMS_CURRENT_ANIMATION_NAME = lmb_anim
            _G.VMS_START_ANIMATION = true
        end
    else 
        lmb_was_pressed = false
    end    

    if input.is_pressed("mouse:right") then
        if (not rmb_was_pressed) and ((not _G.VMS_IN_ANIMATION) or rmb_anim_breakable) and (not rmb_anim_manual) then
            rmb_was_pressed = true
            _G.VMS_CURRENT_ANIMATION_NAME = rmb_anim
            _G.VMS_START_ANIMATION = true
        end
    else 
        rmb_was_pressed = false
    end    

    if _G.VMS_START_ANIMATION then
        _G.VMS_START_ANIMATION = false
        if _G.VMS_CURRENT_ANIMATION_NAME ~= NONE_ANIM then
            anim_name = _G.VMS_CURRENT_ANIMATION_NAME
            _G.VMS_IN_ANIMATION = true
            anim_key = 0
            extract_next_anim()
        else
            print("HANDYMEN API[Error]: Started animation with name \""..NONE_ANIM.."\"")
        end
    end

    if _G.VMS_IN_ANIMATION then
        local s_time = time.uptime()
        if  s_time - anim_start_time > anim_time then
            extract_next_anim()
        end
        anim_alpha = get_alpha_by_time() --i can calculate it once per anim change but who cares?
        if anim_type == "constant" then
            anim_alpha = 1.0
        end
    end

    local item_pos = get_pos()
    local target_pos = vec3.add(hud_pos, lerp_vec(anim_pos_add, anim_target_pos, anim_alpha))

    item_pos = vec3.add(item_pos, vec3.mul(cam:get_right(), target_pos[1]))
    item_pos = vec3.add(item_pos, vec3.mul(cam:get_up(), target_pos[2]))
    item_pos = vec3.add(item_pos, vec3.mul(cam:get_front(), target_pos[3]))

    tsf:set_pos(item_pos)

    local cam_rot = cam:get_rot()

    local target_rot = vec3.add(hud_rot, lerp_vec(anim_rot_add, anim_target_rot, anim_alpha))
    --kill me pls
    for i= 1,3 do
        local axis = {0,0,0}
        axis[i] = 1.0
        mat4.rotate(cam_rot, axis, target_rot[i], cam_rot)
    end


    tsf:set_rot(cam_rot)
end
