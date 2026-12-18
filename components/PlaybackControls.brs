sub init()
    m.layout = PlaybackControlsLayout()
    m.root = m.top
    m.scrim = m.top.FindNode("controlsScrim")
    m.logo = m.top.FindNode("mediaLogo")
    m.episodeLabel = m.top.FindNode("episodeLabel")
    m.logoFadeIn = m.top.FindNode("logoFadeIn")
    m.logoFadeOut = m.top.FindNode("logoFadeOut")
    m.logoFadeInInterpolator = m.top.FindNode("logoFadeInInterpolator")
    m.logoFadeOutInterpolator = m.top.FindNode("logoFadeOutInterpolator")
    m.episodeLabelFadeInInterpolator = m.top.FindNode("episodeLabelFadeInInterpolator")
    m.episodeLabelFadeOutInterpolator = m.top.FindNode("episodeLabelFadeOutInterpolator")
    m.replayButton = m.top.FindNode("replayButton")
    m.subtitlesButton = m.top.FindNode("subtitlesButton")
    m.audioButton = m.top.FindNode("audioButton")
    m.progressBar = m.top.FindNode("progressBar")
    m.visuals = m.top.FindNode("playbackControlsVisuals")
    m.seekRepeatTimer = m.top.FindNode("seekRepeatTimer")
    m.trickPlayTimer = m.top.FindNode("trickPlayTimer")
    m.resumeAutoHideTimer = m.top.FindNode("resumeAutoHideTimer")
    m.controlsFadeOut = m.top.FindNode("controlsFadeOut")
    m.controlsFadeOutInterpolator = m.top.FindNode("controlsFadeOutInterpolator")
    m.trickPlayPill = m.top.FindNode("trickPlayPill")
    m.trickPlayPillBg = m.top.FindNode("trickPlayPillBg")
    m.trickPlayIcon = m.top.FindNode("trickPlayIcon")
    m.trickPlaySpeedLabel = m.top.FindNode("trickPlaySpeed")
    m.mode = "hidden"
    m.actionIndex = 0
    m.displayPosition = 0
    m.seekPending = false
    m.seekRepeatDelta = 0
    m.trickPlayDirection = 0
    m.trickPlaySpeed = 0
    m.trickPlayKeyHeld = false
    m.trickPlayStartPosition = 0
    m.trickPlayFractionalSeconds = 0.0
    m.resumeAutoHidePending = false
    m.autoHideFading = false
    m.logoIsShown = false
    if m.logo <> invalid
        m.logo.visible = false
        m.logo.opacity = 0.0
    end if
    if m.top.HasField("focusable") then m.top.focusable = true

    m.top.ObserveField("active", "Render")
    m.top.ObserveField("position", "onPositionChanged")
    m.top.ObserveField("duration", "Render")
    m.top.ObserveField("logoUri", "Render")
    m.top.ObserveField("episodeLabel", "Render")
    m.top.ObserveField("replayLabel", "Render")
    m.top.ObserveField("subtitlesLabel", "Render")
    m.top.ObserveField("audioLabel", "Render")
    m.top.ObserveField("subtitlesAvailable", "Render")
    m.top.ObserveField("audioAvailable", "Render")
    m.top.ObserveField("seekAvailable", "Render")
    if m.seekRepeatTimer <> invalid then m.seekRepeatTimer.ObserveField("fire", "onSeekRepeatFire")
    if m.trickPlayTimer <> invalid then m.trickPlayTimer.ObserveField("fire", "onTrickPlayTimerFire")
    if m.resumeAutoHideTimer <> invalid then m.resumeAutoHideTimer.ObserveField("fire", "onResumeAutoHideTimerFire")
    m.top.ObserveField("videoPlaying", "onVideoPlayingChanged")
    if m.controlsFadeOut <> invalid then m.controlsFadeOut.ObserveField("state", "onControlsFadeOutStateChanged")
    if m.logo <> invalid then m.logo.ObserveField("loadStatus", "onLogoLoadStatus")
    ApplyLayout()
    Render()
