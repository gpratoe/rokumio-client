sub init()
    m.top.visible = false
    m.picker = m.top.FindNode("subtitlePickerRoot")
    m.subtitleContent = m.top.FindNode("subtitlePickerContent")
    m.audioContent = m.top.FindNode("audioPickerContent")
    m.subtitlePanel = m.top.FindNode("subtitlePickerPanel")
    m.audioPanel = m.top.FindNode("audioPickerPanel")
    m.subtitleDivider = m.top.FindNode("subtitlePickerDivider")
    m.trackFocusLineTop = m.top.FindNode("subtitleTrackFocusLineTop")
    m.trackFocusLineBottom = m.top.FindNode("subtitleTrackFocusLineBottom")
    m.title = m.top.FindNode("subtitlePickerTitle")
    m.languageHeader = m.top.FindNode("subtitlePickerLanguageHeader")
    m.trackHeader = m.top.FindNode("subtitlePickerTrackHeader")
    m.audioHeader = m.top.FindNode("audioPickerHeader")
    m.audioEmpty = m.top.FindNode("audioPickerEmpty")
    m.empty = m.top.FindNode("subtitlePickerEmpty")
    m.languageMeasure = m.top.FindNode("subtitleLanguageMeasure")
    m.arabicFont = m.top.FindNode("subtitleArabicFont")
    m.pickerFontCache = {}

    t = Theme()
    if m.subtitlePanel <> invalid then m.subtitlePanel.color = t.playerCard
    if m.audioPanel <> invalid then m.audioPanel.color = t.playerCard
    if m.title <> invalid then m.title.color = t.textWhite
    if m.languageHeader <> invalid then m.languageHeader.color = t.playerTextMuted
    if m.trackHeader <> invalid then m.trackHeader.color = t.playerTextMuted
    if m.subtitleDivider <> invalid then m.subtitleDivider.color = t.borderSoft
    if m.trackFocusLineTop <> invalid then m.trackFocusLineTop.color = t.textWhite
    if m.trackFocusLineBottom <> invalid then m.trackFocusLineBottom.color = t.textWhite

    ' Roku OS 16+ can shader-round rectangles. Keep only a slight softening on
    ' corners; older devices simply retain the square-corner fallback.
    m.panelEffect = CreatePickerEffect(8, t.borderSoft, 1)
    m.controlEffect = CreatePickerEffect(4, t.borderSoft, 0)
    ApplyPickerEffect(m.subtitlePanel, m.panelEffect)
    ApplyPickerEffect(m.audioPanel, m.panelEffect)
    if m.audioHeader <> invalid then m.audioHeader.color = t.textWhite
    if m.audioEmpty <> invalid then m.audioEmpty.color = t.playerTextMuted
    if m.empty <> invalid then m.empty.color = t.playerTextMuted

    m.languageSlots = []
    m.trackSlots = []
    m.audioSlots = []
    for i = 1 to SUBTITLE_PICKER_LANGUAGE_SLOTS()
        suffix = i.ToStr()
        langText = m.top.FindNode("subtitleLanguageText" + suffix)
        langBg = m.top.FindNode("subtitleLanguageBg" + suffix)
        langSeparator = m.top.FindNode("subtitleLanguageSeparator" + suffix)
        langFont = invalid
        if langText <> invalid then langFont = langText.font
        m.languageSlots.Push({
            group: m.top.FindNode("subtitleLanguageSlot" + suffix)
            text: langText
            bg: langBg
            separator: langSeparator
            defaultFont: langFont
        })
        ApplyPickerEffect(langBg, m.controlEffect)
        if langSeparator <> invalid
            langSeparator.color = t.playerTextMuted
            langSeparator.opacity = 0.55
        end if
    end for
    for i = 1 to SUBTITLE_PICKER_AUDIO_SLOTS()
        suffix = i.ToStr()
        audioText = m.top.FindNode("audioTrackText" + suffix)
        audioFont = invalid
        if audioText <> invalid then audioFont = audioText.font
        m.audioSlots.Push({
            group: m.top.FindNode("audioTrackSlot" + suffix)
            bg: m.top.FindNode("audioTrackBg" + suffix)
            text: audioText
            defaultFont: audioFont
        })
        ApplyPickerEffect(m.top.FindNode("audioTrackBg" + suffix), m.controlEffect)
    end for
    for i = 1 to SUBTITLE_PICKER_TRACK_SLOTS()
        suffix = i.ToStr()
        trackText = m.top.FindNode("subtitleTrackText" + suffix)
        trackFont = invalid
        if trackText <> invalid then trackFont = trackText.font
        m.trackSlots.Push({
            group: m.top.FindNode("subtitleTrackSlot" + suffix)
            text: trackText
            defaultFont: trackFont
        })
    end for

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

    m.top.ObserveField("open", "onOpenChanged")
    m.top.ObserveField("subtitleTracks", "onDataChanged")
    m.top.ObserveField("audioTracks", "onDataChanged")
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
    return 6
