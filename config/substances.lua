-- Defaults only: the admin panel (Settings -> Substances) overrides these live

--- What a player goes through at one stage. Every name can be one from config/effect_presets.lua or your own.
--- @param walk string
--- @param amplitude number
--- @param falls number[]
--- @param timecycle { name: string, strength: number }?
local function stage(walk, amplitude, falls, timecycle)
    return {
        screen = "",                                       -- screen effect (AnimpostfxPlay / StartScreenEffect), looped; "" = none
        timecycle = timecycle or { name = "", strength = 0.0 }, -- colour filter (SetTimecycleModifier); "" = none
        walk = walk,                                       -- walk clipset; "" = normal walk
        shake = { type = "DRUNK_SHAKE", amplitude = amplitude }, -- camera shake; amplitude 0 = none
        anim = {                                           -- plays on its own every so often; dict "" = none
            dict = "", clip = "", flag = 49,
            seconds = 5,                                   -- how long it plays
            every = { 90, 180 },                           -- seconds between two plays, random in between
        },
        falls = falls,                                     -- seconds between falls (ragdoll), random; { 0, 0 } = never
    }
end

--- Effect profiles of one substance: withdrawal tiers 1-3, overdose and passing out
--- @return table
local function effects()
    return {
        withdrawal1 = stage("move_m@drunk@slightlydrunk", 0.3, { 0, 0 }),
        withdrawal2 = stage("move_m@drunk@moderatedrunk", 0.7, { 120, 240 }),
        withdrawal3 = stage("move_m@drunk@verydrunk", 1.2, { 60, 120 }),
        overdose = stage("move_m@drunk@moderatedrunk", 1.0, { 0, 0 }, { name = "drug_flying_base", strength = 0.6 }),
        blackout = {
            screen = "",        -- plays while waking up (one-shot effects work here); "" = none
            screenSeconds = 8,
            anim = { dict = "", clip = "", flag = 0, seconds = 4 }, -- plays once after waking up; dict "" = none
        },
    }
end

