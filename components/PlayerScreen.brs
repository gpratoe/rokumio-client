' PlayerScreen — minimal video playback for a stream handed over by StreamsScreen.
'
' StreamsScreen pushes { stream, serverAddress, … } and playback resolution
' (ResolvePlayback) happens HERE, not on the picker: ResolvePlayback passes a
' direct URL through as-is and creates a torrent engine on the streaming server
' (up to the 120s long timeout on a cold engine) off the render thread. While it
' waits the media logo beats from transparent to solid (the Stremio pre-buffer
' pulse); on success the video starts, on failure the player stays with the
' Stremio wording and Back returns to the stream list.
'
' Tracks position, and on Back (or exit) records where the user stopped through
' LibraryStore.SetPosition so Continue Watching / Resume can pick it up. Leaving
' during the resolve phase never saves — hasPlayed guards the write. Resume
' positions are stored in seconds and carried into the content node's playStart
' field; playback state is surfaced through the status label so a broken stream
' is a message, not a black screen.
'
' Video remains the playback engine. PlaybackControls owns the app's transport
' surface and key navigation; Video.enableUI is disabled so Roku does not paint
' a second control bar. Roku's fullscreen closed-caption dialog remains available
' on * as required by the Video node contract.
'
' Subtitle captions are fetched off-thread (SubtitleLoaderTask) from an add-on
' advertising the "subtitles" resource (OpenSubtitles v3 is the built-in, an
' installed add-on wins). A track list already in hand when the stream starts
' rides on the ContentNode before play, so the native Options dialog still
' lists Off + every track. The selected track's cue file is fetched and parsed
' by SubtitleCueTask and painted by a non-focusable SceneGraph overlay. The
' per-video caption mode starts Off so the native renderer does not double-paint
' those cues; turning captions on in Options hides the custom overlay and leaves
' the platform's exact styling as the fallback. Auto-pick is by device locale,
' else English, else the first track.
'
' Params: { stream, serverAddress, metaType, metaId, videoId, season, episode,
'           position, name, poster, logo }.

' How long the first `control = "play"` waits for this play's caption drain, in
' playKick ticks (0.25s each). Twelve is three seconds.
'
' Why playback waits at all: SubtitleTracks belongs on the ContentNode BEFORE
' the pump starts — that pre-play path is the only one Roku reliably accepts.
' A track array written onto a content node the video is already playing is a
' mid-play mutation of the thing the pump is reading, and the symptom is not a
' polite error: the video hangs, plays a moment and then buffers forever, or
' fills the buffer and never renders a frame. The drain is sequential (one
' provider in flight, the next launched from onSubtitleResult), so every extra
' subtitle add-on installed is one more of those writes landing later — which is
' how a third add-on turned an occasional wedge into an every-play one.
'
' Why the wait is bounded: a provider that never answers must not be able to
' hold playback hostage. Three seconds is several healthy providers' worth of
' round trips; past it the drain is reaped and the video plays without the
' stragglers (see CancelSubtitles in onPlayKickFire), because a cancelled
' request can never land and can never be applied.
sub init()
    m.video = m.top.FindNode("video")
    m.playbackControls = m.top.FindNode("playbackControls")
    m.playbackFeedback = m.top.FindNode("playbackFeedback")
    m.status = m.top.FindNode("playerStatus")
    m.bufferingGroup = m.top.FindNode("bufferingGroup")
    m.noLogoBufferingGroup = m.top.FindNode("noLogoBufferingGroup")
    m.noLogoSpinner = m.top.FindNode("noLogoSpinner")
    m.noLogoSpinnerAnim = m.top.FindNode("noLogoSpinnerAnim")
    m.noLogoBufferPercent = m.top.FindNode("noLogoBufferPercent")
    m.logoBack = m.top.FindNode("logoBack")
    m.logoFront = m.top.FindNode("logoFront")
    m.preVideoPulse = m.top.FindNode("preVideoPulse")
    m.subtitlePickerOpen = false
    ' Defined before InitPlaybackControls: HideControls runs through
    ' UpdateSubtitleOverlayPosition -> RenderSubtitleAt during init, and an
    ' unset field is Invalid, which `not` rejects at runtime.
    m.hasPlayed = false
    t = Theme()
    m.top.FindNode("playerBg").color = t.playerBg
    m.status.color = t.textPrimary
    if m.noLogoBufferPercent <> invalid then m.noLogoBufferPercent.color = t.textPrimary
    m.subtitleSession = SubtitleSession()

    InitCustomSubtitles()
    InitSubtitlePicker()
    InitTorrentStats()
    InitPlaybackControls()

    ' Observed here rather than in CreateVideo: this screen is a static child
    ' that survives every pop, so CreateVideo runs once per play and observing
    ' there would re-observe the same two fields on each one.
    m.video.ObserveField("state", "onVideoStateChanged")
    m.video.ObserveField("bufferingStatus", "onBufferingStatusChanged")
    m.video.ObserveField("position", "onVideoPositionChanged")
    if m.video.HasField("duration") then m.video.ObserveField("duration", "onVideoDurationChanged")
    if m.video.HasField("globalCaptionMode") then m.video.ObserveField("globalCaptionMode", "onCaptionModeChanged")
    if m.video.HasField("subtitleTrack") then m.video.ObserveField("subtitleTrack", "onSubtitleTrackChanged")
    if m.video.HasField("availableSubtitleTracks") then m.video.ObserveField("availableSubtitleTracks", "onAvailableSubtitleTracksChanged")
    if m.video.HasField("availableAudioTracks") then m.video.ObserveField("availableAudioTracks", "onAudioTracksChanged")
    if m.video.HasField("audioTrack") then m.video.ObserveField("audioTrack", "onAudioTrackChanged")
    if m.video.HasField("currentAudioTrack") then m.video.ObserveField("currentAudioTrack", "onAudioTrackChanged")
    m.resolveTask = invalid
    m.subtitleTask = invalid
    m.subtitleParams = invalid
    m.subtitleCandidates = []
    m.subtitleCursor = 0
    m.subtitleTracks = invalid
    m.subtitleIndex = -1
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    m.subtitlePickerTracks = []
    m.subtitleAsked = ""
    m.subtitleReached = 0
    m.subtitleTried = 0
    m.subtitleStorePicker = SubtitlesStore(invalid)
    m.subtitleApplyingAuto = false

    ' Custom subtitle renderer state. CaptionStyle.bs supplies the look, the cue
    ' Task supplies one parsed track, and the position observer decides which
    ' cue is live. None of it owns focus or intercepts a remote key.
    m.subtitleCueTask = invalid
    m.subtitleCueUrl = ""
    m.subtitleCues = []
    m.activeCueIndex = -1
    m.subtitleDelaySeconds = 0.0
    m.customCaptionActive = false
    m.nativeCaptionsActive = false
    m.captionStyle = CaptionStyleDefaults()

    ' Subtitle picker is a child component; PlayerScreen orchestrates Video-side
    ' effects (enableUI, track selection, cue loading) from picker events.
    m.subtitlePickerReturnButtonIndex = 1
    m.subtitlePickerPreviousEnableUi = true
    m.subtitlePickerUiSuppressed = false
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    m.subtitlePickerTracks = []
    m.audioTrackOptions = []
    ' True once the platform has reported this play's audio tracks. The Video
    ' field keeps the previous stream's list until the new content initializes,
    ' so an ungated read leaks one video's tracks into the next.
    m.audioTracksForPlay = false
    m.audioTrackIndex = 0
    m.audioTrackOffset = 0

    ' The tick boundary StartPlayback defers `control = "play"` across. Observed
    ' here rather than in CreateVideo so it is armed exactly once, and armed
    ' before any play can ask for it.
    m.playTimer = m.top.FindNode("playKick")
    m.playArmed = false
    ' The add-on request headers of the current play. Kept so a stall recovery
    ' can reapply them: a header-gated stream reopened without them answers
    ' 401/403 and the recovery turns into a failure.
    m.playbackHeaders = {}
    ' Tracking add-ons (Trakt and friends): one delivery task at a time, with a
    ' queue for events that arrive while it runs.
    m.trackingTask = invalid
    m.trackingQueue = []
    m.lastTrackingAction = ""
    m.lastTrackingTimeMs = -1
    ' A video that ended on its own is not a "player closed early" stop.
    m.trackingEnded = false
    ' Set for real the moment a play asks to play, it is the flag that makes the
    ' "never write track arrays onto a playing node" rule enforceable: the drain
    ' only ever applies to a node that has not played yet. Reset per play in
    ' OnEnter — before StartSubtitles runs there, or the next play's drain is
    ' refused before it asks anyone.
    m.playStarted = false
    ' Ticks the playKick has spent waiting on the caption drain, against
    ' m.subtitleHoldMaxTicks.
    m.subtitleHoldTicks = 0
    ' The bound on that wait: twelve 0.25s ticks is three seconds of patience
    ' for a caption drain that cannot finish, which is several healthy
    ' providers' worth of round trips. A component file is compiled as standard
    ' BrightScript, where a file-scope `const` is not available, so the number
    ' lives here — see the header comment for why the wait exists and why it is
    ' bounded.
    m.subtitleHoldMaxTicks = 12
    if m.playTimer <> invalid then m.playTimer.ObserveField("fire", "onPlayKickFire")
    m.stallWatch = m.top.FindNode("stallWatch")
    if m.stallWatch <> invalid then m.stallWatch.ObserveField("fire", "onStallWatch")
    m.recoverKick = m.top.FindNode("recoverKick")
    if m.recoverKick <> invalid then m.recoverKick.ObserveField("fire", "onRecoverKick")
    ResetRecovery()
end sub

function OnEnter(params as object) as void
    ' The language first: every word this screen shows (the status line, the
    ' toasts, the failure messages) comes from the table, and the player is
    ' pushed with a stream — never re-entered from a settings screen — so the
    ' pull here is the one that matters.
    RefreshTexts()
    ApplyCaptionSettings()
    if params = invalid or params.stream = invalid then return
    m.playParams = params
    m.saved = false
    m.hasPlayed = false
    if m.playbackControls <> invalid
        m.playbackControls.logoUri = ""
        if params.logo <> invalid and params.logo <> "" then m.playbackControls.logoUri = params.logo
        episodeLabel = ""
        if params.metaType <> invalid and params.metaType.ToStr() = "series"
            season = 0
            episode = 0
            if params.season <> invalid then season = Int(params.season)
            if params.episode <> invalid then episode = Int(params.episode)
            episodeName = ""
            if params.episodeName <> invalid then episodeName = params.episodeName.ToStr().Trim()
            prefix = ""
            if season > 0 or episode > 0
                prefix = Fill(Lang("common", "episodeMarker"), { season: season.ToStr(), episode: episode.ToStr() })
            end if
            if prefix <> "" and episodeName <> ""
                episodeLabel = prefix + ": " + episodeName
            else if prefix <> ""
                episodeLabel = prefix
            else
                episodeLabel = episodeName
            end if
        end if
        m.playbackControls.episodeLabel = episodeLabel
        m.playbackControls.replayLabel = Lang("player", "playbackReplay")
        m.playbackControls.subtitlesLabel = Lang("player", "captionsFallback")
        m.playbackControls.audioLabel = Lang("player", "subtitlePickerAudio")
        m.playbackControls.callFunc("HideControls")
    end if
    ' The per-play flags reset at the real per-play boundary. m.playStarted in
    ' particular: LaunchSubtitleFetch refuses a fetch while it stands, so a flag
    ' left over from the previous play silently kills every play after the
    ' first — no provider is ever asked, no captions land, and the playKick hold
    ' then spends its whole budget against a drain that never started. This has
    ' to happen HERE and not in StartPlayback: StartSubtitles runs from this
    ' function, before the resolve returns, and would already be refused.
    m.playStarted = false
    m.lastTrackingAction = ""
    m.lastTrackingTimeMs = -1
    m.trackingEnded = false
    ' A new play starts with no audio tracks until Roku reports its own.
    m.audioTracksForPlay = false
    m.audioTrackOptions = []
    if m.subtitlePicker <> invalid
        m.subtitlePicker.audioTracks = []
        m.subtitlePicker.selectedAudioTrack = ""
    end if
    SetupTorrentStats(params)
    ' The status line is cleared here, not left to the first onVideoStateChanged.
    ' "playing" is the only branch that clears it (see below), and a stream that
    ' cannot resolve never reaches it — so without this, a dead source's message
    ' outlives the pop and is still on screen for the WHOLE of the next play's
    ' resolve, which for a torrent is up to the long timeout. ResetVideoNode
    ' clears it too; this is the belt to that braces, since a play entered
    ' without a preceding OnExit (the very first one) still starts clean.
    m.status.text = ""

    ' The pre-video pulse (logo beating transparent to solid, Stremio-style)
    ' only has something to show when a logo URL is available; otherwise the
    ' bare screen waits it out. No status label of its own — the pulse IS the
    ' indicator, and it runs from here until the platform's buffering UI takes
    ' over (see StartPreVideoPulse for the lifetime).
    logo = ""
    if params.logo <> invalid then logo = params.logo.ToStr().Trim()
    if logo <> ""
        m.logoBack.uri = logo
        m.logoFront.uri = logo
        m.bufferingGroup.visible = true
        StartPreVideoPulse()
    else
        m.logoBack.uri = ""
        m.logoFront.uri = ""
        m.bufferingGroup.visible = false
    end if

    ' The picker's per-play mode wins; the setting is only the fallback for
    ' entries that did not choose (ask mode is resolved in the picker).
    playMode = DirectPlayModeSetting()
    if params.directPlayMode = "on" or params.directPlayMode = "off" then playMode = params.directPlayMode
    m.playMode = playMode
    StartResolve(params.stream, params.serverAddress, ResolveOrdinal(params.season), ResolveOrdinal(params.episode))
    StartSubtitles(params)
end function

' Kick stream resolution off the render thread. The task frees the UI while the
' torrent engine warms or an ambiguous direct URL gets a short format probe.
'
' Season and episode go across as INTEGERS, not as the name fragments the server
' will match release names against. Two reasons, and the second is the one that
' bites: the fragments are the streaming server's protocol, so the store builds
' them; and a Task field is assigned through AddReplace, which enforces its
' declared type and rejects an array on the device with a runtime "Type
' mismatch" the test suite cannot see.
sub StartResolve(stream as object, serverAddress as dynamic, season = 0 as integer, episode = 0 as integer)
    if stream = invalid then
        m.status.text = Lang("player", "sourceUnavailable")
        return
    end if
    if serverAddress = invalid then serverAddress = ""
    ' The pre-video wait starts here, so its label does too. StartSubtitles runs
    ' on the very next line of OnEnter and overwrites this with the drain's own
    ' moving counter whenever there is a provider to ask — which is why a play
    ' WITH subtitle add-ons never actually sees this line. It survives only when
    ' there is nothing to drain (no subtitle add-on, a live channel), where the
    ' alternative is a blank status line under the pulsing logo for the whole of a
    ' torrent warm-up.
    m.status.text = PreVideoWaitLabel()
    task = AsyncTask_Launch(m.top, "StreamResolveTask", "onResolveResult", {
        stream: stream
        serverAddress: serverAddress
        season: season
        episode: episode
        audioPassthrough: AudioPassthroughEnabled()
        audioTransmux: AudioTransmuxEnabled()
        directPlayMode: m.playMode
    }, "playerResolve")
    m.resolveTask = task
end sub

' Whether the streaming server may copy the audio instead of re-encoding it.
' Read here, where the stores are reachable: a Task gets its input as fields
' and cannot ask the store itself. The names are literals on purpose — the
' static check that catches a mistyped callFunc is what stands between a
' typo and the device's &hf4.
function AudioPassthroughEnabled() as boolean
    if m.stores = invalid then return false
    return m.stores.settings.callFunc("SettingsGetAudioPassthrough")
end function

function AudioTransmuxEnabled() as boolean
    if m.stores = invalid then return false
    return m.stores.settings.callFunc("SettingsGetAudioTransmux")
end function

function DirectPlayModeSetting() as string
    if m.stores = invalid then return "off"
    mode = m.stores.settings.callFunc("SettingsGetDirectPlayMode")
    if mode = "on" or mode = "ask" or mode = "off" then return mode
    return "off"
end function

' Season and episode as whole numbers, 0 when the play has neither. Coerced
' rather than passed through because the Task fields are declared integer and
' AddReplace will not coerce a float on the player's behalf.
function ResolveOrdinal(value as dynamic) as integer
    if value = invalid then return 0
    try
        return Int(value)
    catch notANumber
        return 0
    end try
end function

' Start the pre-video pulse. Its lifetime is the whole of playback preparation
' — the stream resolve (a torrent's engine warm-up happens inside the resolve
' task, so it is covered here too), and the caption drain that continues after
' the resolve returns — NOT just the resolve. It is started once, on entry, and
' is stopped only where playback is handed over to the platform or where no
' video will follow at all; nothing in between restarts it.
'
' The lifetime is the whole point. A restart rewinds the 3s animation to its
' first keyframe, and the beat visibly jumps — as a flicker, not a pulse. Tying
' the stop to the resolve boundary is what forced that restart the moment the
' caption drain pushed pre-video work past the resolve; keep the boundary where
' the WORK ends, not where one subroutine happens to return.
sub StartPreVideoPulse()
    if m.preVideoPulse = invalid then return
    ' The pulse is logoBack alone — the front (reveal) copy is hidden so it can't
    ' sit solid on top and mask the beat. StopPreVideoPulse brings it back for the
    ' buffering fill.
    if m.logoFront <> invalid then m.logoFront.visible = false
    m.preVideoPulse.control = "stop"
    m.preVideoPulse.control = "start"
end sub

' The end of the pre-video phase, and the only way the pulse is ever stopped
' from a running state. Freeze it and restore the resting buffering pose: the
' back returns to its faint opacity (0.22), the solid front is back on top but
' fully clipped so it is "not shown" yet — onBufferingStatusChanged reveals it
' from the left as buffering % arrives.
'
' Called at the handoff to the platform (both play paths, in onPlayKickFire and
' MaybeReleaseHeldPlay), when buffering takes over, and on the exits where the
' resolve fails — see onResolveResult for why it is deliberately NOT called when
' the resolve task merely returns.
sub StopPreVideoPulse()
    if m.preVideoPulse <> invalid then m.preVideoPulse.control = "stop"
    if m.logoFront <> invalid
        m.logoFront.visible = true
        m.logoFront.clippingRect = [0, 0, 0, 506]
    end if
    if m.logoBack <> invalid then m.logoBack.opacity = 0.22
end sub

