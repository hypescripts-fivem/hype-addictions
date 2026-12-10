-- Defaults only: the admin panel (Settings -> Dealers) overrides these live.
-- Drugs and street medicines aren't sold in shops: players text these dealers from the burner phone item,
-- haggle, then meet them at one of their meet points.
--
-- products: basePrice is the asking price per unit. The dealer's hidden lowest price is basePrice times a random
--           value between minFactor[1] and minFactor[2], picked once per conversation. Unit offers below
--           basePrice * insultFactor are insults. aliases are the words that name the product in a typed message.
-- patience: a counter offer costs 1, an insult 2. Out of patience on the phone = blocked for blockMinutes,
--           face to face = the dealer pulls a gun.
-- hours:    in-game hours the dealer answers (needs a weather sync that shares the time); nil = always.
-- number:   his phone number: shown in the contacts, and dialing it on the keypad calls him.
-- area:     where the dealer hangs out, shown in the phone's contacts (his meet points should be there).
-- purity:   quality range of his drugs in %; every deal is one batch, rolled in the range (nil = no quality,
--           e.g. medicines). Better stuff fills the bar more; cut stuff (< 45%) can cause coughing / nausea and
--           builds an overdose faster.
-- startRating: rating (1-5) before players vote; it counts as 3 votes.
-- crew:     guards waiting with the dealer at the meeting (count 0-4, nil = alone). When the dealer is angered,
--           aimed at, or anyone of them is shot, the whole crew attacks the player.
-- payment:  type "account" takes money from that account (cash, bank, black_money...);
--           type "item" takes that many of the item (1 item = $1).

--- @param item string
--- @param price integer
--- @param aliases string[]
local function product(item, price, aliases)
    return { item = item, basePrice = price, minFactor = { 0.70, 0.85 }, insultFactor = 0.5, aliases = aliases }
end

local rosaProducts = {
    product("hype_joint", 140, { "joint", "jnt" }),
    product("hype_weed", 70, { "weed", "esrar", "ot" }),
    product("hype_glasspipe", 300, { "pipe", "pipo" }),
    product("hype_grinder", 200, { "grinder" }),
    product("hype_weed_chocolate", 150, { "chocolate", "cikolata" }),
    product("hype_weed_cookie", 150, { "cookie", "kurabiye" }),
    product("hype_weed_lollipop", 150, { "lollipop", "lolipop" }),
    product("hype_cocaine", 280, { "cocaine", "coke", "kokain", "kokin" }),
}

