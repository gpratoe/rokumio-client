sub init()
    m.top.visible = false
    m.picker = m.top.FindNode("subtitlePickerRoot")
    m.subtitleContent = m.top.FindNode("subtitlePickerContent")
    m.audioContent = m.top.FindNode("audioPickerContent")
    m.subtitlePanel = m.top.FindNode("subtitlePickerPanel")
    m.audioPanel = m.top.FindNode("audioPickerPanel")
    m.subtitleLeftDivider = m.top.FindNode("subtitlePickerLeftDivider")
    m.subtitleDivider = m.top.FindNode("subtitlePickerDivider")
    m.syncDivider = m.top.FindNode("subtitleSyncDivider")
    m.subtitleRightDivider = m.top.FindNode("subtitlePickerRightDivider")
    m.syncHeader = m.top.FindNode("subtitleSyncHeader")
    m.languageHeaderUnderline = m.top.FindNode("subtitleLanguageHeaderUnderline")
    m.trackHeaderUnderline = m.top.FindNode("subtitleTrackHeaderUnderline")
    m.syncHeaderUnderline = m.top.FindNode("subtitleSyncHeaderUnderline")
    m.syncGroup = m.top.FindNode("subtitleSyncGroup")
    m.syncPlusHighlight = m.top.FindNode("subtitleSyncPlusHighlight")
    m.syncPlusPulse = m.top.FindNode("subtitleSyncPlusPulse")
    m.syncPlus = m.top.FindNode("subtitleSyncPlus")
    m.syncValue = m.top.FindNode("subtitleSyncValue")
    m.syncMinusHighlight = m.top.FindNode("subtitleSyncMinusHighlight")
    m.syncMinusPulse = m.top.FindNode("subtitleSyncMinusPulse")
    m.syncMinus = m.top.FindNode("subtitleSyncMinus")
    m.syncHint = m.top.FindNode("subtitleSyncHint")
    m.syncEmbeddedNote = m.top.FindNode("subtitleSyncEmbeddedNote")
    m.trackFocusLineTop = m.top.FindNode("subtitleTrackFocusLineTop")
    m.trackFocusLineBottom = m.top.FindNode("subtitleTrackFocusLineBottom")
    m.languageLoopSeparator = m.top.FindNode("subtitleLanguageLoopSeparator")
    m.languageLoopRule = m.top.FindNode("subtitleLanguageLoopRule")
    m.languageFadeTop = m.top.FindNode("subtitleLanguageFadeTop")
    m.languageFadeBottom = m.top.FindNode("subtitleLanguageFadeBottom")
    m.audioFadeTop = m.top.FindNode("audioFadeTop")
    m.audioFadeBottom = m.top.FindNode("audioFadeBottom")
    m.audioLoopSeparator = m.top.FindNode("audioLoopSeparator")
    m.audioLoopRule = m.top.FindNode("audioLoopRule")
    m.embeddedSection = m.top.FindNode("subtitleEmbeddedSection")
    m.addonsSection = m.top.FindNode("subtitleAddonsSection")
    m.title = m.top.FindNode("subtitlePickerTitle")
    m.languageHeader = m.top.FindNode("subtitlePickerLanguageHeader")
    m.trackHeader = m.top.FindNode("subtitlePickerTrackHeader")
    m.audioHeader = m.top.FindNode("audioPickerHeader")
    m.audioHeaderUnderline = m.top.FindNode("audioHeaderUnderline")
    m.audioLeftDivider = m.top.FindNode("audioLeftDivider")
    m.audioRightDivider = m.top.FindNode("audioRightDivider")
    m.audioEmpty = m.top.FindNode("audioPickerEmpty")
    m.empty = m.top.FindNode("subtitlePickerEmpty")
    m.arabicFont = m.top.FindNode("subtitleArabicFont")
    m.pickerFontCache = {}
    m.layout = SubtitlePickerLayout()

    t = Theme()
    if m.subtitlePanel <> invalid then m.subtitlePanel.color = "0x000000DC"
    if m.audioPanel <> invalid then m.audioPanel.color = "0x000000DC"
    if m.title <> invalid then m.title.color = t.textWhite
    if m.languageHeader <> invalid then m.languageHeader.color = t.playerTextMuted
    if m.trackHeader <> invalid then m.trackHeader.color = t.playerTextMuted
    if m.syncHeader <> invalid then m.syncHeader.color = t.playerTextMuted
    if m.languageHeaderUnderline <> invalid then m.languageHeaderUnderline.color = t.textWhite
    if m.trackHeaderUnderline <> invalid then m.trackHeaderUnderline.color = t.textWhite
    if m.syncHeaderUnderline <> invalid then m.syncHeaderUnderline.color = t.textWhite
    if m.subtitleLeftDivider <> invalid then m.subtitleLeftDivider.color = t.borderSoft
    if m.subtitleDivider <> invalid then m.subtitleDivider.color = t.borderSoft
    if m.syncDivider <> invalid then m.syncDivider.color = t.borderSoft
    if m.subtitleRightDivider <> invalid then m.subtitleRightDivider.color = t.borderSoft
    if m.syncValue <> invalid then m.syncValue.color = t.textWhite
    if m.syncHint <> invalid then m.syncHint.color = t.playerTextMuted
    if m.syncPlus <> invalid then m.syncPlus.color = t.textWhite
    if m.syncMinus <> invalid then m.syncMinus.color = t.textWhite

    if m.syncPlusHighlight <> invalid
        m.syncPlusHighlight.color = t.textWhite
        m.syncPlusHighlight.opacity = 0.0
        m.syncPlusHighlight.visible = false
    end if
    if m.syncMinusHighlight <> invalid
        m.syncMinusHighlight.color = t.textWhite
        m.syncMinusHighlight.opacity = 0.0
        m.syncMinusHighlight.visible = false
    end if
    if m.trackFocusLineTop <> invalid then m.trackFocusLineTop.color = t.textWhite
    if m.trackFocusLineBottom <> invalid then m.trackFocusLineBottom.color = t.textWhite
    if m.languageLoopRule <> invalid then m.languageLoopRule.color = t.playerTextMuted
    panelDim = "0x000000DC"
    if m.languageFadeTop <> invalid then m.languageFadeTop.blendColor = panelDim
    if m.languageFadeBottom <> invalid then m.languageFadeBottom.blendColor = panelDim
    if m.audioFadeTop <> invalid then m.audioFadeTop.blendColor = panelDim
    if m.audioFadeBottom <> invalid then m.audioFadeBottom.blendColor = panelDim
    if m.audioLoopRule <> invalid then m.audioLoopRule.color = t.playerTextMuted

    ' Roku OS 16+ can shader-round rectangles. Keep only a slight softening on
    ' corners; older devices simply retain the square-corner fallback.
    m.controlEffect = CreatePickerEffect(m.layout.effects.controlRadius, t.borderSoft, 0)
    syncCircleRadius = Int(m.layout.sync.buttonSize / 2)
    ApplyPickerEffect(m.syncPlusHighlight, CreatePickerEffect(syncCircleRadius, "0x00000000", 0))
    ApplyPickerEffect(m.syncMinusHighlight, CreatePickerEffect(syncCircleRadius, "0x00000000", 0))
    if m.audioHeader <> invalid then m.audioHeader.color = t.textWhite
    if m.audioHeaderUnderline <> invalid then m.audioHeaderUnderline.color = t.textWhite
    if m.audioLeftDivider <> invalid then m.audioLeftDivider.color = t.textWhite
    if m.audioRightDivider <> invalid then m.audioRightDivider.color = t.textWhite
    if m.audioEmpty <> invalid then m.audioEmpty.color = t.playerTextMuted
    if m.empty <> invalid then m.empty.color = t.playerTextMuted

    m.measureLabel = CreateObject("roSGNode", "Label")
    m.measureLabel.visible = false
    m.top.appendChild(m.measureLabel)

    m.languageSlots = []
    m.trackSlots = []
    m.audioSlots = []
    for i = 1 to SUBTITLE_PICKER_LANGUAGE_SLOTS()
        suffix = i.ToStr()
        langText = m.top.FindNode("subtitleLanguageText" + suffix)
        langBg = m.top.FindNode("subtitleLanguageBg" + suffix)
        langCheck = m.top.FindNode("subtitleLanguageCheck" + suffix)
        langFont = invalid
        if langText <> invalid then langFont = langText.font
        m.languageSlots.Push({
            group: m.top.FindNode("subtitleLanguageSlot" + suffix)
            text: langText
            bg: langBg
            check: langCheck
            defaultFont: langFont
        })
        ApplyPickerEffect(langBg, m.controlEffect)
    end for
    for i = 1 to SUBTITLE_PICKER_AUDIO_SLOTS()
        suffix = i.ToStr()
        audioText = m.top.FindNode("audioTrackText" + suffix)
        audioBg = m.top.FindNode("audioTrackBg" + suffix)
        audioCheck = m.top.FindNode("audioTrackCheck" + suffix)
        audioFont = invalid
        if audioText <> invalid then audioFont = audioText.font
        m.audioSlots.Push({
            group: m.top.FindNode("audioTrackSlot" + suffix)
            bg: audioBg
            check: audioCheck
            text: audioText
            defaultFont: audioFont
        })
        ApplyPickerEffect(audioBg, m.controlEffect)
    end for
    for i = 1 to SUBTITLE_PICKER_TRACK_SLOTS()
        suffix = i.ToStr()
        trackText = m.top.FindNode("subtitleTrackText" + suffix)
        trackBg = m.top.FindNode("subtitleTrackBg" + suffix)
        trackCheck = m.top.FindNode("subtitleTrackCheck" + suffix)
        trackFont = invalid
        if trackText <> invalid then trackFont = trackText.font
        m.trackSlots.Push({
            group: m.top.FindNode("subtitleTrackSlot" + suffix)
            text: trackText
            bg: trackBg
            check: trackCheck
            defaultFont: trackFont
        })
        ApplyPickerEffect(trackBg, m.controlEffect)
    end for

    ApplyPickerLayout()

    m.isOpen = false
    m.mode = "subtitles"
    m.column = 0
    m.subtitleTracks = []
    m.embeddedLanguages = []
    m.addonLanguages = []
    m.languageItems = []
    m.languageListIndex = 0
    m.languageListOffset = 0
    m.languageSource = "off"
    m.languageIndex = -1
    m.trackOptions = []
    m.trackIndex = 0
    m.trackOffset = 0
    m.audioOptions = []
    m.audioIndex = 0
    m.audioOffset = 0
    m.selectedTrackName = ""
    m.selectedSource = "off"
    m.selectedSubtitleIndex = -1
    m.selectedAudioTrack = ""
    m.subtitleDelaySeconds = 0.0
    m.subtitleDelayEnabled = false

    m.top.ObserveField("open", "onOpenChanged")
    m.top.ObserveField("subtitleTracks", "onDataChanged")
    m.top.ObserveField("audioTracks", "onDataChanged")
    m.top.ObserveField("selectedAudioTrack", "onDataChanged")
    m.top.ObserveField("subtitleDelaySeconds", "onDelayChanged")
    m.top.ObserveField("subtitleDelayEnabled", "onDelayChanged")
    RefreshPickerTexts()
