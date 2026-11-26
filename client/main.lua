--[[
    KD Teams - client
]]

local Team       = nil     -- offentlig holdtabel fra serveren
local Invites    = {}
local Positions  = {}      -- [serverId] = { x, y, z, hp, max }
local Blips      = {}      -- [serverId] = blip
local PanelOpen  = false
local HudEnabled = Config.MemberHud.enabled
local ReadyPending = false
local MyId = GetPlayerServerId(PlayerId())

local function nui(action, data)
    data = data or {}
    data.action = action
    SendNUIMessage(data)
end

local function toast(msg, ntype)
    if not msg or msg == '' then return end
    nui('toast', { text = msg, type = ntype or 'info' })
end
RegisterNetEvent('kd_teams:toast', toast)

-- ─── Blips ──────────────────────────────────────────────────────────────────
local function removeBlip(id)
    if Blips[id] then RemoveBlip(Blips[id]); Blips[id] = nil end
end

local function clearBlips()
    for id in pairs(Blips) do removeBlip(id) end
end

local function memberName(id)
    if not Team then return '' end
    for _, m in ipairs(Team.members) do
        if m.id == id then return m.name end
    end
    return ''
end

local function updateBlips()
    if not Config.Blips.enabled or not Team then clearBlips() return end
    local keep = {}
    for _, m in ipairs(Team.members) do
        if m.id ~= MyId then
            keep[m.id] = true
            local player = GetPlayerFromServerId(m.id)
            local ped = player ~= -1 and GetPlayerPed(player) or 0
            local pos = Positions[m.id]
            local coords = (ped ~= 0 and DoesEntityExist(ped)) and GetEntityCoords(ped) or (pos and vector3(pos.x, pos.y, pos.z))
            if coords then
                local b = Blips[m.id]
                if not b or not DoesBlipExist(b) then
                    b = AddBlipForCoord(coords.x, coords.y, coords.z)
                    SetBlipSprite(b, Config.Blips.sprite)
                    SetBlipColour(b, Config.Blips.color)
                    SetBlipScale(b, Config.Blips.scale)
                    SetBlipAsShortRange(b, false)
                    SetBlipCategory(b, 7)
                    ShowHeadingIndicatorOnBlip(b, true)
                    if Config.Blips.showName then
                        BeginTextCommandSetBlipName('STRING')
                        AddTextComponentSubstringPlayerName(m.name)
                        EndTextCommandSetBlipName(b)
                    end
                    Blips[m.id] = b
                end
                SetBlipCoords(b, coords.x, coords.y, coords.z)
                if ped ~= 0 then SetBlipRotation(b, math.ceil(GetEntityHeading(ped))) end
            end
        end
    end
    for id in pairs(Blips) do
        if not keep[id] then removeBlip(id) end
    end
end

