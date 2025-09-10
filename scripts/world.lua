local ent

function on_world_open()
    local file_path = pack.data_file("vms_hud", 'hud.json')
    if not file.isfile(file.resolve(file_path)) then
        ent = entities.spawn("vms_hud:hud_model", {0,0,0})
        file.write(file_path, "true")
    end
end