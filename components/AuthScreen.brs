' AuthScreen - the first-run and post-logout decision screen.
'
' A centered column: brand lockup, one-line tagline and two actions (log in
' with Stremio, or continue as a local guest). The screen owns focus and key
' handling for the small stack; OK publishes one pushRequest, which MainScene
' routes. Back is swallowed by OnBackPressed so a not-logged-in launch cannot
' slip past the gate into the guest home beneath.

sub init()
    m.loginCard = m.top.FindNode("loginCard")
    m.guestCard = m.top.FindNode("guestCard")
    m.tagline = m.top.FindNode("authTagline")

    t = Theme()
    m.tagline.color = t.textSecondary

    ' The ScreenStack focuses the screen node itself; it has to accept focus
    ' for the stack's key events to reach OnKeyEvent.
    m.top.focusable = true
    m.rows = []
    m.selected = 0
end sub

function OnEnter(params as object) as void
    ' The language first: every word on the gate comes from the table.
    RefreshTexts()
    m.tagline.text = Lang("auth", "tagline")
    BuildRows()
    m.top.SetFocus(true)
end function

function OnExit() as void
end function

' Swallow Back: the only exits from this gate are the two actions or Home.
function OnBackPressed() as boolean
    return true
end function

sub BlurFocus()
    SetCardsFocus(false)
end sub

sub BuildRows()
    m.rows = []
    ' Primary path first: it is both the hierarchy and the default focus.
    m.rows.Push({
        action: "loginStremio"
        title: Lang("auth", "loginStremio")
    })
    m.rows.Push({
        action: "continueGuest"
        title: Lang("auth", "continueGuest")
    })

    cards = [m.loginCard, m.guestCard]
    for i = 0 to cards.Count() - 1
        if cards[i] = invalid or i >= m.rows.Count() then continue for
        row = m.rows[i]
        content = CreateObject("roSGNode", "ContentNode")
        content.title = row.title
        ' AuthOption reads this to pick its variant.
        content.id = row.action
        cards[i].itemContent = content
    end for
    m.selected = 0
    SetCardsFocus(true)
end sub

sub SetCardsFocus(rowHasFocus as boolean)
    if m.loginCard <> invalid then m.loginCard.itemHasFocus = (rowHasFocus and m.selected = 0)
    if m.guestCard <> invalid then m.guestCard.itemHasFocus = (rowHasFocus and m.selected = 1)
end sub

sub SelectRow()
    if m.selected < 0 or m.selected >= m.rows.Count() then return
    action = m.rows[m.selected].action
    if action = "continueGuest"
        m.top.pushRequest = { action: "continueGuest" }
    else if action = "loginStremio"
        m.top.pushRequest = { action: "startLogin" }
    end if
end sub

function OnKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "up"
        if m.selected > 0
            m.selected = m.selected - 1
            SetCardsFocus(true)
        end if
        return true
    else if key = "down"
        if m.selected < m.rows.Count() - 1
            m.selected = m.selected + 1
            SetCardsFocus(true)
        end if
        return true
    else if key = "OK"
        SelectRow()
        return true
    end if
    return false
end function
