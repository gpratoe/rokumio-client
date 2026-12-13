' TorrentStatsTask — fetch torrent stream stats off the UI thread.
' Stats are polled while a torrent stream is prebuffering or when the playback
' controls overlay is visible. Result shape: { ok, peers, downloadSpeed, error }.

sub init()
    m.top.functionName = "load"
end sub

sub load()
    try
        serverAddress = m.top.serverAddress
        infoHash = m.top.infoHash
        fileIdx = m.top.fileIdx
        if serverAddress = invalid or serverAddress = "" or infoHash = invalid or infoHash = ""
            m.top.result = { ok: false, peers: invalid, downloadSpeed: invalid, streamProgress: invalid, error: "missing params" }
            return
        end if

        url = serverAddress + "/" + LCase(infoHash.Trim()) + "/" + fileIdx.ToStr() + "/stats.json"
        http = Transport()
        response = http.Get(url)
        if not response.ok or response.json = invalid
            m.top.result = { ok: false, peers: invalid, downloadSpeed: invalid, streamProgress: invalid, error: response.error }
            return
        end if

        json = response.json
        peers = invalid
        downloadSpeed = invalid
        streamProgress = invalid
        if json.DoesExist("peers") then peers = json.peers
        if json.DoesExist("downloadSpeed") then downloadSpeed = json.downloadSpeed
        if json.DoesExist("streamProgress") then streamProgress = json.streamProgress
        m.top.result = { ok: true, peers: peers, downloadSpeed: downloadSpeed, streamProgress: streamProgress, error: "" }
    catch e
        m.top.result = { ok: false, peers: invalid, downloadSpeed: invalid, streamProgress: invalid, error: e.message }
    end try
end sub
