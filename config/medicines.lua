-- Defaults only: the admin panel (Settings -> Medicines) overrides these live.
-- legal: slow and safe. Each dose is one step; doses must be between minGapMinutes and maxGapMinutes of online time apart,
--        and withdrawal gets weaker with every dose (intensity[n] after n doses)
-- illegal: cures in one dose, with a chance of a side effect
-- Taking a medicine for an addiction the player doesn't have makes them sick
return {
    hype_rehab_cannabis = {
        substance = "weed", kind = "legal", label = "item_hype_rehab_cannabis",
        legal = { doses = 3, minGapMinutes = 30, maxGapMinutes = 180, intensity = { 0.66, 0.33 } },
    },
    hype_rehab_alcohol = {
        substance = "alcohol", kind = "legal", label = "item_hype_rehab_alcohol",
        legal = { doses = 3, minGapMinutes = 30, maxGapMinutes = 180, intensity = { 0.66, 0.33 } },
    },
    hype_cleanse_cannabis = {
        substance = "weed", kind = "illegal", label = "item_hype_cleanse_cannabis",
        sideEffectChance = 0.35,
    },
    hype_cleanse_alcohol = {
        substance = "alcohol", kind = "illegal", label = "item_hype_cleanse_alcohol",
        sideEffectChance = 0.35,
    },
    -- Nicotine patches: the pharmacy's slow, safe way off cigarettes (one patch per dose)
    hype_nicotine_patch = {
        substance = "nicotine", kind = "legal", label = "item_hype_nicotine_patch",
        legal = { doses = 4, minGapMinutes = 30, maxGapMinutes = 180, intensity = { 0.75, 0.5, 0.25 } },
    },
    -- Hard drugs: longer courses, riskier cleanses
    hype_rehab_meth = {
        substance = "meth", kind = "legal", label = "item_hype_rehab_meth",
        legal = { doses = 4, minGapMinutes = 30, maxGapMinutes = 180, intensity = { 0.75, 0.5, 0.25 } },
    },
    hype_rehab_cocaine = {
        substance = "cocaine", kind = "legal", label = "item_hype_rehab_cocaine",
        legal = { doses = 4, minGapMinutes = 30, maxGapMinutes = 180, intensity = { 0.75, 0.5, 0.25 } },
    },
    hype_methadone = {
        substance = "heroin", kind = "legal", label = "item_hype_methadone",
        legal = { doses = 5, minGapMinutes = 30, maxGapMinutes = 180, intensity = { 0.8, 0.6, 0.4, 0.2 } },
    },
    hype_cleanse_meth = {
        substance = "meth", kind = "illegal", label = "item_hype_cleanse_meth",
        sideEffectChance = 0.45,
    },
    hype_cleanse_cocaine = {
        substance = "cocaine", kind = "illegal", label = "item_hype_cleanse_cocaine",
        sideEffectChance = 0.45,
    },
    hype_cleanse_heroin = {
        substance = "heroin", kind = "illegal", label = "item_hype_cleanse_heroin",
        sideEffectChance = 0.5,
    },
}