end sub

function CreatePickerEffect(radius as integer, borderColor as string, borderWidth as integer) as dynamic
    effect = invalid
    try
        effectType = "Eff" + "ect"
        effect = CreateObject("roSGNode", effectType)
        if effect = invalid then return invalid
        if effect.HasField("supported") and not effect.supported then return invalid
        if effect.HasField("borderRadius") then effect.borderRadius = [radius]
        if effect.HasField("borderColor") then effect.borderColor = borderColor
        if effect.HasField("borderWidth") then effect.borderWidth = borderWidth
    catch e
        return invalid
    end try
    return effect
end function

sub ApplyPickerEffect(node as dynamic, effect as dynamic)
    if node = invalid or effect = invalid then return
    if node.HasField("effect") then node.effect = effect
end sub

sub ApplyPickerLayout()
    layout = m.layout
    if layout = invalid then return
    if m.subtitleContent <> invalid then m.subtitleContent.clippingRect = [layout.panel.x, layout.panel.y, layout.panel.width, layout.panel.height]

    ApplyPickerNodeLayout(m.subtitlePanel, layout.panel)
    ApplyPickerNodeLayout(m.audioPanel, layout.audioPanel)
    ApplyPickerNodeLayout(m.title, layout.title)
    ApplyPickerNodeLayout(m.languageHeader, layout.languageHeader)
    ApplyPickerNodeLayout(m.trackHeader, layout.trackHeader)
    languageSectionX = layout.leftDivider.x
    languageSectionW = layout.divider.x - layout.leftDivider.x
    trackSectionX = layout.divider.x
    trackSectionW = layout.syncDivider.x - layout.divider.x
    syncSectionX = layout.syncDivider.x
    syncSectionW = layout.rightDivider.x - layout.syncDivider.x
    underlineY = layout.languageHeader.y + layout.languageHeader.height + 10
    panelTop = layout.panel.y
    panelH = layout.panel.height
    ApplyPickerNodeLayout(m.languageHeaderUnderline, { x: languageSectionX, y: underlineY, width: languageSectionW, height: 2 })
    ApplyPickerNodeLayout(m.trackHeaderUnderline, { x: trackSectionX, y: underlineY, width: trackSectionW, height: 2 })
    if layout.syncHeader <> invalid then ApplyPickerNodeLayout(m.syncHeaderUnderline, { x: syncSectionX, y: underlineY, width: syncSectionW, height: 2 })
    if layout.leftDivider <> invalid then ApplyPickerNodeLayout(m.subtitleLeftDivider, { x: layout.leftDivider.x, y: panelTop, width: layout.leftDivider.width, height: panelH })
    ApplyPickerNodeLayout(m.subtitleDivider, { x: layout.divider.x, y: panelTop, width: layout.divider.width, height: panelH })
    ApplyPickerNodeLayout(m.syncDivider, { x: layout.syncDivider.x, y: panelTop, width: layout.syncDivider.width, height: panelH })
    if layout.rightDivider <> invalid then ApplyPickerNodeLayout(m.subtitleRightDivider, { x: layout.rightDivider.x, y: panelTop, width: layout.rightDivider.width, height: panelH })
    ApplyPickerNodeLayout(m.empty, layout.empty)
    loopLayout = layout.language.loopSeparator
    loopY = Int((layout.language.rowHeight - loopLayout.height) / 2)
    if m.languageLoopRule <> invalid
        m.languageLoopRule.translation = [0, loopY]
        m.languageLoopRule.width = layout.language.width
        m.languageLoopRule.height = loopLayout.height
        m.languageLoopRule.opacity = loopLayout.opacity
    end if

    fadeRows = layout.language.edgeFadeRows
    fadeHeight = layout.language.rowHeight + (fadeRows - 1) * layout.language.pitch
    ApplyPickerNodeLayout(m.languageFadeTop, {
        x: layout.panel.x
        y: layout.language.y
        width: layout.panel.width
        height: fadeHeight
    })
    ApplyPickerNodeLayout(m.languageFadeBottom, {
        x: layout.panel.x
        y: SubtitlePickerLanguageRowY(layout.language.slots - fadeRows)
        width: layout.panel.width
        height: fadeHeight
    })
    if m.languageFadeTop <> invalid then m.languageFadeTop.loadDisplayMode = "scaleToFill"
    if m.languageFadeBottom <> invalid then m.languageFadeBottom.loadDisplayMode = "scaleToFill"

    for i = 0 to m.languageSlots.Count() - 1
        slot = m.languageSlots[i]
        row = layout.language
        if slot.group <> invalid then slot.group.translation = [row.x, SubtitlePickerLanguageRowY(i)]
        SetPickerNodeSize(slot.bg, row.width, row.rowHeight)
        if slot.bg <> invalid then slot.bg.translation = [0, 0]
        if slot.check <> invalid
            checkY = Int((row.rowHeight - row.checkHeight) / 2)
            checkX = row.width - row.checkRightInset - row.checkWidth
            slot.check.translation = [checkX, checkY]
            slot.check.width = row.checkWidth
            slot.check.height = row.checkHeight
        end if
        if slot.text <> invalid
            slot.text.translation = [row.textInsetX, row.textInsetY]
            slot.text.width = row.width - row.textInsetX - row.textRightInset
            slot.text.height = row.textHeight
        end if
    end for

    trackLayout = layout.tracks
    if m.trackFocusLineTop <> invalid then m.trackFocusLineTop.visible = false
    if m.trackFocusLineBottom <> invalid then m.trackFocusLineBottom.visible = false
    for i = 0 to m.trackSlots.Count() - 1
        slot = m.trackSlots[i]
        if slot.group <> invalid then slot.group.translation = [trackLayout.x, SubtitlePickerTrackRowY(i)]
        SetPickerNodeSize(slot.bg, trackLayout.width, trackLayout.rowHeight)
        if slot.bg <> invalid then slot.bg.translation = [0, 0]
        if slot.check <> invalid
            checkY = Int((trackLayout.rowHeight - trackLayout.checkHeight) / 2)
            checkX = trackLayout.width - trackLayout.checkRightInset - trackLayout.checkWidth
            slot.check.translation = [checkX, checkY]
            slot.check.width = trackLayout.checkWidth
            slot.check.height = trackLayout.checkHeight
        end if
        if slot.text <> invalid
            slot.text.translation = [trackLayout.textInsetX, trackLayout.textInsetY]
            slot.text.width = trackLayout.width - trackLayout.textInsetX - trackLayout.textRightInset
            slot.text.height = trackLayout.textHeight
        end if
    end for

    ApplyPickerNodeLayout(m.audioHeader, layout.audio.header)
    audioUnderlineY = layout.audio.header.y + layout.audio.header.height + 10
    ApplyPickerNodeLayout(m.audioHeaderUnderline, { x: layout.audioPanel.x, y: audioUnderlineY, width: layout.audioPanel.width, height: 2 })
    ApplyPickerNodeLayout(m.audioLeftDivider, { x: layout.audioPanel.x, y: layout.audioPanel.y, width: 2, height: layout.audioPanel.height })
    ApplyPickerNodeLayout(m.audioRightDivider, { x: layout.audioPanel.x + layout.audioPanel.width - 2, y: layout.audioPanel.y, width: 2, height: layout.audioPanel.height })
    ApplyPickerNodeLayout(m.audioEmpty, layout.audio.empty)
    audioLayout = layout.audio.rows
    for i = 0 to m.audioSlots.Count() - 1
        slot = m.audioSlots[i]
        if slot.group <> invalid then slot.group.translation = [audioLayout.x, SubtitlePickerAudioRowY(i)]
        SetPickerNodeSize(slot.bg, audioLayout.width, audioLayout.height)
        if slot.bg <> invalid then slot.bg.translation = [0, 0]
        if slot.check <> invalid
            checkY = Int((audioLayout.height - audioLayout.checkHeight) / 2)
            checkX = audioLayout.width - audioLayout.checkRightInset - audioLayout.checkWidth
            slot.check.translation = [checkX, checkY]
            slot.check.width = audioLayout.checkWidth
            slot.check.height = audioLayout.checkHeight
        end if
        if slot.text <> invalid
            slot.text.translation = [audioLayout.textInsetX, audioLayout.textInsetY]
            slot.text.width = audioLayout.width - audioLayout.textInsetX - audioLayout.textRightInset
            slot.text.height = audioLayout.textHeight
        end if
    end for

    audioFadeRows = layout.audio.edgeFadeRows
    audioFadeHeight = audioLayout.height + (audioFadeRows - 1) * audioLayout.pitch
    ApplyPickerNodeLayout(m.audioFadeTop, {
        x: audioLayout.x
        y: audioLayout.y
        width: audioLayout.width
        height: audioFadeHeight
    })
    ApplyPickerNodeLayout(m.audioFadeBottom, {
        x: audioLayout.x
        y: SubtitlePickerAudioRowY(layout.audio.slots - audioFadeRows)
        width: audioLayout.width
        height: audioFadeHeight
    })
    if m.audioFadeTop <> invalid then m.audioFadeTop.loadDisplayMode = "scaleToFill"
    if m.audioFadeBottom <> invalid then m.audioFadeBottom.loadDisplayMode = "scaleToFill"

    audioLoop = layout.audio.loopSeparator
    audioLoopY = Int((audioLayout.height - audioLoop.height) / 2)
    if m.audioLoopRule <> invalid
        m.audioLoopRule.translation = [0, audioLoopY]
        m.audioLoopRule.width = audioLayout.width
        m.audioLoopRule.height = audioLoop.height
        m.audioLoopRule.opacity = audioLoop.opacity
    end if

    if layout.syncHeader <> invalid then ApplyPickerNodeLayout(m.syncHeader, layout.syncHeader)
    syncLayout = layout.sync
    if syncLayout <> invalid
        if m.syncGroup <> invalid then m.syncGroup.translation = [syncLayout.x, syncLayout.y]
        centerX = Int((syncLayout.width - syncLayout.buttonSize) / 2)
        plusY = syncLayout.plusY - syncLayout.y
        minusY = syncLayout.minusY - syncLayout.y

        if m.syncPlusHighlight <> invalid
            m.syncPlusHighlight.translation = [centerX - 1, plusY]
            m.syncPlusHighlight.width = syncLayout.buttonSize
            m.syncPlusHighlight.height = syncLayout.buttonSize
        end if
        if m.syncPlus <> invalid
            m.syncPlus.translation = [centerX, plusY + 2]
            m.syncPlus.width = syncLayout.buttonSize
            m.syncPlus.height = syncLayout.buttonSize
        end if
        if m.syncValue <> invalid
            m.syncValue.translation = [0, syncLayout.valueY - syncLayout.y]
            m.syncValue.width = syncLayout.width
            m.syncValue.height = syncLayout.valueHeight
        end if

        if m.syncMinusHighlight <> invalid
            m.syncMinusHighlight.translation = [centerX - 1, minusY]
            m.syncMinusHighlight.width = syncLayout.buttonSize
            m.syncMinusHighlight.height = syncLayout.buttonSize
        end if
        if m.syncMinus <> invalid
            m.syncMinus.translation = [centerX, minusY + 2]
            m.syncMinus.width = syncLayout.buttonSize
            m.syncMinus.height = syncLayout.buttonSize
        end if
        if m.syncHint <> invalid
            m.syncHint.translation = [20, syncLayout.hintY - syncLayout.y]
            m.syncHint.width = syncLayout.width - 40
            m.syncHint.height = syncLayout.hintHeight
        end if
        if m.syncEmbeddedNote <> invalid
            m.syncEmbeddedNote.translation = [20, syncLayout.valueY - syncLayout.y - 20]
            m.syncEmbeddedNote.width = syncLayout.width - 40
            m.syncEmbeddedNote.height = 120
        end if
    end if
