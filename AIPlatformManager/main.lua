-- AI Platform Manager: independent rack manager using the ModKit 0.8.4 API.
local kit = require("dctmk.kit")
local patches = require("dctmk.patches")
local OWNER = DCT.mod.id

-- 1.0.7: TEMPORARILY DISABLED. The game update moved the functions this mod
-- hooks natively (details in CHANGELOG 1.0.5/1.0.6). Until every hook target
-- is re-derived and validated in-game, the mod stays inert: no dll, no tab.
DCT.warn("AI Platform Manager: tymczasowo wyłączony — aktualizacja gry przeniosła funkcje, na których opiera się mod. Wróci po przerobieniu (patrz strona moda).")
return
local WORKLOAD = 3
local previous = kit.mods_by_id.PlatformProbe
if previous and previous.state ~= "disabled" then
    error("Turn off AI Platform Control (PlatformProbe) before using AI Platform Manager.", 0)
end

local lib, loadError = DCT.dll("manager.dll")
local running = false
local chosenModel = -1
local restoreModelPending = true
local reason = loadError or "Waiting for code-change approval and startup."
local function native(command,argument)
    if not lib then error(tostring(loadError), 0) end
    local answer, err = lib.call(command,argument)
    if not answer or answer:sub(1,4) == "ERR " then
        error(answer or tostring(err), 0)
    end
    return answer
end

local function ownGroup()
    for _,g in ipairs(patches.groups) do
        if g.mod == OWNER and g.file == "routing.json" then return g end
    end
end

-- Only switch our patch group; mods already active keep their existing state.
local function syncRouting(want)
    local allowed = {[OWNER] = want}
    for _,g in ipairs(patches.groups) do
        if g.mod ~= OWNER and g.state == "active" then allowed[g.mod] = true end
    end
    patches.sync(function(id) return allowed[id] == true end)
end

