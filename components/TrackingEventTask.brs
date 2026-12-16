' TrackingEventTask - deliver tracking add-on events off the UI thread.
'
' The Stremio protocol says the client ignores the response of a player or
' library event, so this only fires the GETs and reports the tally. A dead
' tracking service must never affect playback.

sub init()
    m.top.functionName = "load"
end sub

sub load()
    urls = m.top.urls
    sent = 0
    failed = 0
    if urls = invalid or Type(urls) <> "roArray"
        m.top.result = { ok: true, sent: 0, failed: 0 }
        return
    end if
    for each url in urls
        if url = invalid or url = "" then continue for
        try
            http = Transport()
            response = http.Get(url)
            if response <> invalid and response.ok
                sent = sent + 1
            else
                failed = failed + 1
            end if
        catch e
            failed = failed + 1
        end try
    end for
    if failed > 0 then print "[tracking] " ; failed.ToStr() ; " event(s) not delivered"
    m.top.result = { ok: (failed = 0), sent: sent, failed: failed }
end sub