return {
    weed = {
        label = "substance_weed",    -- locale key
        puffsToAddict = 3,           -- puffs / sips before the player becomes addicted
        startLevel = 80,             -- the bar starts here once addicted
        decayPerMinute = 10 / 30,    -- 10% per 30 minutes online
        withdrawalBelow = 20,        -- withdrawal starts below this
        withdrawalTiers = { 20, 12, 5 }, -- below each value the withdrawal gets one step worse
        satietyAt = 80,              -- puffs taken at or above this build up an overdose
        excessDecayPerMinute = 10,   -- the overdose build-up fades this fast
        overdoseAbove = 40,          -- overdose effects above this build-up
        blackoutAt = 100,            -- the player passes out here
        excessAfterBlackout = 50,    -- build-up left after waking up
        blackoutSeconds = 30,
        effects = effects(),
    },
    alcohol = {
        label = "substance_alcohol",
        puffsToAddict = 3,
        startLevel = 80,
        decayPerMinute = 10 / 30,
        withdrawalBelow = 20,
        withdrawalTiers = { 20, 12, 5 },
        satietyAt = 80,
        excessDecayPerMinute = 10,
        overdoseAbove = 40,
        blackoutAt = 100,
        excessAfterBlackout = 50,
        blackoutSeconds = 30,
        effects = effects(),
    },
    -- Cigarettes and cigars: hooks fast and wears off fast, but the withdrawal is restless hands, not falling over
    nicotine = {
        label = "substance_nicotine",
        puffsToAddict = 16,          -- about two cigarettes
        startLevel = 80,
        decayPerMinute = 20 / 30,    -- 20% per 30 minutes online: a smoker needs one every hour or so
        withdrawalBelow = 25,
        withdrawalTiers = { 25, 15, 5 },
        satietyAt = 85,
        excessDecayPerMinute = 12,
        overdoseAbove = 50,          -- chain smoking: dizzy and sick
        blackoutAt = 100,
        excessAfterBlackout = 40,
        blackoutSeconds = 15,
        effects = {
            withdrawal1 = {
                screen = "", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "HAND_SHAKE", amplitude = 0.3 },
                anim = { dict = "mp_player_int_upperscratch_head", clip = "mp_player_int_scratch_head", flag = 49, seconds = 4, every = { 150, 300 } },
                falls = { 0, 0 },
            },
            withdrawal2 = {
                screen = "", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "HAND_SHAKE", amplitude = 0.6 },
                anim = { dict = "anim@mp_player_intcelebrationmale@face_palm", clip = "face_palm", flag = 48, seconds = 3, every = { 90, 180 } },
                falls = { 0, 0 },
            },
            withdrawal3 = {
                screen = "", timecycle = { name = "spectator5", strength = 0.25 }, walk = "move_m@sad@a",
                shake = { type = "HAND_SHAKE", amplitude = 1.0 },
                anim = { dict = "timetable@gardener@smoking_joint", clip = "idle_cough", flag = 49, seconds = 4, every = { 60, 120 } },
                falls = { 0, 0 },
            },
            overdose = {
                screen = "", timecycle = { name = "drug_wobbly", strength = 0.4 }, walk = "move_m@drunk@slightlydrunk",
                shake = { type = "DRUNK_SHAKE", amplitude = 0.5 },
                anim = { dict = "oddjobs@taxi@tie", clip = "vomit_outside", flag = 49, seconds = 7, every = { 120, 240 } },
                falls = { 0, 0 },
            },
            blackout = {
                screen = "",
                screenSeconds = 6,
                anim = { dict = "", clip = "", flag = 0, seconds = 4 },
            },
        },
    },
    -- Meth: hooks fast, the comedown is a crash, too much is a paranoid heart race
    meth = {
        label = "substance_meth",
        puffsToAddict = 4,
        startLevel = 75,
        decayPerMinute = 25 / 30,    -- 25% per 30 minutes online
        withdrawalBelow = 30,
        withdrawalTiers = { 30, 18, 8 },
        satietyAt = 80,
        excessDecayPerMinute = 6,    -- an overdose lingers
        overdoseAbove = 35,
        blackoutAt = 100,
        excessAfterBlackout = 60,
        blackoutSeconds = 40,
        effects = {
            withdrawal1 = {
                screen = "", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "HAND_SHAKE", amplitude = 0.4 },
                anim = { dict = "mp_player_int_upperscratch_head", clip = "mp_player_int_scratch_head", flag = 49, seconds = 4, every = { 90, 180 } },
                falls = { 0, 0 },
            },
            withdrawal2 = {
                screen = "", timecycle = { name = "spectator5", strength = 0.3 }, walk = "move_m@sad@a",
                shake = { type = "HAND_SHAKE", amplitude = 0.7 },
                anim = { dict = "mp_player_int_upperscratch_head", clip = "mp_player_int_scratch_head", flag = 49, seconds = 5, every = { 60, 120 } },
                falls = { 0, 0 },
            },
            withdrawal3 = {
                screen = "", timecycle = { name = "spectator5", strength = 0.55 }, walk = "move_m@sad@a",
                shake = { type = "HAND_SHAKE", amplitude = 1.1 },
                anim = { dict = "amb@medic@standing@kneel@idle_a", clip = "idle_a", flag = 1, seconds = 6, every = { 90, 180 } },
                falls = { 180, 360 },    -- the body just gives up now and then
            },
            overdose = {
                screen = "Rampage", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "VIBRATE_SHAKE", amplitude = 0.8 },
                anim = { dict = "mp_player_int_upperscratch_head", clip = "mp_player_int_scratch_head", flag = 49, seconds = 4, every = { 45, 90 } },
                falls = { 0, 0 },
            },
            blackout = {
                screen = "Dont_tazeme_bro",  -- seizure
                screenSeconds = 10,
                anim = { dict = "amb@medic@standing@kneel@idle_a", clip = "idle_a", flag = 0, seconds = 5 },
            },
        },
    },
    -- Cocaine: wears off fastest, the comedown is restless and irritable
    cocaine = {
        label = "substance_cocaine",
        puffsToAddict = 6,           -- lines
        startLevel = 80,
        decayPerMinute = 30 / 30,    -- 30% per 30 minutes online
        withdrawalBelow = 25,
        withdrawalTiers = { 25, 15, 6 },
        satietyAt = 75,
        excessDecayPerMinute = 10,
        overdoseAbove = 40,
        blackoutAt = 100,
        excessAfterBlackout = 50,
        blackoutSeconds = 25,
        effects = {
            withdrawal1 = {
                screen = "", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "HAND_SHAKE", amplitude = 0.3 },
                anim = { dict = "anim@mp_player_intcelebrationmale@face_palm", clip = "face_palm", flag = 48, seconds = 3, every = { 120, 240 } },
                falls = { 0, 0 },
            },
            withdrawal2 = {
                screen = "", timecycle = { name = "hud_def_blur", strength = 0.2 }, walk = "",
                shake = { type = "HAND_SHAKE", amplitude = 0.6 },
                anim = { dict = "anim@mp_player_intcelebrationmale@face_palm", clip = "face_palm", flag = 48, seconds = 3, every = { 60, 120 } },
                falls = { 0, 0 },
            },
            withdrawal3 = {
                screen = "", timecycle = { name = "spectator5", strength = 0.35 }, walk = "move_m@sad@a",
                shake = { type = "HAND_SHAKE", amplitude = 1.0 },
                anim = { dict = "mp_player_int_upperscratch_head", clip = "mp_player_int_scratch_head", flag = 49, seconds = 4, every = { 45, 90 } },
                falls = { 0, 0 },
            },
            overdose = {
                screen = "DrugsDrivingIn", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "VIBRATE_SHAKE", amplitude = 0.6 },
                anim = { dict = "amb@medic@standing@kneel@idle_a", clip = "idle_a", flag = 1, seconds = 5, every = { 60, 120 } },
                falls = { 0, 0 },
            },
            blackout = {
                screen = "MinigameTransitionIn",
                screenSeconds = 5,
                anim = { dict = "anim@mp_player_intcelebrationmale@face_palm", clip = "face_palm", flag = 48, seconds = 3 },
            },
        },
    },
    -- Heroin: the worst withdrawal, an overdose nods the player off and lingers
    heroin = {
        label = "substance_heroin",
        puffsToAddict = 3,           -- shots
        startLevel = 85,
        decayPerMinute = 15 / 30,    -- 15% per 30 minutes online
        withdrawalBelow = 30,
        withdrawalTiers = { 30, 18, 8 },
        satietyAt = 85,
        excessDecayPerMinute = 4,
        overdoseAbove = 30,
        blackoutAt = 90,
        excessAfterBlackout = 55,
        blackoutSeconds = 60,
        effects = {
            withdrawal1 = {
                screen = "", timecycle = { name = "", strength = 0.0 }, walk = "",
                shake = { type = "HAND_SHAKE", amplitude = 0.3 },
                anim = { dict = "anim@mp_player_intupperfreezing", clip = "idle_a", flag = 49, seconds = 5, every = { 90, 180 } },
                falls = { 0, 0 },
            },
            withdrawal2 = {
                screen = "", timecycle = { name = "spectator5", strength = 0.25 }, walk = "move_m@injured",
                shake = { type = "HAND_SHAKE", amplitude = 0.6 },
                anim = { dict = "anim@mp_player_intupperfreezing", clip = "idle_a", flag = 49, seconds = 5, every = { 60, 120 } },
                falls = { 0, 0 },
            },
            withdrawal3 = {
                screen = "", timecycle = { name = "spectator5", strength = 0.5 }, walk = "move_m@injured",
                shake = { type = "DRUNK_SHAKE", amplitude = 0.6 },
                anim = { dict = "oddjobs@taxi@tie", clip = "vomit_outside", flag = 49, seconds = 7, every = { 60, 120 } },
                falls = { 120, 240 },
            },
            overdose = {
                screen = "", timecycle = { name = "hud_def_blur", strength = 0.5 }, walk = "move_m@drunk@verydrunk",
                shake = { type = "DRUNK_SHAKE", amplitude = 0.8 },
                anim = { dict = "", clip = "", flag = 49, seconds = 5, every = { 90, 180 } },
                falls = { 45, 90 },      -- nodding off
            },
            blackout = {
                screen = "DeathFailOut",
                screenSeconds = 10,
                anim = { dict = "amb@medic@standing@kneel@idle_a", clip = "idle_a", flag = 0, seconds = 6 },
            },
        },
    },
}
