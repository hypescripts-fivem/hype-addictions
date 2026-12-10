import type { AdminPlayer, EffectPresets, OverviewData, SettingsMap } from "@/stores/admin";

export const mockOverview: OverviewData = {
    substances: [
        { id: "alcohol", label: "Alcohol", addictedTotal: 12, addictedOnline: 3, withdrawalOnline: 1, treatmentOnline: 1, overdoseOnline: 0, averageLevel: 54 },
        { id: "nicotine", label: "Nicotine", addictedTotal: 46, addictedOnline: 11, withdrawalOnline: 4, treatmentOnline: 2, overdoseOnline: 1, averageLevel: 38 },
        { id: "weed", label: "Cannabis", addictedTotal: 31, addictedOnline: 7, withdrawalOnline: 2, treatmentOnline: 0, overdoseOnline: 0, averageLevel: 61 },
    ],
    summary: { addictedPlayers: 64, onlinePlayers: 38, addictedOnline: 17, withdrawalOnline: 6, treatmentOnline: 3 },
    crisis: [
        { source: 4, identifier: "ABC12345", name: "Tony Vercetti", substance: "weed", label: "Cannabis", level: 3.5, tier: 3 },
        { source: 9, identifier: "QWE55511", name: "Mia Lopez", substance: "nicotine", label: "Nicotine", level: 9.2, tier: 2 },
        { source: 12, identifier: "ZXC77733", name: "Big Smoke", substance: "nicotine", label: "Nicotine", level: 21.8, tier: 1 },
    ],
    economy: { activeDeals: 2, openPhones: 5, phones: 87, vpnActive: 14, chatAccounts: 41, listings: 9, callsToday: 23 },
};

export const mockPlayers: AdminPlayer[] = [
    {
        identifier: "ABC12345", name: "Tony Vercetti", online: true, source: 4,
        records: [
            { substance: "alcohol", addicted: false, level: 0, puffs: 2 },
            { substance: "weed", addicted: true, level: 17.5, puffs: 0, treatment: { doses: 1, elapsed: 12 } },
        ],
    },
    {
        identifier: "XYZ98765", name: "Rosa Diaz", online: false,
        records: [{ substance: "alcohol", addicted: true, level: 64, puffs: 0 }],
    },
];

const visual = (dict: string, clip: string, model: string) => ({
    anim: { dict, clip, flag: 49 },
    props: [{ model, bone: 28422, pos: { x: 0, y: 0, z: 0 }, rot: { x: 0, y: 20, z: 80 } }],
});

const stage = (walk: string, amplitude: number, falls: number[], timecycle = { name: "", strength: 0 }) => ({
    screen: "", timecycle, walk, shake: { type: "DRUNK_SHAKE", amplitude },
    anim: { dict: "", clip: "", flag: 49, seconds: 5, every: [90, 180] }, falls,
});

const effects = () => ({
    withdrawal1: stage("move_m@drunk@slightlydrunk", 0.3, [0, 0]),
    withdrawal2: stage("move_m@drunk@moderatedrunk", 0.7, [120, 240]),
    withdrawal3: stage("move_m@drunk@verydrunk", 1.2, [60, 120]),
    overdose: stage("move_m@drunk@moderatedrunk", 1.0, [0, 0], { name: "drug_flying_base", strength: 0.6 }),
    blackout: { screen: "", screenSeconds: 8, anim: { dict: "", clip: "", flag: 0, seconds: 4 } },
});

const substance = (label: string) => ({
    label, puffsToAddict: 3, startLevel: 80, decayPerMinute: 10 / 30, withdrawalBelow: 20, withdrawalTiers: [20, 12, 5],
    satietyAt: 80, excessDecayPerMinute: 10, overdoseAbove: 40, blackoutAt: 100, excessAfterBlackout: 50, blackoutSeconds: 30,
    effects: effects(),
});

export const mockPresets: EffectPresets = {
    screens: [
        { label: "Aliens fight (colour pulse)", name: "DrugsMichaelAliensFight", looped: true },
        { label: "DMT flight", name: "DMT_flight", looped: true },
        { label: "Death fade (once)", name: "DeathFailOut", looped: false },
    ],
    timecycles: [{ label: "Drug haze", name: "drug_flying_base" }, { label: "Drunk", name: "Drunk" }],
    anims: [
        { label: "Vomiting", dict: "oddjobs@taxi@tie", clip: "vomit_outside", flag: 49, seconds: 7 },
        { label: "Coughing", dict: "timetable@gardener@smoking_joint", clip: "idle_cough", flag: 49, seconds: 4 },
    ],
    walks: [{ label: "Slightly drunk", name: "move_m@drunk@slightlydrunk" }, { label: "Very drunk", name: "move_m@drunk@verydrunk" }],
    shakes: [{ label: "Drunk", name: "DRUNK_SHAKE" }, { label: "Shaking hands", name: "HAND_SHAKE" }],
};