end sub

sub ApplyLayout()
    layout = m.layout
    if m.scrim <> invalid
        m.scrim.uri = layout.scrim.uri
        m.scrim.translation = [layout.scrim.x, layout.scrim.y]
        m.scrim.width = layout.scrim.width
        m.scrim.height = layout.scrim.height
    end if
    logoLayout = ActiveLogoLayout()
    if m.logo <> invalid
        m.logo.width = logoLayout.width
        m.logo.height = logoLayout.height
        m.logo.translation = [logoLayout.x, logoLayout.y]
    end if
    if m.episodeLabel <> invalid
        m.episodeLabel.width = layout.episodeLabel.width
        m.episodeLabel.height = layout.episodeLabel.height
        m.episodeLabel.translation = [layout.episodeLabel.x, layout.episodeLabel.y]
        m.episodeLabel.color = Theme().textSecondary
    end if
    if m.logoFadeIn <> invalid then m.logoFadeIn.duration = layout.actions.logoFadeSeconds
    if m.logoFadeOut <> invalid then m.logoFadeOut.duration = layout.actions.logoFadeSeconds
    if m.controlsFadeOut <> invalid then m.controlsFadeOut.duration = layout.controlsFadeSeconds

    actions = layout.actions
    startX = actions.x
    buttons = [m.replayButton, m.subtitlesButton, m.audioButton]
    for i = 0 to buttons.Count() - 1
        button = buttons[i]
        if button <> invalid
            buttonY = actions.centerY - Int(actions.diameter / 2) - actions.labelHeight - actions.labelGap
            button.translation = [startX + i * (actions.diameter + actions.gap), buttonY]
            button.diameter = actions.diameter
        end if
    end for

    if m.progressBar <> invalid
        m.progressBar.translation = [0, 0]
    end if
    trick = layout.trickPlay
    if m.trickPlayPill <> invalid then m.trickPlayPill.translation = [trick.x, trick.y]
    if m.trickPlayPillBg <> invalid
        m.trickPlayPillBg.translation = [0, 0]
        m.trickPlayPillBg.width = trick.width
        m.trickPlayPillBg.height = trick.height
        m.trickPlayPillBg.uri = trick.backgroundImage
    end if
    if m.trickPlayIcon <> invalid
        m.trickPlayIcon.translation = [trick.iconX, trick.iconY]
        m.trickPlayIcon.width = trick.iconSize
        m.trickPlayIcon.height = trick.iconSize
    end if
    if m.trickPlaySpeedLabel <> invalid
        m.trickPlaySpeedLabel.translation = [trick.speedX, 0]
        m.trickPlaySpeedLabel.width = trick.speedWidth
        m.trickPlaySpeedLabel.height = trick.height
        m.trickPlaySpeedLabel.font = trick.speedFont
        m.trickPlaySpeedLabel.color = Theme().textWhite
    end if
end sub

sub ShowActions(actionIndex = 0 as integer)
    CancelResumeAutoHide()
    StopSeekRepeat()
    ClearTrickPlay()
    if m.visuals <> invalid then m.visuals.opacity = 1.0
    m.actionIndex = PlaybackControlsNextAction(actionIndex, 0, m.layout.actions.count)
    if m.actionIndex < 0 then m.actionIndex = 0
    m.mode = "actions"
    m.displayPosition = m.top.position
    m.seekPending = false
    m.top.active = true
    Render()
    m.top.SetFocus(true)
    RestartAutoHideIfPlaying()
end sub

sub ShowProgress()
    CancelResumeAutoHide()
    StopSeekRepeat()
    ClearTrickPlay()
    if m.visuals <> invalid then m.visuals.opacity = 1.0
    m.mode = "progress"
    m.displayPosition = m.top.position
    m.seekPending = false
    m.top.active = true
    Render()
    m.top.SetFocus(true)
    RestartAutoHideIfPlaying()
end sub