' The resolve finished. Success starts playback; a failure (e.g. "request timed
' out") stays on the player with the Stremio wording and Back returns to the
' stream list. Results that land after a Back-out are dropped by the
' m.resolveTask guard.
'
' The handoff to the player is wrapped in a try. Uncaught, a throw between here
' and the first frame killed playback with nothing on screen to say why — the
' status line kept whatever the pre-resolve text was, so a dead player and a
' player that had not started yet looked identical. This says which it was.
sub onResolveResult()
    if m.resolveTask = invalid then return
    task = m.resolveTask
    m.resolveTask = invalid
    result = task.result
    try
        AsyncTask_Reap(task, m.top, false)
        ' The pulse is deliberately NOT stopped here. Its lifetime is the whole
        ' pre-video phase — the resolve, the engine warm-up just below, and the
        ' caption drain that outlives this call — so it runs on into playback
        ' and is ended where playback is actually handed over (the play paths)
        ' or where no video follows at all (the two exits at the bottom of this
        ' function). Stopping it here is what used to freeze the logo at the
        ' resolve boundary and force a restart, and a restart rewinds the
        ' animation to its first keyframe: that rewind is the flicker.

        ' The engine warm-up, printed on both paths and unconditionally within
        ' them. The transport trace deliberately stays quiet about a 2xx, so
        ' without this line a warm-up that worked leaves no trace at all — and
        ' "did the HEAD reach the server" is the first thing to establish when a
        ' torrent is slow to start, since everything downstream of it assumes the
        ' engine exists.
        '
        ' `trackers` is the field that decides what the answer meant. A cold engine
        ' given trackers resolves in seconds; one given none has DHT alone to find
        ' metadata, which is a wait no timeout here should be tuned against.
        '
        ' `range` is the second request in that warm-up: a ranged GET of the first
        ' 64KB of the file, which is what actually waits out the metadata. The HEAD
        ' above only reports that the engine was CREATED — it returns in
        ' milliseconds and says nothing about whether the engine can then answer.
        ' Printed next to it because the pair is the diagnosis: HEAD 200 with a
        ' dead range means the engine was created and never became ready (the
        ' stream is not coming), and both 200 means the engine was ready and
        ' anything after this is the player''s own problem.
        if result <> invalid and result.warmup <> invalid then
            warmTrackers = -1
            if result.warmup.trackers <> invalid then warmTrackers = result.warmup.trackers
            warmIdx = -1
            if result.warmup.fileIdx <> invalid then warmIdx = result.warmup.fileIdx
            print "[resolve] engine warm-up HEAD -> status=" ; result.warmup.status ; " ok=" ; result.warmup.ok ; " trackers=" ; warmTrackers ; " fileIdx=" ; warmIdx ; " error=[" ; result.warmup.error ; "]"
            ' Printed on its own line rather than folded into the one above, because
            ' a range of `invalid` is a warm-up that never got to run the request
            ' and concatenating a missing field would throw &h18 — the same trap
            ' MainScene.onAddonSyncResult documents.
            if result.warmup.range <> invalid then
                print "[resolve] engine metadata read -> status=" ; result.warmup.range.status ; " ok=" ; result.warmup.range.ok ; " error=[" ; result.warmup.range.error ; "]"
            end if
        end if

        ' The probe's own account, and it is printed for the SUCCESS case too. That used to
        ' be gated to the failure branch on the reasoning that a probe which gave up
        ' is always an unsuccessful resolve — which is true, and which meant the
        ' successful case reported nothing at all. A play that timed out once and
        ' then recovered on attempt 2 is a SUCCESS, so its one timeout was visible
        ' only as a stray [http] line with nothing to say how many attempts it took
        ' or what the first one answered. That is exactly the distinction needed to
        ' tell a cold engine (first attempt expires, engine not ready yet) from a
        ' flaky link (an already-warm engine still loses a request), and it was the
        ' thing that made the two indistinguishable in the log.
        '
        ' Read only when result is known valid: a field read on invalid throws &h18
        ' (the trap MainScene.onAddonSyncResult documents). Printed only when the
        ' probe took more than one attempt — a first-try success is the expected
        ' case and printing it every play would be noise, so its absence from the
        ' log IS the signal that nothing went wrong.
        if result <> invalid and result.probe <> invalid then
            probeStatus = -1
            if result.probe.status <> invalid then probeStatus = result.probe.status
            probeAttempts = 0
            if result.probe.attempts <> invalid then probeAttempts = result.probe.attempts
            if result.probe.gaveUp = true then
                print "[resolve] probe gave up after " ; probeAttempts ; " attempt(s) — status=" ; probeStatus ; " firstError=[" ; result.probe.firstError ; "] body=" ; Left(result.probe.body, 200)
            else if probeAttempts > 1 then
                print "[resolve] probe recovered after " ; probeAttempts ; " attempt(s) — status=" ; probeStatus ; " firstError=[" ; result.probe.firstError ; "]"
            end if
        end if

        if result = invalid or not result.ok or result.url = invalid or result.url = ""
            m.status.text = Lang("player", "sourceUnavailable")
            ' No video follows, so nothing downstream will end the pulse: this
            ' exit ends it.
            StopPreVideoPulse()
            return
        end if

        StartPlayback(result.url, result.streamFormat, result.requestHeaders)
    catch e
        ' Printed on purpose: this catch used to swallow the failure in silence,
        ' which is how a dead player came to look exactly like one still
        ' preparing — the pulse frozen, and the caption drain overwriting the
        ' status line set below. A caught handoff failure must always name itself.
        print "[video] handoff FAILED (caught): " ; e.message
        m.status.text = Lang("player", "couldNotStart")
        ' Same as the failure exit above: a play that never starts leaves the
        ' pulse with nothing to hand off to.
        StopPreVideoPulse()
    end try
end sub

sub CancelResolve()
    if m.resolveTask <> invalid
        task = m.resolveTask
        m.resolveTask = invalid
        AsyncTask_Reap(task, m.top, true)
    end if
    StopPreVideoPulse()
end sub


' Kick the caption fetch off the render thread.
'
' The drain is SEQUENTIAL and playback waits for it: one provider in flight at a
' time, the next launched from onSubtitleResult, and StartPlayback's first
' `control = "play"` is held until the drain finishes (onPlayKickFire, budget
' m.subtitleHoldMaxTicks — twelve 0.25s ticks). That ordering is the point:
' SubtitleTracks on the ContentNode before the pump starts is the only path Roku
' reliably accepts, and a track array applied to a node the video is already
' playing is a mid-play mutation that hangs it. A result that does land after
' playback has started is dropped instead (see onSubtitleResult).
'
' The candidate list comes from SubtitlesAddresses, which RANKS by what a
' provider is rather than taking whatever the registry happened to yield first.
'
' Every ranked provider is asked, in that order, and their tracks are MERGED
' rather than raced: first provider's captions are usable after one round trip,
' and each later provider only adds to them. So the ranking decides which captions
' appear first in the list and which provider's pick wins by default, not which
' provider is the only one that gets a say — a provider that cannot answer costs
' one round trip and contributes nothing rather than ending the search.
sub StartSubtitles(params as object)
    if m.stores = invalid then return
    if m.subtitleTask <> invalid then return
    if params.metaType = invalid or params.videoId = invalid then return
    if params.metaType = "" or params.videoId = "" then return

    ' A merge is append-only, so it has to start from nothing. Reusing the
    ' previous play's tracks would mix two videos' captions into one list and
    ' leave m.subtitleIndex pointing into the older half.
    m.subtitleSession.ResetForPlay()
    m.subtitleTracks = invalid
    m.subtitleIndex = -1
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    m.subtitleDelaySeconds = 0.0
    CancelCustomSubtitles()

    m.subtitleParams = { metaType: params.metaType, videoId: params.videoId }
    m.subtitleCandidates = SubtitlesAddresses(m.stores.addons.callFunc("AddonsGetAll"))
    m.subtitleCursor = 0
    ' What this play's drain is able to report when it ends. `reached` counts the
    ' providers that actually produced an HTTP response; `tried` counts every
    ' provider asked. The pair is what separates "nobody has captions for this
    ' title" (tried > 0, reached > 0) from "we could not get to anyone" (tried >
    ' 0, reached = 0) — the two are the same empty list to the player and only one
    ' of them is worth telling the user about.
    m.subtitleReached = 0
    m.subtitleTried = 0
    print "[subs] enter " ; params.metaType ; "/" ; params.videoId ; " — registry has " ; AddonsCount() ; " addon(s), " ; m.subtitleCandidates.Count() ; " offer subtitles"
    LaunchSubtitleFetch()
end sub

' Playback is waiting on the caption drain and the drain is done: play now
' instead of making the user sit out the rest of the budget. The tracks are
' already on the content node by every path that reaches here, so this is the
' last thing that happens before `control = "play"`.
sub MaybeReleaseHeldPlay()
    if not m.playArmed then return
    m.playArmed = false
    m.subtitleHoldTicks = 0
    if m.video = invalid then return
    m.playStarted = true
    StopPreVideoPulse()
    m.video.control = "play"
end sub

' The caption drain has nothing left to ask. Two things follow, in this order:
' the status line stops naming the drain — the work it names is finished — and a
' play that was holding for exactly this drain is released.
'
' Both drain-exhaustion points route through here rather than calling
' MaybeReleaseHeldPlay directly, because there are two of them (a provider with
' nothing to give, and the last provider's tracks landing), and the status handoff
' is wanted on both.
sub DrainSettled()
    UpdatePreVideoStatus()
    MaybeReleaseHeldPlay()
end sub

' Hand the status line back to whatever the play is still waiting on. It only
' speaks while the RESOLVE is still out and playback has not been handed over: past
' that point the platform's buffering UI owns the screen and clears the line itself
' (onVideoStateChanged), and a resolve that fails writes its own message over this
' one.
'
' This exists because the pre-video wait has two workers and only one of them says
' anything. The caption drain writes "Loading subtitles x/n…"; when the drain ends
' on a torrent the resolve is usually still out, so before this the last counter
' sat on screen naming work that had already finished, for the whole of a torrent
' engine warm-up that can run for a minute.
sub UpdatePreVideoStatus()
    if m.playStarted then return
    if m.resolveTask = invalid then return
    m.status.text = PreVideoWaitLabel()
end sub

' What the screen says while it is preparing a stream and nothing more specific
' applies. Deliberately vague about which half is slow: one label covers a torrent
' engine warm-up and a direct URL that is merely taking its time, and it is never
' shown alongside the drain's own counter.
function PreVideoWaitLabel() as string
    return Lang("player", "preparingStream")
end function

sub Notify(message as string, kind = "info" as string)
    scene = m.top.getScene()
    if scene <> invalid then scene.callFunc("Notify", message, kind)
end sub

' How many add-ons the registry holds right now. Reporting it separately from the
' subtitle count is the whole diagnostic: a provider list of 0 against a registry
' of 12 means the ranking found nothing to ask, and a registry of 0 means the
' snapshot was taken before the sync registered anything (see
' EnsureSubtitleProviders). Print, because this app is debugged over telnet.
function AddonsCount() as integer
    addons = m.stores.addons.callFunc("AddonsGetAll")
    if addons = invalid then return 0
    return addons.Count()
end function

' The display name of the add-on behind an address, or "" when the registry no
' longer holds that address. The subtitle queue ranks addresses, but a failure
' toast that named only the address would lecture with a URL; the name is what
' the user installed and recognises.
function SubtitleProviderName(address as string) as string
    addons = m.stores.addons.callFunc("AddonsGetAll")
    if addons = invalid then return ""
    for each addon in addons
        if addon <> invalid and addon.address <> invalid and addon.address = address
            ' StringOf: the registry's name is manifest JSON, and this one is read
            ' back out as a string for a toast.
            name = StringOf(addon.name)
            if name <> "" then return name
        end if
    end for
    return ""
end function

' The provider list was snapshotted once, at OnEnter — during the stream resolve,
' which is the busiest moment in the app's startup. When the add-on sync has not
' registered its descriptors by then, SubtitlesAddresses returns an empty list,
' LaunchSubtitleFetch has nothing to ask, MoreSubtitleCandidates is false, and
' SubtitlesAddresses has no other caller: the caption search is over for that
' play and the Options dialog lists nothing, permanently. Nothing had failed, so
' nothing said so — it only ever showed on a stremio session whose subtitle
' provider is an account add-on, because the built-in seeds cover every other case.
'
' MainScene calls this from the two points the registry actually moves (the sync
' install loop, and a Rokumio import), next to its own HomeScreen call. Re-derive
' the list and append whatever is new, so a provider that arrived mid-play is
' asked then and its tracks land on the live node through the existing late-arrival
' path (onSubtitleResult -> ApplySubtitleIndex(invalid)).
'
' Appending, not re-queuing: the cursor only moves forward, so pushing onto the
' tail asks the new provider without re-asking one already tried, and AddressIn
' keeps a provider that merely appears twice from being fetched twice. m.subtitleIndex
' is untouched — onSubtitleResult picks the default once, on the first provider
' that yields tracks, so a list that grows later cannot renumber a selection the
' user has already made.
sub EnsureSubtitleProviders()
    if m.stores = invalid then return
    ' Not a play, or the play is over: OnExit's CancelSubtitles blanked the
    ' params, and there is nothing left to attach captions to.
    if m.subtitleParams = invalid then return
    ' One request in flight at a time. The drain resumes from onSubtitleResult
    ' when this one settles, against a candidate list this call has already
    ' extended, so there is nothing to do but wait.
    if m.subtitleTask <> invalid then return

    fresh = SubtitlesAddresses(m.stores.addons.callFunc("AddonsGetAll"))
    added = 0
    for each address in fresh
        if not AddressIn(m.subtitleCandidates, address)
            m.subtitleCandidates.Push(address)
            added = added + 1
            print "[subs] new provider joined the queue: " ; RedactUrl(address)
        end if
    next
    if added = 0
        print "[subs] registry moved but offered nothing new"
        return
    end if
    print "[subs] resuming: " ; added ; " new provider(s), queue now " ; m.subtitleCandidates.Count() ; " at cursor " ; m.subtitleCursor
    LaunchSubtitleFetch()
end sub

' Is there another ranked provider left to ask? Kept as one predicate because
' two branches need it — a provider that answered with nothing, and a provider
' that answered with something and still has company — and they must agree.
sub MoreSubtitleCandidates() as boolean
    if m.subtitleCandidates = invalid then return false
    return m.subtitleCursor < m.subtitleCandidates.Count()
end sub

' Ask the next queued provider. One candidate is in flight at a time and the
' cursor only ever moves forward, so a registry full of dead providers costs one
' request each and still terminates.
'
' Drain may continue after playback starts: onSubtitleResult merges late tracks
' for the picker but does not write SubtitleTracks onto a playing Video node.
sub LaunchSubtitleFetch()
    if m.subtitleParams = invalid then return
    if m.subtitleTask <> invalid then return
    if m.subtitleCandidates = invalid then return
    if m.subtitleCursor >= m.subtitleCandidates.Count() then return

    address = m.subtitleCandidates[m.subtitleCursor]
    m.subtitleCursor = m.subtitleCursor + 1
    if address = invalid or address = "" then
        LaunchSubtitleFetch()
        return
    end if
    m.subtitleAsked = address
    m.subtitleTried = m.subtitleTried + 1
    print "[subs] asking #" ; m.subtitleCursor ; "/" ; m.subtitleCandidates.Count() ; " -> " ; RedactUrl(address)

    ' Progress on the status line, because the drain is now something playback
    ' visibly waits on and a moving counter beats a frozen screen. This line names
    ' the drain, so it is only ever true while the drain runs: when the drain ends
    ' with the resolve still out, DrainSettled hands the line back to the phase
    ' label, and the platform's buffering UI clears it when playback takes over.
    ' Leaving it standing at the end of a drain is what put a finished counter on
    ' screen for the whole of a torrent resolve.
    if not m.playStarted
        m.status.text = Fill(Lang("player", "loadingSubtitles"), { loaded: m.subtitleCursor.ToStr(), total: m.subtitleCandidates.Count().ToStr() })
        if not HasLogo()
            if m.noLogoBufferingGroup <> invalid then m.noLogoBufferingGroup.visible = true
            if m.noLogoSpinnerAnim <> invalid then m.noLogoSpinnerAnim.control = "start"
            if m.noLogoBufferPercent <> invalid then m.noLogoBufferPercent.text = ""
        end if
    end if

    task = AsyncTask_Launch(m.top, "SubtitleLoaderTask", "onSubtitleResult", {
        addonAddress: address
        metaType: m.subtitleParams.metaType
        videoId: m.subtitleParams.videoId
    }, "playerSubtitles")
    m.subtitleTask = task
end sub

' Ranked list of addresses worth asking for captions, best first.
'
' This used to answer "the first add-on advertising subtitles, and prefer it
' over the built-in" — a winner decided by POSITION, in a list that has no
' position. The registry is an roAssociativeArray, so on a Roku device "the
' first" was whichever entry the hash order produced: a different pick on every
' device, and one no test in this repo could have caught because the brs
' interpreter only has a single ordering. Guest sessions escaped it because the
' two built-in seeds head the list and the winner fell out of that deterministic
' part. A stremio session is hash-ordered end to end, so it was the only session
' where the pick was arbitrary — and the symptom was the working provider
' sitting right there in the registry, never being asked.
'
' Ranked by capability now:
'   1. the official built-in, recognised by ID. The built-in is the one provider
'      proven to need no credentials, so it leads.
'   2. everything else advertising subtitles, ordered by name then id.
'
' Duplicates collapse, so a provider that answered under two records is asked
' once rather than twice.
function SubtitlesAddresses(addons as object) as object
    ranked = []
    rest = []
    if addons = invalid then return ranked
    for each addon in addons
        if addon <> invalid and addon.address <> invalid and addon.address <> ""
            if addon.resources <> invalid and m.stores.addons.callFunc("AddonsHasResource", addon.resources, "subtitles")
                if m.stores.addons.callFunc("AddonsIsBuiltin", addon.id)
                    if not AddressIn(ranked, addon.address) then ranked.Push(addon.address)
                else
                    if not AddressIn(rest, addon.address) then rest.Push(addon.address)
                end if
            end if
        end if
    end for
    SortAddressesByName(rest)
    for each address in rest
        ranked.Push(address)
    end for
    return ranked
end function

function AddressIn(list as object, address as string) as boolean
    if list = invalid then return false
    for each entry in list
        if entry = address then return true
    end for
    return false
end function

' Insertion sort so the tail of the candidate list is ordered by something the
' screen controls outright, rather than by however the registry happened to
' iterate.
sub SortAddressesByName(list as object) as void
    for i = 1 to list.Count() - 1
        item = list[i]
        j = i - 1
        while j >= 0
            if not (list[j] > item) then exit while
            list[j + 1] = list[j]
            j = j - 1
        end while
        list[j + 1] = item
    end for
end sub