end function

function SUBTITLE_PICKER_AUDIO_SLOTS() as integer
    return 6
end function

function SUBTITLE_PICKER_TRACK_SLOTS() as integer
    return 5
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

sub OpenPicker()
    RefreshPickerTexts()
    m.subtitleTracks = []
    if m.top.subtitleTracks <> invalid then m.subtitleTracks = m.top.subtitleTracks
    m.audioOptions = BuildAudioOptions(m.top.audioTracks)
    m.selectedTrackName = m.top.selectedSubtitleTrackName
    m.selectedSource = m.top.selectedSubtitleSource
    m.selectedSubtitleIndex = m.top.selectedSubtitleIndex
    m.selectedAudioTrack = m.top.selectedAudioTrack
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
    m.audioIndex = AudioOptionForSelection(m.audioOptions, m.selectedAudioTrack)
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
    if m.audioIndex >= m.audioOptions.Count() then m.audioIndex = m.audioOptions.Count() - 1
    if m.audioIndex < 0 then m.audioIndex = 0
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
    return items[index].kind <> "separator"
end function

function NextSelectableLanguageListIndex(items as object, fromIndex as integer, delta as integer) as integer
    if items = invalid or items.Count() = 0 then return fromIndex
    i = fromIndex + delta
    while i >= 0 and i < items.Count()
        if SubtitleLanguageListSelectableIndex(items, i) then return i
        i = i + delta
    end while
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
        if identifier <> ""
            langCode = AudioTrackLanguageCode(track)
            langInfo = SubtitleLanguageInfo({ lang: langCode })
            useArabicFont = SubtitleLanguageUsesArabicFont(langInfo.key)
            options.Push({ track: identifier, label: AudioTrackDisplayLabel(track), languageKey: langInfo.key, arabicFont: useArabicFont })
        end if
    end for
    return options
end function

function AudioOptionForSelection(options as object, selectedAudioTrack as string) as integer
    if options = invalid or options.Count() = 0 then return 0
    for i = 0 to options.Count() - 1
        if options[i].track = selectedAudioTrack then return i
    end for
    return 0
end function

sub EnsureLanguageVisible()
    shown = SUBTITLE_PICKER_LANGUAGE_SLOTS()
    count = 0
    if m.languageItems <> invalid then count = m.languageItems.Count()
    if count <= shown
        m.languageListOffset = 0
        return
    end if
    if m.languageListIndex < m.languageListOffset then m.languageListOffset = m.languageListIndex
    if m.languageListIndex >= m.languageListOffset + shown then m.languageListOffset = m.languageListIndex - shown + 1
    maxOffset = count - shown
    if m.languageListOffset > maxOffset then m.languageListOffset = maxOffset
    if m.languageListOffset < 0 then m.languageListOffset = 0
end sub

sub EnsureTrackVisible()
    count = m.trackOptions.Count()
    if count = 0
        m.trackOffset = 0
        return
    end if
    ' Keep the active option in the center; Render wraps neighboring indices
    ' around the options list to make the carousel loopable.
    m.trackOffset = m.trackIndex - Int(SUBTITLE_PICKER_TRACK_SLOTS() / 2)