sub HideControls()
    CancelResumeAutoHide()
    StopSeekRepeat()
    ClearTrickPlay()
    m.mode = "hidden"
    m.seekPending = false
    m.displayPosition = m.top.position
    m.top.active = false
    Render()
    m.top.SetFocus(false)
end sub

sub StartResumeAutoHide()
    CancelResumeAutoHide()
    m.resumeAutoHidePending = true
    if m.visuals <> invalid then m.visuals.opacity = 1.0
    if m.resumeAutoHideTimer <> invalid
        m.resumeAutoHideTimer.duration = m.layout.resumeAutoHideSeconds
        m.resumeAutoHideTimer.control = "start"
    end if
end sub

sub CancelResumeAutoHide()
    m.resumeAutoHidePending = false
    m.autoHideFading = false
    if m.resumeAutoHideTimer <> invalid then m.resumeAutoHideTimer.control = "stop"
    if m.controlsFadeOut <> invalid then m.controlsFadeOut.control = "stop"
    if m.visuals <> invalid then m.visuals.opacity = 1.0
end sub

sub RestartAutoHideIfPlaying()
    if m.top.videoPlaying then StartResumeAutoHide()
end sub

sub onVideoPlayingChanged()
    if m.top.videoPlaying
        if m.top.active then RestartAutoHideIfPlaying()
    else
        CancelResumeAutoHide()
    end if
end sub

sub onResumeAutoHideTimerFire()
    if not m.resumeAutoHidePending or m.top.active <> true or m.visuals = invalid then return
    if not m.top.videoPlaying
        CancelResumeAutoHide()
        return
    end if
    m.autoHideFading = true
    if m.controlsFadeOutInterpolator <> invalid then m.controlsFadeOutInterpolator.keyValue = [m.visuals.opacity, 0.0]
    if m.controlsFadeOut <> invalid
        m.controlsFadeOut.control = "stop"
        m.controlsFadeOut.control = "start"
    else
        FinishResumeAutoHide()
    end if
end sub

sub onControlsFadeOutStateChanged()
    if not m.autoHideFading or m.controlsFadeOut = invalid then return
    if m.controlsFadeOut.state = "stopped" then FinishResumeAutoHide()
end sub

sub FinishResumeAutoHide()
    m.resumeAutoHidePending = false
    m.autoHideFading = false
    ' Auto-hide drops any uncommitted seek; HideControls resets the preview.
    HideControls()
    m.top.request = "controlsTimeout"
end sub

sub onPositionChanged()
    if m.mode <> "progress" or not m.seekPending
        m.displayPosition = m.top.position
    else if m.top.position <> invalid and Abs(m.top.position - m.displayPosition) <= 2
        m.displayPosition = m.top.position
        m.seekPending = false
    end if
    Render()
end sub

sub Render()
    if m.layout = invalid then return
    active = (m.top.active = true and (m.mode = "actions" or m.mode = "progress"))
    m.top.visible = active
    if not active
        if m.progressBar <> invalid then m.progressBar.focused = false
        if m.trickPlayPill <> invalid then m.trickPlayPill.visible = false
        if m.visuals <> invalid then m.visuals.opacity = 1.0
        if m.logoFadeIn <> invalid then m.logoFadeIn.control = "stop"
        if m.logoFadeOut <> invalid then m.logoFadeOut.control = "stop"
        if m.logo <> invalid
            m.logo.visible = false
            m.logo.opacity = 0.0
        end if
        m.logoIsShown = false
        return
    end if

    logoLayout = ActiveLogoLayout()
    if m.logo <> invalid
        if m.logo.uri <> m.top.logoUri then m.logo.uri = m.top.logoUri
        m.logo.translation = [logoLayout.x, logoLayout.y]
        PositionLogoToVisibleEdge()
    end if
    if m.episodeLabel <> invalid then m.episodeLabel.text = m.top.episodeLabel
    RenderLogo(m.mode = "progress" and (m.top.logoUri <> "" or m.top.episodeLabel <> ""))

    m.replayButton.label = m.top.replayLabel
    m.replayButton.iconUri = m.layout.actions.replayIcon
    m.replayButton.focusIconUri = m.layout.actions.replayIcon
    m.replayButton.focused = (m.mode = "actions" and m.actionIndex = 0)
    m.replayButton.disabled = (m.top.seekAvailable <> true)

    m.subtitlesButton.label = m.top.subtitlesLabel
    m.subtitlesButton.iconUri = m.layout.actions.subtitlesIcon
    m.subtitlesButton.focusIconUri = m.layout.actions.subtitlesFocusIcon
    m.subtitlesButton.focused = (m.mode = "actions" and m.actionIndex = 1)
    m.subtitlesButton.disabled = (m.top.subtitlesAvailable <> true)

    m.audioButton.label = m.top.audioLabel
    m.audioButton.iconUri = m.layout.actions.audioIcon
    m.audioButton.focusIconUri = m.layout.actions.audioFocusIcon
    m.audioButton.focused = (m.mode = "actions" and m.actionIndex = 2)
    m.audioButton.disabled = (m.top.audioAvailable <> true)

    m.progressBar.position = m.displayPosition
    m.progressBar.duration = m.top.duration
    m.progressBar.focused = (m.mode = "progress")
    m.progressBar.translation = [0, 0]
    RenderTrickPlay()
    RenderTrickPlay()
