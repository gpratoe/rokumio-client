' SubtitleCueTask — fetch and parse the selected subtitle file off-thread.
'
' The provider list Task returns track metadata only. The custom renderer needs
' the cue timings themselves, so the chosen track's URL is fetched here with
' Transport.GetRaw (SRT/VTT is text, not JSON) and parsed into cue records.
'
' STOP is cooperative: a cancelled task can still be inside a blocking transfer,
' but checking state before publishing keeps a late result from landing after
' the screen has stopped watching this task.
sub init()
    m.top.functionName = "loadCues"
end sub

sub loadCues()
    url = m.top.url
    result = { ok: false, url: url, cues: [], error: "" }
    if m.top.state = "stop" then return

    if url = invalid or url = ""
        result.error = "noUrl"
        m.top.result = result
        return
    end if
    result.url = url

    client = Transport()
    response = client.GetRaw(url)
    if m.top.state = "stop" then return

    if not response.ok
        result.error = response.error
    else if response.body = invalid or response.body = ""
        result.error = "emptyBody"
    else
        cues = SubtitleCuesParse(response.body)
        result.cues = cues
        if cues.Count() > 0
            result.ok = true
        else
            result.error = "noCues"
        end if
    end if

    if m.top.state <> "stop" then m.top.result = result
end sub
