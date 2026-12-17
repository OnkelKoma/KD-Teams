<div align="center">

# 👥 KD-Teams

**A free, lightweight team/party system for FiveM, with exports that other scripts can build on.**

Create a team, invite players nearby or by server ID, and accept with **Y** or decline with **N** without opening a menu. Your teammates show up on the map and in a small on-screen list.

![FiveM](https://img.shields.io/badge/FiveM-cerulean-f40552?style=flat-square)
![Lua](https://img.shields.io/badge/Lua-5.4-2C2D72?style=flat-square&logo=lua)
![QBox](https://img.shields.io/badge/QBox-supported-6c5ce7?style=flat-square)
![QBCore](https://img.shields.io/badge/QBCore-supported-d63031?style=flat-square)
![ESX](https://img.shields.io/badge/ESX-supported-0984e3?style=flat-square)
![Standalone](https://img.shields.io/badge/Standalone-supported-636e72?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)

<img src="docs/images/preview.png" alt="The KD-Teams panel with a three-player team, the activity line and the on-screen member list" width="820">

<sub>The team panel. Open it with <code>/hold</code> or <b>F7</b>.</sub>

</div>

---

## ✨ Features

- **Invite without menus.** Invite a player from the nearby list or by server ID. They get a prompt and answer with **Y** or **N**. The keys only do something while an invite or ready check is waiting, so they never get in the way.
- **Leader tools:** kick members, hand over leadership, rename the team, pick a team colour, or disband the team.
- **Ready checks.** Other scripts can ask the whole team "Ready?" and get each member's answer back in a callback. [KD Jobs Bundle](https://komadev.dk) uses this before a job starts.
- **Teammates on the map,** with heading, coloured blips and their names in the map legend.
- **Small on-screen member list** with health and distance. Each player can turn it on or off in the panel.
- **Activity line.** Scripts can show what the team is doing, e.g. *"Electrician · Service route"*.
- **Team locking.** Lock a team during a job so no new members can join halfway through.
- **Character names** from ESX, QBCore or Qbox are used automatically. Standalone falls back to the FiveM name.
- **Server-side logic.** Leadership, team size, invite distance and timeouts are all checked on the server.
- **No database.** Teams live in memory and are cleaned up when players leave.
- **Locales:** English and Danish included.

---

## 📦 Requirements

| | |
|---|---|
| **Required** | [ox_lib](https://github.com/overextended/ox_lib) |
| **Server** | OneSync enabled |
| **Optional** | [qbx_core](https://github.com/Qbox-project/qbx_core) · [qb-core](https://github.com/qbcore-framework/qb-core) · [es_extended](https://github.com/esx-framework/esx_core), only for character names |

---

## 🚀 Installation

1. **Download** the [latest release](../../releases/latest) and extract it.
2. Rename the folder to `kd_teams` if needed and drop it into your `resources` folder.
3. Add it to your `server.cfg` **after** `ox_lib` (and your framework, if you use one):
   ```cfg
   ensure ox_lib
   ensure kd_teams
   ```
4. Restart your server and open the panel with `/hold` or **F7**.

> [!NOTE]
> The resource folder must be named `kd_teams`, because other scripts call `exports.kd_teams`.

---

## 🎮 Usage

| Action | Default |
|---|---|
| Open / close the panel | `/hold` or **F7** |
| Accept an invite or ready check | **Y** |
| Decline an invite or ready check | **N** |

Players can change all three keys in **Settings → Key Bindings → FiveM**.

---

## ⚙️ Configuration

Everything is in [`config.lua`](config.lua).

```lua
Config.Locale = 'en'                 -- 'en' | 'da'

Config.Command    = 'hold'           -- command that opens the panel
Config.OpenKey    = 'F7'             -- '' = no default key
Config.AcceptKey  = 'Y'
Config.DeclineKey = 'N'

Config.MaxMembers     = 4            -- including the leader
Config.InviteTimeout  = 30           -- seconds
Config.NearbyDistance = 10.0         -- range of the "players nearby" list
Config.InviteById     = true         -- allow inviting by server ID (any distance)
Config.NameMaxLength  = 24
Config.ReadyCheckTime = 20           -- seconds

Config.SyncInterval = 2000           -- ms between position updates (blips + HUD)
```

### Blips

```lua
Config.Blips = {
    enabled  = true,
    sprite   = 1,
    color    = 3,      -- https://docs.fivem.net/docs/game-references/blips/
    scale    = 0.8,
    showName = true,   -- show the member's name in the map legend
}
```

### Member list on screen

```lua
Config.MemberHud = {
    enabled  = true,
    position = 'left',   -- 'left' | 'right'
}
```

### Team colours

```lua
Config.Colors = { '#4f8cff', '#22c55e', '#f59e0b', '#ef4444', '#a855f7', '#14b8a6', '#ec4899', '#eab308' }
```

---

## 🔌 API

KD-Teams is built so other scripts can use it for jobs, heists, races or anything else played in a group.

### Server exports

```lua
-- Team of a player, or nil
-- { id, name, color, leader, activity, locked, members = {{ id, name, leader }}, memberIds = { src, ... } }
local team = exports.kd_teams:GetPlayerTeam(source)

exports.kd_teams:GetPlayerTeamId(source)
exports.kd_teams:GetTeam(teamId)
exports.kd_teams:GetTeamMembers(teamId)      -- { src, src, ... }
exports.kd_teams:GetTeamLeader(teamId)
exports.kd_teams:IsTeamLeader(source)
exports.kd_teams:IsInSameTeam(a, b)

-- Show what the team is doing in the panel (nil clears it)
exports.kd_teams:SetTeamActivity(teamId, 'Electrician · Service route')

-- Stop new members from joining, e.g. while a job is running
exports.kd_teams:SetTeamLocked(teamId, true)

-- Notify every member
exports.kd_teams:NotifyTeam(teamId, 'The van is ready', 'success')
```

### Ready check

```lua
exports.kd_teams:RequestReadyCheck(teamId, 'Ready for the heist?', 20, function(answers)
    -- answers = { [src] = true | false }
    for src, ready in pairs(answers) do
        if not ready then return end
    end
    -- everyone is ready, start the job
end)
```

The leader is counted as ready automatically. Members who don't answer before the timeout count as `false`.

### Server event

```lua
AddEventHandler('kd_teams:server:changed', function(teamId, reason, src)
    -- reason: 'created' | 'joined' | 'left' | 'kicked' | 'leader' | 'disbanded'
end)
```

### Client exports & event

```lua
local team = exports.kd_teams:GetTeam()     -- team table or nil
exports.kd_teams:IsInTeam()
exports.kd_teams:IsLeader()
exports.kd_teams:OpenPanel()

AddEventHandler('kd_teams:client:changed', function(team)
    -- team is nil when the player left or the team was disbanded
end)
```

### Example: only let teams start a job

```lua
RegisterNetEvent('myjob:start', function()
    local src = source
    local team = exports.kd_teams:GetPlayerTeam(src)
    if not team or team.leader ~= src then return end

    exports.kd_teams:RequestReadyCheck(team.id, 'Start the job?', 20, function(answers)
        for _, ready in pairs(answers) do
            if not ready then
                return exports.kd_teams:NotifyTeam(team.id, 'Not everyone is ready', 'error')
            end
        end
        exports.kd_teams:SetTeamLocked(team.id, true)
        exports.kd_teams:SetTeamActivity(team.id, 'My job')
        -- ...
    end)
end)
```

---

## 🧪 Structure

```
kd_teams/
├── client/      panel, key mappings, blips, member list
├── locales/     da, en
├── server/      team logic, validation, exports, position sync
├── shared/      locale helper
├── web/         NUI (vanilla JS/CSS, no build step)
└── config.lua
```

Want a new language? Copy `locales/en.lua` to `locales/xx.lua`, translate it, and set `Config.Locale = 'xx'`.

---

## ❓ FAQ

<details>
<summary><b>Do teams survive a restart?</b></summary>

No. Teams only live in memory while the server runs. That is on purpose, since a party is something you make for the session you're playing.
</details>

<details>
<summary><b>Pressing Y or N does something else on my server</b></summary>

KD-Teams only reacts to Y and N while an invite or ready check is waiting. If another script uses the same keys, change the defaults in `config.lua`, or let players rebind them under Key Bindings → FiveM.
</details>

<details>
<summary><b>Members show their Steam/FiveM name instead of their character name</b></summary>

Character names come from ESX, QBCore or Qbox. Make sure your framework starts **before** `kd_teams`. Names are refreshed when a character loads.
</details>

<details>
<summary><b>Can I use it without a framework?</b></summary>

Yes. Only `ox_lib` and OneSync are required.
</details>

---

## 📝 License

[MIT](LICENSE). Use it, modify it, ship it. Credit is appreciated but not required.

<div align="center">

If you like it, a ⭐ on GitHub is much appreciated!

<sub>Made by <a href="https://komadev.dk">Koma Development</a> · <a href="https://discord.gg/komadev">discord.gg/komadev</a></sub>

</div>

## What's new in 1.0.1

- Built-in update check: the server console and admins are told when a new version is out