end sub

sub onLogoLoadStatus()
    PositionLogoToVisibleEdge()
end sub

sub PositionLogoToVisibleEdge()
    if m.logo = invalid or m.logo.loadStatus <> "ready" then return
    if m.top.logoUri = "" or m.logo.uri <> m.top.logoUri then return
    bitmapWidth = m.logo.bitmapWidth
    bitmapHeight = m.logo.bitmapHeight
    if bitmapWidth = invalid or bitmapHeight = invalid or bitmapWidth <= 0 or bitmapHeight <= 0 then return

    logoLayout = ActiveLogoLayout()
    fitScale = logoLayout.width / bitmapWidth
    heightScale = logoLayout.height / bitmapHeight
    if heightScale < fitScale then fitScale = heightScale
    renderedWidth = bitmapWidth * fitScale
    renderedHeight = bitmapHeight * fitScale
    horizontalLetterbox = Int((logoLayout.width - renderedWidth) / 2)
    ' Bottom-align the visible logo inside the layout box so the label gap
    ' below is consistent regardless of logo aspect ratio (scaleToFit centers
    ' vertically by default, which makes the visual gap unpredictable).
    verticalLetterbox = Int((logoLayout.height - renderedHeight) / 2)
    m.logo.translation = [logoLayout.x - horizontalLetterbox, logoLayout.y + verticalLetterbox]
end sub

function ActiveLogoLayout() as object
    if m.top <> invalid and m.top.episodeLabel <> invalid and m.top.episodeLabel <> "" and m.layout.seriesLogo <> invalid
        return m.layout.seriesLogo
    end if
    return m.layout.logo
end function