end sub

sub EnsureAudioVisible()
    shown = SUBTITLE_PICKER_AUDIO_SLOTS()
    count = m.audioOptions.Count()
    if count <= shown
        m.audioOffset = 0
        return
    end if
    if m.audioIndex < m.audioOffset then m.audioOffset = m.audioIndex
    if m.audioIndex >= m.audioOffset + shown then m.audioOffset = m.audioIndex - shown + 1
    maxOffset = count - shown
    if m.audioOffset > maxOffset then m.audioOffset = maxOffset
    if m.audioOffset < 0 then m.audioOffset = 0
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
    if m.languageHeader <> invalid
        m.languageHeader.text = Lang("player", "subtitlePickerLanguages")
        if m.column = 0 then m.languageHeader.color = t.textWhite else m.languageHeader.color = t.playerTextMuted
    end if
    if m.trackHeader <> invalid
        m.trackHeader.text = Lang("player", "subtitlePickerTracks")
        if m.column = 2 then m.trackHeader.color = t.textWhite else m.trackHeader.color = t.playerTextMuted
    end if
    if m.audioHeader <> invalid then m.audioHeader.text = Lang("player", "subtitlePickerAudio")
    if m.empty <> invalid then m.empty.visible = false

    selectedListIndex = SubtitleLanguageListIndexForSelection(m.languageItems, m.selectedSource, m.selectedTrackName, m.selectedSubtitleIndex, m.embeddedLanguages, m.addonLanguages, m.subtitleTracks)
    for i = 0 to SUBTITLE_PICKER_LANGUAGE_SLOTS() - 1
        slot = m.languageSlots[i]
        index = m.languageListOffset + i
        if m.mode = "subtitles" and index < m.languageItems.Count()
            item = m.languageItems[index]
            focused = (m.column = 0 and index = m.languageListIndex)
            selected = (item.kind <> "separator" and index = selectedListIndex)
            slot.group.visible = true
            slot.text.text = item.label
            if item.kind = "separator"
                if slot.bg <> invalid then slot.bg.visible = false
                if slot.separator <> invalid then slot.separator.visible = true
                slot.text.translation = [0, 7]
                slot.text.font = "font:SmallestSystemFont"
                slot.text.color = t.playerTextMuted
                slot.text.opacity = 0.78
                if slot.separator <> invalid
                    measuredWidth = Len(item.label) * 8
                    if m.languageMeasure <> invalid
                        m.languageMeasure.text = item.label
                        try
                            bounds = m.languageMeasure.boundingRect()
                            if bounds <> invalid and bounds.width > 0 then measuredWidth = Int(bounds.width)
                        catch e
                            ' Keep the conservative text-length estimate if layout isn't ready.
                        end try
                    end if
                    lineX = measuredWidth + 12
                    if lineX < 12 then lineX = 12
                    lineWidth = 452 - lineX - 16
                    if lineWidth < 0 then lineWidth = 0
                    slot.separator.translation = [lineX, 16]
                    slot.separator.width = lineWidth
                end if
            else
                if slot.separator <> invalid then slot.separator.visible = false
                slot.text.translation = [44, 7]
                slot.text.opacity = 1.0
                if slot.bg <> invalid
                    slot.bg.visible = focused or selected
                    if focused
                        slot.bg.color = t.textWhite
                    else
                        slot.bg.color = t.playerControlSelected
                    end if
                end if
                pickerFont = PickerFontForLangKey(item.key, 34)
                if pickerFont <> invalid
                    slot.text.font = pickerFont
                else
                    slot.text.font = slot.defaultFont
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

    trackCount = 0
    if m.trackOptions <> invalid then trackCount = m.trackOptions.Count()
    if m.trackFocusLineTop <> invalid then m.trackFocusLineTop.visible = (m.mode = "subtitles" and trackCount > 0)
    if m.trackFocusLineBottom <> invalid then m.trackFocusLineBottom.visible = (m.mode = "subtitles" and trackCount > 0)
    if m.trackFocusLineTop <> invalid
        if m.column = 2 then m.trackFocusLineTop.opacity = 0.9 else m.trackFocusLineTop.opacity = 0.55
    end if
    if m.trackFocusLineBottom <> invalid
        if m.column = 2 then m.trackFocusLineBottom.opacity = 0.9 else m.trackFocusLineBottom.opacity = 0.55
    end if
    for i = 0 to SUBTITLE_PICKER_TRACK_SLOTS() - 1
        slot = m.trackSlots[i]
        centerSlot = Int(SUBTITLE_PICKER_TRACK_SLOTS() / 2)
        if m.mode = "subtitles" and trackCount > 0 and (trackCount > 1 or i = centerSlot)
            index = m.trackOffset + i
            while index < 0
                index = index + trackCount
            end while
            while index >= trackCount
                index = index - trackCount
            end while
            option = m.trackOptions[index]
            slot.group.visible = true
            slot.text.text = option.label
            if i = centerSlot
                slot.text.font = "font:LargeBoldSystemFont"
                slot.text.color = t.textWhite
                slot.text.opacity = 1.0
            else
                slot.text.font = "font:MediumBoldSystemFont"
                slot.text.color = t.playerTextMuted
                distance = i - Int(SUBTITLE_PICKER_TRACK_SLOTS() / 2)
                if distance < 0 then distance = 0 - distance
                if distance > 1 then slot.text.opacity = 0.52 else slot.text.opacity = 0.78
            end if
        else
            slot.group.visible = false
        end if
    end for

    audioCount = m.audioOptions.Count()
    if m.audioEmpty <> invalid
        m.audioEmpty.text = Lang("player", "subtitlePickerAudioUnavailable")
        m.audioEmpty.visible = (audioCount = 0)
    end if
    for i = 0 to SUBTITLE_PICKER_AUDIO_SLOTS() - 1
        slot = m.audioSlots[i]
        index = m.audioOffset + i
        if m.mode = "audio" and index < audioCount
            option = m.audioOptions[index]
            selected = (option.track = m.selectedAudioTrack)
            PaintSlot(slot, option.label, m.column = 5 and index = m.audioIndex, selected, t)
            pickerFont = PickerFontForLangKey(option.languageKey, 34)
            if pickerFont <> invalid
                slot.text.font = pickerFont
            else
                slot.text.font = slot.defaultFont
            end if
            slot.group.visible = true
        else
            slot.group.visible = false
        end if
    end for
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
        m.languageListIndex = nextIndex
        SyncLanguageFromList()
        EnsureLanguageVisible()
        BuildTrackOptions()
    else if m.column = 2
        count = m.trackOptions.Count()
        if count = 0 then return
        newIndex = m.trackIndex + delta
        if newIndex < 0 then newIndex = count - 1
        if newIndex >= count then newIndex = 0
        if newIndex = m.trackIndex then return
        m.trackIndex = newIndex
        EnsureTrackVisible()
        PreviewCurrentTrack()
    else if m.column = 5
        count = m.audioOptions.Count()
        if count = 0 then return
        newIndex = m.audioIndex + delta
        if newIndex < 0 then newIndex = 0
        if newIndex >= count then newIndex = count - 1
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

    if key = "back" or key = "options"
        ClosePicker(true)
        return true
    else if key = "up"
        if m.column = 5 or m.column = 0 or m.column = 2 then MoveFocus(-1)
        return true
    else if key = "down"
        if m.column = 5 or m.column = 0 or m.column = 2 then MoveFocus(1)
        return true
    else if key = "left"
        if m.column = 5
            return true
        else if m.column = 2
            FocusListIndex(m.languageListIndex)
        else if m.column = 0
            return true
        end if
        return true
    else if key = "right"
        if m.column = 0
            if m.languageSource <> "off"
                FocusTrackOptions()
            else
                return true
            end if
        else if m.column = 2
            ' Delay controls are omitted until adjustment exists; embedded
            ' subtitles will not expose a delay pane.
            return true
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
        else if m.column = 5
            CommitCurrentAudio()
        end if
        return true
    end if
    return true
end function
