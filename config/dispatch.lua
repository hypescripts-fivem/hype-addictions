-- File only (not in the admin panel): runs on the buyer's client when Dealers -> dispatch is on.
-- kind "shots":     a dealer opened fire; coords = the dealer
-- kind "messaging": the phone VPN was off and a message or a deal got picked up
--                   (Dealers -> vpnMessageRiskPercent: coords = where the sender stood;
--                    Dealers -> vpnRiskPercent: coords = the meet point)
-- Put your dispatch resource's call here.
return function(kind, coords)
    -- if kind == "messaging" then
    --     ps-dispatch: exports['ps-dispatch']:SuspiciousActivity()
    --     return
    -- end

    -- ps-dispatch:
    -- exports['ps-dispatch']:Shooting()

    -- cd_dispatch:
    -- local data = exports['cd_dispatch']:GetPlayerInfo()
    -- TriggerServerEvent('cd_dispatch:AddNotification', {
    --     job_table = { 'police' },
    --     coords = coords,
    --     title = '10-71 - Shots fired',
    --     message = 'Shots fired near ' .. data.street,
    --     flash = 0,
    --     unique_id = data.unique_id,
    --     sound = 1,
    --     blip = { sprite = 110, scale = 1.2, colour = 1, flashes = false, text = 'Shots fired', time = 5, radius = 0 },
    -- })
end
