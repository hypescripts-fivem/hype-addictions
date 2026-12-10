return {
    -- Everything down to General is read from this file only; changing it needs a restart
    Debug = false,
    AutoRunSQL = true, -- runs INSTALL/install.sql on resource start

    -- Bridges: "auto" picks the first running resource of the supported list
    Framework = "auto",     -- "auto" | "qbx_core" | "qb-core" | "es_extended"
    Inventory = "auto",     -- "auto" | "ox_inventory" | "qb-inventory" | "ps-inventory" | "jpr-inventory"
    Notifications = "auto", -- "auto" | "okokNotify" | "ps-ui" | "ox_lib"
    TextUI = "auto",        -- "auto" | "jg-textui" | "okokTextUI" | "ps-ui" | "ox_lib" | "qb-core"

    Commands = {
        Menu = {
            name = "addictions",
            help = "Show your addictions",
            key = "F7", -- default key, players can rebind it in GTA settings -> Key Bindings -> FiveM; nil = command only
        },
        Admin = {
            name = "addictionsadmin",
            help = "Open the addictions admin panel",
        },
    },

    -- Defaults only: the admin panel (/addictionsadmin -> Settings -> General) overrides these live
    General = {
        hudCommandSeconds = 5, -- how long /addictions shows every bar

        -- Control ids: https://docs.fivem.net/docs/game-references/controls/
        keys = {
            puff = { control = 38, label = "E" },
            drop = { control = 73, label = "X" },
        },

        session = {
            allowInVehicle = false,
            cancelOnRagdoll = true,
            droppedPropSeconds = 10, -- a dropped joint / bottle stays on the ground this long
        },

        interaction = {
            target = true,     -- use ox_target / qb-target when one is running, text UI otherwise
            distance = 2.0,    -- how close the player must be to open a shop
            maxDistance = 4.0, -- the server rejects purchases from further than this
        },

        tickSeconds = 60, -- how often bars drain and treatments count
        saveMinutes = 5,  -- how often changed addictions are written to the database

        -- Logs (Discord webhook) are set in config/server/logs.lua: server only, not in the admin panel

        -- Test kits: a breathalyzer (kept) and a single-use drug test, used on another player who agrees
        -- (cuffed or downed players don't get asked). They show recent use, not addiction
        tests = {
            jobs = { "police", "sheriff", "ambulance" },
            breathalyzerItem = "hype_breathalyzer",
            drugTestItem = "hype_drug_test",
            consentSeconds = 20,          -- time the tested player has to do the test before it counts as refused
            blowSeconds = 4,              -- breathalyzer: how long the tested player holds the mouthpiece
            swabSeconds = 3,              -- drug test: how long the swab stays in the mouth
            promillePerLevel = 0.03,      -- blood alcohol (per mille) per bar point a sip gives (a beer = ~0.5)
            promilleDecayPerMinute = 0.01, -- blood alcohol the body clears per minute
            drugWindowMinutes = 60,       -- the drug test is positive this long after the last cannabis, meth, cocaine or heroin use
        },

        -- Phone forensics: a monitor with HYPE OS (our own OS, drawn on the screen with a DUI) at each location.
        -- The allowed jobs type commands in its terminal to crack a seized phone's PIN (the phone must be in their
        -- inventory). Success shows the PIN; the phone stays as it is
        phoneHack = {
            enabled = true,
            jobs = { "police", "sheriff" },
            station = "MRPD Forensics", -- shown in the OS title bar
            lives = 5,                  -- wrong / late bypass keys allowed
            stageSeconds = { 9, 8, 7, 6 }, -- one bypass key per stage, and the time to type it
            cooldownMinutes = 5,        -- a failed (or abandoned) attempt: that phone can't be tried again for this long
            minSeconds = 10,            -- a crack faster than this is rejected (nobody types that fast)
            -- The computer spawned at each location. HYPE OS replaces the model's own screen texture, so it sits
            -- exactly in the glass. screenDict / screenTexture = that texture (embedded in the model).
            -- The replacement hits EVERY object of that model on the client, so use a model the map doesn't use
            -- elsewhere: Lester's laptop only exists in his warehouse (a common office monitor would light up every
            -- desk of the station). keyboard = an extra keyboard prop in front of it ("" = none)
            monitor = {
                model = "prop_laptop_lester2",
                screenDict = "prop_laptop_lester2",
                screenTexture = "script_rt_tvscreen",
                keyboard = "",
                facesForward = false, -- Lester's laptop has its screen on the model's back side
            },
            -- Where each monitor stands on a desk; w = the way the officer faces when looking at it.
            -- Admin panel: stand at the desk facing it and press "Add monitor here"
            locations = {
                { x = 438.6223, y = -980.1583, z = 30.8933, w = 0.3545 }, -- Mission Row police station
            },
        },
    },
}
