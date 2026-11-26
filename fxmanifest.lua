fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'kd_teams'
author 'Koma Development · komadev.dk'
description 'KD Teams - gratis hold/party-system til FiveM (bruges af KD Jobs)'
version '1.0.0'
repository 'https://komadev.dk'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/locale.lua',
    'locales/*.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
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