' One provider answered. Its tracks are APPENDED to whatever earlier providers
' contributed, and the drain continues: the ranking decides the order tracks
' appear in and which provider's pick wins by default, not which provider gets to
' be the only one with a say. First-hit-wins meant a perfectly good second
' provider was never asked, so a user with one flaky add-on and one good one
' sometimes got captions and sometimes did not, with nothing on screen to explain
' which.
'
' Two properties make append-only safe rather than merely different:
'
'   m.subtitleIndex is chosen ONCE, on the first provider that yields tracks, and
'   never recomputed. Later providers only push to the end of the list, so every
'   index the user could already be looking at still means the same track. A
'   re-pick per provider would renumber the list underneath a selection the user
'   had already made, silently switching them to a different caption.
'
'   BuildSubtitleTracks numbers duplicates per language as it walks the list
'   ("English 1", "English 2"), so two providers offering English produce two
'   distinguishable entries rather than two identical-looking ones. No dedup is
'   wanted: the same caption offered twice is not an error, and dropping the
'   second copy would make the count depend on provider order.
sub onSubtitleResult()
    task = m.subtitleTask
    if task = invalid then return
    result = task.result

    ' alwaysNotify can fire before the worker wrote a real answer. Ignore the
    ' initial/default notification and keep the task observed. Every real
    ' SubtitleLoaderTask result includes `ok`, so missing `ok` means "not ready".
    if result = invalid or Type(result) <> "roAssociativeArray" or not result.DoesExist("ok") then return

    asked = m.subtitleAsked
    m.subtitleTask = invalid
    AsyncTask_Reap(task, m.top, false)

    raw = 0
    if result.subtitles <> invalid then raw = result.subtitles.Count()
    have = 0
    if m.subtitleTracks <> invalid then have = m.subtitleTracks.Count()

    ' Every outcome is reported with its classification, its attempt count and the
    ' transport's own error string. Those three together are what makes this
    ' diagnosable from a telnet trace: `kind` says whether the request could have
    ' been retried, `attempts` says whether it was, and `error` says what actually
    ' happened at the socket — none of which reached the screen before, because the
    ' only test on this branch was `not result.ok`, which cannot tell a timeout
    ' from a 404 from a malformed body.
    kind = "?"
    if result.kind <> invalid then kind = result.kind
    attempts = 0
    if result.attempts <> invalid then attempts = result.attempts
    reached = false
    if result.reached = true then reached = true
    status = -1
    if result.status <> invalid then status = result.status
    if result.reached = true then m.subtitleReached = m.subtitleReached + 1

    if not result.ok or result.subtitles = invalid or result.subtitles.Count() = 0
        print "[subs] " ; RedactUrl(asked) ; " gave nothing — kind=" ; kind ; " status=" ; status ; " attempts=" ; attempts ; " reached=" ; reached ; " raw=" ; raw ; " error=[" ; result.error ; "] merged so far: " ; have

        ' An empty list from a provider that DID answer is not a fault and gets no
        ' toast: the add-on was asked a well-formed question about this title and
        ' reported it holds no captions, which is an answer, not a failure. Only a
        ' provider that never got to answer is worth apologising for, and by this
        ' point it has already been retried.
        ' The failure is one provider's, not subtitles as a whole: the drain keeps
        ' asking the rest of the queue and tracks merged so far stay put, so a
        ' verdict like "Could not fetch subtitles" would denounce the whole system
        ' for one add-on's answer. Say which add-on could not be reached, in terms
        ' the user would recognise — a URL on a toast reads as noise.
        if not result.ok and (kind = "retry" or kind = "server") then
            name = SubtitleProviderName(asked)
            if name = "" then
                Notify(Lang("player", "subtitlesOneUnreachable"), "error")
            else
                Notify(Fill(Lang("player", "subtitlesOneUnreachableNamed"), { name: name }), "error")
            end if
        end if

        ' This provider had nothing to give. Another candidate still queued means
        ' the search is not over: choosing the wrong provider must not read the
        ' same as owning no subtitles at all, which is exactly what made an
        ' unreachable pick indistinguishable from a device with no subtitle
        ' add-ons. Tracks already merged from an EARLIER provider are kept — a
        ' later provider coming back empty is not a reason to throw away captions
        ' the user can already see.
        if MoreSubtitleCandidates() then
            LaunchSubtitleFetch()
            return
        end if

        print "[subs] drain exhausted after " ; m.subtitleTried ; " provider(s), " ; m.subtitleReached ; " reached, " ; have ; " track(s)"

        ' The end of the drain is the only place a verdict is possible, and it needs
        ' both counts: tried = 0 means this play never had a provider to ask at
        ' all (nothing to apologise for — EnsureSubtitleProviders will resume the
        ' search if the registry is still filling), and tried > 0 with reached = 0
        ' means every provider was asked and not one of them could be reached. That
        ' last case is worth a word on screen, because the list the Options dialog
        ' shows is empty and otherwise says nothing about why.
        if m.subtitleTried > 0 and m.subtitleReached = 0 then
            Notify(Lang("player", "subtitlesSomeUnreachable"), "error")
        end if

        if m.subtitleTracks = invalid or m.subtitleTracks.Count() = 0 then ClearSubtitles()

        ' Nothing left to wait for: if the play is holding on this drain, this
        ' is its cue to start.
        DrainSettled()
        return
    end if

    ' First tracks of this play? Then this is the first chance to auto-select
    ' based on Roku system subtitle preference. Embedded tracks are preferred
    ' over add-ons when both match.
    firstTracks = m.subtitleTracks = invalid or m.subtitleTracks.Count() = 0
    if m.subtitleTracks = invalid then m.subtitleTracks = []
    for each track in result.subtitles
        m.subtitleTracks.Push(track)
    end for
    if firstTracks then ApplyAutoSubtitleSelection()

    ' Everyone ranked is still worth asking, even though the list already has
    ' tracks in it.
    if MoreSubtitleCandidates() then LaunchSubtitleFetch()

    if not m.playStarted
        ' Pre-play, on the ContentNode that is about to be handed to the Video:
        ' the one path Roku reliably accepts, and the whole reason the kick held.
        ' The native Options dialog picks the tracks up from the SubtitleTracks
        ' written here.
        ApplySubtitleIndex(invalid)
    else
        ' The gate's last line of defence, and the reason it exists at all: the
        ' tracks are merged for the count, but the array is NOT written onto the
        ' content node. SubtitleTracks on a node the pump is already reading is
        ' a mid-play mutation, and that mutation is what hangs a running video
        ' (buffers forever, or fills and never renders). The next play re-asks
        ' every provider anyway, so nothing is lost permanently.
        print "[subs] merged " ; raw ; " track(s) from " ; RedactUrl(asked) ; " post-play for picker; not written to content node mid-play"
        m.subtitlePickerTracks = BuildSubtitlePickerTracks()
        ConfigurePlaybackControls()
        RefreshOpenSubtitlePickerData()
    end if
    picked = SelectedSubtitleTrack()
    usable = "none"
    if picked <> "" then usable = "ok"
    print "[subs] LANDED " ; raw ; " from " ; RedactUrl(asked) ; " on attempt " ; attempts ; "/3 — merged " ; have ; " + " ; raw ; " = " ; m.subtitleTracks.Count() ; ", picked index " ; m.subtitleIndex ; " (url " ; usable ; ")"

    ' The drain is done (no candidates left) and the tracks are on the content
    ' node: release a play that was holding for exactly this.
    if not MoreSubtitleCandidates() then DrainSettled()
end sub

sub CancelSubtitles(cancelCustom = false as boolean)
    m.subtitleCandidates = []
    m.subtitleCursor = 0
    m.subtitleParams = invalid
    m.subtitleAsked = ""
    ' The play-kick budget also calls this to stop an over-long PROVIDER drain.
    ' A track that already landed may have a cue fetch in flight, and killing
    ' that here would play the video with no subtitles at all. Only a real exit
    ' (or the node reset) tears the custom renderer down.
    if cancelCustom then CancelCustomSubtitles()
    ' A held kick waiting on this drain must not fire into a play that is ending
    ' (OnExit) — the node is static and would outlive it.
    m.playArmed = false
    m.subtitleHoldTicks = 0
    if m.subtitleTask <> invalid
        task = m.subtitleTask
        m.subtitleTask = invalid
        AsyncTask_Reap(task, m.top, true)
    end if
end sub

' Drop the caption state back to none without touching the Video node's current
' config — a per-play node starts clean, so there is nothing to undo.
sub ClearSubtitles()
    m.subtitleTracks = invalid
    m.subtitleIndex = -1
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    ' The custom controls mirror the raw list, not the built ContentNode array:
    ' clear both together so a stale Subtitles action cannot stay enabled after a
    ' play that ended up with no usable captions.
    ConfigurePlaybackControls()
end sub

' Apply the current subtitle selection. Add-on tracks are app-managed: we never
' write them to content.subtitleTracks (Roku would mirror them into
' availableSubtitleTracks and duplicate the picker). Add-ons render through the
' custom cue overlay with globalCaptionMode Off. Embedded tracks are stream-native
' and selected via video.subtitleTrack with globalCaptionMode On.
sub ApplySubtitleIndex(content as object)
    if content = invalid then content = CurrentContent()
    if content = invalid then return
    ' Keep custom action availability in step with tracks on both sides of the
    ' pre-play handoff; no subtitle track arrays are written to content here.
    ConfigurePlaybackControls()
    RefreshOpenSubtitlePickerData()

    selected = SelectedSubtitleTrack()
    if selected <> "" and SubtitleRawIndexForTrackName(selected) >= 0
        if m.subtitlePickerSelectedSource <> "addon" or m.subtitlePickerSelectedTrackName <> selected then m.subtitleDelaySeconds = 0.0
        m.subtitlePickerSelectedSource = "addon"
        m.subtitlePickerSelectedTrackName = selected
        SetCaptionMode("off")
        ClearSubtitleTrack()
        LoadSubtitleCues(selected)
        UpdateCaptionFontForSubtitle()
        SyncSubtitlePickerDelay()
        return
    end if

    current = CurrentSubtitleTrack()
    if m.subtitlePickerSelectedSource = "embedded" and current <> "" and SubtitleRawIndexForTrackName(current) < 0
        m.subtitleDelaySeconds = 0.0
        SetCaptionMode("On")
        LoadSubtitleCues("")
        HideCustomSubtitles()
        UpdateCaptionFontForSubtitle()
        SyncSubtitlePickerDelay()
        return
    end if

    if m.subtitleIndex < 0
        m.subtitlePickerSelectedSource = "off"
        m.subtitlePickerSelectedTrackName = ""
        m.subtitleDelaySeconds = 0.0
        SetCaptionMode("off")
        ClearSubtitleTrack()
        LoadSubtitleCues("")
        UpdateCaptionFontForSubtitle()
        SyncSubtitlePickerDelay()
        return
    end if

    ' Addon index selected but URL not usable - clear safely.
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    m.subtitleDelaySeconds = 0.0
    SetCaptionMode("off")
    ClearSubtitleTrack()
    LoadSubtitleCues("")
    UpdateCaptionFontForSubtitle()
    SyncSubtitlePickerDelay()
end sub

' The TrackName URL of the picked raw track — the same URL BuildSubtitleTracks
' wrote into the built array — or "" when there is nothing to select.
function SelectedSubtitleTrack() as string
    if m.subtitleTracks = invalid then return ""
    if m.subtitleIndex < 0 or m.subtitleIndex >= m.subtitleTracks.Count() then return ""
    rawTrack = m.subtitleTracks[m.subtitleIndex]
    if rawTrack = invalid then return ""
    url = ""
    if rawTrack.DoesExist("url") and rawTrack.url <> invalid then url = rawTrack.url
    if url = "" and rawTrack.DoesExist("downloadUrl") and rawTrack.downloadUrl <> invalid then url = rawTrack.downloadUrl
    return url
end function

' ---------------------------------------------------------------------------
' Custom subtitle renderer.
'
' The native player keeps ownership of the stream, the remote, and the Options
' dialog. This overlay is only a set of non-focusable SceneGraph nodes painted
' after the Video, driven by Video.position and fed by SubtitleCueTask. Nothing
' here calls SetFocus or consumes a key, so Up/Down/Left/Right/* still reach the
' platform. If the user turns native captions on in Options, the mode observer
' hides this group and the platform's own renderer takes over.
'
' CaptionStyle.bs is the single source of truth for the custom overlay look.
' It currently paints white Liberation Sans Bold with a sharp black shadow and
' no plate; changing that file restyles every cue. Roku's own renderer is never
' given a captionStyle override, so the native fallback stays exact.
sub InitCustomSubtitles()
    m.subtitleOverlay = m.top.FindNode("subtitleOverlay")
    m.subtitleContentGroup = m.top.FindNode("subtitleContentGroup")
    m.captionFont = m.top.FindNode("captionFont")
    m.subtitleWindow = m.top.FindNode("subtitleWindow")
    m.subtitleLineGroups = [
        m.top.FindNode("subtitleLine1Group")
        m.top.FindNode("subtitleLine2Group")
        m.top.FindNode("subtitleLine3Group")
    ]
    m.subtitleLines = [
        m.top.FindNode("subtitleLine1")
        m.top.FindNode("subtitleLine2")
        m.top.FindNode("subtitleLine3")
    ]
    m.subtitleShadows = [
        m.top.FindNode("subtitleLine1Shadow")
        m.top.FindNode("subtitleLine2Shadow")
        m.top.FindNode("subtitleLine3Shadow")
    ]
    m.subtitleBackgrounds = [
        m.top.FindNode("subtitleLine1Bg")
        m.top.FindNode("subtitleLine2Bg")
        m.top.FindNode("subtitleLine3Bg")
    ]
    m.subtitleCues = []
    m.subtitleCueUrl = ""
    m.activeCueIndex = -1
    m.customCaptionActive = false
    m.nativeCaptionsActive = false
    if m.captionStyle = invalid then m.captionStyle = CaptionStyleDefaults()
    m.captionSubtitleLangKey = ""
    m.activeCaptionFontUri = CaptionDefaultFontUri()
    m.paintingSubtitle = false

    ' Hidden Label + Font used only for text measurement. roFontRegistry is a
    ' MAIN|TASK-only component, so it cannot be created here on the render
    ' thread; a SceneGraph Label reports its rendered size via boundingRect().
    m.captionMeasureLabel = CreateObject("roSGNode", "Label")
    if m.captionMeasureLabel <> invalid
        m.captionMeasureLabel.width = 0
        m.captionMeasureLabel.height = 0
        m.captionMeasureLabel.horizAlign = "left"
        m.captionMeasureLabel.vertAlign = "top"
        m.captionMeasureLabel.wrap = false
        m.captionMeasureLabel.translation = [0, 0]
    end if

    PreloadCaptionFonts()
    UpdateCaptionMeasureFont()
    ApplyCaptionStyle()
    HideCustomSubtitles()
end sub

' Rebuild the caption look from the Settings choices (size, plate, color) and
' repaint. The style object is built in CaptionStyle.bs so the look still has a
' single source of truth.
sub ApplyCaptionSettings()
    size = "medium"
    styleMode = "default"
    colorMode = "white"
    if m.stores <> invalid
        size = m.stores.settings.callFunc("SettingsGetSubtitleSize")
        styleMode = m.stores.settings.callFunc("SettingsGetSubtitleStyle")
        colorMode = m.stores.settings.callFunc("SettingsGetSubtitleColor")
    end if
    m.captionStyle = CaptionStyleForSettings(size, styleMode, colorMode)
    UpdateCaptionMeasureFont()
    ApplyCaptionStyle()
end sub

' Keep the hidden Label's Font in step with the visible caption Font, then use
' boundingRect() for the real line height. CaptionBoxWidth reuses the same Label
' to measure each cue line. No roFontRegistry: it is not available on RENDER.
function CurrentSubtitleLangKey() as string
    ' Add-on selection: use the selected raw track metadata.
    if m.subtitlePickerSelectedSource = "addon" and m.subtitleIndex >= 0 and m.subtitleTracks <> invalid and m.subtitleIndex < m.subtitleTracks.Count()
        track = m.subtitleTracks[m.subtitleIndex]
        if track <> invalid and Type(track) = "roAssociativeArray"
            if track.DoesExist("lang")
                langCode = SubtitleTextValue(track.lang)
                if langCode <> "" then return langCode
            end if
        end if
    end if

    ' Embedded selection: read from Roku availableSubtitleTracks.
    if m.subtitlePickerSelectedSource = "embedded"
        current = CurrentSubtitleTrack()
        if current <> "" and m.video <> invalid and m.video.HasField("availableSubtitleTracks")
            available = m.video.availableSubtitleTracks
            if available <> invalid and Type(available) = "roArray"
                for each track in available
                    if NativeSubtitleTrackName(track) = current
                        langCode = NativeSubtitleTrackLanguage(track)
                        if langCode <> "" then return langCode
                        exit for
                    end if
                end for
            end if
        end if
    end if

    ' Fallback: if we have an active cue text, script detection can handle it.
    return ""
end function

sub UpdateCaptionFontForSubtitle()
    try
        langKey = CurrentSubtitleLangKey()
        uri = ResolveCaptionFontUri(langKey)
        if uri = invalid or uri = "" then uri = CaptionDefaultFontUri()
        if uri <> m.activeCaptionFontUri
            ApplyCaptionFont(uri)
            ApplyCaptionStyle()
        end if
    catch e
    end try
end sub

sub ApplyCaptionFont(fontUri as string)
    if fontUri = invalid or fontUri = "" then fontUri = CaptionDefaultFontUri()
    m.activeCaptionFontUri = fontUri

    useSystem = CaptionFontIsSystem(fontUri)
    systemRole = "MediumBoldSystemFont"
    if useSystem then systemRole = CaptionSystemFontNodeRole(fontUri)

    if m.captionFont <> invalid
        if useSystem
            m.captionFont.uri = ""
            if m.captionFont.HasField("role") then m.captionFont.role = systemRole
        else
            if m.captionFont.HasField("role") then m.captionFont.role = ""
            m.captionFont.uri = fontUri
        end if
        if m.captionStyle <> invalid and m.captionStyle.fontSize <> invalid then m.captionFont.size = m.captionStyle.fontSize
    end if

    ' Use shared Font nodes for both bundled and system fallback so size stays
    ' controlled by CaptionStyle. System fallback uses a Font node role with no uri.
    if m.subtitleLines <> invalid
        for each label in m.subtitleLines
            if label <> invalid then label.font = m.captionFont
        end for
    end if
    if m.subtitleShadows <> invalid
        for each label in m.subtitleShadows
            if label <> invalid then label.font = m.captionFont
        end for
    end if

    if m.captionMeasureFont = invalid then m.captionMeasureFont = CreateObject("roSGNode", "Font")
    if m.captionMeasureFont <> invalid
        if useSystem
            m.captionMeasureFont.uri = ""
            if m.captionMeasureFont.HasField("role") then m.captionMeasureFont.role = systemRole
        else
            if m.captionMeasureFont.HasField("role") then m.captionMeasureFont.role = ""
            m.captionMeasureFont.uri = fontUri
        end if
        if m.captionStyle <> invalid and m.captionStyle.fontSize <> invalid then m.captionMeasureFont.size = m.captionStyle.fontSize
    end if
    if m.captionMeasureLabel <> invalid then m.captionMeasureLabel.font = m.captionMeasureFont

    UpdateCaptionMeasureFont()
end sub

sub PreloadCaptionFonts()
    ' Preload bundled caption fonts to avoid first-render glyph/layout snap when
    ' switching scripts. Hidden labels keep the fonts referenced.
    m.captionFontPreload = []
    uris = CaptionBundledFontUris()
    if uris = invalid then return
    container = m.subtitleOverlay
    if container = invalid then container = m.top
    for each uri in uris
        if uri = invalid or uri = "" then continue for
        f = CreateObject("roSGNode", "Font")
        f.uri = uri
        f.size = 48
        lbl = CreateObject("roSGNode", "Label")
        lbl.visible = false
        lbl.width = 1
        lbl.height = 1
        lbl.text = " "
        lbl.font = f
        container.appendChild(lbl)
        m.captionFontPreload.Push({ font: f, label: lbl })
    end for
end sub

