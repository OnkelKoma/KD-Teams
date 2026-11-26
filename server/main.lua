--[[
    KD Teams - server
    Hold lever kun mens serveren kører (ingen database). Al logik og validering sker her.
]]

local Teams       = {}   -- [teamId] = team
local PlayerTeam  = {}   -- [src] = teamId
local Invites     = {}   -- [target] = { [teamId] = { from = src, expires = os.time() } }
local NextId      = 0

-- ─── Navne (ESX / QBCore / QBOX, ellers FiveM-navn) ────────────────────────
local ESX, QBCore
CreateThread(function()
    if GetResourceState('es_extended') == 'started' then
        pcall(function() ESX = exports.es_extended:getSharedObject() end)
    elseif GetResourceState('qb-core') == 'started' then
        pcall(function() QBCore = exports['qb-core']:GetCoreObject() end)
    end
end)

local function charName(src)
    if ESX then
        local x = ESX.GetPlayerFromId(src)
        if x then return x.getName() end
    elseif GetResourceState('qbx_core') == 'started' then
        local ok, p = pcall(function() return exports.qbx_core:GetPlayer(src) end)
        if ok and p then return p.PlayerData.charinfo.firstname .. ' ' .. p.PlayerData.charinfo.lastname end
    elseif QBCore then
        local p = QBCore.Functions.GetPlayer(src)
        if p then return p.PlayerData.charinfo.firstname .. ' ' .. p.PlayerData.charinfo.lastname end
    end
    return GetPlayerName(src) or ('#' .. src)
end

local function notify(src, msg, ntype)
    TriggerClientEvent('kd_teams:toast', src, msg, ntype or 'info')
end

local function online(src)
    return src and GetPlayerName(src) ~= nil
end

-- ─── Helpers ────────────────────────────────────────────────────────────────
local function public(t)
    if not t then return nil end
    local members = {}
    for i, src in ipairs(t.members) do
        members[i] = {
            id     = src,
            name   = t.names[src] or ('#' .. src),
            leader = src == t.leader,
            ready  = t.readyCheck and t.readyCheck.answers[src],
        }
    end
    return {
        id = t.id, name = t.name, color = t.color, leader = t.leader,
        members = members, max = Config.MaxMembers, activity = t.activity,
        locked = t.locked or false,
        readyCheck = t.readyCheck and {
            label = t.readyCheck.label,
            expires = t.readyCheck.expires,
        } or nil,
    }
end

local function sync(t)
    local p = public(t)
    for _, src in ipairs(t.members) do
        TriggerClientEvent('kd_teams:update', src, p)
    end
end

local function broadcast(t, msg, ntype, except)
    for _, src in ipairs(t.members) do
        if src ~= except then notify(src, msg, ntype) end
    end
end

local function indexOf(list, v)
    for i = 1, #list do if list[i] == v then return i end end
end

local function validName(name)
    if type(name) ~= 'string' then return nil end
    name = name:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if #name < 2 or #name > Config.NameMaxLength then return nil end
    return name
end

local function distance(a, b)
    local pa, pb = GetPlayerPed(a), GetPlayerPed(b)
    if pa == 0 or pb == 0 then return math.huge end
    return #(GetEntityCoords(pa) - GetEntityCoords(pb))
end

