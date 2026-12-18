' SettingsOptionItem - one setting row in the right-hand pane.
'
' Focus is the app's single focus vocabulary (AuthOption/PrefRow): a white
' plate with dark text. Idle rows are flat with a hairline separator. Values
' are written into the item's content node in place, so a setting that changes
' repaints without rebuilding the list and moving the cursor.

sub init()
    m.face = m.top.FindNode("face")
    m.hairline = m.top.FindNode("hairline")
    m.title = m.top.FindNode("title")
    m.value = m.top.FindNode("value")

    m.face.translation = [0, 0]
    m.face.width = 1280
    m.face.height = 88
    m.hairline.translation = [0, 87]
    m.hairline.width = 1280
    m.hairline.height = 1

    effect = RoundedEffect(14)
    if effect <> invalid and m.face.HasField("effect") then m.face.effect = effect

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
    content.ObserveField("description", "onContentFieldChanged")
    ApplyContent()
end sub

sub onContentFieldChanged()
    ApplyContent()
end sub

sub ApplyContent()
    content = m.top.itemContent
    if content = invalid then return
    m.title.text = content.title
    value = content.description
    if value = invalid then value = ""
    m.value.text = value
    UpdateLook()
end sub

sub onFocusChanged()
    UpdateLook()
end sub

sub UpdateLook()
    t = Theme()
    focused = (m.top.itemHasFocus = true)
    rowFocused = (m.top.rowHasFocus = true)

    if focused
        m.face.visible = true
        m.face.color = t.textWhite
        m.hairline.visible = false
        m.title.color = t.playerBg
        m.value.color = t.playerBg
    else
        m.face.visible = false
        m.hairline.visible = true
        m.hairline.color = t.borderSoft
        m.title.color = t.textPrimary
        m.value.color = t.textSecondary
    end if

    if rowFocused then m.top.opacity = 1.0 else m.top.opacity = 0.8
end sub
