-- Defaults only: the admin panel (Settings -> HSChat) overrides these live.
-- HSChat is the phone's underground chat app: rooms, listings and direct messages between players.
-- Signing up needs a referral code; the referral NPC sells one, usable only by the character who bought it.
return {
    enabled = true,

    -- Without the phone VPN, chance per sent message that the police learn where it came from (config/dispatch.lua)
    -- Off when Dealers -> Police alert is off
    vpnMessageRiskPercent = 5,

    usernameMin = 3,
    usernameMax = 16,
    maxRoomsPerUser = 3, -- rooms one account can own
    maxListings = 5,     -- active listings per account
    listingHours = 24,   -- a listing closes on its own after this
    historyLimit = 100,  -- messages kept per room / direct chat

    referral = {
        enabled = true,
        price = 500,
        account = "cash",        -- money account the code is paid from
        ped = "a_m_y_hipster_02", -- empty = no ped (target zone / TextUI only)
        codeHours = 72,          -- an unused code runs out after this
        locations = {
            { x = -1171.4258, y = -1570.7404, z = 4.6636, w = 126.8995 },
        },
    },

    -- Rooms every account is in; they can't be left or deleted
    fixedRooms = {
        { id = "market", name = "market" },
        { id = "lounge", name = "lounge" },
    },
}
