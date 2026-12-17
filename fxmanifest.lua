fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'kd_teams'
author 'Koma Development · komadev.dk'
description 'KD Teams - gratis hold/party-system til FiveM (bruges af KD Jobs)'
version '1.0.1'
distribution 'free' -- free (MIT, GitHub) | paid (Tebex) | koma-club (Koma Club only, never on GitHub)
repository 'https://komadev.dk'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/locale.lua',
    'locales/*.lua',
}

server_scripts {
    'server/main.lua',
    'server/version.lua',
}

client_scripts {
    'client/main.lua',
    'client/version.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
}

dependencies {
    'ox_lib',
    '/onesync',
}