end sub

sub ApplyPickerNodeLayout(node as dynamic, rect as object)
    if node = invalid or rect = invalid then return
    node.translation = [rect.x, rect.y]
    node.width = rect.width
    node.height = rect.height
end sub

sub SetPickerNodeSize(node as dynamic, width as integer, height as integer)
    if node = invalid then return
    node.width = width
    node.height = height
end sub

sub RefreshPickerTexts()
    if m.stores = invalid or m.stores.texts = invalid
        scene = m.top.getScene()
        if scene <> invalid
            host = scene.findNode("storeHost")
            if host <> invalid then m.stores = { texts: host }
        end if
    end if
    RefreshTexts()
end sub

function SUBTITLE_PICKER_LANGUAGE_SLOTS() as integer
    layout = SubtitlePickerLayout()
    return layout.language.slots
end function

function SUBTITLE_PICKER_AUDIO_SLOTS() as integer
    layout = SubtitlePickerLayout()
    return layout.audio.slots
end function

function SUBTITLE_PICKER_TRACK_SLOTS() as integer
    layout = SubtitlePickerLayout()
    return layout.tracks.slots
end function

sub onOpenChanged()
    if m.top.open = true
        OpenPicker()
    else
        ClosePicker(false)
    end if
end sub

sub onDataChanged()
    if m.isOpen then RefreshPicker()
end sub

sub onDelayChanged()
    m.subtitleDelaySeconds = SubtitleDelayClamp(m.top.subtitleDelaySeconds)
    m.subtitleDelayEnabled = (m.top.subtitleDelayEnabled = true)
    if m.isOpen
        if m.column = 3 and not CanShowSync()
            if m.trackOptions <> invalid and m.trackOptions.Count() > 0
                m.column = 2
            else
                m.column = 0
            end if
            Render()
        else
            RenderSyncControls()
        end if
    end if
end sub

sub OpenPicker()
    RefreshPickerTexts()
    m.subtitleTracks = []
    if m.top.subtitleTracks <> invalid then m.subtitleTracks = m.top.subtitleTracks
    m.audioOptions = BuildAudioOptions(m.top.audioTracks)
    m.selectedTrackName = m.top.selectedSubtitleTrackName
    m.selectedSource = m.top.selectedSubtitleSource
    m.selectedSubtitleIndex = m.top.selectedSubtitleIndex
    m.selectedAudioTrack = m.top.selectedAudioTrack
    m.subtitleDelaySeconds = SubtitleDelayClamp(m.top.subtitleDelaySeconds)
    m.subtitleDelayEnabled = (m.top.subtitleDelayEnabled = true)
    m.mode = m.top.mode
    if m.mode <> "audio" then m.mode = "subtitles"

    groups = RebuildSubtitleLanguageGroups(m.subtitleTracks)
    m.embeddedLanguages = groups.embedded
    m.addonLanguages = groups.addon

    m.languageItems = BuildSubtitleLanguageItems(m.embeddedLanguages, m.addonLanguages)
    m.languageListIndex = SubtitleLanguageListIndexForSelection(m.languageItems, m.selectedSource, m.selectedTrackName, m.selectedSubtitleIndex, m.embeddedLanguages, m.addonLanguages, m.subtitleTracks)
    SyncLanguageFromList()
    EnsureLanguageVisible()
    BuildTrackOptions()
    m.audioOptions = BuildAudioOptions(m.top.audioTracks)
    m.audioIndex = AudioOptionForSelection(m.audioOptions, m.selectedAudioTrack)
    if m.audioIndex < 0 then m.audioIndex = 0
    if m.audioOptions.Count() > 0 and m.audioIndex < m.audioOptions.Count() and m.audioOptions[m.audioIndex] <> invalid and m.audioOptions[m.audioIndex].kind = "loopSeparator"
        for i = 0 to m.audioOptions.Count() - 1
            if m.audioOptions[i] = invalid or m.audioOptions[i].kind <> "loopSeparator"
                m.audioIndex = i
                exit for
            end if
        end for
    end if
    ' Do not guess selection when current audio track is unknown.
    EnsureAudioVisible()

    m.isOpen = true
    m.top.visible = true
    m.picker.visible = true
    m.subtitleContent.visible = (m.mode = "subtitles")
    m.audioContent.visible = (m.mode = "audio")
    if m.mode = "audio" then m.column = 5 else m.column = 0
    m.picker.SetFocus(true)
    Render()