sub RenderLogo(shouldShow as boolean)
    if m.logo = invalid then return
    hasLogo = (m.top.logoUri <> "")
    hasEpisode = (m.episodeLabel <> invalid and m.top.episodeLabel <> "")
    showAny = (shouldShow and (hasLogo or hasEpisode))

    if not showAny
        if not m.logoIsShown then return
        fromOpacity = m.logo.opacity
        if fromOpacity = invalid then fromOpacity = 1.0
        if m.logoFadeIn <> invalid then m.logoFadeIn.control = "stop"
        if m.logoFadeOutInterpolator <> invalid then m.logoFadeOutInterpolator.keyValue = [fromOpacity, 0.0]
        if m.episodeLabelFadeOutInterpolator <> invalid then m.episodeLabelFadeOutInterpolator.keyValue = [fromOpacity, 0.0]
        if m.logoFadeOut <> invalid
            m.logoFadeOut.duration = m.layout.actions.logoFadeSeconds
            m.logoFadeOut.control = "stop"
            m.logoFadeOut.control = "start"
        else
            m.logo.opacity = 0.0
            if m.episodeLabel <> invalid then m.episodeLabel.opacity = 0.0
        end if
        if m.episodeLabel <> invalid then m.episodeLabel.visible = false
        m.logoIsShown = false
        return
    end if

    if m.logoIsShown then
        if m.episodeLabel <> invalid
            m.episodeLabel.visible = hasEpisode
            m.episodeLabel.opacity = m.logo.opacity
        end if
        return
    end if

    fromOpacity = m.logo.opacity
    if fromOpacity = invalid then fromOpacity = 0.0
    if m.logoFadeOut <> invalid then m.logoFadeOut.control = "stop"
    m.logo.visible = hasLogo
    if m.episodeLabel <> invalid
        m.episodeLabel.visible = hasEpisode
        m.episodeLabel.opacity = fromOpacity
    end if
    if m.logoFadeInInterpolator <> invalid then m.logoFadeInInterpolator.keyValue = [fromOpacity, 1.0]
    if m.episodeLabelFadeInInterpolator <> invalid then m.episodeLabelFadeInInterpolator.keyValue = [fromOpacity, 1.0]
    if m.logoFadeIn <> invalid
        m.logoFadeIn.duration = m.layout.actions.logoFadeSeconds
        m.logoFadeIn.control = "stop"
        m.logoFadeIn.control = "start"
    else
        m.logo.opacity = 1.0
        if m.episodeLabel <> invalid then m.episodeLabel.opacity = 1.0
    end if
    m.logoIsShown = true
end sub

sub ActivateAction()
    if m.actionIndex = 0
        if m.top.seekAvailable
            HideControls()
            m.top.request = "replay"
        end if
    else if m.actionIndex = 1
        if m.top.subtitlesAvailable then
            HideControls()
            m.top.request = "subtitles"
        end if
    else if m.actionIndex = 2
        if m.top.audioAvailable then
            HideControls()
            m.top.request = "audio"
        end if
    end if
end sub

sub SeekBy(delta as integer)
    if not m.top.seekAvailable then return
    duration = m.top.duration
    if duration = invalid or duration <= 0 then return
    target = PlaybackControlsSeekTarget(m.displayPosition, duration, delta, m.layout.progress.seekStepSeconds)
    if target = m.displayPosition then return
    m.displayPosition = target
    m.seekPending = true
    Render()
end sub

sub CommitSeekAndReturn()
    CancelResumeAutoHide()
    StopSeekRepeat()
    ClearTrickPlay()
    if m.seekPending
        m.top.seekRequest = m.displayPosition
        m.seekPending = false
        HideControls()
        m.top.request = "commitSeek"
    else
        HideControls()
        m.top.request = "video"
    end if
end sub

sub HandleTransportKey(key as string)
    if m.mode = "progress"
        if m.top.videoPlaying
            CommitSeekAndReturn()
        else
            ResumeWithControls()
        end if
    else if m.mode = "actions"
        m.mode = "progress"
        if not m.seekPending then m.displayPosition = m.top.position
        Render()
    else
        ShowProgress()
    end if
end sub

sub ResumeWithControls()
    if m.mode <> "progress" then m.mode = "progress"
    ' Leaving a trick-play preview: freeze the indicator where the user stopped
    ' before handing the position over.
    StopTrickPlayPreview()
    if m.seekPending
        m.top.seekRequest = m.displayPosition
        m.seekPending = false
        m.top.request = "playWithControls"
    else
        m.top.request = "resumeWithControls"
    end if
end sub

function CurrentMode() as string
    return m.mode
end function

