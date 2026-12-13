sub init()
    m.lineGroup = m.top.FindNode("progressLineGroup")
    m.track = m.top.FindNode("progressTrack")
    m.fill = m.top.FindNode("progressFill")
    m.knob = m.top.FindNode("progressKnob")
    m.elapsed = m.top.FindNode("elapsedLabel")
    m.remaining = m.top.FindNode("remainingLabel")
    m.geometryAnimation = m.top.FindNode("progressGeometryAnimation")
    m.scaleInterpolator = m.top.FindNode("progressScaleInterpolator")
    m.translationInterpolator = m.top.FindNode("progressTranslationInterpolator")
    m.timesFadeIn = m.top.FindNode("progressTimesFadeIn")
    m.timesFadeOut = m.top.FindNode("progressTimesFadeOut")
    m.elapsedFadeIn = m.top.FindNode("elapsedFadeInInterpolator")
    m.remainingFadeIn = m.top.FindNode("remainingFadeInInterpolator")
    m.elapsedFadeOut = m.top.FindNode("elapsedFadeOutInterpolator")
    m.remainingFadeOut = m.top.FindNode("remainingFadeOutInterpolator")
    m.layout = PlaybackControlsLayout()
    m.currentFocused = false
    m.timesShown = false
    t = Theme()
    if m.track <> invalid then m.track.color = t.progressTrack
    if m.fill <> invalid then m.fill.color = t.progressFill
    if m.elapsed <> invalid
        m.elapsed.color = t.textWhite
        m.elapsed.visible = false
        m.elapsed.opacity = 0.0
    end if
    if m.remaining <> invalid
        m.remaining.color = t.textWhite
        m.remaining.visible = false
        m.remaining.opacity = 0.0
    end if
    m.top.ObserveField("position", "Render")
    m.top.ObserveField("duration", "Render")
    m.top.ObserveField("focused", "Render")
    ApplyLayout()
    Render()
end sub

sub ApplyLayout()
    layout = m.layout.progress
    focused = layout.focused
    compact = layout.compact
    compactScale = [compact.width / focused.width, compact.height / focused.height]
    if m.lineGroup <> invalid
        m.lineGroup.scale = compactScale
        m.lineGroup.scaleRotateCenter = [0, 0]
        m.lineGroup.translation = [compact.x, compact.y]
    end if
    if m.scaleInterpolator <> invalid then m.scaleInterpolator.keyValue = [compactScale, [1.0, 1.0]]
    if m.translationInterpolator <> invalid then m.translationInterpolator.keyValue = [[compact.x, compact.y], [focused.x, focused.y]]
    localTrackY = Int((layout.knobSize - focused.height) / 2)
    if m.track <> invalid
        m.track.translation = [0, localTrackY]
        m.track.width = focused.width
        m.track.height = focused.height
    end if
    if m.fill <> invalid
        m.fill.translation = [0, localTrackY]
        m.fill.width = 0
        m.fill.height = focused.height
    end if
    if m.knob <> invalid
        m.knob.width = layout.knobSize
        m.knob.height = layout.knobSize
        m.knob.translation = [0, 0]
        m.knob.visible = false
    end if
    if m.elapsed <> invalid
        m.elapsed.translation = [layout.timeLeftX, layout.timeY]
        m.elapsed.width = layout.timeLeftWidth
        m.elapsed.height = layout.timeHeight
    end if
    if m.remaining <> invalid
        m.remaining.translation = [layout.timeRightX, layout.timeY]
        m.remaining.width = layout.timeRightWidth
        m.remaining.height = layout.timeHeight
    end if
    if m.geometryAnimation <> invalid then m.geometryAnimation.duration = layout.animationSeconds
    if m.timesFadeIn <> invalid then m.timesFadeIn.duration = layout.timeFadeInSeconds
    if m.timesFadeOut <> invalid then m.timesFadeOut.duration = layout.timeFadeOutSeconds
end sub

