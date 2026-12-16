' LinkStremioScreen — displays the link-code pairing UI.
'
' Observes the LinkStremioTask's qrcode/link fields to show the pairing info, and
' the result field to detect completion or failure. A spinner covers the create
' call, then a centered column appears the moment the scan URL is known — with
' the two instruction steps, a "Press OK to get a new code" hint and a countdown
' to the pairing deadline. The QR is NOT what reveals the screen: it loads into
' the already-visible column and fills in when it arrives, or is replaced by
' "QR code unavailable — use the link below" if it fails, so a slow or broken
' image can never hide the link the user can type by hand. OK on the revealed
' column asks MainScene to restart the flow, which swaps in a fresh task; this
' screen re-binds through the taskNode field observer. Back publishes a
' cancelLogin; MainScene cancels the task and pops to AuthScreen.

sub init()
    m.PAIR_LIFETIME_SECONDS = 300
    m.titleLabel = m.top.FindNode("pairTitle")
    m.qrPoster = m.top.FindNode("pairQr")
    m.qrFallback = m.top.FindNode("pairQrFallback")
    m.column = m.top.FindNode("pairColumn")

    m.step1Label = m.top.FindNode("pairStep1Line")
    m.timerLabel = m.top.FindNode("pairTimer")
    m.statusLabel = m.top.FindNode("pairStatus")
    m.refreshPlate = m.top.FindNode("pairRefreshPlate")
    m.refreshHint = m.top.FindNode("pairRefreshHint")
    m.loadingGroup = m.top.FindNode("pairLoading")
    m.spinnerAnim = m.top.FindNode("pairSpinnerAnim")
    m.ticker = m.top.FindNode("pairTicker")

    t = Theme()
    m.titleLabel.color = t.textPrimary
    m.qrFallback.color = t.textSecondary
    ' One type scale: steps share the same font and body color, the link is
    ' the only accent inside them.
    m.step1Label.drawingStyles = {
        default: { fontUri: "font:MediumSystemFont", color: t.textPrimary }
        link: { fontUri: "font:MediumSystemFont", color: t.accent }
    }
    m.top.FindNode("pairStep2").color = t.textPrimary
    m.timerLabel.color = t.textSecondary
    m.refreshHint.color = t.textPrimary
    m.statusLabel.color = t.textSecondary
    if m.refreshPlate <> invalid
        m.refreshPlate.color = t.tileFace
        refreshEffect = RoundedEffect(32, 2)
        if refreshEffect <> invalid and m.refreshPlate.HasField("effect")
            m.refreshPlate.effect = refreshEffect
            if refreshEffect.HasField("borderColor") then refreshEffect.borderColor = t.borderSoft
        end if
    end if

    ' The screen group itself takes focus at push (all its focusable children
    ' start inside the hidden column), which puts this subtree in the Roku focus
    ' chain. Without it, the push-time SetFocus cascade finds nothing focusable
    ' and the later button SetFocus after Reveal is silently dropped.
    m.top.focusable = true

    m.taskNode = invalid
    m.currentLink = invalid
    m.countdownSeconds = 0
    m.refreshing = false

    m.ticker.ObserveField("fire", "onTickerFire")
    m.top.ObserveField("taskNode", "onTaskNodeChanged")
end sub

function OnEnter(params as object) as void
    ' The language first, then the pairing copy: the title, the two steps, the
    ' QR fallback, the expiry line and the refresh hint all live in the markup
    ' as the English default.
    RefreshTexts()
    m.top.FindNode("pairTitle").text = Lang("link", "title")
    m.top.FindNode("pairStep2").text = Lang("link", "step2")
    m.top.FindNode("pairQrFallback").text = Lang("link", "qrUnavailable")
    m.top.FindNode("pairTimer").text = Lang("link", "expiresDefault")
    m.refreshHint.text = Lang("link", "newCodeHint")
    LayoutRefreshButton()
    ' The step-1 line is "<prefix><link>" — the prefix is a word of the table,
    ' and the table is only loaded now, so it is read here.
    m.STEP1_PREFIX = Lang("link", "step1Prefix")
    BindTask(m.top.taskNode)
end function

function OnExit() as void
    m.ticker.control = "stop"
end function

function OnBackPressed() as boolean
    m.top.pushRequest = { action: "cancelLogin" }
    return true
end function

sub BlurFocus()
end sub