function OnKeyEvent(key as string, press as boolean) as boolean
    if not press
        if key = "left" or key = "right" then StopSeekRepeat()
        if key = "rewind" or key = "fastforward" then StopTrickPlayHold()
        return false
    end if
    CancelResumeAutoHide()
    if key = "back"
        HideControls()
        m.top.request = "dismiss"
        return true
    end if
    if key = "options" or key = "play" or key = "pause" then return false
    if key = "rewind"
        BeginTrickPlay(-1)
        return true
    else if key = "fastforward"
        BeginTrickPlay(1)
        return true
    end if
    if m.mode = "actions"
        if key = "left"
            m.actionIndex = PlaybackControlsNextAction(m.actionIndex, -1, m.layout.actions.count)
            Render()
            RestartAutoHideIfPlaying()
            return true
        else if key = "right"
            m.actionIndex = PlaybackControlsNextAction(m.actionIndex, 1, m.layout.actions.count)
            Render()
            RestartAutoHideIfPlaying()
            return true
        else if key = "down"
            m.mode = PlaybackControlsModeAfterKey(m.mode, key)
            if not m.seekPending then m.displayPosition = m.top.position
            Render()
            RestartAutoHideIfPlaying()
            return true
        else if key = "up"
            HideControls()
            m.top.request = "video"
            return true
        else if key = "OK"
            ActivateAction()
            return true
        end if
        return true
    else if m.mode = "progress"
        if key = "left"
            ClearTrickPlay()
            SeekBy(-1)
            StartSeekRepeat(-1)
            RestartAutoHideIfPlaying()
            return true
        else if key = "right"
            ClearTrickPlay()
            SeekBy(1)
            StartSeekRepeat(1)
            RestartAutoHideIfPlaying()
            return true
        else if key = "up"
            StopSeekRepeat()
            CancelTrickPlayPreview()
            m.mode = PlaybackControlsModeAfterKey(m.mode, key)
            Render()
            RestartAutoHideIfPlaying()
            return true
        else if key = "OK"
            if m.top.videoPlaying
                if m.seekPending
                    ' Finish the seek and keep playing, with the preview frozen
                    ' at the committed position.
                    StopTrickPlayPreview()
                    m.top.seekRequest = m.displayPosition
                    m.seekPending = false
                    m.top.request = "commitSeek"
                else
                    m.top.request = "pause"
                end if
            else
                ResumeWithControls()
            end if
            return true
        end if
        return true
    end if
    return false
end function

sub StartSeekRepeat(delta as integer)
    if not m.top.seekAvailable or m.mode <> "progress" then return
    m.seekRepeatDelta = delta
    if m.seekRepeatTimer <> invalid
        m.seekRepeatTimer.duration = m.layout.progress.seekRepeatSeconds
        m.seekRepeatTimer.control = "stop"
        m.seekRepeatTimer.control = "start"
    end if
end sub

sub StopSeekRepeat()
    m.seekRepeatDelta = 0
    if m.seekRepeatTimer <> invalid then m.seekRepeatTimer.control = "stop"
end sub

sub onSeekRepeatFire()
    if m.mode <> "progress" or m.seekRepeatDelta = 0 then return
    SeekBy(m.seekRepeatDelta)
    RestartAutoHideIfPlaying()
end sub

sub BeginTrickPlay(direction as integer)
    if not m.top.seekAvailable or m.trickPlayKeyHeld then return
    startingTrickPlay = (m.trickPlayDirection = 0)
    if startingTrickPlay
        m.trickPlayDirection = direction
        m.trickPlaySpeed = 1
        m.trickPlayFractionalSeconds = 0.0
    else if m.trickPlayDirection = direction
        if m.trickPlaySpeed >= 3
            m.trickPlayKeyHeld = true
            RenderTrickPlay()
            return
        end if
        m.trickPlaySpeed = m.trickPlaySpeed + 1
    else
        ' Opposite direction brakes first: x3 -> x2 -> x1 -> stop. The direction
        ' does not flip until the preview has stopped, and stopping is not a
        ' commit: nothing is sought or played. The next press of the opposite
        ' key then starts that direction at x1.
        m.trickPlaySpeed = m.trickPlaySpeed - 1
        m.trickPlayFractionalSeconds = 0.0
        if m.trickPlaySpeed <= 0
            m.trickPlaySpeed = 0
            m.trickPlayDirection = 0
            if m.trickPlayTimer <> invalid then m.trickPlayTimer.control = "stop"
            m.trickPlayKeyHeld = true
            RenderTrickPlay()
            return
        end if
    end if

    StopSeekRepeat()
    m.mode = "progress"
    ' A fresh start snaps to the real position; a direction/speed change keeps
    ' the previewed one, or switching direction would jump back to the video's
    ' current time.
    if startingTrickPlay and not m.seekPending
        m.displayPosition = m.top.position
    end if
    if startingTrickPlay then m.trickPlayStartPosition = Int(m.displayPosition)
    m.top.active = true
    m.top.SetFocus(true)
    m.trickPlayKeyHeld = true
    Render()
    m.top.request = "trickPlay"
    AdvanceTrickPlayPreview()
    if m.trickPlayTimer <> invalid
        m.trickPlayTimer.duration = m.layout.trickPlay.repeatSeconds
        m.trickPlayTimer.control = "stop"
        m.trickPlayTimer.control = "start"
    end if
