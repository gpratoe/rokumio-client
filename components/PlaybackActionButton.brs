sub init()
    m.circle = m.top.FindNode("buttonCircle")
    m.icon = m.top.FindNode("buttonIcon")
    m.label = m.top.FindNode("buttonLabel")
    m.layout = PlaybackControlsLayout()
    m.top.ObserveField("label", "Render")
    m.top.ObserveField("iconUri", "Render")
    m.top.ObserveField("focusIconUri", "Render")
    m.top.ObserveField("focused", "Render")
    m.top.ObserveField("disabled", "Render")
    m.top.ObserveField("diameter", "Render")
    Render()
end sub

sub Render()
    if m.layout = invalid then m.layout = PlaybackControlsLayout()
    actions = m.layout.actions
    diameter = m.top.diameter
    if diameter <= 0 then diameter = actions.diameter
    focused = (m.top.focused = true)
    disabled = (m.top.disabled = true)

    if m.circle <> invalid
        if focused
            m.circle.uri = actions.focusCircle
        else
            m.circle.uri = actions.normalCircle
        end if
        m.circle.translation = [0, actions.labelHeight + actions.labelGap]
        m.circle.width = diameter
        m.circle.height = diameter
        m.circle.opacity = 1.0
        if disabled then m.circle.opacity = 0.42
    end if

    if m.icon <> invalid
        iconUri = m.top.iconUri
        if focused and m.top.focusIconUri <> "" then iconUri = m.top.focusIconUri
        m.icon.uri = iconUri
        if focused
            m.icon.blendColor = Theme().playerBg
        else
            m.icon.blendColor = Theme().textWhite
        end if
        iconSize = actions.iconSize
        iconX = Int((diameter - iconSize) / 2)
        iconY = actions.labelHeight + actions.labelGap + Int((diameter - iconSize) / 2)
        m.icon.translation = [iconX, iconY]
        m.icon.width = iconSize
        m.icon.height = iconSize
        m.icon.opacity = 1.0
        if disabled then m.icon.opacity = 0.42
    end if

    if m.label <> invalid
        m.label.text = m.top.label
        m.label.translation = [Int((diameter - actions.labelWidth) / 2), 0]
        m.label.width = actions.labelWidth
        m.label.height = actions.labelHeight
        m.label.font = "font:MediumBoldSystemFont"
        m.label.color = Theme().textWhite
        m.label.visible = focused
    end if
end sub
