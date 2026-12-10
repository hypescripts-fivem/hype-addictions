-- Add these to the return { ... } table in ox_inventory/data/items.lua.
--
-- consume = 0   : ox_inventory does not remove the item; hype-addictions removes it when it is really used.
-- server.export : item use goes straight to hype-addictions (with ox_inventory running, the script does not
--                 register framework usable items, so this line is required on every usable item).
-- Items added later in the admin panel need the same two lines.
--
-- Copy the images in INSTALL/item-images to ox_inventory/web/images (if you have them).

['hype_joint'] = {
    label = 'Joint',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Rolled and ready. 10 puffs.',
},

['hype_glasspipe'] = {
    label = 'Glass pipe',
    weight = 50,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_grinder'] = {
    label = 'Grinder',
    weight = 200,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Turns raw cannabis into ground cannabis.',
},

['hype_bong_green'] = {
    label = 'Green bong',
    weight = 500,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_bong_purple'] = {
    label = 'Purple bong',
    weight = 500,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_bong_blue'] = {
    label = 'Blue bong',
    weight = 500,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_bong_yellow'] = {
    label = 'Yellow bong',
    weight = 500,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_bong_glass'] = {
    label = 'Glass bong',
    weight = 500,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_bong_lit'] = {
    label = 'Illuminated bong',
    weight = 500,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_vape_a'] = {
    label = 'Vaporizer',
    weight = 200,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_vape_b'] = {
    label = 'Vaporizer',
    weight = 200,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_vape_c'] = {
    label = 'Vaporizer',
    weight = 200,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_vape_d'] = {
    label = 'Vaporizer',
    weight = 200,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs ground cannabis.',
},

['hype_weed_drink_green'] = {
    label = 'Cannabis drink (green)',
    weight = 150,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_drink_blue'] = {
    label = 'Cannabis drink (blue)',
    weight = 150,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_drink_red'] = {
    label = 'Cannabis drink (red)',
    weight = 150,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_chocolate'] = {
    label = 'Cannabis chocolate',
    weight = 100,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_cookie'] = {
    label = 'Cannabis cookie',
    weight = 80,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_lollipop'] = {
    label = 'Cannabis lollipop',
    weight = 30,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_gummy_b'] = {
    label = 'Cannabis gummy bear',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_gummy_c'] = {
    label = 'Cannabis gummy bear',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_gummy_d'] = {
    label = 'Cannabis gummy bear',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed_gummy_e'] = {
    label = 'Cannabis gummy bear',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Kicks in after a while.',
},

['hype_weed'] = {
    label = 'Ground cannabis',
    weight = 5,
    stack = true,
    close = true,
    description = 'Ground cannabis for bongs, pipes and vaporizers.',
},

['hype_weed_raw'] = {
    label = 'Raw cannabis',
    weight = 10,
    stack = true,
    close = true,
    description = 'Needs a grinder.',
},

['hype_beer'] = {
    label = 'Beer',
    weight = 330,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = '8 sips.',
},

['hype_wine'] = {
    label = 'Wine',
    weight = 750,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = '8 sips.',
},

['hype_whiskey'] = {
    label = 'Whiskey',
    weight = 700,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = '10 sips.',
},

['hype_vodka'] = {
    label = 'Vodka',
    weight = 700,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = '10 sips.',
},

['hype_rehab_cannabis'] = {
    label = 'Cannabis rehab pills',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Pharmacy treatment. Takes several doses.',
},

['hype_rehab_alcohol'] = {
    label = 'Alcohol rehab pills',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Pharmacy treatment. Takes several doses.',
},

['hype_cleanse_cannabis'] = {
    label = 'Street cannabis cleanse',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Works at once. Not without risks.',
},

['hype_cleanse_alcohol'] = {
    label = 'Street alcohol cleanse',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Works at once. Not without risks.',
},

['hype_cigarette'] = {
    label = 'Cigarette',
    weight = 5,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = '8 puffs.',
},

['hype_cigar'] = {
    label = 'Cigar',
    weight = 15,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = '12 puffs. Stronger than a cigarette.',
},

['hype_cigarette_pack'] = {
    label = 'Pack of cigarettes',
    weight = 60,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Open it for 20 cigarettes.',
},

['hype_nicotine_patch'] = {
    label = 'Nicotine patch',
    weight = 5,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Pharmacy treatment. Takes several patches.',
},

['hype_meth'] = {
    label = 'Bag of meth',
    weight = 5,
    stack = true,
    close = true,
    description = 'Crystals for a meth pipe.',
},

['hype_meth_pipe'] = {
    label = 'Meth pipe',
    weight = 50,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Needs a bag of meth.',
},

['hype_cocaine'] = {
    label = 'Bag of cocaine',
    weight = 5,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Two lines.',
},

['hype_heroin_syringe'] = {
    label = 'Heroin syringe',
    weight = 10,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'One shot.',
},

['hype_rehab_meth'] = {
    label = 'Meth rehab pills',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Pharmacy treatment. Takes several doses.',
},

['hype_rehab_cocaine'] = {
    label = 'Cocaine rehab pills',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Pharmacy treatment. Takes several doses.',
},

['hype_methadone'] = {
    label = 'Methadone',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Pharmacy treatment for heroin. Takes several doses.',
},

['hype_cleanse_meth'] = {
    label = 'Street meth cleanse',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Works at once. Not without risks.',
},

['hype_cleanse_cocaine'] = {
    label = 'Street cocaine cleanse',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Works at once. Not without risks.',
},

['hype_cleanse_heroin'] = {
    label = 'Street heroin cleanse',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Works at once. Not without risks.',
},
['hype_phone'] = {
    label = 'Phone',
    weight = 150,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Sold without a battery and a SIM card.',
},

['hype_phone_battery'] = {
    label = 'Phone battery',
    weight = 40,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Use it to put it in a phone.',
},

['hype_sim_card'] = {
    label = 'SIM card',
    weight = 5,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Use it to put it in a phone. Every card has its own number.',
},

-- Same card once it is used / burned: same image, only the name and the label differ
['hype_sim_card_used'] = {
    label = 'Used SIM card',
    weight = 5,
    stack = true,
    close = true,
    consume = 0,
    client = {
        image = 'hype_sim_card.png',
    },
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Used a lot: without a VPN the police pick it up more easily.',
},

['hype_sim_card_burned'] = {
    label = 'Burned SIM card',
    weight = 5,
    stack = true,
    close = true,
    consume = 0,
    client = {
        image = 'hype_sim_card.png',
    },
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Burned: without a VPN the police are all over it.',
},

['hype_powerbank'] = {
    label = 'Power bank',
    weight = 120,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Charges a phone to 100%.',
},

['hype_breathalyzer'] = {
    label = 'Breathalyzer',
    weight = 200,
    stack = false,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Shows someone\'s blood alcohol. Kept after use.',
},

['hype_drug_test'] = {
    label = 'Drug test (multi-panel)',
    weight = 20,
    stack = true,
    close = true,
    consume = 0,
    server = {
        export = 'hype-addictions.useItem',
    },
    description = 'Single-use test: cannabis, meth, cocaine, heroin.',
},