end sub

sub AdvanceTrickPlayPreview()
    if m.trickPlayDirection = 0 or m.trickPlaySpeed < 1 then return
    duration = m.top.duration
    if duration = invalid or duration <= 0 then return
    rate = PlaybackControlsTrickPlayRate(m.trickPlaySpeed, m.layout.trickPlay.timelineSecondsPerSecond)
    if rate <= 0 then return
    m.trickPlayFractionalSeconds = m.trickPlayFractionalSeconds + m.layout.trickPlay.repeatSeconds * rate
    wholeSeconds = Int(m.trickPlayFractionalSeconds)
    if wholeSeconds <= 0 then return
    m.trickPlayFractionalSeconds = m.trickPlayFractionalSeconds - wholeSeconds
    target = PlaybackControlsSeekTarget(m.displayPosition, duration, m.trickPlayDirection, wholeSeconds)
    if target = m.displayPosition then return
    m.displayPosition = target
    m.seekPending = (target <> m.trickPlayStartPosition)
    Render()
end sub

sub onTrickPlayTimerFire()
    if m.trickPlayDirection = 0 or m.mode <> "progress" then return
    AdvanceTrickPlayPreview()
end sub

sub StopTrickPlayHold()
    m.trickPlayKeyHeld = false
    RenderTrickPlay()
end sub

' Stop the preview timer and drop the trick-play state, keeping displayPosition
' and seekPending for the caller to commit. Without the timer stop the progress
' indicator kept moving after OK.
sub StopTrickPlayPreview()
    if m.trickPlayTimer <> invalid then m.trickPlayTimer.control = "stop"
    ClearTrickPlay()
end sub

sub ClearTrickPlay()
    m.trickPlayKeyHeld = false
    m.trickPlayDirection = 0
    m.trickPlaySpeed = 0
    m.trickPlayStartPosition = 0
    m.trickPlayFractionalSeconds = 0.0
    if m.trickPlayTimer <> invalid then m.trickPlayTimer.control = "stop"
    if m.trickPlayPill <> invalid then m.trickPlayPill.visible = false
end sub

sub CancelTrickPlayPreview()
    if m.trickPlayDirection = 0 then return
    if m.trickPlayTimer <> invalid then m.trickPlayTimer.control = "stop"
    m.displayPosition = m.top.position
    m.seekPending = false
    ClearTrickPlay()
    Render()
end sub

sub RenderTrickPlay()
    if m.trickPlayPill = invalid then return
    show = m.top.active and m.mode = "progress" and m.trickPlayDirection <> 0 and m.trickPlaySpeed >= 1
    m.trickPlayPill.visible = show
    if not show then return
    if m.trickPlayDirection < 0
        m.trickPlayIcon.uri = m.layout.trickPlay.rewindImage
    else
        m.trickPlayIcon.uri = m.layout.trickPlay.forwardImage
    end if
    m.trickPlayIcon.blendColor = Theme().textWhite
    m.trickPlaySpeedLabel.text = "x" + m.trickPlaySpeed.ToStr()
end sub