end sub

sub ClosePicker(emit as boolean)
    wasOpen = m.isOpen
    m.isOpen = false
    m.top.visible = false
    if m.picker <> invalid then m.picker.visible = false
    if m.subtitleContent <> invalid then m.subtitleContent.visible = false
    if m.audioContent <> invalid then m.audioContent.visible = false
    m.top.open = false
    if emit and wasOpen then m.top.closeRequested = true
end sub

sub RefreshPicker()
    m.subtitleTracks = []
    if m.top.subtitleTracks <> invalid then m.subtitleTracks = m.top.subtitleTracks
    m.selectedTrackName = m.top.selectedSubtitleTrackName
    m.selectedSource = m.top.selectedSubtitleSource
    m.selectedSubtitleIndex = m.top.selectedSubtitleIndex
    m.selectedAudioTrack = m.top.selectedAudioTrack
    groups = RebuildSubtitleLanguageGroups(m.subtitleTracks)
    m.embeddedLanguages = groups.embedded
    m.addonLanguages = groups.addon
    m.languageItems = BuildSubtitleLanguageItems(m.embeddedLanguages, m.addonLanguages)
    if m.languageListIndex >= m.languageItems.Count() then m.languageListIndex = m.languageItems.Count() - 1
    if m.languageListIndex < 0 then m.languageListIndex = 0
    SyncLanguageFromList()
    EnsureLanguageVisible()
    BuildTrackOptions()
    m.audioOptions = BuildAudioOptions(m.top.audioTracks)
    m.audioIndex = AudioOptionForSelection(m.audioOptions, m.selectedAudioTrack)
    if m.audioIndex < 0 then m.audioIndex = 0
    if m.audioOptions.Count() > 0 and m.audioIndex >= 0 and m.audioIndex < m.audioOptions.Count() and m.audioOptions[m.audioIndex] <> invalid and m.audioOptions[m.audioIndex].kind = "loopSeparator"
        for i = 0 to m.audioOptions.Count() - 1
            if m.audioOptions[i] = invalid or m.audioOptions[i].kind <> "loopSeparator"
                m.audioIndex = i
                exit for
            end if
        end for
    end if
    ' Do not guess selection when current audio track is unknown.
    EnsureAudioVisible()
    Render()
end sub

function RebuildSubtitleLanguageGroups(tracks as object) as object
    embedded = []
    addons = []
    embeddedByKey = {}
    addonByKey = {}
    if tracks = invalid then return { embedded: embedded, addon: addons }
    for i = 0 to tracks.Count() - 1
        track = tracks[i]
        if track <> invalid and track.trackName <> ""
            info = SubtitleLanguageGroupInfo({ lang: track.lang, langName: track.langName })
            key = info.key
            if key = "" then key = "unknown"
            groups = addons
            byKey = addonByKey
            if track.source = "embedded"
                groups = embedded
                byKey = embeddedByKey
            end if
            group = invalid
            if byKey.DoesExist(key) then group = byKey[key]
            if group = invalid
                group = { key: key, label: info.label, indexes: [] }
                byKey[key] = group
                groups.Push(group)
            end if
            group.indexes.Push(i)
        end if
    end for
    return { embedded: embedded, addon: addons }
end function

function BuildSubtitleLanguageItems(embeddedLanguages as object, addonLanguages as object) as object
    items = []
    items.Push({ kind: "off", source: "off", label: Lang("common", "off"), key: "off", groupIndex: -1 })
    if embeddedLanguages.Count() > 0
        items.Push({ kind: "separator", source: "embedded", label: Lang("player", "subtitlePickerEmbedded"), key: "", groupIndex: -1 })
        for i = 0 to embeddedLanguages.Count() - 1
            g = embeddedLanguages[i]
            items.Push({ kind: "language", source: "embedded", label: g.label, key: g.key, groupIndex: i })
        end for
    end if
    if addonLanguages.Count() > 0
        items.Push({ kind: "separator", source: "addon", label: Lang("player", "subtitlePickerAddons"), key: "", groupIndex: -1 })
        for i = 0 to addonLanguages.Count() - 1
            g = addonLanguages[i]
            items.Push({ kind: "language", source: "addon", label: g.label, key: g.key, groupIndex: i })
        end for
    end if
    return items
end function

function SubtitleLanguageListSelectableIndex(items as object, index as integer) as boolean
    if items = invalid then return false
    if index < 0 or index >= items.Count() then return false
    return items[index].kind <> "separator" and items[index].kind <> "loopSeparator"
end function

function NextSelectableLanguageListIndex(items as object, fromIndex as integer, delta as integer) as integer
    if items = invalid or items.Count() = 0 then return fromIndex
    i = fromIndex
    for attempts = 1 to items.Count()
        i = i + delta
        if i < 0 or i >= items.Count() then return fromIndex
        if SubtitleLanguageListSelectableIndex(items, i) then return i
    end for
    return fromIndex
end function

function SubtitleLanguageListIndexForSelection(items as object, selectedSource as string, selectedTrackName as string, selectedSubtitleIndex as integer, embeddedLanguages as object, addonLanguages as object, tracks as object) as integer
    if items = invalid then return 0
    if selectedSource = "off" or selectedTrackName = "" then
        if selectedSubtitleIndex < 0 then return 0
        selectedSource = "addon"
    end if
    selectedGroup = -1
    groups = addonLanguages
    if selectedSource = "embedded" then groups = embeddedLanguages
    for i = 0 to groups.Count() - 1
        for each trackIndex in groups[i].indexes
            if trackIndex >= 0 and trackIndex < tracks.Count()
                track = tracks[trackIndex]
                if selectedTrackName <> "" and track.trackName = selectedTrackName then selectedGroup = i
                if selectedTrackName = "" and selectedSource = "addon" and track.rawIndex = selectedSubtitleIndex then selectedGroup = i
            end if
        end for
        if selectedGroup >= 0 then exit for
    end for
    if selectedGroup < 0
        for i = 0 to items.Count() - 1
            item = items[i]
            if item.kind = "language" and item.source = selectedSource then return i
        end for
        return 0
    end if
    for i = 0 to items.Count() - 1
        item = items[i]
        if item.kind = "language" and item.source = selectedSource and item.groupIndex = selectedGroup then return i
    end for
    return 0
end function

sub SyncLanguageFromList()
    if m.languageItems = invalid or m.languageItems.Count() = 0
        m.languageSource = "off"
        m.languageIndex = -1
        return
    end if
    if m.languageListIndex < 0 then m.languageListIndex = 0
    if m.languageListIndex >= m.languageItems.Count() then m.languageListIndex = m.languageItems.Count() - 1
    if not SubtitleLanguageListSelectableIndex(m.languageItems, m.languageListIndex)
        m.languageListIndex = NextSelectableLanguageListIndex(m.languageItems, m.languageListIndex, 1)
        if not SubtitleLanguageListSelectableIndex(m.languageItems, m.languageListIndex)
            m.languageListIndex = NextSelectableLanguageListIndex(m.languageItems, m.languageListIndex, -1)
        end if
    end if
    item = m.languageItems[m.languageListIndex]
    m.languageSource = item.source
    if item.kind = "language"
        m.languageIndex = item.groupIndex
    else
        m.languageIndex = -1
    end if
end sub

function BuildTrackOptionsFor(source as string, groupIndex as integer, tracks as object, embeddedLanguages as object, addonLanguages as object) as object
    options = []
    groups = addonLanguages
    if source = "embedded" then groups = embeddedLanguages
    if groupIndex < 0 or groupIndex >= groups.Count() then return options
    for each trackIndex in groups[groupIndex].indexes
        if trackIndex < 0 or trackIndex >= tracks.Count() then continue for
        track = tracks[trackIndex]
        options.Push({
            index: trackIndex
            label: SubtitleTrackOptionLabel(options.Count() + 1)
            source: track.source
            trackName: track.trackName
            rawIndex: track.rawIndex
            lang: track.lang
        })
    end for
    return options
end function

sub BuildTrackOptions()
    m.trackOptions = BuildTrackOptionsFor(m.languageSource, m.languageIndex, m.subtitleTracks, m.embeddedLanguages, m.addonLanguages)
    m.trackIndex = TrackOptionForSelection(m.trackOptions, m.selectedTrackName, m.selectedSubtitleIndex)
    if m.trackIndex < 0 and m.trackOptions.Count() > 0 then m.trackIndex = 0
    m.trackOffset = 0
    EnsureTrackVisible()
end sub