' (Re)attach to a pairing task, resetting the UI to its loading pose. Rebinds
' safely: the previous task node's observers are dropped first so a stale worker
' can never write into this screen after a refresh. Task-written results are
' re-read so a task that settled before this screen started observing still
' lands on screen.
sub BindTask(task as object)
    if m.taskNode <> invalid then UnbindTask()
    m.taskNode = task
    if m.taskNode = invalid then return

    ResetUI()
    m.taskNode.ObserveField("link", "onTaskLink")
    m.taskNode.ObserveField("qrcode", "onTaskQrcode")
    m.taskNode.ObserveField("result", "onTaskResult")


    if m.taskNode.link <> invalid and m.taskNode.link <> "" and m.currentLink <> m.taskNode.link
        ShowLink(m.taskNode.link)
    end if
    if m.taskNode.qrcode <> invalid and m.taskNode.qrcode <> "" and m.qrPoster.uri <> m.taskNode.qrcode
        ShowQr(m.taskNode.qrcode)
    end if
    result = m.taskNode.result
    if result <> invalid then onTaskResult()
end sub

sub UnbindTask()
    if m.taskNode = invalid then return
    m.taskNode.UnobserveField("link")
    m.taskNode.UnobserveField("qrcode")
    m.taskNode.UnobserveField("result")
end sub

' MainScene swapped in a fresh task (refresh or initial). Rebinding resets the
' spinner/column to the loading pose and restarts the 5-minute countdown, so a
' requested new code shows a fresh UI with a clean clock.
sub onTaskNodeChanged()
    m.refreshing = false
    BindTask(m.top.taskNode)
end sub

' Back to the "fetching the QR" pose: spinner up, column down, countdown armed.
sub ResetUI()
    m.refreshing = false
    m.column.visible = false
    if m.loadingGroup <> invalid then m.loadingGroup.visible = true
    if m.spinnerAnim <> invalid then m.spinnerAnim.control = "start"
    m.qrPoster.uri = ""
    ' onQrLoadStatus hides the poster when an image fails. ResetUI has to put it
    ' back: without this, one failed fetch left the poster hidden for the rest of
    ' the session, so "Request new code" could never show a QR again — the
    ' fallback text stayed up permanently even once a good code arrived.
    m.qrPoster.visible = true
    m.qrFallback.visible = false
    m.currentLink = invalid
    m.step1Label.text = m.STEP1_PREFIX
    ' No placeholder ellipsis: an empty line is quieter and never reads as
    ' truncated text.
    m.statusLabel.text = ""
    m.timerLabel.visible = true
    StopCountdown()
end sub

sub onTaskLink()
    if m.taskNode = invalid then return
    link = m.taskNode.link
    if link = invalid or link = "" then link = "https://link.stremio.com"
    ShowLink(link)
end sub

sub ShowLink(link as string)
    if m.currentLink = link then return
    m.currentLink = link
    ' The scan URL tags <link> (accent green) inside the white step1 prefix; the
    ' two are one MultiStyleLabel line, so they stay glued as the URL changes.
    m.step1Label.text = m.STEP1_PREFIX + "<link>" + link + "</link>"
    ' The link is what the user needs; the QR is an enhancement on top of it.
    ' Reveal on the link and start the pairing clock here, NOT when the PNG
    ' lands: the whole screen used to stay behind a spinner until a network
    ' image resolved, so a slow or stuck QR fetch meant no code, no URL and no
    ' way out but Back. The poster still fills in when it loads, and still falls
    ' back to text when it cannot.
    Reveal()
    StartCountdown()
end sub

sub onTaskQrcode()
    if m.taskNode = invalid then return
    qrcode = m.taskNode.qrcode
    if qrcode <> invalid and qrcode <> ""
        ShowQr(qrcode)
    end if
end sub

sub ShowQr(url as string)
    m.qrPoster.uri = url
    m.qrPoster.ObserveField("loadStatus", "onQrLoadStatus")
    ' A task that settled before this screen started observing will not fire the
    ' observer again, so read the current status too.
    ' Poster.loadStatus is none / loading / ready / failed, per the Poster field
    ' reference. "ready" is the success value. This screen used to compare
    ' against "loaded", which is not one of the documented values, so neither
    ' branch ever matched and the QR only ever appeared because the poster is
    ' visible by default — the failure path below had never actually run.
    status = m.qrPoster.loadStatus
    if status = "ready" or status = "failed" then onQrLoadStatus()
end sub

' The QR image finished loading or failing — swap the poster for the fallback
' text. This no longer reveals anything or touches the clock: ShowLink owns both
' now, so the image is purely a decoration and cannot hold the screen hostage.
' A ready QR paints; a failure swaps in the text the user can actually read.
sub onQrLoadStatus()
    status = m.qrPoster.loadStatus
    if status = "failed"
        m.qrPoster.visible = false
        m.qrFallback.visible = true
    else if status = "ready"
        m.qrPoster.visible = true
        m.qrFallback.visible = false
    end if
