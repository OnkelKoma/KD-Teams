--[[
    KD Teams · Koma Development · https://komadev.dk · discord.gg/komadev
    Gratis og open source (MIT). Bruges af KD Jobs Bundle, men virker med alt.
]]

Config = {}

Config.Locale = 'da'                 -- 'da' eller 'en'

-- Åbn panelet med /hold eller tasten herunder (spillere kan ændre tasten i
-- FiveM-indstillinger -> Key Bindings -> FiveM).
Config.Command  = 'hold'
Config.OpenKey  = 'F7'               -- '' = ingen standardtast

-- Svar på invitationer og klar-tjek uden at åbne panelet.
-- Tasterne er kun aktive, mens der er en invitation/klar-tjek.
Config.AcceptKey  = 'Y'
Config.DeclineKey = 'N'

Config.MaxMembers     = 4            -- inkl. lederen
Config.InviteTimeout  = 30           -- sekunder
Config.NearbyDistance = 10.0         -- "Spillere i nærheden" i invitér-listen
Config.InviteById     = true         -- må man invitere med server-id (uanset afstand)?
Config.NameMaxLength  = 24
Config.ReadyCheckTime = 20           -- sekunder

-- Kort-ikoner for holdkammerater
Config.Blips = {
    enabled  = true,
    sprite   = 1,
    color    = 3,                    -- 3 = blå (https://docs.fivem.net/docs/game-references/blips/)
    scale    = 0.8,
    showName = true,                 -- viser navnet i kortlegenden
}

-- Lille medlemsliste på skærmen (navn, liv og afstand). Kan slås fra af den enkelte i panelet.
Config.MemberHud = {
    enabled  = true,
    position = 'left',               -- 'left' (under minimap-højde) eller 'right'
}

-- Hvor ofte serveren sender positioner til holdet (ms). Lavere = glattere blips, mere trafik.
Config.SyncInterval = 2000

-- Holdfarver som lederen kan vælge imellem
Config.Colors = { '#4f8cff', '#22c55e', '#f59e0b', '#ef4444', '#a855f7', '#14b8a6', '#ec4899', '#eab308' }