function TrackOptionForSelection(options as object, selectedTrackName as string, selectedSubtitleIndex as integer) as integer
    if options = invalid or options.Count() = 0 then return -1
    if selectedTrackName <> ""
        for i = 0 to options.Count() - 1
            if options[i].trackName = selectedTrackName then return i
        end for
    end if
    if selectedSubtitleIndex >= 0
        for i = 0 to options.Count() - 1
            if options[i].source = "addon" and options[i].rawIndex = selectedSubtitleIndex then return i
        end for
    end if
    return -1
end function

function AudioTrackIdentifier(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("Track"))
end function

function AudioTrackLanguageCode(track as object) as string
    if track = invalid or Type(track) <> "roAssociativeArray" then return ""
    return SubtitleTextValue(track.LookupCI("Language"))
end function

function AudioTrackDisplayLabel(track as object) as string
    language = AudioTrackLanguageCode(track)
    if language = "" then return Lang("player", "subtitlePickerUnknownLanguage")
    info = SubtitleLanguageInfo({ lang: language })
    if info.label <> invalid and info.label <> "" then return info.label
    return Lang("player", "subtitlePickerUnknownLanguage")
end function

function BuildAudioOptions(audioTracks as object) as object
    options = []
    if audioTracks = invalid or Type(audioTracks) <> "roArray" then return options
    for each track in audioTracks
        identifier = AudioTrackIdentifier(track)
        if identifier = "" then identifier = SubtitleTextValue(track.LookupCI("TrackName"))
        if identifier = "" then identifier = SubtitleTextValue(track.LookupCI("Language"))
        if identifier <> ""
            langCode = AudioTrackLanguageCode(track)
            langInfo = SubtitleLanguageInfo({ lang: langCode })
            useArabicFont = SubtitleLanguageUsesArabicFont(langInfo.key)
            options.Push({ track: identifier, label: AudioTrackDisplayLabel(track), languageKey: langInfo.key, arabicFont: useArabicFont, trackName: SubtitleTextValue(track.LookupCI("TrackName")), languageCode: LCase(SubtitleTextValue(track.LookupCI("Language"))) })
        end if
    end for
    return options
end function

function AudioOptionForSelection(options as object, selectedAudioTrack as string) as integer
    if options = invalid or options.Count() = 0 then return -1
    selected = ""
    if selectedAudioTrack <> invalid then selected = selectedAudioTrack.ToStr()
    if selected = "" then return -1
    for i = 0 to options.Count() - 1
        if options[i].track = selected then return i
    end for
    selectedLc = LCase(selected)
    for i = 0 to options.Count() - 1
        if LCase(options[i].track.ToStr()) = selectedLc then return i
    end for
    for i = 0 to options.Count() - 1
        opt = options[i]
        if opt <> invalid
            tn = ""
            if opt.trackName <> invalid then tn = opt.trackName.ToStr()
            lc = ""
            if opt.languageCode <> invalid then lc = opt.languageCode.ToStr()
            if (tn <> "" and tn = selected) or (lc <> "" and lc = selectedLc) then return i
        end if
    end for
    return -1
end function

sub MoveLanguageListTo(newIndex as integer, delta as integer)
    count = m.languageItems.Count()
    slots = SUBTITLE_PICKER_LANGUAGE_SLOTS()
    if count <= 0
        m.languageListIndex = 0
        m.languageListOffset = 0
        m.languageFocusSlot = 0
        return
    end if
    maxOffset = count - slots
    if maxOffset < 0 then maxOffset = 0
    m.languageListIndex = newIndex
    ' Fixed focus at the first visible slot; the list scrolls underneath.
    m.languageListOffset = m.languageListIndex
    if m.languageListOffset > maxOffset then m.languageListOffset = maxOffset
    if m.languageListOffset < 0 then m.languageListOffset = 0
    m.languageFocusSlot = m.languageListIndex - m.languageListOffset
    if m.languageFocusSlot < 0 then m.languageFocusSlot = 0
    if m.languageFocusSlot >= slots then m.languageFocusSlot = slots - 1
end sub

sub EnsureLanguageVisible()
    count = m.languageItems.Count()
    slots = SUBTITLE_PICKER_LANGUAGE_SLOTS()
    if count <= 0
        m.languageListOffset = 0
        m.languageFocusSlot = 0
        return
    end if
    maxOffset = count - slots
    if maxOffset < 0 then maxOffset = 0
    m.languageListOffset = m.languageListIndex
    if m.languageListOffset > maxOffset then m.languageListOffset = maxOffset
    if m.languageListOffset < 0 then m.languageListOffset = 0
    m.languageFocusSlot = m.languageListIndex - m.languageListOffset
    if m.languageFocusSlot < 0 then m.languageFocusSlot = 0
    if m.languageFocusSlot >= slots then m.languageFocusSlot = slots - 1
end sub

function SubtitlePickerRowIsFaded(slotIndex as integer, hasOverflow as boolean, edgeFadeRows as integer, slots as integer) as boolean
    if not hasOverflow then return false
    return slotIndex < edgeFadeRows or slotIndex >= slots - edgeFadeRows
end function

sub MoveTrackListTo(newIndex as integer, delta as integer)
    count = m.trackOptions.Count()
    slots = SUBTITLE_PICKER_TRACK_SLOTS()
    if count <= 0
        m.trackIndex = 0
        m.trackOffset = 0
        m.trackFocusSlot = 0
        return
    end if
    maxOffset = count - slots
    if maxOffset < 0 then maxOffset = 0
    m.trackIndex = newIndex
    ' Fixed focus at the first visible slot; the list scrolls underneath.
    m.trackOffset = m.trackIndex
    if m.trackOffset > maxOffset then m.trackOffset = maxOffset
    if m.trackOffset < 0 then m.trackOffset = 0
    m.trackFocusSlot = m.trackIndex - m.trackOffset
    if m.trackFocusSlot < 0 then m.trackFocusSlot = 0
    if m.trackFocusSlot >= slots then m.trackFocusSlot = slots - 1
end sub

sub EnsureTrackVisible()
    count = m.trackOptions.Count()
    slots = SUBTITLE_PICKER_TRACK_SLOTS()
    if count <= 0
        m.trackOffset = 0
        m.trackFocusSlot = 0
        return
    end if
    maxOffset = count - slots
    if maxOffset < 0 then maxOffset = 0
    m.trackOffset = m.trackIndex
    if m.trackOffset > maxOffset then m.trackOffset = maxOffset
    if m.trackOffset < 0 then m.trackOffset = 0
    m.trackFocusSlot = m.trackIndex - m.trackOffset
    if m.trackFocusSlot < 0 then m.trackFocusSlot = 0
    if m.trackFocusSlot >= slots then m.trackFocusSlot = slots - 1
end sub

sub EnsureAudioVisible()
    count = m.audioOptions.Count()
    slots = SUBTITLE_PICKER_AUDIO_SLOTS()
    if count <= 0
        m.audioOffset = 0
        m.audioFocusSlot = 0
        return
    end if
    maxOffset = count - slots
    if maxOffset < 0 then maxOffset = 0
    m.audioOffset = m.audioIndex
    if m.audioOffset > maxOffset then m.audioOffset = maxOffset
    if m.audioOffset < 0 then m.audioOffset = 0
    m.audioFocusSlot = m.audioIndex - m.audioOffset
    if m.audioFocusSlot < 0 then m.audioFocusSlot = 0
    if m.audioFocusSlot >= slots then m.audioFocusSlot = slots - 1
end sub

function SubtitleLanguageUsesArabicFont(key as string) as boolean
    return key = "ara" or key = "fas" or key = "urd" or key = "pus" or key = "kur" or key = "snd" or key = "uig"
end function

function PickerFontForLangKey(langKey as string, fontSize as integer) as dynamic
    if langKey = invalid or langKey = "" then return invalid
    key = LCase(langKey.Trim())
    if key = "" then return invalid

    uri = CaptionFontUriForLangKey(key)
    if uri = "" then
        ' Liberation-covered script; default picker font is fine.
        return invalid
    end if

    if CaptionFontIsSystem(uri)
        if fontSize >= 32 then return "font:LargeSystemFont"
        return "font:MediumSystemFont"
    end if

    if m.pickerFontCache = invalid then m.pickerFontCache = {}
    cacheKey = uri + "|" + fontSize.ToStr()
    if m.pickerFontCache.DoesExist(cacheKey) then return m.pickerFontCache[cacheKey]

    fontNode = CreateObject("roSGNode", "Font")
    fontNode.uri = uri
    fontNode.size = fontSize
    m.pickerFontCache[cacheKey] = fontNode
    return fontNode
end function

sub PaintSlot(slot as object, textValue as string, focused as boolean, selected as boolean, t as object)
    if slot = invalid then return
    if slot.bg <> invalid
        slot.bg.visible = focused or selected
        if focused
            slot.bg.color = t.textWhite
        else if selected
            slot.bg.color = t.playerControlSelected
        else
            slot.bg.color = t.playerControl
        end if
    end if
    if slot.text <> invalid
        slot.text.text = textValue
        if slot.bg = invalid
            if focused or selected
                slot.text.color = t.textWhite
            else
                slot.text.color = t.playerTextMuted
            end if
        else if focused
            slot.text.color = t.playerBg
        else if selected
            slot.text.color = t.textWhite
        else
            slot.text.color = t.playerTextMuted
        end if
    end if