end sub

' Swap the spinner for the column. Idempotent — callers (QR ready, QR failure,
' settled task result) may race; the first one wins.
sub Reveal()
    if m.column.visible then return
    if m.loadingGroup <> invalid then m.loadingGroup.visible = false
    if m.spinnerAnim <> invalid then m.spinnerAnim.control = "stop"
    m.column.visible = true
end sub

' A nested Button never gets native OK delivery in this architecture (screen
' Groups visible-toggled under the Scene; Roku forum "Button Nested In Group Does
' Not Receive buttonSelected") — OK bubbles straight up the focus chain. So the
' refresh is handled here by key alone: OK on the revealed column (the "Press OK
' to get a new code" hint) triggers onRefreshSelected. The screen group holds the
' actual focus (m.top.focusable) so this handler receives the press; while the
' spinner covers the column OK is ignored, and Back is the Scene's.
function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "OK" and m.column.visible
        onRefreshSelected()
        return true
    end if
    return false
end function

' Every second, tick the countdown toward the pairing deadline. The create API
' exposes no server expiry, so the countdown targets the task's own read-poll
' window — the moment it stops checking and reports "Login timed out".
sub StartCountdown()
    m.countdownSeconds = m.PAIR_LIFETIME_SECONDS
    UpdateTimerLabel()
    m.ticker.control = "start"
end sub

sub StopCountdown()
    m.ticker.control = "stop"
end sub

sub onTickerFire()
    m.countdownSeconds = m.countdownSeconds - 1
    if m.countdownSeconds <= 0
        m.countdownSeconds = 0
        StopCountdown()
    end if
    UpdateTimerLabel()
end sub

sub UpdateTimerLabel()
    minutes = Int(m.countdownSeconds / 60)
    seconds = m.countdownSeconds mod 60
    m.timerLabel.text = Fill(Lang("link", "expiresIn"), { time: minutes.ToStr() + ":" + Pad2(seconds) })
end sub

' The Effect node only exists on newer firmware; guarded so older devices
' simply paint the flat plate. Same pattern as the auth cards.
function RoundedEffect(radius as integer, borderWidth = 0 as integer) as dynamic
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

' The button hugs its label: measure the text, then size the plate with equal
' padding on both sides. A fixed plate width truncated longer translations.
sub LayoutRefreshButton()
    if m.refreshHint = invalid or m.refreshPlate = invalid then return
    m.refreshHint.width = 0
    m.refreshHint.height = 64
    textWidth = 0
    try
        rect = m.refreshHint.boundingRect()
        if rect <> invalid and rect.width <> invalid then textWidth = Int(rect.width)
    catch e
        textWidth = 0
    end try
    if textWidth <= 0 then textWidth = Len(m.refreshHint.text) * 14

    padding = 96
    plateWidth = textWidth + padding * 2
    if plateWidth < 360 then plateWidth = 360
    if plateWidth > 1720 then plateWidth = 1720
    x = Int((1920 - plateWidth) / 2)

    m.refreshPlate.translation = [x, 892]
    m.refreshPlate.width = plateWidth
    m.refreshPlate.height = 64
    m.refreshHint.translation = [x, 892]
    m.refreshHint.width = plateWidth
    m.refreshHint.height = 64
    ' Center the glyphs in the pill on both axes.
    m.refreshHint.horizAlign = "center"
    m.refreshHint.vertAlign = "center"
end sub

function Pad2(value as integer) as string
    if value < 10 then return "0" + value.ToStr()
    return value.ToStr()
end function

' Request a fresh code: the Scene clears the old task and swaps in a new one,
' which flows back through onTaskNodeChanged. Guarded so rapid OK presses can't
' stack a burst of refreshes.
sub onRefreshSelected()
    if m.refreshing then return
    m.refreshing = true
    m.top.pushRequest = { action: "refreshCode" }
end sub

sub onTaskResult()
    if m.taskNode = invalid then return
    result = m.taskNode.result
    if result = invalid then return
    if result.ok
        StopCountdown()
        Reveal()
        m.statusLabel.text = Lang("link", "loggedIn")
        m.top.pushRequest = { action: "completeLogin", authKey: result.authKey, user: result.user }
    else
        ' Failure stays on screen so the user can read the error; Back is the
        ' exit (it publishes cancelLogin) and the refresh button offers a fresh
        ' code. A transient network hiccup must not boot the user off the
        ' pairing screen. No countdown — there is no code to expire.
        msg = result.error
        if msg = invalid or msg = "" then msg = Lang("link", "loginFailed")
        StopCountdown()
        m.timerLabel.visible = false
        Reveal()
        m.statusLabel.text = msg
    end if
end sub