sub AnimateGeometry(focused as boolean)
    if m.lineGroup = invalid then return
    layout = m.layout.progress
    fromScale = m.lineGroup.scale
    fromTranslation = m.lineGroup.translation
    targetScale = [layout.compact.width / layout.focused.width, layout.compact.height / layout.focused.height]
    targetTranslation = [layout.compact.x, layout.compact.y]
    if focused
        targetScale = [1.0, 1.0]
        targetTranslation = [layout.focused.x, layout.focused.y]
    end if
    if m.scaleInterpolator <> invalid then m.scaleInterpolator.keyValue = [fromScale, targetScale]
    if m.translationInterpolator <> invalid then m.translationInterpolator.keyValue = [fromTranslation, targetTranslation]
    if m.geometryAnimation <> invalid
        m.geometryAnimation.control = "stop"
        m.geometryAnimation.control = "start"
    else
        m.lineGroup.scale = targetScale
        m.lineGroup.translation = targetTranslation
    end if
end sub

sub AnimateTimes(show as boolean)
    if show = m.timesShown then return
    m.timesShown = show
    if show
        if m.elapsed <> invalid
            m.elapsed.visible = true
            if m.elapsed.opacity = invalid then m.elapsed.opacity = 0.0
        end if
        if m.remaining <> invalid
            m.remaining.visible = true
            if m.remaining.opacity = invalid then m.remaining.opacity = 0.0
        end if
        if m.elapsedFadeIn <> invalid then m.elapsedFadeIn.keyValue = [m.elapsed.opacity, 1.0]
        if m.remainingFadeIn <> invalid then m.remainingFadeIn.keyValue = [m.remaining.opacity, 1.0]
        if m.timesFadeOut <> invalid then m.timesFadeOut.control = "stop"
        if m.timesFadeIn <> invalid
            m.timesFadeIn.control = "stop"
            m.timesFadeIn.control = "start"
        else
            if m.elapsed <> invalid then m.elapsed.opacity = 1.0
            if m.remaining <> invalid then m.remaining.opacity = 1.0
        end if
    else
        if m.elapsedFadeOut <> invalid then m.elapsedFadeOut.keyValue = [m.elapsed.opacity, 0.0]
        if m.remainingFadeOut <> invalid then m.remainingFadeOut.keyValue = [m.remaining.opacity, 0.0]
        if m.timesFadeIn <> invalid then m.timesFadeIn.control = "stop"
        if m.timesFadeOut <> invalid
            m.timesFadeOut.control = "stop"
            m.timesFadeOut.control = "start"
        else
            if m.elapsed <> invalid then m.elapsed.opacity = 0.0
            if m.remaining <> invalid then m.remaining.opacity = 0.0
        end if
    end if
end sub

sub Render()
    if m.layout = invalid then m.layout = PlaybackControlsLayout()
    focused = (m.top.focused = true)
    if focused <> m.currentFocused
        AnimateGeometry(focused)
        m.currentFocused = focused
    end if
    AnimateTimes(focused)

    duration = m.top.duration
    position = m.top.position
    ratio = PlaybackControlsProgressFraction(position, duration)
    focusedLayout = m.layout.progress.focused
    fillWidth = Int(focusedLayout.width * ratio)
    if m.fill <> invalid then m.fill.width = fillWidth
    if m.knob <> invalid
        knobX = fillWidth - Int(m.layout.progress.knobSize / 2)
        if knobX < 0 then knobX = 0
        if knobX > focusedLayout.width - m.layout.progress.knobSize then knobX = focusedLayout.width - m.layout.progress.knobSize
        m.knob.translation = [knobX, 0]
        m.knob.visible = focused and duration <> invalid and duration > 0
    end if

    if m.elapsed <> invalid
        m.elapsed.text = PlaybackControlsFormatTime(position)
    end if
    if m.remaining <> invalid
        if duration <> invalid and duration > 0 and position <> invalid
            left = Int(duration - position)
            if left < 0 then left = 0
            m.remaining.text = "-" + PlaybackControlsFormatTime(left)
        else
            m.remaining.text = "--:--"
        end if
    end if
end sub