sub UpdateCaptionMeasureFont()
    if m.captionStyle = invalid then return
    label = m.captionMeasureLabel
    if label = invalid then return

    if m.captionMeasureFont = invalid then m.captionMeasureFont = CreateObject("roSGNode", "Font")
    if m.captionMeasureFont <> invalid
        activeUri = m.activeCaptionFontUri
        if activeUri = invalid or activeUri = "" then activeUri = m.captionStyle.fontUri
        useSystem = CaptionFontIsSystem(activeUri)
        if useSystem
            m.captionMeasureFont.uri = ""
            if m.captionMeasureFont.HasField("role") then m.captionMeasureFont.role = "font"
        else
            m.captionMeasureFont.uri = activeUri
            if m.captionMeasureFont.HasField("role") then m.captionMeasureFont.role = ""
        end if
        m.captionMeasureFont.size = m.captionStyle.fontSize
        label.font = m.captionMeasureFont
    end if
    m.captionStyle.measureLabel = label

    label.width = 0
    label.height = 0
    label.text = "Ag"
    try
        rect = label.boundingRect()
        if rect <> invalid and rect.height <> invalid and rect.height > 0 then m.captionStyle.fontLineHeight = Int(rect.height)
    catch e
        ' Keep the ratio fallback; measurement must never break rendering.
    end try
    label.text = ""
end sub

sub ApplyCaptionStyle()
    style = m.captionStyle
    if style = invalid then return

    geometry = CaptionGeometry(style)
    stackHeight = geometry.maxLines * geometry.lineHeight + (geometry.maxLines - 1) * geometry.gap

    ' Style-only: PaintSubtitleCue owns per-line layout (group/label/bg/shadow
    ' translations, widths, and text). This avoids partial-reset frames.
    if m.captionFont <> invalid
        activeUri = m.activeCaptionFontUri
        if activeUri = invalid or activeUri = "" then activeUri = style.fontUri
        if activeUri <> invalid and CaptionFontIsSystem(activeUri)
            m.captionFont.uri = ""
            if m.captionFont.HasField("role") then m.captionFont.role = CaptionSystemFontNodeRole(activeUri)
        else if activeUri <> invalid and activeUri <> ""
            if m.captionFont.HasField("role") then m.captionFont.role = ""
            m.captionFont.uri = activeUri
        else if style.fontUri <> invalid
            if m.captionFont.HasField("role") then m.captionFont.role = ""
            m.captionFont.uri = style.fontUri
        end if
        m.captionFont.size = style.fontSize
    end if
    ApplySubtitleContentTranslation(geometry)

    if m.subtitleWindow <> invalid
        windowY = geometry.bottomY - stackHeight - geometry.gap
        if SubtitleOverlayTopPositioned() then windowY = geometry.pickerTopY - geometry.gap
        m.subtitleWindow.translation = [geometry.left, windowY]
        m.subtitleWindow.width = geometry.maxWidth
        m.subtitleWindow.height = stackHeight + geometry.gap * 2
        m.subtitleWindow.color = style.windowColor
        m.subtitleWindow.opacity = style.windowOpacity
    end if

    if m.subtitleBackgrounds <> invalid
        for each background in m.subtitleBackgrounds
            if background <> invalid
                background.color = style.backgroundColor
                background.opacity = style.backgroundOpacity
                background.height = geometry.lineHeight
            end if
        end for
    end if

    if m.subtitleLines <> invalid
        for each label in m.subtitleLines
            if label <> invalid
                label.color = style.textColor
                label.opacity = style.textOpacity
                if label.font <> invalid then label.font.size = style.fontSize
                label.height = geometry.lineHeight
            end if
        end for
    end if

    if m.subtitleShadows <> invalid
        for each shadow in m.subtitleShadows
            if shadow <> invalid
                shadow.color = style.shadowColor
                shadow.opacity = style.shadowOpacity
                if shadow.font <> invalid then shadow.font.size = style.fontSize
                shadow.height = geometry.lineHeight
            end if
        end for
    end if

    ' Repaint immediately so style/font changes apply without a broken frame.
    if m.paintingSubtitle <> true
        m.activeCueIndex = -1
        if m.subtitleCues <> invalid and m.subtitleCues.Count() > 0 and not NativeCaptionsOn()
            RenderSubtitleAt(CurrentVideoPosition())
        end if
    end if
end sub

sub ApplySubtitleContentTranslation(geometry = invalid as dynamic)
    if m.subtitleContentGroup = invalid then return
    style = m.captionStyle
    if style = invalid then style = CaptionStyleDefaults()
    if geometry = invalid then geometry = CaptionGeometry(style)
    m.subtitleContentGroup.translation = [0, geometry.yOffset]
end sub

function SubtitleOverlayTopPositioned() as boolean
    return m.subtitlePickerOpen = true or (m.playbackControls <> invalid and m.playbackControls.active = true)
end function

sub UpdateSubtitleOverlayPosition()
    ApplySubtitleContentTranslation()
    m.activeCueIndex = -1
    RenderSubtitleAt(CurrentVideoPosition())
end sub

' Fetch the selected track's cue file. The provider drain only returns track
' metadata, so this is a second, independent load — deliberately after the
' native track list has been placed on the content node, never in place of it.
sub LoadSubtitleCues(url as string)
    if url = "" then
        CancelCustomSubtitles()
        return
    end if
    ' The same URL can be announced twice: once by ApplySubtitleIndex and again
    ' by the subtitleTrack observer it triggers. Treat an in-flight fetch as
    ' already loading instead of cancelling and restarting it; only a finished
    ' cue set is re-rendered here.
    if url = m.subtitleCueUrl
        if m.subtitleCues.Count() > 0
            RenderSubtitleAt(CurrentVideoPosition())
            return
        end if
        if m.subtitleCueTask <> invalid then return
    end if

    if m.subtitleCueTask <> invalid
        stale = m.subtitleCueTask
        m.subtitleCueTask = invalid
        AsyncTask_Reap(stale, m.top, true)
    end if

    m.subtitleCueUrl = url
    m.subtitleCues = []
    m.activeCueIndex = -1
    HideCustomSubtitles()

    task = AsyncTask_Launch(m.top, "SubtitleCueTask", "onSubtitleCueResult", { url: url }, "playerSubtitleCues")
    m.subtitleCueTask = task
end sub

sub onSubtitleCueResult()
    task = m.subtitleCueTask
    if task = invalid then return
    result = task.result
    ' alwaysNotify's initial empty notification is not a result. Keep the task
    ' assigned and observed; the parsed cues arrive on this same task later.
    ' Clearing it here would make the real result hit the guard above and the
    ' overlay would stay hidden for the rest of the play.
    if result = invalid then return

    m.subtitleCueTask = invalid
    AsyncTask_Reap(task, m.top, false)

    ' A cancelled load can still land after a newer one was started. Its url
    ' identifies which play/track it belongs to; only the current one paints.
    if result.url <> invalid and result.url <> m.subtitleCueUrl then return
    if result.ok <> true
        print "[subs] cue load failed for " ; RedactUrl(m.subtitleCueUrl) ; ": " ; result.error
        HideCustomSubtitles()
        return
    end if
    if result.cues = invalid or result.cues.Count() = 0
        HideCustomSubtitles()
        return
    end if

    m.subtitleCues = result.cues
    m.activeCueIndex = -1
    UpdateCaptionFontForSubtitle()
    if m.hasPlayed and not NativeCaptionsOn() then RenderSubtitleAt(CurrentVideoPosition())
end sub

' The renderer has no clock of its own: video.position is the clock, including
' seeks, pause, and recovery reopens. notificationInterval is set to 0.25s in
' CustomizeVideoNode so a cue boundary is hit within a frame or two.
sub onVideoPositionChanged()
    RenderSubtitleAt(CurrentVideoPosition())
    UpdatePlaybackControlsData()
end sub

sub onVideoDurationChanged()
    UpdatePlaybackControlsData()
end sub

sub UpdatePlaybackControlsData()
    if m.playbackControls = invalid then return
    if m.video <> invalid
        position = 0
        duration = 0
        if m.video.HasField("position") and m.video.position <> invalid then position = m.video.position
        if m.video.HasField("duration") and m.video.duration <> invalid then duration = m.video.duration
        m.playbackControls.position = position
        m.playbackControls.duration = duration
        videoState = m.video.state
        m.playbackControls.videoPlaying = (videoState = "playing")
        seekAvailable = m.video.HasField("seek") and duration > 0
        m.playbackControls.seekAvailable = seekAvailable
    end if
end sub

function CurrentVideoPosition() as dynamic
    if m.video = invalid then return 0
    if not m.video.HasField("position") then return 0
    position = m.video.position
    if position = invalid then return 0
    return position
end function

' Native captions are the fallback, not a second painter. globalCaptionMode is
' the per-video switch the Options dialog writes; "On" means the platform has
' taken over and this overlay must stand down until the mode goes back to Off.
function NativeCaptionsOn() as boolean
    if m.video = invalid then return false
    if not m.video.HasField("globalCaptionMode") then return false
    mode = m.video.globalCaptionMode
    if mode = invalid then return false
    return LCase(mode.ToStr()) = "on"
end function

sub onCaptionModeChanged()
    if m.video = invalid then return
    if NativeCaptionsOn()
        m.nativeCaptionsActive = true
        HideCustomSubtitles()
        return
    end if
    m.nativeCaptionsActive = false
    RenderSubtitleAt(CurrentVideoPosition())
end sub

' Track selection remains the platform's: the Options dialog writes the chosen
' TrackName (a URL) to Video.subtitleTrack. Mirror it into the custom renderer
' so the two stay in step when native captions are off.
sub onSubtitleTrackChanged()
    if m.video = invalid then return
    if not m.video.HasField("subtitleTrack") then return
    trackName = CurrentSubtitleTrack()
    if not m.subtitleApplyingAuto and m.playStarted and m.subtitleSession.CanAutoSelectSubtitles()
        currentSource = m.subtitlePickerSelectedSource
        currentName = m.subtitlePickerSelectedTrackName
        if trackName = "" and currentSource = "off"
            ' no-op state change
        else if trackName <> "" and currentName = trackName
            ' matches current selection; likely programmatic
        else
            m.subtitleSession.MarkSubtitleUserSelected()
        end if
    end if
    if trackName = ""
        ' Addon subtitles are app-managed with globalCaptionMode Off and no
        ' video.subtitleTrack; an empty video.subtitleTrack is expected there.
        if m.subtitlePickerSelectedSource = "addon" and m.subtitlePickerSelectedTrackName <> ""
            if m.subtitlePickerOpen and m.subtitlePicker <> invalid
                m.subtitlePickerTracks = BuildSubtitlePickerTracks()
                m.subtitlePicker.subtitleTracks = m.subtitlePickerTracks
                m.subtitlePicker.selectedSubtitleTrackName = m.subtitlePickerSelectedTrackName
                m.subtitlePicker.selectedSubtitleSource = m.subtitlePickerSelectedSource
                m.subtitlePicker.selectedSubtitleIndex = m.subtitleIndex
            end if
            UpdateCaptionFontForSubtitle()
            return
        end if
        m.subtitleIndex = -1
        m.subtitlePickerSelectedSource = "off"
        m.subtitlePickerSelectedTrackName = ""
        LoadSubtitleCues("")
        HideCustomSubtitles()
    else
        rawIndex = SubtitleRawIndexForTrackName(trackName)
        m.subtitlePickerSelectedTrackName = trackName
        if rawIndex >= 0
            m.subtitleIndex = rawIndex
            m.subtitlePickerSelectedSource = "addon"
            LoadSubtitleCues(trackName)
            if NativeCaptionsOn() then HideCustomSubtitles()
        else
            m.subtitleIndex = -1
            m.subtitlePickerSelectedSource = "embedded"
            LoadSubtitleCues("")
            HideCustomSubtitles()
        end if
    end if
    if m.subtitlePickerOpen and m.subtitlePicker <> invalid
        m.subtitlePickerTracks = BuildSubtitlePickerTracks()
        m.subtitlePicker.subtitleTracks = m.subtitlePickerTracks
        m.subtitlePicker.selectedSubtitleTrackName = m.subtitlePickerSelectedTrackName
        m.subtitlePicker.selectedSubtitleSource = m.subtitlePickerSelectedSource
        m.subtitlePicker.selectedSubtitleIndex = m.subtitleIndex
    end if
    UpdateCaptionFontForSubtitle()
end sub

function SubtitleRawIndexForTrackName(trackName as string) as integer
    if trackName = "" or m.subtitleTracks = invalid then return -1
    for i = 0 to m.subtitleTracks.Count() - 1
        if RawSubtitleUrl(m.subtitleTracks[i]) = trackName then return i
    end for
    return -1
end function

function CurrentSubtitleTrack() as string
    if m.subtitlePickerSelectedSource = "addon" and m.subtitlePickerSelectedTrackName <> invalid and m.subtitlePickerSelectedTrackName <> ""
        return m.subtitlePickerSelectedTrackName
    end if
    if m.video = invalid then return ""
    if not m.video.HasField("subtitleTrack") then return ""
    track = m.video.subtitleTrack
    if track = invalid then return ""
    return track.ToStr()
end function

sub RenderSubtitleAt(position as dynamic)
    if m.subtitleOverlay = invalid then return
    if m.subtitleSession = invalid then return
    if not m.hasPlayed
        HideCustomSubtitles()
        return
    end if
    if NativeCaptionsOn()
        HideCustomSubtitles()
        return
    end if
    if m.subtitleCues = invalid or m.subtitleCues.Count() = 0
        HideCustomSubtitles()
        return
    end if

    index = CueIndexAt(position)
    if index < 0
        HideCustomSubtitles()
        return
    end if
    if index = m.activeCueIndex and m.customCaptionActive then return

    m.activeCueIndex = index
    PaintSubtitleCue(m.subtitleCues[index])
end sub

function CueIndexAt(position as dynamic) as integer
    adjustedPosition = SubtitleDelayAdjustedPosition(position, m.subtitleDelaySeconds)
    if adjustedPosition = invalid then return -1
    if m.subtitleCues = invalid then return -1
    count = m.subtitleCues.Count()
    for i = 0 to count - 1
        cue = m.subtitleCues[i]
        if cue <> invalid and cue.start <> invalid and cue.finish <> invalid
            if adjustedPosition >= cue.start and adjustedPosition < cue.finish then return i
        end if
    end for
    return -1
end function

sub PaintSubtitleCue(cue as object)
    m.paintingSubtitle = true
    try
        if cue = invalid
            m.paintingSubtitle = false
            return
        end if
        cueText = ""
        if cue.text <> invalid then cueText = cue.text.ToStr()
        lines = SubtitleRenderLines(cueText)
        if lines.Count() = 0
            HideCustomSubtitles()
            m.paintingSubtitle = false
            return
        end if

    style = m.captionStyle
    geometry = CaptionGeometry(style)
    shadowsEnabled = false
    shadowOffsetX = 0
    shadowOffsetY = 0
    if style <> invalid
        if style.shadowOffsetX <> invalid then shadowOffsetX = style.shadowOffsetX
        if style.shadowOffsetY <> invalid then shadowOffsetY = style.shadowOffsetY
        if shadowOffsetX <> 0 or shadowOffsetY <> 0 then shadowsEnabled = true
    end if

    lineCount = lines.Count()
    if lineCount > geometry.maxLines then lineCount = geometry.maxLines

    for i = 1 to geometry.maxLines
        group = invalid
        label = invalid
        shadow = invalid
        background = invalid
        if m.subtitleLineGroups <> invalid and i <= m.subtitleLineGroups.Count() then group = m.subtitleLineGroups[i - 1]
        if m.subtitleLines <> invalid and i <= m.subtitleLines.Count() then label = m.subtitleLines[i - 1]
        if m.subtitleShadows <> invalid and i <= m.subtitleShadows.Count() then shadow = m.subtitleShadows[i - 1]
        if m.subtitleBackgrounds <> invalid and i <= m.subtitleBackgrounds.Count() then background = m.subtitleBackgrounds[i - 1]

        if i <= lineCount
            text = lines[i - 1]
            boxWidth = CaptionBoxWidth(text, style)
            boxX = Int((geometry.maxWidth - boxWidth) / 2)
            ' Rows are anchored to the bottom and stack upwards with no gap,
            ' like the native renderer: adjacent background plates touch.
            if SubtitleOverlayTopPositioned()
                rowY = geometry.pickerTopY + (i - 1) * (geometry.lineHeight + geometry.gap)
            else
                rowY = geometry.bottomY - (lineCount - i + 1) * geometry.lineHeight - (lineCount - i) * geometry.gap
            end if
            if group <> invalid then group.translation = [geometry.left, rowY]

            ' Label, shadow and background share one box and one translation.
            ' That is what keeps the dark rectangle centred behind the text at
            ' any cue length, instead of starting at the group's left edge.
            if label <> invalid
                label.text = text
                label.width = boxWidth
                label.height = geometry.lineHeight
                label.translation = [boxX, 0]
                label.visible = true
            end if
            if background <> invalid
                background.width = boxWidth
                background.height = geometry.lineHeight
                background.translation = [boxX, 0]
                background.visible = true
            end if
            if shadow <> invalid
                shadow.text = text
                shadow.width = boxWidth
                shadow.height = geometry.lineHeight
                shadow.translation = [boxX + shadowOffsetX, shadowOffsetY]
                shadow.visible = shadowsEnabled
            end if
        else
            if label <> invalid
                label.text = ""
                label.visible = false
            end if
            if shadow <> invalid
                shadow.text = ""
                shadow.visible = false
            end if
            if background <> invalid then background.visible = false
        end if
    end for

        m.subtitleOverlay.visible = true
        m.customCaptionActive = true
    catch e
    end try
    m.paintingSubtitle = false
end sub

function SubtitleRenderLines(text as dynamic) as object
    lines = []
    if text = invalid then return lines
    parts = StringOf(text).Split(chr(10))
    limit = 3
    if m.captionStyle <> invalid and m.captionStyle.maxLines <> invalid then limit = m.captionStyle.maxLines
    if limit > 3 then limit = 3
    if limit < 1 then limit = 1

    rawLines = []
    for each part in parts
        clean = part.Trim()
        if clean <> "" then rawLines.Push(clean)
    end for

    maxChars = CaptionMaxChars(m.captionStyle)
    for each raw in rawLines
        wrapped = CaptionWrapLine(raw, maxChars)
        for each piece in wrapped
            lines.Push(piece)
        end for
    end for

    if lines.Count() > limit
        compact = []
        for i = 0 to limit - 2
            compact.Push(lines[i])
        end for
        tail = ""
        for i = limit - 1 to lines.Count() - 1
            if tail <> "" then tail = tail + " "
            tail = tail + lines[i]
        end for
        compact.Push(tail)
        lines = compact
    end if
    return lines
end function

function SubtitleBackgroundWidth(text as string) as integer
    return CaptionBoxWidth(text, m.captionStyle)
end function

sub HideCustomSubtitles()
    m.activeCueIndex = -1
    m.customCaptionActive = false
    if m.subtitleOverlay <> invalid then m.subtitleOverlay.visible = false
end sub

' Teardown shared by OnExit and ResetVideoNode. STOP reaches the Task before
' the node is removed, so a blocked cue fetch cannot wake up on the next play.
sub CancelCustomSubtitles()
    if m.subtitleCueTask <> invalid
        task = m.subtitleCueTask
        m.subtitleCueTask = invalid
        AsyncTask_Reap(task, m.top, true)
    end if
    m.subtitleCueUrl = ""
    m.subtitleCues = []
    m.nativeCaptionsActive = false
    HideCustomSubtitles()