end sub

sub Render()
    if m.picker = invalid then return
    t = Theme()
    m.subtitleContent.visible = (m.mode = "subtitles")
    m.audioContent.visible = (m.mode = "audio")

    if m.title <> invalid then m.title.text = Lang("player", "subtitlePickerTitle")
    langActive = (m.column = 0)
    trackActive = (m.column = 2)
    syncActive = (m.column = 3)
    inactiveOpacity = 0.25
    langSectionOpacity = inactiveOpacity
    trackSectionOpacity = inactiveOpacity
    syncSectionOpacity = inactiveOpacity
    if langActive then langSectionOpacity = 1.0
    if trackActive then trackSectionOpacity = 1.0
    if syncActive then syncSectionOpacity = 1.0

    if m.languageHeader <> invalid
        m.languageHeader.text = Lang("player", "subtitlePickerLanguages")
        m.languageHeader.color = t.textWhite
        m.languageHeader.opacity = 1.0
    end if
    if m.trackHeader <> invalid
        m.trackHeader.text = Lang("player", "subtitlePickerTracks")
        m.trackHeader.color = t.textWhite
        m.trackHeader.opacity = 1.0
    end if
    if m.syncHeader <> invalid
        m.syncHeader.text = Lang("player", "subtitlePickerSync")
        m.syncHeader.color = t.textWhite
        m.syncHeader.opacity = 1.0
    end if
    if m.mode = "subtitles"
        tabX = m.layout.languageHeader.x
        tabY = m.layout.languageHeader.y
        tabGap = 28
        order = []
        if langActive
            order = ["lang", "track", "sync"]
        else if trackActive
            order = ["track", "sync", "lang"]
        else
            order = ["sync", "lang", "track"]
        end if
        x = tabX
        for each name in order
            node = invalid
            underline = invalid
            isActive = ((name = "lang" and langActive) or (name = "track" and trackActive) or (name = "sync" and syncActive))
            w = 120
            if name = "lang"
                node = m.languageHeader
                underline = m.languageHeaderUnderline
            else if name = "track"
                node = m.trackHeader
                underline = m.trackHeaderUnderline
            else if name = "sync"
                node = m.syncHeader
                underline = m.syncHeaderUnderline
            end if
            if node <> invalid
                txt = ""
                if node.text <> invalid then txt = node.text.ToStr()
                w = (Len(txt) * 18) + 20
                if w < 90 then w = 90
                if m.measureLabel <> invalid
                    m.measureLabel.font = node.font
                    m.measureLabel.text = txt
                    bounds = m.measureLabel.boundingRect()
                    if bounds <> invalid and bounds.width <> invalid and bounds.width > 0
                        w = Int(bounds.width) + 2
                    end if
                end if
                node.translation = [x, tabY]
                node.width = w
                if isActive
                    node.opacity = 1.0
                else
                    node.opacity = 0.35
                end if
            end if
            if underline <> invalid
                underline.translation = [x, tabY + 34]
                underline.width = w
                underline.visible = isActive
            end if
            x = x + w + tabGap
        end for
    end if
    if m.languageHeaderUnderline <> invalid and m.mode <> "subtitles" then m.languageHeaderUnderline.visible = false
    if m.trackHeaderUnderline <> invalid and m.mode <> "subtitles" then m.trackHeaderUnderline.visible = false
    if m.syncHeaderUnderline <> invalid and m.mode <> "subtitles" then m.syncHeaderUnderline.visible = false
    leftDividerActive = langActive
    inner1Active = (langActive or trackActive)
    inner2Active = (trackActive or syncActive)
    rightDividerActive = syncActive
    if m.subtitleLeftDivider <> invalid
        m.subtitleLeftDivider.visible = (m.mode = "subtitles")
        m.subtitleLeftDivider.opacity = inactiveOpacity
        m.subtitleLeftDivider.color = t.borderSoft
        if leftDividerActive
            m.subtitleLeftDivider.opacity = 1.0
            m.subtitleLeftDivider.color = t.textWhite
        end if
    end if
    if m.subtitleDivider <> invalid
        m.subtitleDivider.visible = (m.mode = "subtitles")
        m.subtitleDivider.opacity = inactiveOpacity
        m.subtitleDivider.color = t.borderSoft
        if inner1Active
            m.subtitleDivider.opacity = 1.0
            m.subtitleDivider.color = t.textWhite
        end if
    end if
    if m.syncDivider <> invalid
        m.syncDivider.visible = (m.mode = "subtitles")
        m.syncDivider.opacity = inactiveOpacity
        m.syncDivider.color = t.borderSoft
        if inner2Active
            m.syncDivider.opacity = 1.0
            m.syncDivider.color = t.textWhite
        end if
    end if
    if m.subtitleRightDivider <> invalid
        m.subtitleRightDivider.visible = (m.mode = "subtitles")
        m.subtitleRightDivider.opacity = inactiveOpacity
        m.subtitleRightDivider.color = t.borderSoft
        if rightDividerActive
            m.subtitleRightDivider.opacity = 1.0
            m.subtitleRightDivider.color = t.textWhite
        end if
    end if
    if m.audioHeader <> invalid
        m.audioHeader.text = Lang("player", "subtitlePickerAudio")
        m.audioHeader.color = t.textWhite
        m.audioHeader.opacity = 1.0
    end if
    audioMode = (m.mode = "audio")
    if m.audioHeaderUnderline <> invalid then m.audioHeaderUnderline.visible = false
    if m.audioLeftDivider <> invalid then m.audioLeftDivider.visible = false
    if m.audioRightDivider <> invalid then m.audioRightDivider.visible = false
    if m.empty <> invalid then m.empty.visible = false
    if m.embeddedSection <> invalid
        sectionLabel = Lang("player", "subtitlePickerEmbedded")
        if m.embeddedSection.label <> sectionLabel then m.embeddedSection.label = sectionLabel
        m.embeddedSection.visible = false
    end if
    if m.addonsSection <> invalid
        sectionLabel = Lang("player", "subtitlePickerAddons")
        if m.addonsSection.label <> sectionLabel then m.addonsSection.label = sectionLabel
        m.addonsSection.visible = false
    end if
    if m.languageLoopSeparator <> invalid then m.languageLoopSeparator.visible = false

    selectedListIndex = SubtitleLanguageListIndexForSelection(m.languageItems, m.selectedSource, m.selectedTrackName, m.selectedSubtitleIndex, m.embeddedLanguages, m.addonLanguages, m.subtitleTracks)
    itemCount = m.languageItems.Count()
    hasLanguageOverflow = (itemCount > SUBTITLE_PICKER_LANGUAGE_SLOTS())
    canScrollUp = (m.languageListOffset > 0)
    canScrollDown = (m.languageListOffset + SUBTITLE_PICKER_LANGUAGE_SLOTS() < itemCount)
    if m.languageFadeTop <> invalid then m.languageFadeTop.visible = false
    if m.languageFadeBottom <> invalid then m.languageFadeBottom.visible = false
    loopSeparatorShown = false
    embeddedSectionShown = false
    addonsSectionShown = false
    seenLanguageItems = {}
    for i = 0 to SUBTITLE_PICKER_LANGUAGE_SLOTS() - 1
        slot = m.languageSlots[i]
        index = m.languageListOffset + i
        if m.mode = "subtitles" and itemCount > 0
            while index < 0
                index = index + itemCount
            end while
            while index >= itemCount
                index = index - itemCount
            end while
            seenKey = index.ToStr()
            if seenLanguageItems.DoesExist(seenKey)
                slot.group.visible = false
            else
                seenLanguageItems[seenKey] = true
                item = m.languageItems[index]
                focused = (m.column = 0 and index = m.languageListIndex)
                selected = (item.kind = "off" or item.kind = "language") and index = selectedListIndex
                slot.text.text = item.label
                if item.kind = "separator"
                    slot.group.visible = false
                    section = m.embeddedSection
                    sectionShown = embeddedSectionShown
                    if item.source = "addon"
                        section = m.addonsSection
                        sectionShown = addonsSectionShown
                    end if
                    if section <> invalid
                        if not sectionShown
                            section.translation = [m.layout.language.x, SubtitlePickerLanguageRowY(i)]
                            section.opacity = langSectionOpacity
                            section.visible = true
                            if item.source = "addon"
                                addonsSectionShown = true
                            else
                                embeddedSectionShown = true
                            end if
                        end if
                    end if
                else if item.kind = "loopSeparator"
                    slot.group.visible = false
                    if not loopSeparatorShown and m.languageLoopSeparator <> invalid
                        m.languageLoopSeparator.translation = [m.layout.language.x, SubtitlePickerLanguageRowY(i)]
                        m.languageLoopSeparator.opacity = langSectionOpacity
                        m.languageLoopSeparator.visible = true
                        loopSeparatorShown = true
                    end if
                else
                    slot.group.visible = true
                    slot.group.opacity = langSectionOpacity
                    slot.text.opacity = 1.0
                    if slot.bg <> invalid
                        slot.bg.visible = focused
                        if focused then slot.bg.color = t.textWhite
                    end if
                    if slot.check <> invalid
                        slot.check.visible = selected
                        if focused
                            slot.check.blendColor = t.playerBg
                        else
                            slot.check.blendColor = t.textWhite
                        end if
                    end if
                    emphasized = focused
                    edgeDim = 0.0
                    languageFontSize = 34
                    if not emphasized and hasLanguageOverflow and canScrollDown
                        slotsCount = SUBTITLE_PICKER_LANGUAGE_SLOTS()
                        if i = slotsCount - 1
                            edgeDim = 0.65
                            languageFontSize = 28
                        else if i = slotsCount - 2
                            edgeDim = 0.30
                        end if
                    end if
                    if edgeDim > 0 then slot.group.opacity = langSectionOpacity * (1.0 - edgeDim)
                    pickerFont = PickerFontForLangKey(item.key, languageFontSize)
                    if pickerFont <> invalid
                        slot.text.font = pickerFont
                    else if languageFontSize >= 32
                        slot.text.font = slot.defaultFont
                    else
                        slot.text.font = "font:MediumSystemFont"
                    end if
                    if focused
                        slot.text.color = t.playerBg
                    else if selected
                        slot.text.color = t.textWhite
                    else
                        slot.text.color = t.playerTextMuted
                    end if
                end if
            end if
        else
            slot.group.visible = false
        end if
    end for

    trackCount = 0
    if m.trackOptions <> invalid then trackCount = m.trackOptions.Count()
    hasTrackOverflow = (trackCount > SUBTITLE_PICKER_TRACK_SLOTS())
    canTrackScrollUp = (m.trackOffset > 0)
    canTrackScrollDown = (m.trackOffset + SUBTITLE_PICKER_TRACK_SLOTS() < trackCount)
    if m.trackFocusLineTop <> invalid then m.trackFocusLineTop.visible = (m.mode = "subtitles" and trackCount > 0)
    if m.trackFocusLineBottom <> invalid then m.trackFocusLineBottom.visible = (m.mode = "subtitles" and trackCount > 0)
    if m.trackFocusLineTop <> invalid
        if trackActive then m.trackFocusLineTop.opacity = 0.9 else m.trackFocusLineTop.opacity = 0.2
    end if
    if m.trackFocusLineBottom <> invalid
        if trackActive then m.trackFocusLineBottom.opacity = 0.9 else m.trackFocusLineBottom.opacity = 0.2
    end if
    for i = 0 to SUBTITLE_PICKER_TRACK_SLOTS() - 1
        slot = m.trackSlots[i]
        index = m.trackOffset + i
        if m.mode = "subtitles" and trackCount > 0 and index >= 0 and index < trackCount
            option = m.trackOptions[index]
            focused = (m.column = 2 and index = m.trackIndex)
            selected = (option.trackName <> "" and option.trackName = m.selectedTrackName)
            slot.group.visible = true
            slot.group.opacity = 1.0
            PaintSlot(slot, option.label, focused, selected, t)
            if slot.check <> invalid then slot.check.visible = selected
            edgeDim = 0.0
            trackFontSize = 34
            if not focused and hasTrackOverflow and canTrackScrollDown
                slotsCount = SUBTITLE_PICKER_TRACK_SLOTS()
                if i = slotsCount - 1
                    edgeDim = 0.65
                    trackFontSize = 28
                else if i = slotsCount - 2
                    edgeDim = 0.30
                end if
            end if
            if edgeDim > 0
                slot.group.opacity = 1.0 - edgeDim
                if trackFontSize < 34
                    pickerFont = PickerFontForLangKey(invalid, trackFontSize)
                    if slot.text <> invalid then slot.text.font = "font:MediumSystemFont"
                end if
            end if
        else
            slot.group.visible = false
        end if
    end for

    audioCount = m.audioOptions.Count()
    audioSelectableCount = 0
    for each audioOpt in m.audioOptions
        if audioOpt = invalid or audioOpt.kind <> "loopSeparator" then audioSelectableCount = audioSelectableCount + 1
    end for
    hasAudioOverflow = (audioCount > SUBTITLE_PICKER_AUDIO_SLOTS())
    canAudioScrollDown = (m.audioOffset + SUBTITLE_PICKER_AUDIO_SLOTS() < audioCount)
    if m.audioFadeTop <> invalid then m.audioFadeTop.visible = false
    if m.audioFadeBottom <> invalid then m.audioFadeBottom.visible = false
    if m.audioLoopSeparator <> invalid then m.audioLoopSeparator.visible = false
    if m.audioEmpty <> invalid
        m.audioEmpty.text = Lang("player", "subtitlePickerAudioUnavailable")
        m.audioEmpty.visible = (audioSelectableCount = 0)
    end if
    for i = 0 to SUBTITLE_PICKER_AUDIO_SLOTS() - 1
        slot = m.audioSlots[i]
        index = m.audioOffset + i
        if m.mode = "audio" and audioCount > 0 and index >= 0 and index < audioCount
            option = m.audioOptions[index]
            isLoop = (option <> invalid and option.kind = "loopSeparator")
            if isLoop
                slot.group.visible = false
            else
                focused = (m.column = 5 and index = m.audioIndex)
                selected = (option.track = m.selectedAudioTrack)
                slot.group.visible = true
                slot.group.opacity = 1.0
                slot.text.opacity = 1.0
                slot.text.text = option.label
                if slot.bg <> invalid
                    slot.bg.visible = focused
                    if focused then slot.bg.color = t.textWhite
                end if
                if slot.check <> invalid
                    slot.check.visible = selected
                    if focused
                        slot.check.blendColor = t.playerBg
                    else
                        slot.check.blendColor = t.textWhite
                    end if
                end if
                emphasized = focused
                edgeDim = 0.0
                audioFontSize = 34
                if not emphasized and hasAudioOverflow and canAudioScrollDown
                    slotsCount = SUBTITLE_PICKER_AUDIO_SLOTS()
                    if i = slotsCount - 1
                        edgeDim = 0.65
                        audioFontSize = 28
                    else if i = slotsCount - 2
                        edgeDim = 0.30
                    end if
                end if
                if edgeDim > 0 then slot.group.opacity = 1.0 - edgeDim
                pickerFont = PickerFontForLangKey(option.languageKey, audioFontSize)
                if pickerFont <> invalid
                    slot.text.font = pickerFont
                else if audioFontSize >= 32
                    slot.text.font = slot.defaultFont
                else
                    slot.text.font = "font:MediumSystemFont"
                end if
                if focused
                    slot.text.color = t.playerBg
                else if selected
                    slot.text.color = t.textWhite
                else
                    slot.text.color = t.playerTextMuted
                end if
            end if
        else
            slot.group.visible = false
        end if
    end for
    RenderSyncControls()

    if m.mode = "subtitles"
        langActive = (m.column = 0)
        trackActive = (m.column = 2)
        syncActive = (m.column = 3)
        if not langActive
            for each slot in m.languageSlots
                slot.group.visible = false
            end for
            if m.languageFadeTop <> invalid then m.languageFadeTop.visible = false
            if m.languageFadeBottom <> invalid then m.languageFadeBottom.visible = false
            if m.languageLoopSeparator <> invalid then m.languageLoopSeparator.visible = false
            if m.empty <> invalid then m.empty.visible = false
            if m.embeddedSection <> invalid then m.embeddedSection.visible = false
            if m.addonsSection <> invalid then m.addonsSection.visible = false
        end if
        if not trackActive
            for each slot in m.trackSlots
                slot.group.visible = false
            end for
            if m.trackFocusLineTop <> invalid then m.trackFocusLineTop.visible = false
            if m.trackFocusLineBottom <> invalid then m.trackFocusLineBottom.visible = false
        end if
        if not syncActive
            if m.syncGroup <> invalid then m.syncGroup.visible = false
        end if
        if m.subtitleDivider <> invalid then m.subtitleDivider.visible = false
        if m.syncDivider <> invalid then m.syncDivider.visible = false
        if m.subtitleLeftDivider <> invalid then m.subtitleLeftDivider.visible = false
        if m.subtitleRightDivider <> invalid then m.subtitleRightDivider.visible = false
    end if