export const mockSettings = (): SettingsMap => ({
    general: {
        hudCommandSeconds: 5,
        keys: { puff: { control: 38, label: "E" }, drop: { control: 73, label: "X" } },
        session: { allowInVehicle: false, cancelOnRagdoll: true, droppedPropSeconds: 10 },
        interaction: { target: true, distance: 2, maxDistance: 4 },
        tickSeconds: 60, saveMinutes: 5,
        tests: {
            jobs: ["police", "sheriff", "ambulance"], breathalyzerItem: "hype_breathalyzer", drugTestItem: "hype_drug_test",
            consentSeconds: 20, blowSeconds: 4, swabSeconds: 3, promillePerLevel: 0.03, promilleDecayPerMinute: 0.01, drugWindowMinutes: 60,
        },
    },
    substances: {
        weed: substance("substance_weed"), alcohol: substance("substance_alcohol"), nicotine: substance("substance_nicotine"),
        meth: substance("substance_meth"), cocaine: substance("substance_cocaine"), heroin: substance("substance_heroin"),
    },
    products: {
        hype_joint: {
            substance: "weed", kind: "single", label: "item_hype_joint", puffs: 10, puffMs: 2500,
            gain: { puffs: 1, level: 2, excess: 8 },
            bzzz: visual("amb@world_human_aa_smoke@male@idle_a", "idle_c", "bzzz_weed_joint_b"),
            fallback: visual("amb@world_human_aa_smoke@male@idle_a", "idle_c", "prop_sh_joint_01"),
        },
        hype_beer: {
            substance: "alcohol", kind: "single", label: "item_hype_beer", puffs: 8, puffMs: 2500,
            gain: { puffs: 1, level: 2, excess: 6 },
            fallback: visual("mp_player_intdrink", "loop_bottle", "prop_amb_beer_bottle"),
        },
    },
    medicines: {
        hype_rehab_cannabis: {
            substance: "weed", kind: "legal", label: "item_hype_rehab_cannabis",
            legal: { doses: 3, minGapMinutes: 30, maxGapMinutes: 180, intensity: [0.66, 0.33] },
        },
        hype_cleanse_cannabis: { substance: "weed", kind: "illegal", label: "item_hype_cleanse_cannabis", sideEffectChance: 0.35 },
    },
    shops: {
        liquor: {
            enabled: true, label: "shop_liquor", account: "cash", ped: "mp_m_shopkeep_01",
            blip: { sprite: 93, color: 27, scale: 0.7 },
            locations: [{ x: -1222.3, y: -907, z: 12.3, w: 33 }],
            items: [{ item: "hype_beer", price: 15 }],
        },
        phone: {
            enabled: true, label: "shop_phone", account: "cash", ped: "a_m_y_hipster_01",
            dialog: true, npcName: "Vinny",
            haggle: { patience: 3, minFactor: [0.75, 0.9], insultFactor: 0.5, cooldownMinutes: 5 },
            blip: { sprite: 521, color: 3, scale: 0.7 },
            locations: [{ x: 1741.25, y: -1606.6, z: 112.64, w: 97.47 }],
            items: [
                { item: "hype_phone", price: 300 }, { item: "hype_phone_battery", price: 75 },
                { item: "hype_sim_card", price: 50, group: "sim" }, { item: "hype_sim_card_used", price: 30, group: "sim" },
            ],
        },
    },
    dealers: {
        phone: { item: "hype_phone", brand: "HYPE", batteryItem: "hype_phone_battery", simItem: "hype_sim_card", simUsedItem: "hype_sim_card_used", simBurnedItem: "hype_sim_card_burned", powerbankItem: "hype_powerbank", drainPerMinute: 0.5, vpnPrice: 250, vpnAccount: "bank", vpnHours: 24, simUsedAfter: 15, simBurnedAfter: 40, simFreshMultiplier: 1, simUsedMultiplier: 1.5, simBurnedMultiplier: 2.5 },
        replyDelay: [3, 8], blockMinutes: 30, hostileMinutes: 60, meetMinutes: 10, maxAmount: 20, vpnRiskPercent: 15, vpnMessageRiskPercent: 5,
        payment: { type: "account", name: "cash" },
        dispatch: true,
        unlocks: {
            startContacts: ["tony"],
            rex: [{ dealer: "rosa", deals: 5 }, { dealer: "vincent", deals: 15 }],
            doc: { dealer: "doc", withdrawalTier: 2, pharmacyShop: "pharmacy", pharmacySpend: 1000, fromDealer: "vincent", fromDealerDeals: 5 },
        },
        list: {
            tony: {
                name: "Tony", ped: "g_m_y_mexgoon_01", weapon: "WEAPON_PISTOL", patience: 3,
                crew: { count: 3, ped: "g_m_y_mexgoon_02", weapon: "WEAPON_PISTOL" },
                products: [{ item: "hype_joint", basePrice: 120, minFactor: [0.7, 0.85], insultFactor: 0.5, aliases: ["joint", "jnt"] }],
                meetPoints: [{ x: 87.4, y: -1959.2, z: 20.1, w: 320 }],
            },
            rosa: {
                name: "Rosa", ped: "a_f_y_hipster_02", weapon: "WEAPON_PISTOL", hours: { from: 18, to: 6 }, patience: 4,
                products: [{ item: "hype_glasspipe", basePrice: 300, minFactor: [0.7, 0.85], insultFactor: 0.5, aliases: ["pipe"] }],
                meetPoints: [{ x: -1172.1, y: -1572.6, z: 4.7, w: 120 }],
            },
        },
    },
    chat: {
        enabled: true, vpnMessageRiskPercent: 5, usernameMin: 3, usernameMax: 16,
        maxRoomsPerUser: 3, maxListings: 5, listingHours: 24, historyLimit: 100,
        referral: { enabled: true, price: 500, account: "cash", ped: "a_m_y_hipster_02", codeHours: 72, locations: [{ x: -1168.9, y: -1571.6, z: 4.66, w: 125 }] },
        fixedRooms: [{ id: "market", name: "market" }, { id: "lounge", name: "lounge" }],
    },
});