local function sendInvites(src)
    local list = {}
    for teamId, inv in pairs(Invites[src] or {}) do
        local t = Teams[teamId]
        if t and inv.expires > os.time() then
            list[#list + 1] = { teamId = teamId, teamName = t.name, from = t.names[inv.from] or '?', expires = inv.expires, color = t.color }
        end
    end
    TriggerClientEvent('kd_teams:invites', src, list)
end

-- ─── Kerne ──────────────────────────────────────────────────────────────────
local function createTeam(src, name)
    NextId = NextId + 1
    local t = {
        id = NextId, name = name, leader = src, members = { src },
        names = { [src] = charName(src) }, color = Config.Colors[((NextId - 1) % #Config.Colors) + 1],
        created = os.time(),
    }
    Teams[t.id] = t
    PlayerTeam[src] = t.id
    Invites[src] = nil
    sendInvites(src)
    sync(t)
    TriggerEvent('kd_teams:server:changed', t.id, 'created', src)
    return t
end

local function finishReadyCheck(t)
    local rc = t.readyCheck
    if not rc then return end
    t.readyCheck = nil
    local answers, ready = {}, 0
    for _, src in ipairs(t.members) do
        answers[src] = rc.answers[src] == true
        if answers[src] then ready = ready + 1 end
    end
    broadcast(t, L('ready_done', ready, #t.members), ready == #t.members and 'success' or 'warning')
    sync(t)
    if rc.cb then
        local ok, err = pcall(rc.cb, answers)
        if not ok then print('[kd_teams] ready check callback fejl: ' .. tostring(err)) end
    end
end

local function disband(t, silent)
    if t.readyCheck then
        t.readyCheck.answers = {}
        finishReadyCheck(t)
    end
    for _, src in ipairs(t.members) do
        PlayerTeam[src] = nil
        TriggerClientEvent('kd_teams:update', src, nil)
        if not silent then notify(src, L('disbanded'), 'warning') end
    end
    for target, inv in pairs(Invites) do
        if inv[t.id] then inv[t.id] = nil; sendInvites(target) end
    end
    Teams[t.id] = nil
    TriggerEvent('kd_teams:server:changed', t.id, 'disbanded')
end

local function removeMember(t, src, reason)
    local i = indexOf(t.members, src)
    if not i then return end
    table.remove(t.members, i)
    local name = t.names[src]
    t.names[src] = nil
    PlayerTeam[src] = nil
    if online(src) then TriggerClientEvent('kd_teams:update', src, nil) end
    TriggerEvent('kd_teams:server:changed', t.id, reason, src)

    if #t.members == 0 then
        Teams[t.id] = nil
        TriggerEvent('kd_teams:server:changed', t.id, 'disbanded')
        return
    end
    if t.leader == src then
        t.leader = t.members[1]
        broadcast(t, L('new_leader', t.names[t.leader] or '?'), 'info')
        TriggerEvent('kd_teams:server:changed', t.id, 'leader', t.leader)
    end
    if t.readyCheck then
        t.readyCheck.answers[src] = nil
    end
    broadcast(t, L(reason == 'kicked' and 'kicked' or 'left', name or '?'), 'warning')
    sync(t)
end

local function addMember(t, src)
    t.members[#t.members + 1] = src
    t.names[src] = charName(src)
    PlayerTeam[src] = t.id
    Invites[src] = nil
    sendInvites(src)
    broadcast(t, L('joined', t.names[src]), 'success', src)
    notify(src, L('you_joined', t.name), 'success')
    sync(t)
    TriggerEvent('kd_teams:server:changed', t.id, 'joined', src)
end

local function startReadyCheck(t, label, timeout, cb)
    if t.readyCheck then return false end
    timeout = timeout or Config.ReadyCheckTime
    t.readyCheck = { label = label or L('ready_default'), expires = os.time() + timeout, answers = {}, cb = cb }
    t.readyCheck.answers[t.leader] = true
    local token = {}
    t.readyCheck.token = token
    sync(t)
    for _, src in ipairs(t.members) do
        TriggerClientEvent('kd_teams:readyCheck', src, t.readyCheck.label, t.readyCheck.expires, src == t.leader)
    end
    SetTimeout(timeout * 1000, function()
        if Teams[t.id] == t and t.readyCheck and t.readyCheck.token == token then finishReadyCheck(t) end
    end)
    return true
end

-- ─── Handlinger fra panelet ─────────────────────────────────────────────────
local Actions = {}

function Actions.create(src, data)
    if PlayerTeam[src] then return false, L('err_in_team') end
    local name = validName(data and data.name)
    if not name then return false, L('err_name') end
    local t = createTeam(src, name)
    return true, L('created', t.name)
end

function Actions.invite(src, data)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    if t.leader ~= src then return false, L('err_not_leader') end
    if t.locked then return false, L('err_busy') end
    if #t.members >= Config.MaxMembers then return false, L('err_full', Config.MaxMembers) end
    local target = tonumber(data and data.target)
    if not target or not online(target) then return false, L('err_target') end
    if target == src then return false, L('err_self') end
    if PlayerTeam[target] then return false, L('err_target_team') end
    if data.byId then
        if not Config.InviteById then return false, L('err_by_id') end
    elseif distance(src, target) > Config.NearbyDistance + 5.0 then
        return false, L('err_far')
    end
    Invites[target] = Invites[target] or {}
    local cur = Invites[target][t.id]
    if cur and cur.expires > os.time() then return false, L('err_pending') end
    local expires = os.time() + Config.InviteTimeout
    Invites[target][t.id] = { from = src, expires = expires }
    sendInvites(target)
    TriggerClientEvent('kd_teams:inviteReceived', target, {
        teamId = t.id, teamName = t.name, from = t.names[src], expires = expires, color = t.color,
    })
    SetTimeout(Config.InviteTimeout * 1000 + 250, function()
        local inv = Invites[target] and Invites[target][t.id]
        if inv and inv.expires <= os.time() then
            Invites[target][t.id] = nil
            if online(target) then sendInvites(target) end
        end
    end)
    return true, L('invited', charName(target))
end

function Actions.accept(src, data)
    if PlayerTeam[src] then return false, L('err_in_team') end
    local teamId = tonumber(data and data.teamId)
    local inv = teamId and Invites[src] and Invites[src][teamId]
    if not inv or inv.expires < os.time() then
        if Invites[src] then Invites[src][teamId or 0] = nil end
        sendInvites(src)
        return false, L('err_no_invite')
    end
    local t = Teams[teamId]
    if not t then return false, L('err_no_invite') end
    if t.locked then return false, L('err_busy') end
    if #t.members >= Config.MaxMembers then return false, L('err_full', Config.MaxMembers) end
    addMember(t, src)
    return true
end

function Actions.decline(src, data)
    local teamId = tonumber(data and data.teamId)
    local inv = teamId and Invites[src] and Invites[src][teamId]
    if inv then
        Invites[src][teamId] = nil
        local t = Teams[teamId]
        if t and online(inv.from) then notify(inv.from, L('declined', charName(src)), 'warning') end
    end
    sendInvites(src)
    return true
end

function Actions.leave(src)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    removeMember(t, src, 'left')
    return true, L('you_left')
end

function Actions.kick(src, data)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    if t.leader ~= src then return false, L('err_not_leader') end
    local target = tonumber(data and data.target)
    if not target or target == src or not indexOf(t.members, target) then return false, L('err_target') end
    removeMember(t, target, 'kicked')
    if online(target) then notify(target, L('you_kicked'), 'error') end
    return true
end

function Actions.promote(src, data)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    if t.leader ~= src then return false, L('err_not_leader') end
    local target = tonumber(data and data.target)
    if not target or not indexOf(t.members, target) then return false, L('err_target') end
    t.leader = target
    broadcast(t, L('new_leader', t.names[target]), 'info')
    sync(t)
    TriggerEvent('kd_teams:server:changed', t.id, 'leader', target)
    return true
end

function Actions.disband(src)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    if t.leader ~= src then return false, L('err_not_leader') end
    disband(t)
    return true
end

function Actions.rename(src, data)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    if t.leader ~= src then return false, L('err_not_leader') end
    local name = validName(data and data.name)
    if not name then return false, L('err_name') end
    t.name = name
    if data.color then
        for _, c in ipairs(Config.Colors) do
            if c == data.color then t.color = c end
        end
    end
    sync(t)
    return true
end

function Actions.readycheck(src)
    local t = Teams[PlayerTeam[src]]
    if not t then return false, L('err_no_team') end
    if t.leader ~= src then return false, L('err_not_leader') end
    startReadyCheck(t)
    return true
end

function Actions.ready(src, data)
    local t = Teams[PlayerTeam[src]]
    if not t or not t.readyCheck then return false end
    t.readyCheck.answers[src] = data and data.ready == true
    sync(t)
    local all = true
    for _, m in ipairs(t.members) do
        if t.readyCheck.answers[m] == nil then all = false break end
    end
    if all then finishReadyCheck(t) end
    return true
end

lib.callback.register('kd_teams:action', function(src, action, data)
    local fn = Actions[action]
    if not fn then return false end
    local ok, msg = fn(src, data or {})
    return ok, msg, public(Teams[PlayerTeam[src]])
end)

lib.callback.register('kd_teams:state', function(src)
    sendInvites(src)
    return public(Teams[PlayerTeam[src]])
end)

-- Navne på spillere i nærheden (klienten sender server-id'er; vi tjekker afstanden)
lib.callback.register('kd_teams:nearby', function(src, ids)
    local out = {}
    if type(ids) ~= 'table' then return out end
    for i = 1, math.min(#ids, 24) do
        local id = tonumber(ids[i])
        if id and id ~= src and online(id) and distance(src, id) <= Config.NearbyDistance + 5.0 then
            out[#out + 1] = { id = id, name = charName(id), inTeam = PlayerTeam[id] ~= nil }
        end
    end
    return out
end)

-- ─── Positioner til blips og HUD ────────────────────────────────────────────
CreateThread(function()
    while true do
        Wait(Config.SyncInterval)
        for _, t in pairs(Teams) do
            if #t.members > 1 then
                local list = {}
                for i, src in ipairs(t.members) do
                    local ped = GetPlayerPed(src)
                    if ped ~= 0 then
                        local c = GetEntityCoords(ped)
                        list[#list + 1] = { id = src, x = c.x, y = c.y, z = c.z, hp = GetEntityHealth(ped), max = GetEntityMaxHealth(ped) }
                    end
                end
                for _, src in ipairs(t.members) do
                    TriggerClientEvent('kd_teams:positions', src, list)
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    Invites[src] = nil
    local t = Teams[PlayerTeam[src]]
    if t then removeMember(t, src, 'left') end
end)

-- Opdater navne når en karakter loader (ESX multichar / QB)
local function refreshName(src)
    local t = Teams[PlayerTeam[src]]
    if t then t.names[src] = charName(src); sync(t) end
end
AddEventHandler('esx:playerLoaded', function(src) refreshName(src) end)
RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function() refreshName(source) end)

-- ─── Exports (bruges af KD Jobs og andre scripts) ──────────────────────────
local function copy(t)
    local p = public(t)
    if not p then return nil end
    local ids = {}
    for i, m in ipairs(t.members) do ids[i] = m end
    p.memberIds = ids
    return p
end

exports('GetTeam', function(teamId) return copy(Teams[teamId]) end)
exports('GetPlayerTeam', function(src) return copy(Teams[PlayerTeam[src]]) end)
exports('GetPlayerTeamId', function(src) return PlayerTeam[src] end)
exports('GetTeamMembers', function(teamId)
    local t = Teams[teamId]
    if not t then return {} end
    local ids = {}
    for i, m in ipairs(t.members) do ids[i] = m end
    return ids
end)
exports('GetTeamLeader', function(teamId) return Teams[teamId] and Teams[teamId].leader end)
exports('IsTeamLeader', function(src)
    local t = Teams[PlayerTeam[src]]
    return t ~= nil and t.leader == src
end)
exports('IsInSameTeam', function(a, b)
    return PlayerTeam[a] ~= nil and PlayerTeam[a] == PlayerTeam[b]
end)
exports('SetTeamActivity', function(teamId, text)
    local t = Teams[teamId]
    if not t then return false end
    t.activity = text
    sync(t)
    return true
end)
-- Låst hold = ingen nye medlemmer (fx mens en opgave kører)
exports('SetTeamLocked', function(teamId, locked)
    local t = Teams[teamId]
    if not t then return false end
    t.locked = locked and true or false
    sync(t)
    return true
end)
--- Starter et klar-tjek. cb(answers) kaldes med { [src] = true/false } når alle har svaret eller tiden er gået.
exports('RequestReadyCheck', function(teamId, label, timeout, cb)
    local t = Teams[teamId]
    if not t then return false end
    return startReadyCheck(t, label, timeout, cb)
end)
exports('NotifyTeam', function(teamId, msg, ntype)
    local t = Teams[teamId]
    if t then broadcast(t, msg, ntype) end
end)