end sub

sub RenderSyncControls()
    if m.syncGroup = invalid then return
    showSync = (m.mode = "subtitles")
    m.syncGroup.visible = showSync
    if m.syncDivider <> invalid then m.syncDivider.visible = showSync
    if not showSync then return

    t = Theme()
    enabled = (m.subtitleDelayEnabled = true)
    embeddedSelected = (m.selectedSource = "embedded" or m.languageSource = "embedded")
    opacity = 1.0
    if not enabled then opacity = m.layout.sync.disabledOpacity
    syncSectionOpacity = 1.0
    if m.column <> 3 then syncSectionOpacity = 0.25
    if m.syncGroup <> invalid then m.syncGroup.opacity = syncSectionOpacity

    if m.syncPlusHighlight <> invalid
        m.syncPlusHighlight.visible = (enabled and not embeddedSelected)
        m.syncPlusHighlight.color = t.textWhite
    end if
    if m.syncPlus <> invalid
        m.syncPlus.visible = (not embeddedSelected)
        m.syncPlus.opacity = opacity
        m.syncPlus.color = t.textWhite
    end if

    if m.syncValue <> invalid
        m.syncValue.visible = (not embeddedSelected)
        m.syncValue.text = SubtitleDelayFormat(m.subtitleDelaySeconds)
        if enabled
            m.syncValue.color = t.textWhite
            m.syncValue.opacity = 1.0
        else
            m.syncValue.color = t.playerTextMuted
            m.syncValue.opacity = opacity
        end if
    end if

    if m.syncMinusHighlight <> invalid
        m.syncMinusHighlight.visible = (enabled and not embeddedSelected)
        m.syncMinusHighlight.color = t.textWhite
    end if
    if m.syncMinus <> invalid
        m.syncMinus.visible = (not embeddedSelected)
        m.syncMinus.opacity = opacity
        m.syncMinus.color = t.textWhite
    end if

    if m.syncHint <> invalid
        m.syncHint.visible = (not embeddedSelected)
        if enabled
            m.syncHint.text = Lang("player", "subtitlePickerSyncHint")
        else
            m.syncHint.text = Lang("player", "subtitlePickerSyncUnavailable")
        end if
        m.syncHint.color = t.playerTextMuted
        m.syncHint.opacity = opacity
    end if

    if m.syncEmbeddedNote <> invalid
        m.syncEmbeddedNote.visible = embeddedSelected
        m.syncEmbeddedNote.text = "Embedded subtitles cannot be synced."
        m.syncEmbeddedNote.color = t.playerTextMuted
        m.syncEmbeddedNote.opacity = 0.8
    end if