for _, colour in ipairs({ "green", "purple", "blue", "yellow", "glass", "lit" }) do
    rosaProducts[#rosaProducts + 1] = product("hype_bong_" .. colour, 900, { colour .. " bong" })
end

for _, letter in ipairs({ "a", "b", "c", "d" }) do
    rosaProducts[#rosaProducts + 1] = product("hype_vape_" .. letter, 450, { "vape " .. letter })
end

for _, colour in ipairs({ "green", "blue", "red" }) do
    rosaProducts[#rosaProducts + 1] = product("hype_weed_drink_" .. colour, 150, { colour .. " drink" })
end

for _, letter in ipairs({ "b", "c", "d", "e" }) do
    rosaProducts[#rosaProducts + 1] = product("hype_weed_gummy_" .. letter, 150, { "gummy " .. letter })
end

return {
    phone = {
        item = "hype_phone",
        brand = "HYPE", -- shown in the phone's status bar
        -- Phones are sold without a battery and a SIM card: use these items to put them in the phone
        batteryItem = "hype_phone_battery",
        simItem = "hype_sim_card",               -- a fresh SIM card (what shops should sell)
        simUsedItem = "hype_sim_card_used",      -- same card once it is used (see simUsedAfter below)
        simBurnedItem = "hype_sim_card_burned",  -- same card once it is burned (see simBurnedAfter below)
        powerbankItem = "hype_powerbank", -- charges a phone's battery to 100%
        drainPerMinute = 0.5,             -- battery % used per minute while the phone is open (0.5 = ~3h20m of screen time)

        -- The VPN app is a paid subscription of the phone (whoever has the phone has what is left of it)
        vpnPrice = 250,
        vpnAccount = "bank", -- money account it is paid from
        vpnHours = 24,       -- real hours one payment lasts; paying again early adds on top

        -- SIM card level: every message, call and deal made with a SIM counts as one use of it.
        -- The uses stay on the card: taken out of the phone it becomes the item of its level (simItem,
        -- simUsedItem, simBurnedItem). A used / burned item that never was in a phone starts at that level.
        -- With the VPN off, every police tip-off chance (vpnRiskPercent, vpnMessageRiskPercent, HSChat) is
        -- multiplied by the SIM's level. With the VPN on there is no risk at all, whatever the level.
        simUsedAfter = 15,         -- uses until a fresh SIM counts as used
        simBurnedAfter = 40,       -- uses until it counts as burned
        simFreshMultiplier = 1.0,  -- e.g. 15% deal risk stays 15%
        simUsedMultiplier = 1.5,   -- 15% -> 22.5%
        simBurnedMultiplier = 2.5, -- 15% -> 37.5%
    },

    replyDelay = { 3, 8 }, -- seconds before a dealer answers, random between the two
    blockMinutes = 30,     -- a dealer out of patience on the phone ignores the player this long
    hostileMinutes = 60,   -- a dealer who pulled a gun won't sell to that player this long
    meetMinutes = 10,      -- time to get to the meet point
    maxAmount = 20,        -- most units in one order

    payment = { type = "account", name = "cash" },

    dispatch = true, -- call config/dispatch.lua when a dealer opens fire (and for VPN tip-offs below)

    -- Phone VPN app: with the VPN off, every deal made by text has this % chance to tip off the police
    -- (config/dispatch.lua is called with kind "messaging" and the meet point)
    vpnRiskPercent = 15,
    -- With the VPN off, every message sent to a dealer has this % chance to tip off the police
    -- (config/dispatch.lua is called with kind "messaging" and where the sender is standing)
    vpnMessageRiskPercent = 5,

    -- Who a phone knows. Players only see dealers saved in their phone (Contacts -> add) or that they already texted.
    -- Numbers are learned in game; the player saves them by hand
    unlocks = {
        startContacts = { "tony" }, -- saved in every new phone
        -- Rex (HSChat referral NPC, "Know anyone else?") gives these numbers after this many dealer deals (paid meetings)
        rex = {
            { dealer = "rosa", deals = 5 },
            { dealer = "vincent", deals = 15 },
        },
        -- Doc's number: each way below gives it once per character
        doc = {
            dealer = "doc",
            withdrawalTier = 2,         -- texting a dealer in this withdrawal tier (or worse) makes him send Doc's number; 0 = off
            pharmacyShop = "pharmacy",  -- spending pharmacySpend in total at this shop makes the pharmacist whisper it; 0 = off
            pharmacySpend = 1000,
            fromDealer = "vincent",     -- this dealer texts it after fromDealerDeals deals with him; "" = off
            fromDealerDeals = 5,
        },
    },

    list = {
        tony = {
            -- South Side gang dealer: cheap, cut stuff
            name = "Tony",
            number = "555-0143",
            area = "South Side",
            ped = "g_m_y_mexgoon_01",
            weapon = "WEAPON_PISTOL",
            patience = 3,
            purity = { min = 20, max = 40 },
            startRating = 2.5,
            crew = { count = 3, ped = "g_m_y_mexgoon_02", weapon = "WEAPON_PISTOL" },
            products = {
                product("hype_joint", 90, { "joint", "jnt" }),
                product("hype_weed", 45, { "weed", "esrar", "ot" }),
                product("hype_weed_raw", 35, { "raw", "ham" }),
                product("hype_meth_pipe", 250, { "meth pipe", "pipe", "pipo" }),
                product("hype_meth", 120, { "meth", "ice", "crystal", "kristal" }),
                product("hype_heroin_syringe", 200, { "heroin", "eroin", "dope", "syringe", "siringa" }),
            },
            meetPoints = {
                { x = -9.9760, y = -1816.7329, z = 25.7794, w = 51.4957 },
                { x = -14.1450, y = -1817.5033, z = 25.8255, w = 143.7200 },
                { x = 333.9, y = -2040.6, z = 20.9, w = 50.0 },
            },
        },

        rosa = {
            -- Vinewood: decent stuff and all the gear
            name = "Rosa",
            number = "555-0177",
            area = "Vinewood",
            ped = "a_f_y_hipster_02",
            weapon = "WEAPON_PISTOL",
            hours = { from = 18, to = 6 },
            patience = 4,
            purity = { min = 45, max = 65 },
            startRating = 3.5,
            crew = { count = 2, ped = "a_m_y_hipster_01", weapon = "WEAPON_SNSPISTOL" },
            products = rosaProducts,
            meetPoints = {
                { x = -565.8, y = 271.6, z = 83.0, w = 175.0 },
                { x = 340.7, y = 175.9, z = 103.0, w = 70.0 },
            },
        },

        vincent = {
            -- Richman: the good stuff, for people who can pay
            name = "Vincent",
            number = "555-0199",
            area = "Richman",
            ped = "a_m_y_business_02",
            weapon = "WEAPON_PISTOL50",
            patience = 3,
            purity = { min = 75, max = 95 },
            startRating = 4.0,
            crew = { count = 1, ped = "s_m_m_highsec_01", weapon = "WEAPON_PISTOL50" },
            products = {
                product("hype_joint", 220, { "joint", "jnt" }),
                product("hype_weed", 110, { "weed", "esrar", "ot" }),
                product("hype_weed_raw", 85, { "raw", "ham" }),
                product("hype_weed_cookie", 260, { "cookie", "kurabiye" }),
                product("hype_cocaine", 450, { "cocaine", "coke", "kokain", "kokin" }),
            },
            meetPoints = {
                { x = -1376.8, y = 56.3, z = 53.7, w = 90.0 },
                { x = -1286.0, y = 294.0, z = 64.8, w = 150.0 },
            },
        },

        doc = {
            name = "Doc",
            number = "555-0110",
            area = "Docks",
            ped = "s_m_m_scientist_01",
            weapon = "WEAPON_PISTOL",
            hours = { from = 22, to = 4 },
            patience = 2,
            startRating = 4.0,
            products = {
                product("hype_cleanse_cannabis", 1500, { "cannabis", "weed", "esrar" }),
                product("hype_cleanse_alcohol", 1500, { "alcohol", "alkol", "drink" }),
                product("hype_cleanse_meth", 2500, { "meth", "ice", "crystal", "kristal" }),
                product("hype_cleanse_cocaine", 2500, { "cocaine", "coke", "kokain", "kokin" }),
                product("hype_cleanse_heroin", 3000, { "heroin", "eroin", "dope" }),
            },
            meetPoints = {
                { x = 1240.1, y = -3168.9, z = 7.1, w = 270.0 },
                { x = 717.6, y = -1086.6, z = 22.3, w = 90.0 },
            },
        },
    },
}