-- ─── HUD (medlemsliste) ────────────────────────────────────────────────────
local function hudData()
    if not Team or not HudEnabled or #Team.members < 2 then return nil end
    local me = GetEntityCoords(PlayerPedId())
    local list = {}
    for _, m in ipairs(Team.members) do
        local entry = { id = m.id, name = m.name, leader = m.leader, self = m.id == MyId, ready = m.ready }
        local player = GetPlayerFromServerId(m.id)
        local ped = player ~= -1 and GetPlayerPed(player) or 0
        if m.id == MyId then
            ped = PlayerPedId()
        end
        if ped ~= 0 and DoesEntityExist(ped) then
            local max = math.max(GetEntityMaxHealth(ped) - 100, 1)
            entry.hp = math.max(0, math.min(1, (GetEntityHealth(ped) - 100) / max))
            entry.dist = m.id == MyId and 0 or #(me - GetEntityCoords(ped))
            entry.dead = IsPedDeadOrDying(ped, true) or IsEntityDead(ped)
        elseif Positions[m.id] then
            local p = Positions[m.id]
            local max = math.max((p.max or 200) - 100, 1)
            entry.hp = math.max(0, math.min(1, ((p.hp or 200) - 100) / max))
            entry.dist = #(me - vector3(p.x, p.y, p.z))
            entry.dead = (p.hp or 200) <= 100
        end
        list[#list + 1] = entry
    end
    return list
end

CreateThread(function()
    while true do
        if Team then
            updateBlips()
            local data = hudData()
            nui('hud', { members = data, visible = data ~= nil and not IsPauseMenuActive(), color = Team.color })
            Wait(500)
        else
            Wait(1500)
        end
    end
end)

-- ─── Sync fra serveren ──────────────────────────────────────────────────────
RegisterNetEvent('kd_teams:update', function(team)
    local hadTeam = Team ~= nil
    Team = team
    if not team then
        Positions = {}
        clearBlips()
        ReadyPending = false
        nui('hud', { visible = false })
        nui('readyCheck', { active = false })
    end
    nui('team', { team = team, me = MyId })
    TriggerEvent('kd_teams:client:changed', team, hadTeam)
end)

RegisterNetEvent('kd_teams:positions', function(list)
    Positions = {}
    for _, p in ipairs(list or {}) do Positions[p.id] = p end
end)

RegisterNetEvent('kd_teams:invites', function(list)
    Invites = list or {}
    nui('invites', { invites = Invites })
end)

RegisterNetEvent('kd_teams:inviteReceived', function(inv)
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
    nui('inviteToast', {
        invite = inv,
        text = L('invite_received', inv.from, inv.teamName),
        hint = L('keys_hint', Config.AcceptKey, Config.DeclineKey),
        timeout = Config.InviteTimeout,
    })
end)

RegisterNetEvent('kd_teams:readyCheck', function(label, expires, isLeader)
    PlaySoundFrontend(-1, 'CHECKPOINT_PERFECT', 'HUD_MINI_GAME_SOUNDSET', true)
    ReadyPending = not isLeader
    nui('readyCheck', {
        active = true, label = label, timeout = Config.ReadyCheckTime, leader = isLeader,
        hint = L('keys_hint', Config.AcceptKey, Config.DeclineKey),
    })
    SetTimeout(Config.ReadyCheckTime * 1000, function()
        ReadyPending = false
        nui('readyCheck', { active = false })
    end)
end)

-- ─── Handlinger ─────────────────────────────────────────────────────────────
local function action(name, data)
    local ok, msg, team = lib.callback.await('kd_teams:action', false, name, data)
    if msg then toast(msg, ok and 'success' or 'error') end
    return ok, team
end

local function nearbyPlayers()
    local ids = {}
    local me = GetEntityCoords(PlayerPedId())
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local ped = GetPlayerPed(player)
            if #(me - GetEntityCoords(ped)) <= Config.NearbyDistance then
                ids[#ids + 1] = GetPlayerServerId(player)
            end
        end
    end
    if #ids == 0 then return {} end
    return lib.callback.await('kd_teams:nearby', false, ids) or {}
end

local function openPanel()
    if PanelOpen then return end
    PanelOpen = true
    local team = lib.callback.await('kd_teams:state', false)
    Team = team
    SetNuiFocus(true, true)
    nui('open', {
        team = team, invites = Invites, me = MyId, hud = HudEnabled,
        colors = Config.Colors, byId = Config.InviteById, max = Config.MaxMembers,
    })
end

local function closePanel()
    PanelOpen = false
    SetNuiFocus(false, false)
    nui('close')
end

RegisterNUICallback('close', function(_, cb) closePanel(); cb(1) end)

RegisterNUICallback('action', function(data, cb)
    local ok, team = action(data.name, data.data)
    cb({ ok = ok == true, team = team })
end)

RegisterNUICallback('nearby', function(_, cb)
    cb(nearbyPlayers())
end)

RegisterNUICallback('hud', function(data, cb)
    HudEnabled = data.enabled == true
    SetResourceKvpInt('kd_teams_hud', HudEnabled and 1 or 2)
    cb(1)
end)

-- ─── Taster og kommandoer ──────────────────────────────────────────────────
RegisterCommand(Config.Command, function() if PanelOpen then closePanel() else openPanel() end end, false)
RegisterKeyMapping(Config.Command, L('keymap_open'), 'keyboard', Config.OpenKey or '')

local function answer(yes)
    if ReadyPending then
        ReadyPending = false
        action('ready', { ready = yes })
        nui('readyCheck', { active = false })
        return
    end
    local newest
    for _, inv in ipairs(Invites) do
        if not newest or inv.expires > newest.expires then newest = inv end
    end
    if newest then
        action(yes and 'accept' or 'decline', { teamId = newest.teamId })
        nui('inviteToast', { hide = true, teamId = newest.teamId })
    end
end

RegisterCommand('+kd_teams_yes', function() answer(true) end, false)
RegisterCommand('-kd_teams_yes', function() end, false)
RegisterCommand('+kd_teams_no', function() answer(false) end, false)
RegisterCommand('-kd_teams_no', function() end, false)
RegisterKeyMapping('+kd_teams_yes', L('keymap_accept'), 'keyboard', Config.AcceptKey)
RegisterKeyMapping('+kd_teams_no', L('keymap_decline'), 'keyboard', Config.DeclineKey)

-- ─── Start ──────────────────────────────────────────────────────────────────
CreateThread(function()
    local kvp = GetResourceKvpInt('kd_teams_hud')   -- 0 = ikke sat, 1 = til, 2 = fra
    if kvp ~= 0 then HudEnabled = kvp == 1 end
    Wait(500)
    nui('init', { locale = LocaleTable(), hudPosition = Config.MemberHud.position })
    local team = lib.callback.await('kd_teams:state', false)
    if team then TriggerEvent('kd_teams:update', team) end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clearBlips()
    if PanelOpen then SetNuiFocus(false, false) end
end)

-- ─── Client exports ─────────────────────────────────────────────────────────
exports('GetTeam', function() return Team end)
exports('IsInTeam', function() return Team ~= nil end)
exports('IsLeader', function() return Team ~= nil and Team.leader == MyId end)
exports('OpenPanel', openPanel)
