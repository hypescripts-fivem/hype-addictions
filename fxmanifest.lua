fx_version 'cerulean'
game {'gta5'}

author 'Hype Scripts'
description 'Cannabis, alcohol, nicotine, meth, cocaine and heroin addictions with withdrawal, overdoses, treatments, shops and a live admin panel.'

scriptname 'hype-addictions'
version '1.0.0'

dependencies {
    'ox_lib',
    'oxmysql',
}

shared_scripts {
    '@ox_lib/init.lua',
    'shared/utils.lua',
    'shared/main.lua',
    'frameworks/main.lua',
    'modules/main.lua',
}

client_scripts {
    'frameworks/**/cl-main.lua',
    'modules/**/cl-main.lua',
    'client/*.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'frameworks/**/sv-main.lua',
    'modules/inventory/main.lua',
    'modules/**/sv-main.lua',
    'server/*.lua',
}

escrow_ignore {
    'config/*.lua',
    'config/server/*.lua',
    'shared/*.lua',
    'shared/**/*.lua',
    'server/*.lua',
    'frameworks/**/*.lua',
    'modules/**/*.lua',
    'INSTALL/*.sql',
    'locales/*.json',
}

files {
    'config/*.lua',
    'shared/*.lua',
    'shared/**/*.lua',
    'web/dist/*.*',
    'web/dist/**/*.*',
    'locales/*.json',
}

ui_page 'web/dist/index.html'

lua54 'yes'
use_experimental_fxv2_oal 'yes'
