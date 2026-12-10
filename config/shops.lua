-- Defaults only: the admin panel (Settings -> Shops) overrides these live.
-- Turn a shop off when your server already sells these items somewhere else.
return {
    liquor = {
        enabled = true,
        label = "shop_liquor", -- locale key
        account = "cash",      -- "cash" or "bank"
        blip = { sprite = 93, color = 27, scale = 0.7 },
        ped = "mp_m_shopkeep_01",
        locations = {
            { x = -561.7940, y = 287.1153, z = 82.1765, w = 265.5886 },
            { x = -1388.2990, y = -587.0222, z = 30.2182, w = 34.1869 },
        },
        items = {
            { item = "hype_beer", price = 15 },
            { item = "hype_wine", price = 40 },
            { item = "hype_whiskey", price = 60 },
            { item = "hype_vodka", price = 55 },
            { item = "hype_cigarette_pack", price = 30 },
            { item = "hype_cigarette", price = 3 },
            { item = "hype_cigar", price = 20 },
        },
    },
    -- checkup: the pharmacist examines the player first and only sells the medicines for what he finds
    pharmacy = {
        enabled = true,
        label = "shop_pharmacy",
        account = "cash",
        blip = { sprite = 51, color = 2, scale = 0.7 },
        ped = "s_m_m_doctor_01",
        dialog = true,
        npcName = "Dr. Hale",
        haggle = {
            patience = 2,
            minFactor = { 0.85, 0.95 },
            insultFactor = 0.6,
            cooldownMinutes = 10,
        },
        checkup = {
            price = 50,        -- examination fee, 0 = free
            seconds = 5,       -- how long the examination takes
            wrongChance = 0.3, -- chance he hands over the wrong medicine (the player still pays for the right one)
        },
        locations = {
            { x = -51.4186, y = -211.5513, z = 45.8061, w = 157.1754 },
        },
        items = {
            { item = "hype_rehab_cannabis", price = 250 },
            { item = "hype_rehab_alcohol", price = 250 },
            { item = "hype_nicotine_patch", price = 60 },
            { item = "hype_rehab_meth", price = 400 },
            { item = "hype_rehab_cocaine", price = 400 },
            { item = "hype_methadone", price = 500 },
        },
    },
    -- Burner phones and their parts: phones are sold without a battery and a SIM card.
    -- dialog = true: no shop window, the keeper talks (like the dealer meetings) and haggles over every item
    phone = {
        enabled = true,
        label = "shop_phone",
        account = "cash",
        blip = { sprite = 521, color = 3, scale = 0.7 },
        ped = "a_m_y_hipster_01",
        dialog = true,
        npcName = "Vinny",
        haggle = {
            patience = 3,              -- offers he takes before he gets fed up (an insulting one costs 2)
            minFactor = { 0.75, 0.9 }, -- his hidden lowest price: 75-90% of the list price, rolled per item
            insultFactor = 0.5,        -- an offer under 50% of the list price is an insult
            cooldownMinutes = 5,       -- fed up: he won't sell to that character for this long
        },
        locations = {
            { x = 1741.2529, y = -1606.6002, z = 112.6427, w = 97.4663 },
        },
        -- Items with the same `group` are one "I need a SIM card" option; the keeper then asks which one
        items = {
            { item = "hype_phone", price = 300 },
            { item = "hype_phone_battery", price = 75 },
            { item = "hype_sim_card", price = 50, group = "sim" },
            { item = "hype_sim_card_used", price = 30, group = "sim" },
            { item = "hype_sim_card_burned", price = 15, group = "sim" },
            { item = "hype_powerbank", price = 120 },
        },
    },
}