end sub

' ---------------------------------------------------------------------------
' In-player subtitle picker.
'
' PlaybackControls emits the entry action and this screen supplies the Video
' track data and applies preview/commit effects. The picker stays a separate
' focused component and temporarily replaces the controls surface.
' ---------------------------------------------------------------------------

function SUBTITLE_PICKER_SLOTS() as integer
    return 8
end function

sub InitSubtitlePicker()
    m.subtitlePicker = m.top.FindNode("subtitlePicker")
    if m.subtitlePicker = invalid then return
    m.subtitlePicker.ObserveField("closeRequested", "onSubtitlePickerCloseRequested")
    m.subtitlePicker.ObserveField("previewTrack", "onSubtitlePickerPreviewTrack")
    m.subtitlePicker.ObserveField("commitTrack", "onSubtitlePickerCommitTrack")
    m.subtitlePicker.ObserveField("commitAudio", "onSubtitlePickerCommitAudio")
    m.subtitlePicker.ObserveField("disableSubtitles", "onSubtitlePickerDisableSubtitles")
    m.subtitlePicker.ObserveField("delayChanged", "onSubtitlePickerDelayChanged")
end sub

sub InitTorrentStats()
    m.torrentStatsLabel = m.top.FindNode("torrentStatsLabel")
    m.torrentStatsTimer = m.top.FindNode("torrentStatsTimer")
    m.torrentStatsTask = invalid
    m.torrentStatsIsTorrent = false
    m.torrentStatsServerAddress = ""
    m.torrentStatsInfoHash = ""
    m.torrentStatsFileIdx = -1
    if m.torrentStatsLabel <> invalid
        m.torrentStatsLabel.color = Theme().textSecondary
        m.torrentStatsLabel.visible = false
    end if
    if m.torrentStatsTimer <> invalid
        m.torrentStatsTimer.ObserveField("fire", "onTorrentStatsTimer")
    end if
end sub

sub SetupTorrentStats(params as object)
    StopTorrentStats()
    m.torrentStatsIsTorrent = false
    m.torrentStatsServerAddress = ""
    m.torrentStatsInfoHash = ""
    m.torrentStatsFileIdx = -1
    if m.torrentStatsLabel <> invalid
        m.torrentStatsLabel.text = ""
        m.torrentStatsLabel.visible = false
    end if
    if params = invalid then return
    stream = params.stream
    serverAddress = ""
    if params.serverAddress <> invalid then serverAddress = params.serverAddress.ToStr().Trim()
    if stream = invalid or Type(stream) <> "roAssociativeArray" then return
    infoHash = ""
    if stream.DoesExist("infoHash") and stream.infoHash <> invalid then infoHash = stream.infoHash.ToStr().Trim()
    if infoHash = "" or serverAddress = "" then return
    fileIdx = -1
    if stream.DoesExist("fileIdx") and stream.fileIdx <> invalid
        try
            fileIdx = Int(stream.fileIdx)
        catch e
            fileIdx = -1
        end try
    end if
    if fileIdx < 0 then fileIdx = -1

    m.torrentStatsIsTorrent = true
    m.torrentStatsServerAddress = serverAddress
    m.torrentStatsInfoHash = infoHash
    m.torrentStatsFileIdx = fileIdx
    UpdateTorrentStatsVisibility()
    RequestTorrentStats()
    if m.torrentStatsTimer <> invalid then m.torrentStatsTimer.control = "start"
end sub

sub StopTorrentStats()
    if m.torrentStatsTimer <> invalid then m.torrentStatsTimer.control = "stop"
    ReapTorrentStatsTask()
end sub

' One teardown for the stats task, used by every path that lets go of it: drop
' the observer so a late result cannot land, stop a still-running worker, and
' remove the node from the scene. Clearing the reference FIRST means a result
' arriving mid-teardown finds no task and returns.
sub ReapTorrentStatsTask()
    task = m.torrentStatsTask
    m.torrentStatsTask = invalid
    if task = invalid then return
    AsyncTask_Reap(task, m.top, true)
end sub

sub RequestTorrentStats()
    if not m.torrentStatsIsTorrent then return
    if m.torrentStatsServerAddress = "" or m.torrentStatsInfoHash = "" then return
    ' One poll in flight at a time. A finished-but-unreaped task is torn down
    ' before the next one is created, so nodes cannot accumulate.
    if m.torrentStatsTask <> invalid
        if m.torrentStatsTask.state = "run" then return
        ReapTorrentStatsTask()
    end if
    try
        m.torrentStatsTask = AsyncTask_Launch(m.top, "TorrentStatsTask", "onTorrentStatsResult", {
            serverAddress: m.torrentStatsServerAddress
            infoHash: m.torrentStatsInfoHash
            fileIdx: m.torrentStatsFileIdx
        }, "playerTorrentStats")
    catch e
        print "[torrent-stats] launch failed: " ; e.message
        m.torrentStatsTask = invalid
    end try
end sub

sub onTorrentStatsTimer()
    UpdateTorrentStatsVisibility()
    if TorrentStatsShouldShow() then RequestTorrentStats()
end sub

function TorrentStatsShouldShow() as boolean
    if m.torrentStatsIsTorrent <> true then return false
    if m.playbackControls <> invalid and m.playbackControls.active = true then return true
    if m.hasPlayed <> true then return true
    return false
end function

sub UpdateTorrentStatsVisibility()
    if m.torrentStatsLabel = invalid then return
    m.torrentStatsLabel.visible = TorrentStatsShouldShow() and m.torrentStatsLabel.text <> ""
end sub

sub onTorrentStatsResult()
    task = m.torrentStatsTask
    if task = invalid then return
    result = task.result
    ' The task has delivered what it will: reap it before painting so the
    ' node (and its worker) never outlives the result.
    ReapTorrentStatsTask()
    if result = invalid then return
    if result.ok <> true then return
    peersText = "--"
    speedText = "--"
    if result.peers <> invalid then peersText = Fill(Lang("player", "torrentPeers"), { count: result.peers.ToStr().Trim() })
    if result.downloadSpeed <> invalid then speedText = FormatTorrentSpeed(result.downloadSpeed)
    progressText = ""
    if result.streamProgress <> invalid
        progress = 0.0
        try
            progress = Val(result.streamProgress.ToStr())
        catch e
            progress = 0.0
        end try
        if progress < 0 then progress = 0.0
        if progress > 1 then progress = 1.0
        progressText = Int(progress * 100 + 0.5).ToStr() + "%"
    end if
    if m.torrentStatsLabel <> invalid
        labelText = peersText + "  •  " + speedText
        if progressText <> "" then labelText = labelText + "  •  " + progressText
        m.torrentStatsLabel.text = labelText
    end if
    UpdateTorrentStatsVisibility()
end sub

function FormatTorrentSpeed(bytesPerSecond as dynamic) as string
    bps = 0.0
    try
        bps = Val(bytesPerSecond.ToStr())
    catch e
        bps = 0.0
    end try
    if bps < 0 then bps = 0.0
    kb = 1024.0
    mb = kb * 1024.0
    if bps >= mb
        value = Int((bps / mb) * 10 + 0.5) / 10.0
        return value.ToStr() + " MB/s"
    else if bps >= kb
        value = Int((bps / kb) * 10 + 0.5) / 10.0
        return value.ToStr() + " KB/s"
    end if
    return Int(bps).ToStr() + " B/s"
end function

sub InitPlaybackControls()
    m.playbackControls = m.top.FindNode("playbackControls")
    if m.playbackControls = invalid then return
    m.playbackControls.ObserveField("request", "onPlaybackControlsRequest")
    m.playbackControls.ObserveField("active", "onPlaybackControlsActiveChanged")
    m.playbackControls.callFunc("HideControls")
end sub

sub onPlaybackControlsActiveChanged()
    if m.playbackControls = invalid then return
    UpdateTorrentStatsVisibility()
    if TorrentStatsShouldShow() then RequestTorrentStats()
    UpdateSubtitleOverlayPosition()
end sub

' The action-row visuals are app-owned. Keep Roku's custom native action row
' empty as a guard against duplicate controls if a firmware still paints it.
sub ConfigurePlaybackControls()
    if m.video = invalid then return
    if m.video.HasField("playbackActionButtons") then m.video.playbackActionButtons = []
    if m.playbackControls = invalid then return
    m.subtitlePickerTracks = BuildSubtitlePickerTracks()
    subtitleLanguages = RebuildSubtitleLanguageGroups()
    subtitlesAvailable = subtitleLanguages.embedded.Count() > 0 or subtitleLanguages.addon.Count() > 0
    audio = BuildAudioTrackOptions()
    audioAvailable = (m.audioTracksForPlay and audio.Count() > 1)
    m.playbackControls.subtitlesAvailable = subtitlesAvailable
    m.playbackControls.audioAvailable = audioAvailable
    UpdatePlaybackControlsData()
end sub

sub onPlaybackControlsRequest()
    if m.playbackControls = invalid then return
    request = m.playbackControls.request
    if request = "replay"
        seekApplied = SeekVideoTo(0)
        if seekApplied and m.video <> invalid
            videoState = m.video.state
            if videoState = "paused"
                m.video.control = "resume"
                ShowPlaybackFeedback(true)
            end if
        end if
        m.top.SetFocus(true)
    else if request = "commitSeek"
        seekApplied = SeekVideoTo(m.playbackControls.seekRequest)
        m.top.SetFocus(true)
        if seekApplied and m.video <> invalid
            videoState = m.video.state
            if videoState = "paused"
                m.video.control = "resume"
                ShowPlaybackFeedback(true)
            end if
            ' A seek re-sends the current state with the new time.
            DispatchPlayerEvent("start", true)
        end if
    else if request = "pause"
        if m.video <> invalid
            videoState = m.video.state
            if videoState = "playing"
                m.video.control = "pause"
                ShowPlaybackFeedback(false)
            end if
        end if
    else if request = "commitSeekAndPause"
        SeekVideoTo(m.playbackControls.seekRequest)
        if m.video <> invalid
            videoState = m.video.state
            if videoState = "playing"
                m.video.control = "pause"
                ShowPlaybackFeedback(false)
            end if
            DispatchPlayerEvent("pause", true)
        end if
    else if request = "resumeWithControls"
        if m.video <> invalid
            videoState = m.video.state
            if videoState = "paused"
                m.video.control = "resume"
                ShowPlaybackFeedback(true)
            end if
        end if
        m.playbackControls.callFunc("StartResumeAutoHide")
    else if request = "playWithControls"
        seekApplied = SeekVideoTo(m.playbackControls.seekRequest)
        if seekApplied and m.video <> invalid
            videoState = m.video.state
            if videoState = "paused"
                m.video.control = "resume"
                ShowPlaybackFeedback(true)
            end if
        end if
        m.playbackControls.callFunc("StartResumeAutoHide")
    else if request = "trickPlay"
        if m.video <> invalid
            videoState = m.video.state
            if videoState = "playing" then m.video.control = "pause"
        end if
    else if request = "dismiss"
        if m.top <> invalid then m.top.SetFocus(true)
    else if request = "controlsTimeout"
        if m.top <> invalid then m.top.SetFocus(true)
    else if request = "subtitles"
        OpenSubtitlePicker(1)
    else if request = "audio"
        OpenSubtitlePicker(2)
    else if request = "video"
        if m.top <> invalid then m.top.SetFocus(true)
        if m.video <> invalid
            videoState = m.video.state
            if videoState = "paused"
                m.video.control = "resume"
                ShowPlaybackFeedback(true)
            end if
        end if
    end if
end sub

sub ShowPlaybackFeedback(isPlaying as boolean)
    if m.playbackFeedback <> invalid then m.playbackFeedback.callFunc("Show", isPlaying)
end sub

function SubtitleDelayAdjustable() as boolean
    return m.subtitlePickerSelectedSource = "addon" and m.subtitleIndex >= 0
end function

sub ResetSubtitleDelay()
    if m.subtitleDelaySeconds = 0.0 then return
    m.subtitleDelaySeconds = 0.0
    SyncSubtitlePickerDelay()
    if SubtitleDelayAdjustable() or m.subtitleCues.Count() > 0
        m.activeCueIndex = -1
        RenderSubtitleAt(CurrentVideoPosition())
    end if
end sub

sub SetSubtitleDelay(delaySeconds as dynamic, showFeedback = false as boolean)
    clamped = SubtitleDelayClamp(delaySeconds)
    if clamped = m.subtitleDelaySeconds
        if showFeedback then ShowSubtitleDelayFeedback()
        return
    end if
    m.subtitleDelaySeconds = clamped
    SyncSubtitlePickerDelay()
    m.activeCueIndex = -1
    RenderSubtitleAt(CurrentVideoPosition())
    if showFeedback then ShowSubtitleDelayFeedback()
end sub

sub AdjustSubtitleDelay(direction as integer)
    if not SubtitleDelayAdjustable() then return
    SetSubtitleDelay(SubtitleDelayStep(m.subtitleDelaySeconds, direction), true)
end sub

sub ShowSubtitleDelayFeedback()
    if m.playbackFeedback = invalid then return
    m.playbackFeedback.callFunc("ShowText", SubtitleDelayFormat(m.subtitleDelaySeconds))
end sub

sub SyncSubtitlePickerDelay()
    if m.subtitlePicker = invalid then return
    if m.subtitlePicker.HasField("subtitleDelaySeconds") then m.subtitlePicker.subtitleDelaySeconds = m.subtitleDelaySeconds
    if m.subtitlePicker.HasField("subtitleDelayEnabled") then m.subtitlePicker.subtitleDelayEnabled = SubtitleDelayAdjustable()
end sub

function SeekVideoTo(position as dynamic) as boolean
    if m.video = invalid or not m.video.HasField("seek") then return false
    if position = invalid then return false
    target = Int(position)
    if target < 0 then target = 0
    duration = m.video.duration
    if duration <> invalid and duration > 0 and target > duration then target = Int(duration)
    try
        videoState = m.video.state
        if m.video.HasField("autoplayAfterSeek") then m.video.autoplayAfterSeek = (videoState <> "paused")
        m.video.seek = target
        return true
    catch e
        print "[player-controls] Video seek failed: " ; e.message
        return false
    end try
end function

sub RefreshOpenSubtitlePickerData()
    if not m.subtitlePickerOpen or m.subtitlePicker = invalid then return
    m.subtitlePicker.subtitleTracks = m.subtitlePickerTracks
    m.subtitlePicker.selectedSubtitleTrackName = m.subtitlePickerSelectedTrackName
    m.subtitlePicker.selectedSubtitleSource = m.subtitlePickerSelectedSource
    m.subtitlePicker.selectedSubtitleIndex = m.subtitleIndex
    m.subtitlePicker.subtitleDelaySeconds = m.subtitleDelaySeconds
    m.subtitlePicker.subtitleDelayEnabled = SubtitleDelayAdjustable()
    if m.audioTracksForPlay and m.video <> invalid and m.video.HasField("availableAudioTracks") and m.video.availableAudioTracks <> invalid
        m.subtitlePicker.audioTracks = m.video.availableAudioTracks
    else
        m.subtitlePicker.audioTracks = []
    end if
    m.subtitlePicker.selectedAudioTrack = CurrentAudioTrack()
end sub

sub onAudioTracksChanged()
    ' From here on the field describes THIS play.
    m.audioTracksForPlay = true
    m.audioTrackOptions = BuildAudioTrackOptions()
    ConfigurePlaybackControls()
    if m.subtitlePickerOpen and m.subtitlePicker <> invalid
        if m.video <> invalid and m.video.HasField("availableAudioTracks")
            m.subtitlePicker.audioTracks = m.video.availableAudioTracks
        end if
        m.subtitlePicker.selectedAudioTrack = CurrentAudioTrack()
    end if
end sub

sub onAudioTrackChanged()
    if m.subtitlePickerOpen and m.subtitlePicker <> invalid
        m.subtitlePicker.selectedAudioTrack = CurrentAudioTrack()
    end if
end sub

sub onAvailableSubtitleTracksChanged()
    m.subtitlePickerTracks = BuildSubtitlePickerTracks()
    ConfigurePlaybackControls()
    ApplyAutoSubtitleSelection()
    if m.subtitlePickerOpen and m.subtitlePicker <> invalid
        m.subtitlePicker.subtitleTracks = m.subtitlePickerTracks
    end if
end sub

function RawSubtitleUrl(track as object) as string
    if track = invalid then return ""
    if track.DoesExist("url") then
        url = SubtitleTextValue(track.url)
        if url <> "" then return url
    end if
    if track.DoesExist("downloadUrl") then return SubtitleTextValue(track.downloadUrl)
    return ""
end function

function NativeSubtitleTrackName(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("TrackName"))
end function

function NativeSubtitleTrackLanguage(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("language"))
end function

function NativeSubtitleTrackDescription(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("Description"))
end function

function IsAddonSubtitleTrackName(trackName as string) as boolean
    if trackName = "" or m.subtitleTracks = invalid then return false
    needle = LCase(SubtitleTextValue(trackName).Trim())
    if needle = "" then return false
    for each track in m.subtitleTracks
        url = LCase(RawSubtitleUrl(track).Trim())
        if url <> "" and url = needle then return true
        if track <> invalid and Type(track) = "roAssociativeArray"
            downloadUrl = ""
            if track.DoesExist("downloadUrl") then downloadUrl = LCase(SubtitleTextValue(track.downloadUrl).Trim())
            if downloadUrl <> "" and downloadUrl = needle then return true
        end if
    end for
    return false
end function

' Roku exposes the stream's embedded tracks through availableSubtitleTracks;
' our add-on URLs are also mirrored there after pre-play setup. Exclude those
' URL matches from the embedded section, then append all add-on candidates.
function BuildSubtitlePickerTracks() as object
    addonUrls = {}
    addons = []
    if m.subtitleTracks <> invalid
        for i = 0 to m.subtitleTracks.Count() - 1
            track = m.subtitleTracks[i]
            trackName = RawSubtitleUrl(track)
            if trackName <> ""
                addonUrls[LCase(trackName.Trim())] = true
                langCode = ""
                langName = ""
                label = ""
                if track <> invalid and Type(track) = "roAssociativeArray"
                    if track.DoesExist("lang") then langCode = SubtitleTextValue(track.lang)
                    if track.DoesExist("langName") then langName = SubtitleTextValue(track.langName)
                    if track.DoesExist("label") then label = SubtitleTextValue(track.label)
                    if track.DoesExist("downloadUrl")
                        dl = LCase(SubtitleTextValue(track.downloadUrl).Trim())
                        if dl <> "" then addonUrls[dl] = true
                    end if
                end if
                addons.Push({
                    source: "addon"
                    trackName: trackName
                    lang: langCode
                    langName: langName
                    label: label
                    rawIndex: i
                })
            end if
        end for
    end if

    embedded = []
    if m.video <> invalid and m.video.HasField("availableSubtitleTracks")
        available = m.video.availableSubtitleTracks
        if available <> invalid and Type(available) = "roArray"
            for each track in available
                trackName = NativeSubtitleTrackName(track)
                if trackName <> ""
                    normalized = LCase(trackName.Trim())
                    if addonUrls.DoesExist(normalized) then continue for
                    if IsAddonSubtitleTrackName(trackName) then continue for
                    embedded.Push({
                        source: "embedded"
                        trackName: trackName
                        lang: NativeSubtitleTrackLanguage(track)
                        langName: NativeSubtitleTrackDescription(track)
                        label: NativeSubtitleTrackDescription(track)
                        rawIndex: -1
                    })
                end if
            end for
        end if
    end if

    result = []
    for each track in embedded
        result.Push(track)
    end for
    for each track in addons
        result.Push(track)
    end for
    return result
