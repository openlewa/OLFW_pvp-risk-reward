fx_version 'cerulean'
game 'gta5'

name 'pvp-risk-reward'
author 'openlewa'
description 'PvP economy and bounty rules'
version '1.0.0'

lua54 'yes'
use_experimental_fxv2_oal 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua'
}

dependencies {
    'ox_inventory',
    'pvp-zones'
}