local function startRouting()
    running = false
    if not DCT.patch_state().approved then
        reason = "Approve code changes for AI Platform Manager in ModRack Launcher and restart."
        return
    end
    if not DCT.has_authority() then
        reason = "The session host manages AI Platform racks."
        return
    end
    local success, problem = pcall(function()
        local group = assert(ownGroup(), "Missing routing manifest")
        -- A data reload may have applied the inert templates before this event.
        if group.state == "active" then syncRouting(false) end
        assert(group.state == "loaded", "Routing patch group rejected")
        local replacements = {
            ["Read saved current workload"] = "03",
            ["Read saved pending workload"] = "03",
            ["Permit AI workload RPC"] = "03",
            ["Permit AI workload assignment"] = "03",
            ["Permit AI workload group RPC"] = "03",
            ["Use dedicated capacity in status"] = "90 90",
            ["Permit AI selection in rack menu"] = "03",
        }
        replacements["Dedicated platform payment"] = native("manager_prepare",DCT.language())
        assert(#group.items == 8, "Unexpected number of routing patches")
        for _,patch in ipairs(group.items) do
            local value = assert(replacements[patch.name], "Unexpected routing patch: " .. patch.name)
            assert(#value == #patch.expect, "Invalid replacement size")
            patch.replace = value
        end
        syncRouting(true)
        assert(group.state == "active", group.error or "Routing patches did not activate")
        native("manager_enable")
        running = true
        reason = ""
        DCT.log("Dedicated platform routing ready (game build 27671594, mod " .. tostring(DCT.mod and DCT.mod.version or "1.0.3") .. ")")
    end)
    if not success then
        if lib then pcall(native, "manager_stop") end
        pcall(syncRouting, false)
        reason=tostring(problem)
        DCT.warn("AI Platform Manager startup: %s", reason)
    end
end

DCT.on("mods_loaded", startRouting)
DCT.on("data_reloaded", startRouting)
DCT.on("map_loaded", function()
    chosenModel=-1
    restoreModelPending=true
    if lib then pcall(native, "manager_reset") end
end)

local function gameReady()
    local gs=DCT.game_state()
    if not DCT.valid(gs) then return nil,"Load a saved game first." end
    if not running then return nil,reason end
    if not DCT.has_authority() then return nil,"Only the host can assign racks." end
    local platform=gs.Platform
    if not DCT.valid(platform) or not platform.State.bFounded then return nil,"Found your AI Platform first." end
    return gs
end

local function report()
    local gs,why=gameReady()
    if not gs then return {ready=false,error=why} end
    local ok,answer=pcall(native,"manager_status")
    if not ok then return {ready=false,error=tostring(answer)} end
    local active,hooks,rate,credit,spent=answer:match("^(%d+) (%d+) ([%d.]+) ([%d.]+) ([%d.]+)$")
    return {
        ready=active=="1" and hooks=="6",
        hooks=tonumber(hooks) or 0,
        supply=tonumber(rate) or 0,
        available=tonumber(credit) or 0,
        delivered=tonumber(spent) or 0,
        served=gs.Platform.State.ServedPerSecond or 0,
        revenue=gs.Platform.State.RevenuePerMinute or 0,
        model=DCT.value(gs.Platform.State.ModelName) or "",
        selectedModel=chosenModel,
    }
end

local function describeRack(rack)
    local name=DCT.value(rack.CustomRackName)
    if type(name)~="string" or #name==0 then name=DCT.value(rack:GetRackName()) end
    if type(name)~="string" or #name==0 then name="Rack" end
    local mode,pending=rack.RackMode,rack.PendingRackMode
    return { address=rack:GetAddress(), name=name, group=rack.RackGroup,
        mode=mode,pending=pending,job=rack.AssignedProjectId, rate=rack:GetTokensPerSecond(),
        assigned=pending==WORKLOAD, idle=mode==0 and pending==0 and rack.AssignedProjectId==-1,
        canAssign=(mode==0 or mode==1) and pending==mode and rack.AssignedProjectId==-1 }
end
local function rackList()
    local rows={}
    for _,rack in ipairs(DCT.find_all("DCTServerRack")) do
        if DCT.valid(rack) then rows[#rows+1]=describeRack(rack) end
    end
    table.sort(rows,function(a,b)
        if a.group~=b.group then return a.group<b.group end
        if a.name~=b.name then return a.name<b.name end
        return a.address<b.address
    end)
    return rows
end

local function setRack(address,assign)
    local gs,why=gameReady()
    if not gs then return false,why end
    local pc=DCT.player()
    if not DCT.valid(pc) then return false,"Player controller unavailable" end
    for _,rack in ipairs(DCT.find_all("DCTServerRack")) do
        if DCT.valid(rack) and rack:GetAddress()==address then
            local row=describeRack(rack)
            if assign and row.assigned then return true,"Already assigned" end
            if not assign and not row.assigned then return true,"Already released" end
            if assign and not row.canAssign then return false,"Rack is busy in another workload" end
            pc:ServerSetRackMode(rack,assign and WORKLOAD or 0)
            if (rack.PendingRackMode==WORKLOAD)~=assign then return false,"The game refused the request" end
            return true,assign and "Assigned to AI Platform" or "Returned to Projects"
        end
    end
    return false,"Rack no longer exists"
end

local function switchGroup(group,assign)
    local success,skipped=0,0
    for _,row in ipairs(rackList()) do
        if row.group==group and (assign and not row.assigned or not assign and row.assigned) then
            local ok=setRack(row.address,assign)
            if ok then success=success+1 else skipped=skipped+1 end
        end
    end
    return success,skipped
end

local function letter(id)
    local pl=DCT.language()=="pl"
    if id<=0 then return pl and "Bez grupy" or "Ungrouped" end
    if id<=26 then return (pl and "Grupa " or "Group ")..string.char(64+id) end
    return (pl and "Grupa " or "Group ")..id
end

local function modelList()
    local gs=DCT.game_state()
    if not DCT.valid(gs) or not DCT.valid(gs.ModelLab) then return {} end
    local options={}
    local own=false
    gs.ModelLab.Models:ForEach(function(_,entry)
        local data=entry:get()
        options[#options+1]={id=data.Id,name=DCT.value(data.Name),tier=data.Tier,quality=data.Quality}
        if data.Tier>0 then own=true end
    end)
    if not own then return {} end
    table.sort(options,function(a,b) return a.id<b.id end)
    return options
end

local function setModel(id,persist)
    local gs,why=gameReady()
    if not gs then return false,why end
    if id~=-1 then
        local found=false
        for _,option in ipairs(modelList()) do if option.id==id then found=true;break end end
        if not found then return false,"This model is no longer available." end
    end
    local ok,err=pcall(function() native("manager_select",id) end)
    if not ok then return false,tostring(err) end
    chosenModel=id
    if persist~=false then
        local data=DCT.save_data()
        if data then data.selectedModel=id end
        restoreModelPending=false
    end
    return true,id==-1 and "Automatic model selection" or "Platform model selected"
end

DCT.on("game_ready",function() restoreModelPending=true end)
DCT.every(1000,function()
    if not restoreModelPending or not running or not DCT.has_authority() or not DCT.game_state() then return end
    local data=DCT.save_data()
    if not data then return end
    local id=tonumber(data.selectedModel) or -1
    if not setModel(id,false) then setModel(-1,false) end
    restoreModelPending=false
end)
DCT.on("data_reloaded",function()
    if running and DCT.game_state() then setModel(chosenModel,false) end
end)

local view=require("agent_ops")({stats=report,racks=rackList,setRack=setRack,setGroup=switchGroup,models=modelList,setModel=setModel,groupName=letter})
DCT.export({stats=report,racks=rackList,setRack=setRack,setGroup=switchGroup,models=modelList,setModel=setModel,
    open=view.open,close=view.close,release_agent_ops=view.release})
DCT.test("routing active",function(check)
    local stats=report(); check.ok(stats.ready,stats.error or "native routing ready");if stats.ready then check.equal(stats.hooks,6,"all hooks loaded") end
end)
DCT.log("AI Platform Manager adds its tab to Agent Ops")