end function

function SubtitleLanguageUsesArabicFont(key as string) as boolean
    return key = "ara" or key = "fas" or key = "urd" or key = "pus" or key = "kur" or key = "snd" or key = "uig"
end function

function SubtitlePickerTrackIsSelected(option as object) as boolean
    if option = invalid then return false
    if option.trackName = m.subtitlePickerSelectedTrackName then return true
    current = CurrentSubtitleTrack()
    if current <> "" and option.trackName = current then return true
    if current = "" and option.source = "addon" and option.rawIndex = m.subtitleIndex then return true
    return false
end function

function AudioTrackIdentifier(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("Track"))
end function

function CurrentAudioTrack() as string
    if m.video = invalid then return ""
    ' currentAudioTrack is what is actually playing (including Roku auto-selection).
    ' audioTrack is only the user-selected track and may be empty when auto-selected.
    if m.video.HasField("currentAudioTrack")
        track = m.video.currentAudioTrack
        if track <> invalid and track.ToStr() <> "" then return track.ToStr()
    end if
    if m.video.HasField("audioTrack")
        track = m.video.audioTrack
        if track <> invalid then return track.ToStr()
    end if
    return ""
end function

function AudioTrackDisplayLabel(track as object) as string
    language = AudioTrackLanguageCode(track)
    if language = "" then return Lang("player", "subtitlePickerUnknownLanguage")
    info = SubtitleLanguageInfo({ lang: language })
    if info.label <> invalid and info.label <> "" then return info.label
    return Lang("player", "subtitlePickerUnknownLanguage")
end function

function AudioTrackLanguageCode(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("language"))
end function

function BuildAudioTrackOptions() as object
    options = []
    if m.video = invalid or not m.video.HasField("availableAudioTracks") then return options
    tracks = m.video.availableAudioTracks
    if tracks = invalid or Type(tracks) <> "roArray" then return options
    for i = 0 to tracks.Count() - 1
        track = tracks[i]
        identifier = AudioTrackIdentifier(track)
        if identifier <> ""
            langCode = AudioTrackLanguageCode(track)
            langInfo = SubtitleLanguageInfo({ lang: langCode })
            useArabicFont = SubtitleLanguageUsesArabicFont(langInfo.key)
            options.Push({ track: identifier, label: AudioTrackDisplayLabel(track), languageKey: langInfo.key, arabicFont: useArabicFont })
        end if
    end for
    return options
end function

' Separate language lists for embedded and add-on tracks. Each list collapses
' region variants into one base language, while Off remains its own left option.
function RebuildSubtitleLanguageGroups() as object
    embedded = []
    addons = []
    embeddedByKey = {}
    addonByKey = {}
    if m.subtitlePickerTracks = invalid then return { embedded: embedded, addon: addons }

    for i = 0 to m.subtitlePickerTracks.Count() - 1
        track = m.subtitlePickerTracks[i]
        if track <> invalid and track.trackName <> ""
            info = SubtitleLanguageGroupInfo({ lang: track.lang, langName: track.langName })
            key = info.key
            if key = "" then key = "unknown"
            groups = addons
            byKey = addonByKey
            if track.source = "embedded"
                groups = embedded
                byKey = embeddedByKey
            end if
            group = invalid
            if byKey.DoesExist(key) then group = byKey[key]
            if group = invalid
                group = { key: key, label: info.label, indexes: [] }
                byKey[key] = group
                groups.Push(group)
            end if
            group.indexes.Push(i)
        end if
    end for
    return { embedded: embedded, addon: addons }
end function


function PreferredSubtitleLangKey(preferredLang as dynamic) as string
    if preferredLang = invalid then return ""
    value = SubtitleTextValue(preferredLang)
    if value = "" then return ""
    info = SubtitleLanguageGroupInfo({ lang: value })
    if info = invalid or not info.DoesExist("key") then return ""
    key = LCase(SubtitleTextValue(info.key))
    if key = "" or key = "unknown" then return ""
    return key
end function

function FindPreferredEmbeddedSubtitleTrack(preferredKey as string) as string
    if preferredKey = "" then return ""
    if m.video = invalid or not m.video.HasField("availableSubtitleTracks") then return ""
    available = m.video.availableSubtitleTracks
    if available = invalid or Type(available) <> "roArray" then return ""
    for each track in available
        trackName = NativeSubtitleTrackName(track)
        if trackName = "" then continue for
        if IsAddonSubtitleTrackName(trackName) then continue for
        langCode = NativeSubtitleTrackLanguage(track)
        trackKey = PreferredSubtitleLangKey(langCode)
        if trackKey = "" and track <> invalid and Type(track) = "roAssociativeArray"
            ' Fallback to description/language label when language code is missing.
            trackKey = PreferredSubtitleLangKey(NativeSubtitleTrackDescription(track))
        end if
        if trackKey = preferredKey then return trackName
    end for
    return ""
end function

function FindPreferredAddonSubtitleIndex(preferredKey as string) as integer
    if preferredKey = "" then return -1
    if m.subtitleTracks = invalid or Type(m.subtitleTracks) <> "roArray" then return -1
    for i = 0 to m.subtitleTracks.Count() - 1
        track = m.subtitleTracks[i]
        trackKey = ""
        if track <> invalid and Type(track) = "roAssociativeArray"
            trackKey = PreferredSubtitleLangKey(track.LookupCI("lang"))
            if trackKey = "" then trackKey = PreferredSubtitleLangKey(track.LookupCI("langName"))
        end if
        if trackKey = preferredKey then return i
    end for
    return -1
end function

sub ApplySubtitleSelection(selection as object, auto as boolean)
    if selection = invalid then selection = { source: "off", trackName: "", addonIndex: -1 }
    source = "off"
    if selection.DoesExist("source") and selection.source <> invalid then source = LCase(selection.source.ToStr())
    trackName = ""
    if selection.DoesExist("trackName") and selection.trackName <> invalid then trackName = selection.trackName.ToStr()
    addonIndex = -1
    if selection.DoesExist("addonIndex") and selection.addonIndex <> invalid then addonIndex = Int(selection.addonIndex)

    if source = "embedded" and trackName <> ""
        if m.subtitlePickerSelectedSource = "embedded" and m.subtitlePickerSelectedTrackName = trackName
            return
        end if
        m.subtitleIndex = -1
        m.subtitlePickerSelectedSource = "embedded"
        m.subtitlePickerSelectedTrackName = trackName
        m.subtitleDelaySeconds = 0.0
        SelectSubtitleTrack(trackName)
        SetCaptionMode("On")
        LoadSubtitleCues("")
        HideCustomSubtitles()
        UpdateCaptionFontForSubtitle()
        SyncSubtitlePickerDelay()
        return
    end if

    if source = "addon" and addonIndex >= 0 and m.subtitleTracks <> invalid and addonIndex < m.subtitleTracks.Count()
        addonTrack = m.subtitleTracks[addonIndex]
        addonUrl = RawSubtitleUrl(addonTrack)
        if addonUrl <> "" and trackName = "" then trackName = addonUrl
        if addonUrl <> ""
            if m.subtitlePickerSelectedSource = "addon" and m.subtitleIndex = addonIndex and m.subtitlePickerSelectedTrackName = addonUrl
                return
            end if
            m.subtitleIndex = addonIndex
            m.subtitlePickerSelectedSource = "addon"
            m.subtitlePickerSelectedTrackName = addonUrl
            m.subtitleDelaySeconds = 0.0
            ClearSubtitleTrack()
            SetCaptionMode("off")
            LoadSubtitleCues(addonUrl)
            UpdateCaptionFontForSubtitle()
            SyncSubtitlePickerDelay()
            return
        end if
    end if

    if m.subtitlePickerSelectedSource = "off" and m.subtitleIndex < 0 and m.subtitlePickerSelectedTrackName = ""
        return
    end if
    m.subtitleIndex = -1
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    m.subtitleDelaySeconds = 0.0
    ClearSubtitleTrack()
    SetCaptionMode("off")
    LoadSubtitleCues("")
    HideCustomSubtitles()
    UpdateCaptionFontForSubtitle()
    SyncSubtitlePickerDelay()
end sub

sub ApplyAutoSubtitleSelection()
    if not m.subtitleSession.CanAutoSelectSubtitles() then return
    m.subtitleApplyingAuto = true

    addonTracks = m.subtitleTracks
    if addonTracks = invalid then addonTracks = []
    availableSubtitleTracks = []
    if m.video <> invalid and m.video.HasField("availableSubtitleTracks") and m.video.availableSubtitleTracks <> invalid
        availableSubtitleTracks = m.video.availableSubtitleTracks
    end if
    isAddonUrl = {}
    for each track in addonTracks
        url = RawSubtitleUrl(track)
        if url <> "" then isAddonUrl[LCase(url.Trim())] = true
    end for

    selection = m.subtitleSession.ResolveAutoSelection(PreferredSubtitleLanguage(), addonTracks, availableSubtitleTracks, isAddonUrl)
    ApplySubtitleSelection(selection, true)
    m.subtitleApplyingAuto = false
end sub


sub OpenSubtitlePicker(entryButton = 1 as integer)
    if m.video = invalid or m.subtitlePicker = invalid
        return
    end if
    if m.subtitlePickerOpen then return
    m.subtitlePickerReturnButtonIndex = entryButton
    m.subtitlePickerTracks = BuildSubtitlePickerTracks()

    audioTracks = []
    if m.audioTracksForPlay and m.video.HasField("availableAudioTracks") and m.video.availableAudioTracks <> invalid
        audioTracks = m.video.availableAudioTracks
    end if

    hasSubs = m.subtitlePickerTracks.Count() > 0
    hasAudio = audioTracks.Count() > 1
    if not hasSubs and not hasAudio
        Notify(Lang("player", "subtitlePickerNoTracks"))
        if m.playbackControls <> invalid then m.playbackControls.callFunc("ShowActions", entryButton)
        return
    end if

    m.subtitlePickerOpen = true
    UpdateSubtitleOverlayPosition()
    if m.video.HasField("enableUI")
        m.subtitlePickerPreviousEnableUi = m.video.enableUI
        m.video.enableUI = false
        m.subtitlePickerUiSuppressed = true
    end if

    m.subtitlePicker.subtitleTracks = m.subtitlePickerTracks
    m.subtitlePicker.audioTracks = audioTracks
    m.subtitlePicker.selectedSubtitleTrackName = m.subtitlePickerSelectedTrackName
    m.subtitlePicker.selectedSubtitleSource = m.subtitlePickerSelectedSource
    m.subtitlePicker.selectedSubtitleIndex = m.subtitleIndex
    m.subtitlePicker.selectedAudioTrack = CurrentAudioTrack()
    m.subtitlePicker.subtitleDelaySeconds = m.subtitleDelaySeconds
    m.subtitlePicker.subtitleDelayEnabled = SubtitleDelayAdjustable()
    if entryButton = 2
        m.subtitlePicker.mode = "audio"
    else
        m.subtitlePicker.mode = "subtitles"
    end if
    m.subtitlePicker.open = true
end sub

sub CloseSubtitlePicker()
    wasOpen = m.subtitlePickerOpen
    m.subtitlePickerOpen = false
    UpdateSubtitleOverlayPosition()
    if m.subtitlePicker <> invalid then m.subtitlePicker.open = false
    if m.video = invalid then return
    if m.subtitlePickerUiSuppressed and m.video.HasField("enableUI")
        m.video.enableUI = m.subtitlePickerPreviousEnableUi
        m.subtitlePickerUiSuppressed = false
    end if
    if wasOpen and m.playbackControls <> invalid
        m.playbackControls.callFunc("ShowActions", m.subtitlePickerReturnButtonIndex)
    else if wasOpen
        m.top.SetFocus(true)
    end if
end sub

sub onSubtitlePickerCloseRequested()
    CloseSubtitlePicker()
end sub

sub onSubtitlePickerPreviewTrack()
    option = m.subtitlePicker.previewTrack
    if option = invalid then return
    m.subtitleSession.MarkSubtitleUserSelected()
    previousSource = m.subtitlePickerSelectedSource
    previousTrackName = m.subtitlePickerSelectedTrackName
    previousIndex = m.subtitleIndex
    m.subtitlePickerSelectedTrackName = option.trackName
    m.subtitlePickerSelectedSource = option.source
    trackChanged = (previousSource <> option.source or previousTrackName <> option.trackName or previousIndex <> option.rawIndex)
    if trackChanged then m.subtitleDelaySeconds = 0.0
    if option.source = "embedded"
        m.subtitleIndex = -1
        SelectSubtitleTrack(option.trackName)
        SetCaptionMode("On")
        LoadSubtitleCues("")
        HideCustomSubtitles()
    else
        m.subtitleIndex = option.rawIndex
        ClearSubtitleTrack()
        SetCaptionMode("off")
        LoadSubtitleCues(option.trackName)
    end if
    UpdateCaptionFontForSubtitle()
    SyncSubtitlePickerDelay()
end sub

sub onSubtitlePickerCommitTrack()
    onSubtitlePickerPreviewTrack()
    CloseSubtitlePicker()
end sub

sub onSubtitlePickerCommitAudio()
    option = m.subtitlePicker.commitAudio
    if option = invalid or m.video = invalid or not m.video.HasField("audioTrack") then return
    if option.track <> "" and option.track <> CurrentAudioTrack() then m.video.audioTrack = option.track
    CloseSubtitlePicker()
end sub

sub onSubtitlePickerDisableSubtitles()
    DisableSubtitlePickerSelection()
    CloseSubtitlePicker()
end sub

sub onSubtitlePickerDelayChanged()
    if m.subtitlePicker = invalid then return
    SetSubtitleDelay(m.subtitlePicker.delayChanged, false)
end sub


sub DisableSubtitlePickerSelection()
    m.subtitleSession.MarkSubtitleUserSelected()
    m.subtitleIndex = -1
    m.subtitlePickerSelectedSource = "off"
    m.subtitlePickerSelectedTrackName = ""
    m.subtitleDelaySeconds = 0.0
    SetCaptionMode("off")
    ClearSubtitleTrack()
    LoadSubtitleCues("")
    UpdateCaptionFontForSubtitle()
    SyncSubtitlePickerDelay()
end sub

' The content node currently driving the player, or invalid before StartPlayback.
function CurrentContent() as object
    if m.video <> invalid then return m.video.content
    return invalid
end function

' The per-video caption switch. This is the Video node's globalCaptionMode
' ("On"/"Off"); Roku expects apps to write it whenever captions are toggled, so
' the chosen state applies even when the device-level caption setting says the
' opposite.
sub SetCaptionMode(mode as string)
    if m.video = invalid then return
    if not m.video.HasField("globalCaptionMode") then return
    value = "Off"
    if LCase(mode) = "on" then value = "On"
    currentMode = ""
    if m.video.globalCaptionMode <> invalid then currentMode = m.video.globalCaptionMode.ToStr()
    if currentMode = value then return
    m.video.globalCaptionMode = value
end sub

' Live-node track switch for lists applied after playback has begun:
' Video.subtitleTrack is the documented write field that re-selects a track on
' the fly. Before play the ContentNode carries the tracks, so this is a no-op
' there.
sub SelectSubtitleTrack(trackName as string)
    if m.video = invalid then return
    if not m.video.HasField("subtitleTrack") then return
    if trackName = "" then return
    currentTrack = ""
    if m.video.subtitleTrack <> invalid then currentTrack = m.video.subtitleTrack.ToStr()
    if currentTrack = trackName then return
    m.video.subtitleTrack = trackName
end sub

function TrackDisplayName(track as object) as string
    if track <> invalid
        if track.langName <> invalid and track.langName.Trim() <> "" then return track.langName.Trim()
        if track.lang <> invalid and track.lang.Trim() <> "" then return track.lang.Trim()
    end if
    return Lang("player", "captionsFallback")
end function

' Preferred subtitle language from Roku system settings. Prefer the caption
' language setting (the user's explicit subtitle preference), then fall back to
' the device UI locale. Normalization/matching is handled by SubtitleLanguages.
function PreferredSubtitleLanguage() as string
    device = CreateObject("roDeviceInfo")
    if device = invalid then return ""
    preferred = ""
    try
        captionLang = device.GetPreferredCaptionLanguage()
        if captionLang <> invalid then preferred = captionLang.ToStr().Trim()
    catch e
        preferred = ""
    end try
    if preferred <> "" then return preferred
    locale = ""
    try
        currentLocale = device.GetCurrentLocale()
        if currentLocale <> invalid then locale = currentLocale.ToStr().Trim()
    catch e
        locale = ""
    end try
    return locale
end function

sub CustomizeVideoNode()
    if m.video = invalid then return

    ' All transport affordances are app-owned now. Keep Video's decoder, stream,
    ' captions and Options exception, but opt out of its duplicate UI.
    if m.video.HasField("enableUI") then m.video.enableUI = false

    ' The renderer follows video.position instead of running its own clock, so
    ' it needs position notifications faster than the 0.5s Video default. 0.25s
    ' is also the granularity the eventual sync controls will use.
    if m.video.HasField("notificationInterval") then m.video.notificationInterval = 0.25

    ' Refresh custom action availability before the trickPlayBar early return:
    ' a firmware without that decorative field must still expose our controls.
    ConfigurePlaybackControls()

    ' trickPlayBar is a member READ, and a read of a member the running Roku OS
    ' does not have THROWS — where a set of a missing member (see
    ' enablePositionTracking in StartPlayback) only warns and is discarded. The
    ' throw used to land here, inside CreateVideo, which runs BEFORE
    ' m.video.content is assigned: the player was therefore never handed a URL
    ' at all. What that looks like from the room is the resolve logo pulse ending
    ' on schedule and then nothing playing, with no message, because nothing
    ' failed that anything was watching — the buffer indicator is hidden by the
    ' "finished"/"stopped" state handler, and direct streams and torrents fail
    ' identically because neither ever reached the player.
    '
    ' Guarded the way globalCaptionMode already is below, and additionally
    ' wrapped, because a trick-play bar tint is decoration and decoration is not
    ' allowed to be the reason a video does not start. On a Roku OS that does have
    ' trickPlayBar this changes nothing.
    if not m.video.HasField("trickPlayBar") then return
    try
        m.video.trickPlayBar.filledBarBlendColor = Theme().accent
    catch e
        ' Decoration only. A tint this firmware will not take is not a reason to
        ' refuse playback.
    end try
end sub

' Roku's buffering feedback is spread across internal SceneGraph nodes. The
' app-owned logo reveal is the branded buffering indicator when available:
'
'   - retrievingBar (documented READ_WRITE field, an internal ProgressBar): the
'     bottom bar shown while the stream first loads.
'   - bufferingBar (documented READ_WRITE field, an internal ProgressBar): the
'     bottom bar + percentage shown on a re-buffer.
'
' The Video node is declared in XML so Roku owns its native UI lifecycle. The
' screen is a static child reused across plays, so the node outlives a pop and is
' re-armed here on every play.
sub CreateVideo()
    if m.video = invalid then return
    m.video.visible = true
    CustomizeVideoNode()
