-- Server only: this file is never sent to players and can't be changed from the admin panel.
-- Restart the resource after editing it.
return {
    -- Discord webhook URL for logs. Empty = logging off
    webhook = "",

    -- What gets logged
    adminActions = true, -- settings saved or reset, player addictions changed in the admin panel
}