end sub

sub FocusListIndex(listIndex as integer)
    if m.languageItems = invalid or m.languageItems.Count() = 0 then return
    if listIndex < 0 then listIndex = 0
    if listIndex >= m.languageItems.Count() then listIndex = m.languageItems.Count() - 1
    if not SubtitleLanguageListSelectableIndex(m.languageItems, listIndex)
        nextIndex = NextSelectableLanguageListIndex(m.languageItems, listIndex, 1)
        if nextIndex = listIndex then nextIndex = NextSelectableLanguageListIndex(m.languageItems, listIndex, -1)
        listIndex = nextIndex
    end if
    m.column = 0
    m.languageListIndex = listIndex
    SyncLanguageFromList()
    EnsureLanguageVisible()
    BuildTrackOptions()
    Render()
end sub

function CanFocusSync() as boolean
    return m.subtitleDelayEnabled = true and m.mode = "subtitles"
end function

function CanShowSync() as boolean
    return m.mode = "subtitles"
end function

sub FocusSyncControls()
    if not CanShowSync() then return
    m.column = 3
    Render()
end sub

sub AdjustSyncDelay(direction as integer)
    if not CanFocusSync() then return
    m.subtitleDelaySeconds = SubtitleDelayStep(m.subtitleDelaySeconds, direction)
    m.top.subtitleDelaySeconds = m.subtitleDelaySeconds
    m.top.delayChanged = m.subtitleDelaySeconds
    PulseSyncControl(direction)
    RenderSyncControls()
end sub

sub PulseSyncControl(direction as integer)
    highlight = invalid
    animation = invalid
    if direction > 0
        highlight = m.syncPlusHighlight
        animation = m.syncPlusPulse
    else if direction < 0
        highlight = m.syncMinusHighlight
        animation = m.syncMinusPulse
    end if
    if highlight <> invalid
        highlight.visible = true
        highlight.opacity = 0.28
    end if
    if animation <> invalid
        animation.control = "stop"
        animation.control = "start"
    end if
end sub

sub ResetSyncDelay()
    if not CanFocusSync() then return
    m.subtitleDelaySeconds = 0.0
    m.top.subtitleDelaySeconds = 0.0
    m.top.delayChanged = 0.0
    RenderSyncControls()
end sub

sub FocusTrackOptions()
    if m.languageSource = "off" then return
    BuildTrackOptions()
    if m.trackOptions.Count() = 0 then return
    m.column = 2
    selected = TrackOptionForSelection(m.trackOptions, m.selectedTrackName, m.selectedSubtitleIndex)
    if selected >= 0 then m.trackIndex = selected else m.trackIndex = 0
    EnsureTrackVisible()
    Render()
    PreviewCurrentTrack()
    Render()
end sub

sub PreviewCurrentTrack()
    if m.trackOptions = invalid then return
    if m.trackIndex < 0 or m.trackIndex >= m.trackOptions.Count() then return
    option = m.trackOptions[m.trackIndex]
    m.selectedTrackName = option.trackName
    m.selectedSource = option.source
    m.selectedSubtitleIndex = option.rawIndex
    m.top.selectedSubtitleTrackName = option.trackName
    m.top.selectedSubtitleSource = option.source
    m.top.selectedSubtitleIndex = option.rawIndex
    m.top.previewTrack = option
end sub

sub CommitCurrentTrack()
    PreviewCurrentTrack()
    m.top.commitTrack = m.trackOptions[m.trackIndex]
    ClosePicker(true)
end sub

sub CommitCurrentAudio()
    if m.audioOptions = invalid then return
    if m.audioIndex < 0 or m.audioIndex >= m.audioOptions.Count() then return
    option = m.audioOptions[m.audioIndex]
    if option = invalid or option.kind = "loopSeparator" then return
    m.selectedAudioTrack = option.track
    m.top.selectedAudioTrack = option.track
    m.top.commitAudio = option
    ClosePicker(true)
end sub

sub DisableSubtitles()
    m.selectedTrackName = ""
    m.selectedSource = "off"
    m.selectedSubtitleIndex = -1
    m.top.selectedSubtitleTrackName = ""
    m.top.selectedSubtitleSource = "off"
    m.top.selectedSubtitleIndex = -1
    m.top.disableSubtitles = true
    ClosePicker(true)
end sub

sub MoveFocus(delta as integer)
    if delta = 0 then return
    if m.column = 0
        nextIndex = NextSelectableLanguageListIndex(m.languageItems, m.languageListIndex, delta)
        if nextIndex = m.languageListIndex then return
        MoveLanguageListTo(nextIndex, delta)
        SyncLanguageFromList()
        BuildTrackOptions()
    else if m.column = 2
        count = m.trackOptions.Count()
        if count = 0 then return
        newIndex = m.trackIndex + delta
        if newIndex < 0 or newIndex >= count then return
        MoveTrackListTo(newIndex, delta)
        PreviewCurrentTrack()
    else if m.column = 5
        count = m.audioOptions.Count()
        if count = 0 then return
        newIndex = m.audioIndex + delta
        if newIndex < 0 or newIndex >= count then return
        option = m.audioOptions[newIndex]
        if option <> invalid and option.kind = "loopSeparator"
            newIndex = newIndex + delta
            if newIndex < 0 or newIndex >= count then return
        end if
        if newIndex = m.audioIndex then return
        m.audioIndex = newIndex
        EnsureAudioVisible()
    else
        return
    end if
    Render()
end sub

function OnKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if not m.isOpen then return false
    if key = "play" or key = "pause"
        ' Let the player toggle playback; the picker stays open.
        return false
    end if

    if key = "back" or key = "options"
        ClosePicker(true)
        return true
    else if key = "up"
        if m.column = 3
            AdjustSyncDelay(1)
        else if m.column = 5 or m.column = 0 or m.column = 2
            MoveFocus(-1)
        end if
        return true
    else if key = "down"
        if m.column = 3
            AdjustSyncDelay(-1)
        else if m.column = 5 or m.column = 0 or m.column = 2
            MoveFocus(1)
        end if
        return true
    else if key = "left"
        if m.column = 5
            return true
        else if m.column = 3
            FocusTrackOptions()
        else if m.column = 2
            FocusListIndex(m.languageListIndex)
        else if m.column = 0
            if CanShowSync()
                FocusSyncControls()
            else if m.languageSource <> "off"
                FocusTrackOptions()
            end if
        end if
        return true
    else if key = "right"
        if m.column = 0
            FocusTrackOptions()
        else if m.column = 2
            FocusSyncControls()
        else if m.column = 3
            FocusListIndex(m.languageListIndex)
        end if
        return true
    else if key = "OK"
        if m.column = 0
            if m.languageSource = "off"
                DisableSubtitles()
            else
                FocusTrackOptions()
            end if
        else if m.column = 2
            CommitCurrentTrack()
        else if m.column = 3
            ResetSyncDelay()
        else if m.column = 5
            CommitCurrentAudio()
        end if
        return true
    end if
    return true
end function
