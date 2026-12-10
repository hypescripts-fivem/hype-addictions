-- Defaults only: the admin panel (Settings -> Products) overrides these live.
-- kind: "single" (the item is used up when the session starts), "tool" (stays, uses one `consumes` item per session),
--       "edible" (one animation, `gain` applied once after `delaySeconds`), "grinder" (turns `consumes` into `produces`)
-- gain: what one puff / sip / edible adds. puffs counts towards becoming addicted, level fills the bar,
--       excess builds an overdose while the bar is already satisfied
-- bzzz: used when bzzz_weeditems is running. fallback: GTA's own props and animations otherwise

local SMOKE <const> = { dict = "amb@world_human_aa_smoke@male@idle_a", clip = "idle_c", flag = 49 }
local DRINK <const> = { dict = "mp_player_intdrink", clip = "loop_bottle", flag = 49 }
local EAT <const> = { dict = "mp_player_inteat@burger", clip = "mp_player_int_eat_burger", flag = 49 }
local BONG <const> = { dict = "bzzz_weed_bong", clip = "bzzz_weed_bong", flag = 49 }

--- @param model string
--- @param bone integer
--- @param pos number[]
--- @param rot number[]
local function prop(model, bone, pos, rot)
    return { model = model, bone = bone, pos = { x = pos[1], y = pos[2], z = pos[3] }, rot = { x = rot[1], y = rot[2], z = rot[3] } }
end

--- @param anim table
--- @param props table[]
local function visual(anim, props)
    return { anim = { dict = anim.dict, clip = anim.clip, flag = anim.flag }, props = props }
end

local FALLBACK_BONG <const> = visual({ dict = "anim@safehouse@bong", clip = "bong_stage3", flag = 49 }, {
    prop("prop_bong_01", 18905, { 0.10, -0.25, 0.0 }, { 95.0, 190.0, 180.0 }),
})
local FALLBACK_VAPE <const> = visual(SMOKE, { prop("ba_prop_battle_vape_01", 28422, { 0.03, -0.01, 0.03 }, { 198.0, -6.0, -60.0 }) })
local FALLBACK_DRINK <const> = visual(DRINK, { prop("prop_ld_can_01", 60309, { 0.01, 0.01, 0.04 }, { -10.0, 0.0, -70.0 }) })
local FALLBACK_FOOD <const> = visual(EAT, { prop("prop_choc_ego", 60309, { 0.02, -0.02, -0.02 }, { -50.0, -40.0, -130.0 }) })

local products = {
    hype_joint = {
        substance = "weed", kind = "single", label = "item_hype_joint",
        puffs = 10, puffMs = 2500,
        gain = { puffs = 1, level = 2, excess = 8 },
        bzzz = visual(SMOKE, { prop("bzzz_weed_joint_b", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 20.0, 80.0 }) }),
        fallback = visual(SMOKE, {
            prop("prop_sh_joint_01", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 0.0, 0.0 }),
        }),
    },

    hype_glasspipe = {
        substance = "weed", kind = "tool", label = "item_hype_glasspipe", consumes = "hype_weed",
        puffs = 10, puffMs = 4000,
        gain = { puffs = 1, level = 2, excess = 8 },
        bzzz = visual({ dict = "bzzz_weed_glasspipe", clip = "bzzz_weed_glasspipe", flag = 49 }, {
            prop("bzzz_weed_glasspipe_c", 60309, { 0.09, 0.07, 0.07 }, { 120.0, -10.0, 140.0 }),
            prop("bzzz_weed_lighter_a", 28422, { 0.07, 0.0, -0.02 }, { 110.0, -5.0, 155.0 }),
        }),
        fallback = visual(SMOKE, { prop("prop_cs_crackpipe", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 0.0, 0.0 }) }),
    },

    hype_grinder = {
        substance = "weed", kind = "grinder", label = "item_hype_grinder", consumes = "hype_weed_raw",
        produces = { item = "hype_weed", count = 1 }, useMs = 5000, puffMs = 5000,
        gain = { puffs = 0, level = 0, excess = 0 },
        bzzz = visual({ dict = "bzzz_weed_grinder_anim", clip = "bzzz_weed_grinder_anim", flag = 49 }, {
            prop("bzzz_weed_grinder_a", 60309, { 0.07, 0.04, 0.03 }, { -90.0, 0.0, 0.0 }),
        }),
        fallback = visual({ dict = "mini@repair", clip = "fixing_a_ped", flag = 49 }, {}),
    },
}