end sub

' The resolved URL and request headers are the stream-specific data handed to the
' Video node: apply headers, build the content (title, resume offset, resolved
' stream format), then play. Captions do not arrive mid-play: whatever the drain
' has delivered rides the content pre-play, and a result that lands after
' `control = "play"` is dropped rather than written (see onSubtitleResult).
'
' The format is resolved by PlaybackStore and rides the resolve result, the same
' one path a direct URL and a torrent take. It must not be re-sniffed here: Roku
' defaults an unset streamFormat to MP4, so an MKV or an HLS manifest handed over
' with nothing declared buffers and then errors.
sub StartPlayback(url as string, streamFormat = "" as string, requestHeaders = invalid as dynamic)
    m.playArmed = false
    CreateVideo()
    m.playbackHeaders = requestHeaders
    ApplyPlaybackHeaders(requestHeaders)
    ResetRecovery()
    if m.stallWatch <> invalid
        m.stallWatch.control = "stop"
        m.stallWatch.control = "start"
    end if

    content = CreateObject("roSGNode", "ContentNode")
    content.url = url
    params = m.playParams
    title = params.name
    if title = invalid then title = ""
    content.title = title
    startOffset = 0
    if params.position <> invalid and params.position > 0 then startOffset = params.position
    if startOffset > 0 then content.playStart = startOffset
    if streamFormat <> "" then content.streamFormat = streamFormat

    ' Guarded for the same reason trickPlayBar is, and because the warning this
    ' used to print on every single play ("Tried to set nonexistent field
    ' enablepositiontracking") was the loudest thing in the console and buried
    ' anything real. A set of a missing field is discarded, so losing it costs
    ' nothing; position still reads back, it just is not tracked by the node.
    if m.video.HasField("enablePositionTracking") then m.video.enablePositionTracking = true
    ApplySubtitleIndex(content)
    m.video.content = content
    m.top.SetFocus(true)

    ' Play is asked for on the NEXT tick, not this one. Handing the node its
    ' content and its control in the same tick lets it act on `control` before it
    ' has taken the content in, and the symptom of that is precisely the one
    ' being chased: the buffer indicator comes up, the node goes straight to a
    ' terminal state, and nothing plays with no error anywhere to find. A
    ' one-shot timer is a guaranteed tick boundary. m.playArmed makes it at most
    ' one kick per StartPlayback, and disarms a kick still in flight when a new
    ' play starts before it lands.
    ' Armed through `control`, not Start()/Stop(): an roSGNode Timer has no such
    ' methods and calling one is a runtime &hf4 "Member function not found",
    ' which is what the first version of this did — thrown inside StartPlayback,
    ' so the player died on the one function that must never throw.
    m.playArmed = true
    m.subtitleHoldTicks = 0
    if m.playTimer <> invalid
        m.playTimer.control = "stop"
        m.playTimer.control = "start"
    else
        m.playArmed = false
        ' No tick boundary available, so there is nothing to wait across and
        ' nothing to hold: play now. The flag is still set, because the rule the
        ' hold enforces — never write a track array onto a playing node — has to
        ' hold on this path too.
        m.playStarted = true
        StopPreVideoPulse()
        m.video.control = "play"
    end if
end sub

' Replace the Video node's request headers for every play. SetHeaders is on the
' node's ifHttpAgent interface and applies to the native player's URL requests;
' replacing with an empty map also prevents one stream's headers leaking into
' the next. A header API failure must not prevent ordinary direct playback.
sub ApplyPlaybackHeaders(requestHeaders as dynamic)
    if m.video = invalid then return
    if requestHeaders = invalid then requestHeaders = {}
    if Type(requestHeaders) <> "roAssociativeArray" then requestHeaders = {}

    try
        applied = m.video.SetHeaders(requestHeaders)
        if applied <> true
            print "[video] SetHeaders returned false; continuing with " ; requestHeaders.Count() ; " add-on header(s)"
        else if requestHeaders.Count() > 0
            print "[video] applied " ; requestHeaders.Count() ; " add-on playback header(s)"
        end if
    catch e
        print "[video] SetHeaders failed (continuing without add-on headers): " ; e.message
    end try
end sub

' Tracking add-ons (Trakt and friends) declare the "player" resource and
' receive the user's playback activity as GET events; the response body is
' ignored. Deliver off the UI thread so a dead tracking service can never
' affect playback.
'
' The event is skipped when nothing meaningful changed: the Video state
' observer can fire the same state twice, and a seek re-sends the current
' state explicitly with force = true.
sub DispatchPlayerEvent(action as string, force = false as boolean)
    if action = "" then return
    if m.stores = invalid or m.playParams = invalid then return
    videoId = PlayParamText("videoId")
    if videoId = "" then return
    contentType = PlayContentType()

    positionMs = Int(CurrentVideoPosition() * 1000)
    if positionMs < 0 then positionMs = 0
    durationMs = 0
    if m.video <> invalid and m.video.duration <> invalid then durationMs = Int(m.video.duration * 1000)
    if durationMs < 0 then durationMs = 0

    if not force and action = m.lastTrackingAction and Abs(positionMs - m.lastTrackingTimeMs) < 1000 then return
    m.lastTrackingAction = action
    m.lastTrackingTimeMs = positionMs

    EnqueueTrackingUrls("player", contentType, videoId, action, positionMs, durationMs, "")
end sub

' A library event for the item being played (a watched/unwatched flip, for
' instance). Stremio sends these to tracking add-ons when the library item's
' watched state changes; the id is the meta id and videoId names the video.
sub DispatchLibraryEvent(action as string, videoId as string)
    if action = "" then return
    if m.stores = invalid or m.playParams = invalid then return
    metaId = PlayParamText("metaId")
    if metaId = "" then return
    EnqueueTrackingUrls("library", PlayContentType(), metaId, action, 0, 0, videoId)
end sub

function PlayParamText(name as string) as string
    if m.playParams = invalid then return ""
    value = invalid
    if name = "videoId" then value = m.playParams.videoId
    if name = "metaId" then value = m.playParams.metaId
    if name = "metaType" then value = m.playParams.metaType
    if value = invalid then return ""
    return value.ToStr().Trim()
end function

function PlayContentType() as string
    contentType = PlayParamText("metaType")
    if contentType <> "" then return contentType
    return "movie"
end function

' Ask every installed add-on that declares `resource` for this item, exactly
' like Stremio's AggrRequest::AllOfResource(path).plan(addons).
sub EnqueueTrackingUrls(resource as string, contentType as string, resourceId as string, action as string, positionMs as integer, durationMs as integer, videoId as string)
    addons = m.stores.addons.callFunc("AddonsGetAll")
    if addons = invalid then return
    for each addon in addons
        address = ""
        if addon.address <> invalid then address = addon.address.ToStr()
        if address = "" then continue for
        if not m.stores.addons.callFunc("AddonsSupportsResource", addon.resources, addon.types, addon.idPrefixes, resource, contentType, resourceId) then continue for
        url = ""
        if resource = "player"
            url = TrackingPlayerUrl(address, contentType, resourceId, action, positionMs, durationMs)
        else
            url = TrackingLibraryUrl(address, contentType, resourceId, action, videoId)
        end if
        if url <> "" then m.trackingQueue.Push(url)
    end for
    PumpTrackingEvents()
end sub

sub PumpTrackingEvents()
    if m.trackingTask <> invalid then return
    if m.trackingQueue = invalid or m.trackingQueue.Count() = 0 then return
    urls = m.trackingQueue
    m.trackingQueue = []
    try
        m.trackingTask = AsyncTask_Launch(m.top, "TrackingEventTask", "onTrackingEventResult", { urls: urls }, "trackingEventTask")
    catch e
        print "[tracking] launch failed: " ; e.message
        m.trackingTask = invalid
    end try
end sub

sub onTrackingEventResult()
    task = m.trackingTask
    m.trackingTask = invalid
    if task <> invalid then AsyncTask_Reap(task, m.top, false)
    PumpTrackingEvents()
end sub

' The deferred half of StartPlayback, and where playback waits for captions.
'
' The hold: while this play's subtitle drain can still deliver, the kick re-arms
' itself instead of playing, so the tracks land on the ContentNode pre-play (the
' reliable path) rather than onto a node the pump is already reading. The pulse
' beats through the hold — nothing else on screen says the app is still working —
' and the budget is what ends it if the drain never does.
'
' The budget is spent or the drain drained: either way this ends with exactly
' one `control = "play"`. A spent budget releases playback but does NOT cancel
' the drain: providers may still respond and their tracks are merged for the
' subtitle picker, but onSubtitleResult will not write SubtitleTracks onto a
' playing Video node mid-play.
sub onPlayKickFire()
    if not m.playArmed then return
    m.playArmed = false
    if m.video = invalid then return
    if SubtitlesStillDraining() and m.subtitleHoldTicks < m.subtitleHoldMaxTicks
        m.playArmed = true
        m.subtitleHoldTicks = m.subtitleHoldTicks + 1
        ' The pulse is already beating and simply keeps beating through the hold
        ' — the hold is pre-video work like the resolve is, so it neither starts
        ' nor stops the indicator. See the pulse's charter (StartPreVideoPulse).
        if m.playTimer <> invalid
            m.playTimer.control = "stop"
            m.playTimer.control = "start"
            return
        end if
        ' No timer, no way to wait for it: fall through and play.
    else if m.subtitleHoldTicks >= m.subtitleHoldMaxTicks and SubtitlesStillDraining()
        print "[subs] subtitle hold budget spent; starting playback and continuing drain for picker"
    end if
    m.playStarted = true
    StopPreVideoPulse()
    m.video.control = "play"
end sub

' True while this play's caption drain can still contribute: a provider is in
' flight, or candidates are still queued. A play with no subtitle providers at
' all (a live channel, or a registry with no subtitle add-on) answers false
' immediately, so playback never waits on behalf of nothing.
function SubtitlesStillDraining() as boolean
    if m.subtitleTask <> invalid then return true
    return MoreSubtitleCandidates()
end function

' The stream format is resolved by PlaybackStore.ResolvePlayback, not sniffed
' here — see StartPlayback for why an unset format is not a safe default.

' Surface playback state on the status line for the grab-before-video resolve
' phase and for failures: a broken stream is a message, not a silent black frame.
sub onVideoStateChanged()
    if m.video = invalid then return
    state = m.video.state
    if state = invalid then return
    if m.playbackControls <> invalid then m.playbackControls.videoPlaying = (state = "playing")
    ' Tracking add-ons hear start/pause; stop is sent on exit, and only when
    ' the video did not end on its own (Stremio's playback_started && !ended).
    if state = "finished" then m.trackingEnded = true
    trackingAction = TrackingActionForVideoState(state)
    if trackingAction <> "" then DispatchPlayerEvent(trackingAction)
    ' A picker left over from a paused play must not outlive that play. Closing
    ' it here prevents a focused invisible Group from leaking into the next play.
    if state = "error" or state = "finished" or state = "stopped" then CloseSubtitlePicker()
    if state = "playing"
        hadPlayed = m.hasPlayed
        m.hasPlayed = true
        m.status.text = ""
        HideBuffering()
        if not hadPlayed then RenderSubtitleAt(CurrentVideoPosition())
        UpdateTorrentStatsVisibility()
    else if state = "error" and m.hasPlayed = true and not NotPlayableOnDevice() and m.recoverCount < STALL_MAX_RECOVERIES()
        ' Mid-play failure of a stream that was already playing: almost always
        ' the connection to the host dropping. Reopen at the last good position
        ' instead of leaving a dead player on screen.
        LogVideoError()
        TryRecover("error")
    else if state = "finished" and EndedEarly()
        ' The host closed the connection and the platform read that as the end
        ' of the file. Treat it like a drop, not a real ending.
        TryRecover("early-finish")
    else if state = "error"
        ' Show the platform's error code on the status line; the diagnosis itself
        ' (category/errcode/dbgmsg) is printed by LogVideoError below. The status
        ' line alone cannot tell a network drop from a format the device refuses,
        ' but a capability verdict (unsupported container/codec on THIS box) gets
        ' its own wording so it is not blamed on the network.
        code = 0
        if m.video.HasField("errorCode") and m.video.errorCode <> invalid then code = m.video.errorCode
        if NotPlayableOnDevice() then
            message = Lang("player", "notPlayable")
        else
            message = Lang("player", "playbackFailed")
        end if
        if code <> 0 then message = Fill(Lang("player", "playbackFailedCode"), { message: message, code: Str(code).Trim() })
        m.status.text = message
        HideBuffering()
        HideCustomSubtitles()
        LogVideoError()
    else if state = "buffering"
        ' The platform's own buffering UI (wheel + bars) is suppressed in favor of
        ' the app-owned reveal/status, so the pre-video indicators yield together:
        ' pulse freezes into the reveal pose, the "Loading subtitles x/n" line
        ' goes, and native wheel/bars come down so only app buffering feedback remains.
        ' By the time a play can reach buffering, the drain is over or has been
        ' reaped — nothing is still being waited on.
        StopPreVideoPulse()
        m.status.text = ""
        if m.playbackControls <> invalid and m.playbackControls.active
            m.playbackControls.callFunc("HideControls")
            m.top.SetFocus(true)
        end if
        if HasLogo()
            m.bufferingGroup.visible = true
        else
            m.status.text = ""
            if m.noLogoBufferingGroup <> invalid then m.noLogoBufferingGroup.visible = true
            if m.noLogoSpinnerAnim <> invalid then m.noLogoSpinnerAnim.control = "start"
            if m.noLogoBufferPercent <> invalid then m.noLogoBufferPercent.text = "0%"
        end if
    else if state = "paused"
        PublishWatchState()
        if m.subtitlePickerOpen <> true and m.playbackControls <> invalid and not m.playbackControls.active
            m.playbackControls.callFunc("ShowProgress")
        end if
    else if state = "finished" or state = "stopped"
        HideBuffering()
        HideCustomSubtitles()
    end if
    if state = "error" or state = "finished" or state = "stopped"
        HideBuffering()
        if m.playbackControls <> invalid then m.playbackControls.callFunc("HideControls")
        m.top.SetFocus(true)
    end if
end sub

' True when the failure is this device's capability, not the network: the
' platform reports an unsupported container/codec as errorCode -5 ("unknown or
' unsupported media format") and — on the OS versions that phrase it — names it
' "no playable tracks". Either signature means no stream of this type will ever
' start on this box, so the status line says that instead of blaming the
' connection.
function NotPlayableOnDevice() as boolean
    if m.video = invalid then return false
    if m.video.HasField("errorCode") and m.video.errorCode <> invalid and m.video.errorCode = -5 then return true
    text = ""
    if m.video.HasField("errorStr") and m.video.errorStr <> invalid then text = m.video.errorStr
    if m.video.HasField("errorInfo") and m.video.errorInfo <> invalid and m.video.errorInfo.dbgmsg <> invalid then
        text = text + " " + m.video.errorInfo.dbgmsg
    end if
    if text.InStr("no playable tracks") > 0 or text.InStr("not supported") > 0 then return true
    return false
end function

' Print the platform's real verdict for a playback failure. The status line is
' one sentence for every cause — a bad container, a dropped connection, a DRM
' refusal — so a report of "it will not play" otherwise arrives with nothing to
' act on. The Video node carries the diagnosis: errorCode (-5 unknown or
' unsupported media format, -1 network, -2 timeout, -6 DRM), errorStr
' (category/errcode/source) and errorInfo (category/errcode/dbgmsg). Every read
' is guarded because a missing field on a node throws, and this is the one path
' that must not itself fail.
sub LogVideoError()
    if m.video = invalid then return
    code = 0
    if m.video.HasField("errorCode") then code = m.video.errorCode
    message = ""
    if m.video.HasField("errorMsg") then message = m.video.errorMsg
    detail = ""
    if m.video.HasField("errorStr") then detail = m.video.errorStr
    print "[video] error code=" ; code ; " msg=[" ; message ; "] str=[" ; detail ; "]"
    if m.video.HasField("errorInfo")
        info = m.video.errorInfo
        if info <> invalid and Type(info) = "roAssociativeArray"
            print "[video] error category=" ; info.category ; " errcode=" ; info.errcode ; " dbgmsg=[" ; info.dbgmsg ; "]"
        end if
    end if
end sub

' Native playback owns every remote key once a Video exists: the platform's
' pause screen, seek/trick-play, and Options (captions) dialog all handle their
' own keys when this handler lets them through, so nothing is intercepted and
' every key except Back falls through to the focused Video node.
'
' The exception is the app-owned subtitle picker. It is a sibling Group that
' takes focus only while visible, so OnKeyEvent is called for its keys (on OS 8
' a focused Video consumes * before the screen ever sees it). Keys are consumed
' ONLY while the picker is open; when it closes focus goes back to the Video and
' the native path below is byte-for-byte the previous behaviour.
'
' The remote follows the cards' geometry: Up/Down move the language/audio lists,
' step from embedded to add-on variants, then to Delay; Left/Right move the
' numbered variants and cross to audio. OK applies the hovered choice, Back
' closes, and closing restores the action button that opened the tray.
'
' Before the stream resolves (or after a failure) there is no video: Back still
' pops (OnBackPressed returns false) and every other key is swallowed so a
' press routes nowhere else. Everything else falls through (Back reaches the
' stack → stop + save + pop).
function OnKeyEvent(key as string, press as boolean) as boolean
    if not press
        if (key = "rewind" or key = "fastforward") and m.playbackControls <> invalid
            m.playbackControls.callFunc("StopTrickPlayHold")
        end if
        return false
    end if

    if m.subtitlePickerOpen
        ' Play/pause bubbles up from the picker so playback can be toggled
        ' without closing the picker.
        if key = "play" or key = "pause"
            if m.video <> invalid
                if m.video.state = "playing"
                    m.video.control = "pause"
                    ShowPlaybackFeedback(false)
                else
                    m.video.control = "resume"
                    ShowPlaybackFeedback(true)
                end if
            end if
            return true
        end if
        ' The picker component owns the rest of the keys while open. This is a
        ' safety net in case focus routing delivers an event here.
        if key = "back" or key = "options" then CloseSubtitlePicker()
        return true
    end if

    if m.video = invalid
        if key = "back" then return false
        return true
    end if

    if not m.hasPlayed
        if key = "back" or key = "options" then return false
        return true
    end if

    if key = "pause"
        m.video.control = "pause"
        ShowPlaybackFeedback(false)
        if m.playbackControls <> invalid
            if m.playbackControls.active
                if m.playbackControls.callFunc("CurrentMode") = "actions"
                    m.playbackControls.callFunc("HandleTransportKey", key)
                end if
            else
                m.playbackControls.callFunc("ShowProgress")
            end if
        end if
        return true
    else if key = "play"
        videoState = m.video.state
        if videoState = "playing"
            m.video.control = "pause"
            ShowPlaybackFeedback(false)
            if m.playbackControls <> invalid and m.playbackControls.active and m.playbackControls.callFunc("CurrentMode") = "actions"
                m.playbackControls.callFunc("HandleTransportKey", key)
            else if m.playbackControls <> invalid and not m.playbackControls.active
                m.playbackControls.callFunc("ShowProgress")
            end if
        else if videoState = "paused"
            if m.playbackControls <> invalid and m.playbackControls.active
                if m.playbackControls.callFunc("CurrentMode") = "progress"
                    m.playbackControls.callFunc("HandleTransportKey", key)
                else
                    m.video.control = "resume"
                    ShowPlaybackFeedback(true)
                    m.playbackControls.callFunc("HandleTransportKey", key)
                    m.playbackControls.callFunc("StartResumeAutoHide")
                end if
            else
                m.video.control = "resume"
                ShowPlaybackFeedback(true)
            end if
        end if
        return true
    else if key = "rewind" or key = "fastforward"
        if m.playbackControls <> invalid
            delta = -1
            if key = "fastforward" then delta = 1
            m.playbackControls.callFunc("BeginTrickPlay", delta)
        end if
        return true
    end if

    ' The top screen owns input while the controls are hidden. The focused
    ' PlaybackControls component handles all directional navigation when shown.
    if key = "back" or key = "options" then return false
    if m.playbackControls <> invalid and m.playbackControls.active then return false
    if key = "OK"
        videoState = m.video.state
        if videoState = "playing"
            m.video.control = "pause"
            ShowPlaybackFeedback(false)
            if m.playbackControls <> invalid then m.playbackControls.callFunc("ShowProgress")
        else if videoState = "paused"
            m.video.control = "resume"
            ShowPlaybackFeedback(true)
        end if
        return true
    else if key = "left" or key = "right"
        PauseVideoForControls()
        if m.playbackControls <> invalid then m.playbackControls.callFunc("ShowProgress")
        return true
    else if key = "up" or key = "down"
        videoState = m.video.state
        if videoState = "playing" and SubtitleDelayAdjustable()
            direction = 1
            if key = "down" then direction = -1
            AdjustSubtitleDelay(direction)
            return true
        end if
        PauseVideoForControls()
        if m.playbackControls <> invalid then m.playbackControls.callFunc("ShowActions", 0)
        return true
    end if
    return false
