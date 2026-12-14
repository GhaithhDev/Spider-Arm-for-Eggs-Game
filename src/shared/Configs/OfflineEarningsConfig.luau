local OfflineEarningsConfig = {}

-- Pets earn for at most this long per absence. Unclaimed earnings carry over to
-- the next join but never add up past this much of the player's income.
OfflineEarningsConfig.MAX_OFFLINE_SECONDS = 6 * 60 * 60

-- Shorter absences pay nothing, so a quick rejoin doesn't throw up the popup.
OfflineEarningsConfig.MIN_OFFLINE_SECONDS = 60

-- Fraction of the player's normal income their pets earn while offline.
OfflineEarningsConfig.OFFLINE_RATE = 1

-- How often LastOnlineAt is stamped while the player is in game. Stamped on a
-- timer rather than only on leave, so a server crash or shutdown can cost at
-- most this much of the absence.
OfflineEarningsConfig.HEARTBEAT_SECONDS = 30

-- Fade for HUD.OfflineMoney, the per-day figure shown while in your base.
OfflineEarningsConfig.HUD_FADE_TWEEN_INFO = TweenInfo.new(0.4)

return OfflineEarningsConfig