-- Bongs: same animation, one model per colour
local bongs <const> = {
    hype_bong_green = { "bzzz_weed_bong_a", -0.04 },
    hype_bong_purple = { "bzzz_weed_bong_b", -0.04 },
    hype_bong_blue = { "bzzz_weed_bong_c", -0.04 },
    hype_bong_yellow = { "bzzz_weed_bong_d", -0.04 },
    hype_bong_glass = { "bzzz_weed_bong_e", -0.06 },
    hype_bong_lit = { "bzzz_weed_bong_f", -0.06 },
}

for item, data in pairs(bongs) do
    products[item] = {
        substance = "weed", kind = "tool", label = "item_" .. item, consumes = "hype_weed",
        puffs = 10, puffMs = 4000,
        gain = { puffs = 1, level = 3, excess = 7 },
        bzzz = visual(BONG, {
            prop("bzzz_weed_smoke_a", 12844, { 0.0, 0.5, -0.1 }, { 0.0, 0.0, 0.0 }),
            prop(data[1], 60309, { 0.05, data[2], 0.05 }, { -115.0, 22.0, -18.0 }),
        }),
        fallback = FALLBACK_BONG,
    }
end

for _, letter in ipairs({ "a", "b", "c", "d" }) do
    local item = "hype_vape_" .. letter
    products[item] = {
        substance = "weed", kind = "tool", label = "item_" .. item, consumes = "hype_weed",
        puffs = 10, puffMs = 2500,
        gain = { puffs = 1, level = 2, excess = 6 },
        bzzz = visual(SMOKE, { prop("bzzz_weed_vaporizer_" .. letter, 28422, { 0.03, -0.01, 0.03 }, { 198.0, -6.0, -60.0 }) }),
        fallback = FALLBACK_VAPE,
    }
end

-- Edibles: eaten in one go, the effect kicks in after a minute
local edibles <const> = {
    hype_weed_drink_green = { DRINK, "bzzz_weed_drink_a", 60309, { 0.01, 0.01, 0.04 }, { -10.0, 0.0, -70.0 }, FALLBACK_DRINK, 7000 },
    hype_weed_drink_blue = { DRINK, "bzzz_weed_drink_b", 60309, { 0.01, 0.01, 0.04 }, { -10.0, 0.0, -70.0 }, FALLBACK_DRINK, 7000 },
    hype_weed_drink_red = { DRINK, "bzzz_weed_drink_c", 60309, { 0.01, 0.01, 0.04 }, { -10.0, 0.0, -70.0 }, FALLBACK_DRINK, 7000 },
    hype_weed_chocolate = { EAT, "bzzz_weed_chocolate_a", 60309, { 0.02, -0.02, -0.02 }, { -50.0, -40.0, -130.0 }, FALLBACK_FOOD, 5000 },
    hype_weed_cookie = { EAT, "bzzz_weed_cookie_b", 60309, { -0.02, -0.02, -0.01 }, { -50.0, -40.0, -130.0 }, FALLBACK_FOOD, 5000 },
    hype_weed_lollipop = { { dict = "missheistdocksprep1hold_cellphone", clip = "static", flag = 49 }, "bzzz_weed_lollipop_a", 12844, { -0.01, 0.12, 0.0 }, { -47.0, 85.0, -160.0 }, FALLBACK_FOOD, 5000 },
    hype_weed_gummy_b = { EAT, "bzzz_weed_gummies_b", 60309, { -0.02, 0.0, 0.0 }, { 13.0, -85.0, 3.0 }, FALLBACK_FOOD, 1500 },
    hype_weed_gummy_c = { EAT, "bzzz_weed_gummies_c", 60309, { -0.02, 0.0, 0.0 }, { 13.0, -85.0, 3.0 }, FALLBACK_FOOD, 1500 },
    hype_weed_gummy_d = { EAT, "bzzz_weed_gummies_d", 60309, { -0.02, 0.0, 0.0 }, { 13.0, -85.0, 3.0 }, FALLBACK_FOOD, 1500 },
    hype_weed_gummy_e = { EAT, "bzzz_weed_gummies_e", 60309, { -0.02, 0.0, 0.0 }, { 13.0, -85.0, 3.0 }, FALLBACK_FOOD, 1500 },
}

