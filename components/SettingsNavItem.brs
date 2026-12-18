' SettingsNavItem - one section entry in the Settings rail.
'
' Three quiet states:
'   focused  - the D-pad is in the rail: white plate, dark label
'   active   - the section shown on the right: primary bold label + brand dot
'   inactive - muted label, no plate
'
' No whole-item opacity dimming: the text colour already carries the state,
' and dimming secondary text further drops it below 10-foot readability.
'
' Every inbound change repaints the whole look (rows are recycled).

sub init()
    m.plate = m.top.FindNode("plate")
    m.label = m.top.FindNode("label")
    m.accent = m.top.FindNode("accent")

    m.plate.translation = [0, 0]
    m.plate.width = 384
    m.plate.height = 64

    effect = RoundedEffect(12)
    if effect <> invalid and m.plate.HasField("effect") then m.plate.effect = effect

    m.top.ObserveField("itemContent", "onContentChanged")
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

sub onContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    content.ObserveField("title", "onContentFieldChanged")
    if content.HasField("active") then content.ObserveField("active", "onContentFieldChanged")
    ApplyContent()
end sub

sub onContentFieldChanged()
    ApplyContent()
end sub

sub ApplyContent()
    content = m.top.itemContent
    if content = invalid then return
    m.label.text = content.title
    UpdateLook()
end sub

sub onFocusChanged()
    UpdateLook()
end sub

function IsActive() as boolean
    content = m.top.itemContent
    if content = invalid then return false
    if not content.HasField("active") then return false
    return content.getField("active") = true
end function

sub UpdateLook()
    t = Theme()
    focused = (m.top.itemHasFocus = true)
    active = IsActive()

    if focused
        m.plate.visible = true
        m.plate.color = t.textWhite
        m.label.color = t.playerBg
        m.label.font = "font:MediumSystemFont"
        m.accent.visible = false
    else if active
        m.plate.visible = false
        m.label.color = t.textPrimary
        m.label.font = "font:MediumBoldSystemFont"
        m.accent.visible = true
        m.accent.color = t.accent
    else
        m.plate.visible = false
        m.label.color = t.textSecondary
        m.label.font = "font:MediumSystemFont"
        m.accent.visible = false
    end if
end sub