end function

sub PauseVideoForControls()
    if m.video = invalid then return
    videoState = m.video.state
    if videoState = "playing" then m.video.control = "pause"
end sub

' The buffering logo tracks Video.bufferingStatus for real: percentage (0-100)
' is "% buffering complete", reported on every segment fetch, so the left-to-right
' reveal mirrors actual throughput — a fast stream fills fast, a slow one crawls.
' The field turns invalid the moment buffering finishes (including rebuffers), so
' that is the "done" signal: hide and rewind the clip.
sub onBufferingStatusChanged()
    if m.video = invalid then return
    status = m.video.bufferingStatus
    if status = invalid
        HideBuffering()
        videoState = m.video.state
        if videoState = "buffering" then m.status.text = ""
        return
    end if
    pct = status.percentage
    if pct = invalid then pct = 0
    if pct < 0 then pct = 0
    if pct > 100 then pct = 100
    if m.logoFront <> invalid then m.logoFront.clippingRect = [0, 0, Int(900 * pct / 100), 506]
    if m.noLogoBufferPercent <> invalid then m.noLogoBufferPercent.text = Int(pct).ToStr() + "%"
    if not HasLogo() and m.noLogoBufferingGroup <> invalid and m.video.state = "buffering"
        m.noLogoBufferingGroup.visible = true
        if m.noLogoSpinnerAnim <> invalid then m.noLogoSpinnerAnim.control = "start"
    end if
end sub

function HasLogo() as boolean
    if m.logoBack = invalid then return false
    return m.logoBack.uri <> invalid and m.logoBack.uri <> ""
end function

sub HideBuffering()
    if m.logoFront <> invalid then m.logoFront.clippingRect = [0, 0, 0, 506]
    if m.bufferingGroup <> invalid then m.bufferingGroup.visible = false
    if m.noLogoBufferingGroup <> invalid then m.noLogoBufferingGroup.visible = false
    if m.noLogoSpinnerAnim <> invalid then m.noLogoSpinnerAnim.control = "stop"
    if m.noLogoBufferPercent <> invalid then m.noLogoBufferPercent.text = ""
end sub

' Back records the position (while the node can still report one) and declines,
' so the stack pops. The stop itself is OnExit's business, which runs before the
' screen is hidden.
function OnBackPressed() as boolean
    if m.video = invalid then return false
    SavePosition()
    return false
end function

' Leaving cancels the resolve, records where we got to, and resets the Video
' node. Nothing is reaped: this screen and its node are static children of the
' Scene and survive the pop, so the next play re-arms them in CreateVideo.
function OnExit() as void
    ' Tell tracking add-ons the player is closing while position/duration are
    ' still readable off the node - unless the video already ended, which is
    ' not a stop event in Stremio's protocol.
    if not m.trackingEnded then DispatchPlayerEvent("stop", true)
    CancelResolve()
    CancelSubtitles(true)
    CloseSubtitlePicker()
    SavePosition()
    ResetVideoNode()
end function

' Leave the node as the next play expects to find it: stopped, and carrying
' nothing of the play that just ended.
'
' Blanking the content is the whole point. The node survives the pop, so whatever
' is still on it is what the NEXT entry starts from — and the screen becomes
' visible again before anything has been resolved, with the native chrome
' (enableUI) painting content.title off whatever ContentNode is attached. That is
' why the prebuffer showed the PREVIOUS title, correcting itself only once
' StartPlayback replaced the content. Clear it here, on the way out, where the
' screen is already hidden: ScreenStack.pop sets visible = false before it calls
' OnExit, so this cannot flicker.
'
' Order matters twice over: SavePosition has already read position and duration
' off the node by the time this runs, and the stop goes before the blank so the
' node is not still holding a stream when we detach from it.
sub ResetVideoNode()
    ' Same cross-play leak the toast nodes below are swept for: playerStatus is a
    ' static child too, and onVideoStateChanged only ever blanks it on "playing".
    ' A source that failed to resolve — or a video that reached "error" — leaves
    ' its message behind, so the next entry would open already showing the last
    ' play's verdict while the new resolve is still running. The screen is
    ' already hidden here (ScreenStack.pop sets visible = false before OnExit),
    ' so clearing it cannot flicker.
    '
    ' Before the m.video guard, not after it: this is a Label, so it exists
    ' whether or not the Video node did, and a label left holding the previous
    ' play's verdict is exactly the bug. A missing Video would fail the play
    ' anyway — that is onVideoStateChanged's "The player could not start." — but
    ' it must not also inherit stale text on the way there.
    m.status.text = ""
    ' ResetVideoNode is called both from OnExit and while reopening the same
    ' static screen; close here as well so no cross-play path can leave the
    ' hidden picker holding focus or its stale language rows on screen.
    CloseSubtitlePicker()
    StopTorrentStats()
    if m.torrentStatsLabel <> invalid
        m.torrentStatsLabel.text = ""
        m.torrentStatsLabel.visible = false
    end if
    m.torrentStatsIsTorrent = false
    if m.stallWatch <> invalid then m.stallWatch.control = "stop"
    if m.recoverKick <> invalid then m.recoverKick.control = "stop"
    ResetRecovery()
    if m.video = invalid then return
    m.video.control = "stop"
    m.video.content = invalid
    if m.video.HasField("enableUI") then m.video.enableUI = true
    ClearSubtitleTrack()
    CancelCustomSubtitles()
    HideBuffering()
end sub

' video.subtitleTrack is a write-only selector on the LIVE node, so unlike
' SubtitleTracks (which lives on the ContentNode and goes with it) its value
' outlives the play that set it. It is inert while the next play has no tracks at
' all — the native dialog has nothing to list — but the one place it could bite
' is a play that DOES get tracks: the stale name is not among them, so it
' selects nothing at best. Cleared with the rest of the node so every play
' starts at the platform default.
sub ClearSubtitleTrack()
    if m.video = invalid then return
    if not m.video.HasField("subtitleTrack") then return
    m.video.subtitleTrack = ""
end sub

sub BlurFocus()
end sub

sub SavePosition()
    if m.saved then return
    if m.playParams = invalid or m.playParams.videoId = invalid then return
    if m.stores = invalid then return
    ' Leaving while the stream is still buffering means nothing was actually
    ' watched — the video node cannot even report a position yet. Skip the write
    ' so an existing resume point is never clobbered with a bogus one.
    if not m.hasPlayed then return

    params = m.playParams

    ' Live channels (Stremio types "channel"/"tv") are kept out of Continue
    ' Watching on every session, by policy: a live stream has no resume point,
    ' and on a linked session a position record would also propagate a
    ' meaningless resume marker to the account. Leaving the gate out here would
    ' resurrect them through either the local stack or the server push.
    metaType = params.metaType
    if metaType = invalid then metaType = ""
    if m.stores.library.callFunc("LibraryIsChannelType", metaType) then return

    position = m.video.position
    duration = m.video.duration
    if position = invalid then position = 0
    if duration = invalid then duration = 0
    ' A player that errored, ended early or was reset can report 0 (or junk)
    ' for position. The watchdog's last position that actually played is the
    ' honest resume point there, so a freeze is never saved as "start over".
    nodeState = m.video.state
    if m.lastGoodPos <> invalid and m.lastGoodPos > 0
        if position <= 0 or nodeState = "error" or (nodeState = "finished" and EndedEarly())
            print "[resume] node pos=" ; position ; " state=" ; nodeState ; " — saving lastGoodPos=" ; m.lastGoodPos ; " instead"
            position = m.lastGoodPos
        end if
    end if

    season = 0
    if params.season <> invalid then season = params.season
    episode = 0
    if params.episode <> invalid then episode = params.episode
    name = ""
    if params.name <> invalid then name = params.name
    poster = ""
    if params.poster <> invalid then poster = params.poster
    posterShape = ""
    if params.posterShape <> invalid then posterShape = params.posterShape

    m.stores.library.callFunc("LibrarySetPosition", params.videoId, params.metaId, params.metaType, season, episode, name, poster, Int(position), Int(duration), posterShape)
    mid = ""
    if params.metaId <> invalid then mid = params.metaId
    watchedNow = m.stores.library.callFunc("LibraryMarkWatchedIfFinished", mid, params.videoId, Int(position), Int(duration))
    ' The watched flip is what Stremio reports to tracking add-ons as a
    ' library event; this is the only place the player marks a video watched.
    if watchedNow = true then DispatchLibraryEvent("watched", params.videoId)
    m.saved = true
    PublishWatchState()
end sub

' Publish the current playback position through the watchStateUpdate field for
' MainScene to push back to Stremio (a stremio session only). Fired on pause
' and on leave (from SavePosition); MainScene coalesces, so the last state
' always wins and at most one push is in flight at a time. Publishing is purely
' local state — the player never touches the API — and harmless in a guest
' session, where MainScene drops it.
sub PublishWatchState()
    if m.playParams = invalid or m.playParams.videoId = invalid then return
    if m.stores = invalid then return
    if m.video = invalid then return
    if not m.hasPlayed then return

    ' Same live-channel policy as SavePosition: a paused channel must not
    ' publish a position for the account push either. WatchRecord never sees
    ' the packet, so the buffer and MainScene's push stay clean.
    params = m.playParams
    metaType = ""
    if params.metaType <> invalid then metaType = params.metaType
    if m.stores.library.callFunc("LibraryIsChannelType", metaType) then return

    position = m.video.position
    duration = m.video.duration
    if position = invalid then position = 0
    if duration = invalid then duration = 0

    name = ""
    if params.name <> invalid then name = params.name
    poster = ""
    if params.poster <> invalid then poster = params.poster

    packet = {
        videoId: params.videoId
        metaId: params.metaId
        metaType: metaType
        name: name
        poster: poster
        position: Int(position)
        duration: Int(duration)
    }
    ' Record before publishing: MainScene's observer can fire synchronously on
    ' the field write, so the shared buffer must already hold this packet when
    ' it reads.
    m.stores.watch.callFunc("WatchRecord", packet)
    m.top.watchStateUpdate = packet
end sub

' ---------------------------------------------------------------------------
' Stall recovery.
'
' Long streams (debrid links especially) can lose their connection mid-play.
' The platform then sits buffering forever, reports "error", or reads the
' closed connection as "finished" well before the real end. Seeking re-opens
' the stream and it plays on fine, so this does that automatically: a 1s
' watchdog notes the last position that actually advanced, and on a stall,
' a mid-play error or an early finish, the same content is re-opened a few
' seconds before that position. Bounded so a stream that is really gone ends
' with a message instead of looping.
' ---------------------------------------------------------------------------

' Seconds without progress while playing/buffering before we reopen.
function STALL_SECONDS() as integer
    return 20
end function

' Reopen attempts before giving up. The count resets after a stretch of
' healthy playback, so a long film can survive several separate drops.
function STALL_MAX_RECOVERIES() as integer
    return 5
end function

' Healthy playback (seconds) that clears the attempt count.
function STALL_HEALTHY_RESET_SECONDS() as integer
    return 120
end function

sub ResetRecovery()
    m.lastGoodPos = 0
    m.lastSeenPos = -1
    m.lastProgressAt = UpTime(0)
    m.recoverCount = 0
    m.recovering = false
    m.healthySince = UpTime(0)
    m.lastCheckpointAt = UpTime(0)
end sub

' How often the resume point is written while a video plays.
function CHECKPOINT_SECONDS() as integer
    return 30
end function

' Write the resume point mid-play. SavePosition only runs on the way out, so
' a freeze that ends with Roku killing the channel, or a stream abandoned from
' the stream list, used to leave the old resume point behind. Local write only:
' the account push still happens once, on exit, via SavePosition.
sub Checkpoint(position as dynamic)
    if m.stores = invalid or m.playParams = invalid or m.playParams.videoId = invalid then return
    if position = invalid or position <= 0 then return
    params = m.playParams
    metaType = params.metaType
    if metaType = invalid then metaType = ""
    if m.stores.library.callFunc("LibraryIsChannelType", metaType) then return
    duration = m.video.duration
    if duration = invalid then duration = 0
    season = 0
    if params.season <> invalid then season = params.season
    episode = 0
    if params.episode <> invalid then episode = params.episode
    name = ""
    if params.name <> invalid then name = params.name
    poster = ""
    if params.poster <> invalid then poster = params.poster
    posterShape = ""
    if params.posterShape <> invalid then posterShape = params.posterShape
    metaId = ""
    if params.metaId <> invalid then metaId = params.metaId
    m.stores.library.callFunc("LibrarySetPosition", params.videoId, metaId, metaType, season, episode, name, poster, Int(position), Int(duration), posterShape)
end sub

' "finished" with more than a minute of a known duration left is a dropped
' connection, not the end of the video.
function EndedEarly() as boolean
    if m.video = invalid then return false
    if m.hasPlayed <> true then return false
    duration = m.video.duration
    if duration = invalid or duration <= 0 then return false
    return m.lastGoodPos > 0 and m.lastGoodPos < duration - 60
end function

sub onStallWatch()
    if m.video = invalid or m.recovering then return
    if m.hasPlayed <> true then return
    state = m.video.state
    curPos = m.video.position
    if curPos = invalid then curPos = 0
    now = UpTime(0)

    if curPos <> m.lastSeenPos
        ' Any movement counts, including a seek backwards by the viewer.
        m.lastSeenPos = curPos
        m.lastProgressAt = now
        if state = "playing" then m.lastGoodPos = curPos
    end if

    if state = "paused" or state = "stopped" or state = "finished" or state = "error"
        ' A viewer pause is not a stall; neither is a terminal state (those are
        ' handled by onVideoStateChanged).
        m.lastProgressAt = now
        m.healthySince = now
        return
    end if

    if state = "playing" and now - m.lastCheckpointAt >= CHECKPOINT_SECONDS()
        m.lastCheckpointAt = now
        Checkpoint(curPos)
    end if

    if state = "playing" and m.recoverCount > 0 and now - m.healthySince >= STALL_HEALTHY_RESET_SECONDS()
        print "[recover] healthy for " ; STALL_HEALTHY_RESET_SECONDS() ; "s at pos=" ; curPos ; " — attempts reset (was " ; m.recoverCount ; ")"
        m.recoverCount = 0
    end if

    stalledFor = now - m.lastProgressAt
    if stalledFor >= STALL_SECONDS()
        print "[recover] stall detected: state=" ; state ; " pos=" ; curPos ; " no progress for " ; Int(stalledFor) ; "s buffering=" ; FormatJson(m.video.bufferingStatus)
        TryRecover("stall-" + state)
    end if
end sub

sub TryRecover(reason as string)
    if m.video = invalid or m.recovering then return
    content = m.video.content
    if content = invalid
        print "[recover] " ; reason ; " — no content on the node, cannot reopen"
        return
    end if
    if m.recoverCount >= STALL_MAX_RECOVERIES()
        print "[recover] " ; reason ; " — giving up after " ; m.recoverCount ; " attempts at pos=" ; m.lastGoodPos
        m.status.text = Lang("player", "streamKeptDropping")
        HideBuffering()
        if m.stallWatch <> invalid then m.stallWatch.control = "stop"
        return
    end if

    m.recovering = true
    m.recoverCount = m.recoverCount + 1
    m.healthySince = UpTime(0)
    ' After a viewer seek the node reports the seek target while it buffers, so
    ' a stall there resumes from the target, not from before the seek. A
    ' finished/error node's position is not trusted.
    base = m.lastGoodPos
    if Left(reason, 5) = "stall" and m.video.position <> invalid and m.video.position > base then base = m.video.position
    resumeAt = base - 3
    if resumeAt < 0 then resumeAt = 0
    print "[recover] " ; reason ; " — attempt " ; m.recoverCount ; "/" ; STALL_MAX_RECOVERIES() ; " lastGoodPos=" ; m.lastGoodPos ; " nodePos=" ; m.video.position ; " resumeAt=" ; resumeAt ; " dur=" ; m.video.duration ; " up=" ; UpTime(0)
    Notify(Lang("player", "reconnecting"))

    ' A fresh copy of the same ContentNode (url, format, subtitle tracks) so the
    ' platform treats it as a new open rather than a no-op re-assign.
    reopened = invalid
    try
        reopened = content.Clone(true)
    catch e
        print "[recover] clone failed (" ; e.message ; "), reusing the node"
    end try
    if reopened = invalid then reopened = content
    reopened.playStart = resumeAt

    m.video.control = "stop"
    ' The reopen is a new request: reapply this play's headers or a
    ' header-gated stream comes back unauthorized.
    ApplyPlaybackHeaders(m.playbackHeaders)
    m.video.content = reopened
    ' Same reason StartPlayback defers play by a tick: content and control in
    ' one tick can race.
    if m.recoverKick <> invalid
        m.recoverKick.control = "stop"
        m.recoverKick.control = "start"
    else
        onRecoverKick()
    end if
end sub

sub onRecoverKick()
    if m.video = invalid then return
    content = m.video.content
    if content = invalid
        print "[recover] no content on the node at kick; cannot resume"
        m.recovering = false
        return
    end if
    print "[recover] play from " ; content.playStart ; " up=" ; UpTime(0)
    m.lastProgressAt = UpTime(0)
    m.lastSeenPos = -1
    m.video.control = "play"
    m.recovering = false
end sub