for item, data in pairs(edibles) do
    products[item] = {
        substance = "weed", kind = "edible", label = "item_" .. item,
        useMs = data[7], puffMs = data[7], delaySeconds = 60,
        gain = { puffs = 3, level = 10, excess = 25 },
        bzzz = visual(data[1], { prop(data[2], data[3], data[4], data[5]) }),
        fallback = data[6],
    }
end

-- Alcohol: GTA bottles, one sip per press
local bottles <const> = {
    hype_beer = { "prop_amb_beer_bottle", 8, { puffs = 1, level = 2, excess = 6 } },
    hype_wine = { "prop_wine_bot_01", 8, { puffs = 1, level = 3, excess = 8 } },
    hype_whiskey = { "prop_whiskey_bottle", 10, { puffs = 1, level = 4, excess = 9 } },
    hype_vodka = { "prop_vodka_bottle", 10, { puffs = 1, level = 4, excess = 9 } },
}

for item, data in pairs(bottles) do
    products[item] = {
        substance = "alcohol", kind = "single", label = "item_" .. item,
        puffs = data[2], puffMs = 2500,
        gain = data[3],
        fallback = visual(DRINK, { prop(data[1], 60309, { 0.01, 0.01, 0.04 }, { -10.0, 0.0, -70.0 }) }),
    }
end

-- Nicotine: GTA's own cigarette and cigar props
products.hype_cigarette = {
    substance = "nicotine", kind = "single", label = "item_hype_cigarette",
    puffs = 8, puffMs = 2500,
    gain = { puffs = 1, level = 3, excess = 5 },
    fallback = visual(SMOKE, { prop("prop_cs_ciggy_01", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 20.0, 80.0 }) }),
}

products.hype_cigar = {
    substance = "nicotine", kind = "single", label = "item_hype_cigar",
    puffs = 12, puffMs = 3000,
    gain = { puffs = 1, level = 4, excess = 7 },
    fallback = visual(SMOKE, { prop("prop_cigar_02", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 20.0, 80.0 }) }),
}

-- A pack is used up and gives its cigarettes (same mechanic as the grinder: consumes itself, produces the cigarettes)
products.hype_cigarette_pack = {
    substance = "nicotine", kind = "grinder", label = "item_hype_cigarette_pack", consumes = "hype_cigarette_pack",
    produces = { item = "hype_cigarette", count = 20 }, useMs = 2500, puffMs = 2500,
    gain = { puffs = 0, level = 0, excess = 0 },
    fallback = visual({ dict = "amb@world_human_smoking@male@male_a@enter", clip = "enter", flag = 49 }, {
        prop("prop_cigar_pack_01", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 0.0, 0.0 }),
    }),
}

-- Meth pipe: one bag of meth per session
products.hype_meth_pipe = {
    substance = "meth", kind = "tool", label = "item_hype_meth_pipe", consumes = "hype_meth",
    puffs = 6, puffMs = 3500,
    gain = { puffs = 1, level = 5, excess = 10 },
    fallback = visual({ dict = "switch@trevor@trev_smoking_meth", clip = "trev_smoking_meth_loop", flag = 49 }, {
        prop("prop_cs_meth_pipe", 28422, { 0.0, 0.0, 0.0 }, { 0.0, 0.0, 0.0 }),
    }),
}

-- Cocaine: two lines per bag
products.hype_cocaine = {
    substance = "cocaine", kind = "single", label = "item_hype_cocaine",
    puffs = 2, puffMs = 3000,
    gain = { puffs = 1, level = 12, excess = 18 },
    fallback = visual({ dict = "missfbi3_party", clip = "snort_coke_b_male3", flag = 49 }, {}),
}

products.hype_heroin_syringe = {
    substance = "heroin", kind = "single", label = "item_hype_heroin_syringe",
    puffs = 1, puffMs = 6000,
    gain = { puffs = 1, level = 35, excess = 35 },
    fallback = visual({ dict = "rcmpaparazzo1ig_4", clip = "miranda_shooting_up", flag = 49 }, {
        prop("prop_syringe_01", 57005, { 0.11, 0.0, -0.02 }, { -70.0, 0.0, 0.0 }),
    }),
}

return products
