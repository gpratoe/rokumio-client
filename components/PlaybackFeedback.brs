sub init()
    m.layout = PlaybackFeedbackLayout()
    m.group = m.top.FindNode("feedbackGroup")
    m.circle = m.top.FindNode("feedbackCircle")
    m.icon = m.top.FindNode("feedbackIcon")
    m.animation = m.top.FindNode("feedbackAnimation")
    m.opacityInterpolator = m.top.FindNode("feedbackOpacityInterpolator")
    m.scaleInterpolator = m.top.FindNode("feedbackScaleInterpolator")
    m.isAnimating = false

    if m.group <> invalid
        x = Int((m.layout.screen.width - m.layout.diameter) / 2)
        y = Int((m.layout.screen.height - m.layout.diameter) / 2)
        m.group.translation = [x, y]
        m.group.scaleRotateCenter = [Int(m.layout.diameter / 2), Int(m.layout.diameter / 2)]
        m.group.scale = [m.layout.startScale, m.layout.startScale]
        m.group.opacity = 0.0
    end if
    if m.circle <> invalid
        m.circle.uri = m.layout.circleImage
        m.circle.width = m.layout.diameter
        m.circle.height = m.layout.diameter
        m.circle.opacity = m.layout.circleOpacity
    end if
    if m.icon <> invalid
        iconOffset = Int((m.layout.diameter - m.layout.iconSize) / 2)
        m.icon.translation = [iconOffset, iconOffset]
        m.icon.width = m.layout.iconSize
        m.icon.height = m.layout.iconSize
        m.icon.blendColor = Theme().textWhite
    end if
    if m.animation <> invalid then m.animation.ObserveField("state", "onAnimationStateChanged")
end sub

sub Show(isPlaying as boolean)
    if m.group = invalid then return
    m.isAnimating = false
    if m.animation <> invalid then m.animation.control = "stop"

    if isPlaying
        m.icon.uri = m.layout.playIcon
    else
        m.icon.uri = m.layout.pauseIcon
    end if
    m.group.visible = true
    m.group.opacity = 0.0
    m.group.scale = [m.layout.startScale, m.layout.startScale]
    animationKey = [0.0, m.layout.fadePeak, 1.0]
    if m.opacityInterpolator <> invalid
        m.opacityInterpolator.key = animationKey
        m.opacityInterpolator.keyValue = [0.0, 1.0, 0.0]
    end if
    if m.scaleInterpolator <> invalid
        m.scaleInterpolator.key = animationKey
        m.scaleInterpolator.keyValue = [
            [m.layout.startScale, m.layout.startScale]
            [1.0, 1.0]
            [m.layout.endScale, m.layout.endScale]
        ]
    end if
    if m.animation <> invalid
        m.animation.duration = m.layout.animationSeconds
        m.animation.control = "start"
        m.isAnimating = true
    else
        m.group.opacity = 1.0
        m.group.scale = [m.layout.endScale, m.layout.endScale]
        m.group.visible = false
    end if
end sub

sub onAnimationStateChanged()
    if not m.isAnimating or m.animation = invalid then return
    if m.animation.state = "stopped"
        m.isAnimating = false
        m.group.opacity = 0.0
        m.group.visible = false
    end if
end sub
