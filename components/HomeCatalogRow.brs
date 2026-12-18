' HomeCatalogRow - a provider header or a catalog row with a pill switch.
'
' Focus follows the app's single vocabulary: a white plate with dark text.
' Idle rows are flat with a hairline. The switch is the state: green when the
' row (or every catalog under a provider) is shown on Home, grey when off.

sub init()
    m.face = m.top.FindNode("rowFace")
    m.hairline = m.top.FindNode("rowHairline")
    m.title = m.top.FindNode("rowTitle")
    m.meta = m.top.FindNode("rowMeta")
    m.toggleTrack = m.top.FindNode("toggleTrack")
    m.toggleThumb = m.top.FindNode("toggleThumb")
    m.visibleOnHome = true
    m.isProvider = false

    m.face.translation = [0, 0]
    m.face.width = 1728
    m.face.height = 88
    m.hairline.translation = [0, 87]
    m.hairline.width = 1728
    m.hairline.height = 1

    faceEffect = RoundedEffect(14)
    if faceEffect <> invalid and m.face.HasField("effect") then m.face.effect = faceEffect
    trackEffect = RoundedEffect(20)
    if trackEffect <> invalid and m.toggleTrack.HasField("effect") then m.toggleTrack.effect = trackEffect
    thumbEffect = RoundedEffect(15)
    if thumbEffect <> invalid and m.toggleThumb.HasField("effect") then m.toggleThumb.effect = thumbEffect

    m.top.ObserveField("itemContent", "onItemContentChanged")
    m.top.ObserveField("itemHasFocus", "onFocusChanged")
    m.top.ObserveField("rowHasFocus", "onFocusChanged")
    UpdateLook()
end sub

' Native rounded corners where the firmware has them; flat rectangles
' everywhere else. Created by name so the compiler does not assume the node.
function RoundedEffect(radius as integer) as dynamic
    effect = invalid
    try
        effectType = "Eff" + "ect"
        effect = CreateObject("roSGNode", effectType)
        if effect = invalid then return invalid
        if effect.HasField("supported") and not effect.supported then return invalid
        if effect.HasField("borderRadius") then effect.borderRadius = [radius]
    catch e
        return invalid
    end try
    return effect
end function

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    content.ObserveField("title", "onContentChanged")
    content.ObserveField("description", "onContentChanged")
    content.ObserveField("visibleOnHome", "onContentChanged")
    ApplyContent()
end sub

sub onContentChanged()
    ApplyContent()
end sub

sub ApplyContent()
    content = m.top.itemContent
    if content = invalid then return
    m.isProvider = (content.kind = "provider")
    m.title.text = content.title
    m.meta.text = content.description
    m.visibleOnHome = content.visibleOnHome
    if m.isProvider
        m.title.font = "font:MediumBoldSystemFont"
        m.title.translation = [32, 0]
        m.title.width = 1200
        m.hairline.translation = [0, 87]
        m.hairline.width = 1728
    else
        m.title.font = "font:MediumSystemFont"
        ' A catalog belongs to the provider above it: indent it so the
        ' hierarchy reads at a glance.
        m.title.translation = [64, 0]
        m.title.width = 1168
        m.hairline.translation = [64, 87]
        m.hairline.width = 1664
    end if
    UpdateLook()
end sub

sub onFocusChanged()
    UpdateLook()
end sub

sub UpdateLook()
    palette = Theme()
    focused = m.top.itemHasFocus = true

    if focused
        m.face.visible = true
        m.face.color = palette.textWhite
        m.hairline.visible = false
        m.title.color = palette.playerBg
        m.meta.color = palette.playerBg
    else
        m.face.visible = false
        m.hairline.visible = true
        m.hairline.color = palette.borderSoft
        m.title.color = palette.textPrimary
        m.meta.color = palette.textSecondary
    end if

    ' The pill is the state, not the focus: green = shown, grey = hidden.
    if m.visibleOnHome
        m.toggleTrack.color = palette.accent
        m.toggleThumb.translation = [41, 5]
    else
        m.toggleTrack.color = palette.toggleOff
        m.toggleThumb.translation = [5, 5]
    end if
    m.toggleThumb.color = palette.textWhite
end sub
