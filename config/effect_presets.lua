-- File only (not in the admin panel): the ready-made choices the admin panel lists for withdrawal / overdose
-- effects (Settings -> Substances -> Effects). Admins can always pick "Custom" and type any other name.
-- Add your own entries here; they show up in the lists after a restart.
return {
    -- Screen effects (AnimpostfxPlay / StartScreenEffect). looped = false: plays once and ends by itself,
    -- so it is only offered for passing out (blackout), not for the withdrawal / overdose stages.
    screens = {
        { label = "Aliens fight (colour pulse)", name = "DrugsMichaelAliensFight", looped = true },
        { label = "Clowns fight (colour pulse)", name = "DrugsTrevorClownsFight", looped = true },
        { label = "Drugs driving",               name = "DrugsDrivingIn",          looped = true },
        { label = "DMT flight",                  name = "DMT_flight",              looped = true },
        { label = "Dog vision",                  name = "ChopVision",              looped = true },
        { label = "Tazed",                       name = "Dont_tazeme_bro",         looped = true },
        { label = "Rampage (red)",               name = "Rampage",                 looped = true },
        { label = "Death fade (once)",           name = "DeathFailOut",            looped = false },
        { label = "Transition flash (once)",     name = "MinigameTransitionIn",    looped = false },
    },

    -- Colour filters (SetTimecycleModifier), used with a strength 0-1
    timecycles = {
        { label = "Drug haze",    name = "drug_flying_base" },
        { label = "Wobbly",       name = "drug_wobbly" },
        { label = "Drunk",        name = "Drunk" },
        { label = "Grey, washed", name = "spectator5" },
        { label = "Blur",         name = "hud_def_blur" },
    },

    -- Animations: plays `seconds` long; flag 49 = upper body + loop (can still walk), 1 = loop, 0 = once
    anims = {
        { label = "Shivering",       dict = "anim@mp_player_intupperfreezing", clip = "idle_a",              flag = 49, seconds = 5 },
        { label = "Scratching",      dict = "mp_player_int_upperscratch_head",  clip = "mp_player_int_scratch_head", flag = 49, seconds = 4 },
        { label = "Coughing",        dict = "timetable@gardener@smoking_joint", clip = "idle_cough",          flag = 49, seconds = 4 },
        { label = "Vomiting",        dict = "oddjobs@taxi@tie",                 clip = "vomit_outside",       flag = 49, seconds = 7 },
        { label = "Headache",        dict = "anim@mp_player_intcelebrationmale@face_palm", clip = "face_palm", flag = 48, seconds = 3 },
        { label = "Down on knees",   dict = "amb@medic@standing@kneel@idle_a",  clip = "idle_a",              flag = 1,  seconds = 6 },
        { label = "Drunk stumble",   dict = "move_m@drunk@verydrunk_idles@",    clip = "fidget_01",           flag = 0,  seconds = 4 },
    },

    -- Walk clipsets
    walks = {
        { label = "Slightly drunk", name = "move_m@drunk@slightlydrunk" },
        { label = "Drunk",          name = "move_m@drunk@moderatedrunk" },
        { label = "Very drunk",     name = "move_m@drunk@verydrunk" },
        { label = "Injured",        name = "move_m@injured" },
        { label = "Sad",            name = "move_m@sad@a" },
    },

    -- Camera shakes (ShakeGameplayCam), used with a strength 0-5
    shakes = {
        { label = "Drunk",          name = "DRUNK_SHAKE" },
        { label = "Shaking hands",  name = "HAND_SHAKE" },
        { label = "Vibration",      name = "VIBRATE_SHAKE" },
        { label = "Road vibration", name = "ROAD_VIBRATION_SHAKE" },
    },
}
