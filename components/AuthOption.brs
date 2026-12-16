' AuthOption - one action on the auth gate.
'
' Two variants share this component: the primary login button and the muted
' guest button. The variant is read from itemContent.id, which AuthScreen fills
' with the row action. Focus arrives through itemHasFocus; AuthScreen owns key
' handling and the detail panel.
'
' Every inbound change re-applies the whole look, so a recycled state can never
' leak into the next. Rounded corners use the OS 16 "Effect" node when the
' platform supports it, guarded so older firmware just paints the rectangles.

sub init()
    m.border = m.top.FindNode("border")
    m.face = m.top.FindNode("face")
    m.title = m.top.FindNode("title")

    ' Round the plate and its border. Created once and retuned, not per frame.
    m.borderEffect = RoundedEffect(14, 1)
    m.faceEffect = RoundedEffect(12, 0)
    if m.borderEffect <> invalid and m.border.HasField("effect") then m.border.effect = m.borderEffect
    if m.faceEffect <> invalid and m.face.HasField("effect") then m.face.effect = m.faceEffect

    m.top.ObserveField("itemContent", "onItemContentChanged")
    m.top.ObserveField("itemHasFocus", "onFocusChanged")
    UpdateLook()
end sub

' The Effect node is created by name at runtime: it only exists on newer
' firmware, and the compiler must not assume it. Same guarded pattern the
' subtitle picker uses.
function RoundedEffect(radius as integer, borderWidth as integer) as dynamic
    effect = invalid
    try
        effectType = "Eff" + "ect"
        effect = CreateObject("roSGNode", effectType)
        if effect = invalid then return invalid
        if effect.HasField("supported") and not effect.supported then return invalid
        if effect.HasField("borderRadius") then effect.borderRadius = [radius]
        if effect.HasField("borderWidth") then effect.borderWidth = borderWidth
    catch e
        return invalid
    end try
    return effect
end function

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    content.ObserveField("title", "onContentFieldChanged")
    ApplyContent()
end sub

sub onContentFieldChanged()
    ApplyContent()
end sub

sub ApplyContent()
    content = m.top.itemContent
    if content = invalid then return
    m.title.text = content.title
    UpdateLook()
end sub

sub onFocusChanged()
    UpdateLook()
end sub

function IsPrimary() as boolean
    content = m.top.itemContent
    if content = invalid then return true
    return content.id <> "continueGuest"
end function

sub UpdateLook()
    t = Theme()
    focused = (m.top.itemHasFocus = true)
    primary = IsPrimary()

    m.border.translation = [0, 0]
    m.border.width = 720
    m.border.height = 96
    m.face.translation = [2, 2]
    m.face.width = 716
    m.face.height = 92
    m.title.translation = [32, 0]
    m.title.width = 656
    m.title.height = 92

    if primary
        m.title.font = "font:MediumBoldSystemFont"
        if focused
            m.face.color = t.textWhite
            m.title.color = t.playerBg
        else
            m.face.color = t.tileFace
            m.title.color = t.textPrimary
        end if
        m.top.opacity = 1.0
    else
        m.title.font = "font:MediumSystemFont"
        if focused
            m.face.color = t.textWhite
            m.title.color = t.playerBg
        else
            m.face.color = t.tileFace
            ' Secondary, not disabled: the same readable text, a step quieter.
            m.title.color = t.textPrimary
        end if
        ' The guest path is secondary: a gentle step down while the login
        ' button has the focus.
        if focused
            m.top.opacity = 1.0
        else
            m.top.opacity = 0.9
        end if
    end if

    if m.borderEffect <> invalid and m.borderEffect.HasField("borderColor") then m.borderEffect.borderColor = t.borderSoft
end sub
