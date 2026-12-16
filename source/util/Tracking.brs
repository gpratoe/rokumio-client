' Tracking add-on event URLs (Stremio "tracking addons").
'
' A tracking add-on (Trakt and friends) declares the "player" and/or
' "library" resources. Instead of serving data, it RECEIVES the user's
' activity: the client GETs /{resource}/{type}/{id}/{extraArgs}.json and
' ignores the body. These helpers are pure so the URL shape is testable
' without a transport or a device.
'
' See the Stremio add-on protocol: player events carry
' action=start|pause|stop with currentTime/duration in milliseconds, and a
' seek re-sends the current state with the new time.

function TrackingBaseAddress(address as string) as string
    if address = invalid then return ""
    base = address.Trim()
    while base.Right(1) = "/"
        base = base.Left(base.Len() - 1)
    end while
    return base
end function

function TrackingPlayerUrl(address as string, contentType as string, videoId as string, action as string, currentTimeMs as integer, durationMs as integer) as string
    base = TrackingBaseAddress(address)
    if base = "" or contentType = "" or videoId = "" or action = "" then return ""
    if currentTimeMs < 0 then currentTimeMs = 0
    if durationMs < 0 then durationMs = 0
    extra = "action=" + action + "&currentTime=" + currentTimeMs.ToStr() + "&duration=" + durationMs.ToStr()
    return base + "/player/" + contentType + "/" + videoId + "/" + extra + ".json"
end function

function TrackingLibraryUrl(address as string, contentType as string, metaId as string, action as string, videoId = "" as string) as string
    base = TrackingBaseAddress(address)
    if base = "" or contentType = "" or metaId = "" or action = "" then return ""
    extra = "action=" + action
    if videoId <> "" then extra = extra + "&videoId=" + videoId
    return base + "/library/" + contentType + "/" + metaId + "/" + extra + ".json"
end function

' The player action a Video state maps to, or "" for states that are not a
' player event of their own. Stremio sends stop only when the player closes
' before the end (playback_started && !ended); a naturally finished video is
' not a stop, and buffering is not an event either.
function TrackingActionForVideoState(state as string) as string
    if state = "playing" then return "start"
    if state = "paused" then return "pause"
    return ""
end function
