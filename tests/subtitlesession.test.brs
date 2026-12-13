' SubtitleSession unit tests. The class owns one decision - whether the user
' has taken over subtitle selection - plus the pure preferred-language
' matching used to resolve the initial track.

sub Test_SubtitleSession_StartsOpenForAutoSelection()
    Harness_Suite("SubtitleSession starts open for auto-selection")
    session = SubtitleSession()
    Harness_Ok(session.CanAutoSelectSubtitles(), "auto-selection is allowed before the user chooses")
    session.MarkSubtitleUserSelected()
    Harness_Ok(not session.CanAutoSelectSubtitles(), "a user choice turns auto-selection off")
    session.ResetForPlay()
    Harness_Ok(session.CanAutoSelectSubtitles(), "a new play resets it")
end sub

sub Test_SubtitleSession_PreferredLangKey()
    Harness_Suite("SubtitleSession normalizes the preferred language")
    session = SubtitleSession()
    Harness_Equal(session.PreferredLangKey("en"), "eng", "ISO 639-1 maps to the group key")
    Harness_Equal(session.PreferredLangKey("eng"), "eng", "an already-normalized code stays")
    Harness_Equal(session.PreferredLangKey(""), "", "empty has no key")
    Harness_Equal(session.PreferredLangKey(invalid), "", "invalid has no key")
    Harness_Equal(session.PreferredLangKey("und"), "und", "undetermined keeps its code")
end sub

sub Test_SubtitleSession_ResolveAutoSelection()
    Harness_Suite("SubtitleSession resolves the preferred track")
    session = SubtitleSession()
    embedded = [
        { TrackName: "http://server/en.srt", language: "en" }
        { TrackName: "http://server/es.srt", language: "es" }
    ]
    addons = [
        { lang: "es", url: "http://addon/es.srt" }
    ]

    embeddedChoice = session.ResolveAutoSelection("en", addons, embedded, {})
    Harness_Equal(embeddedChoice.source, "embedded", "an embedded match wins")
    Harness_Equal(embeddedChoice.trackName, "http://server/en.srt", "the matching embedded track is chosen")

    addonChoice = session.ResolveAutoSelection("es", addons, [], {})
    Harness_Equal(addonChoice.source, "addon", "an add-on is used when no embedded track matches")
    Harness_Equal(addonChoice.addonIndex, 0, "the matching add-on index is returned")

    offChoice = session.ResolveAutoSelection("fr", addons, embedded, {})
    Harness_Equal(offChoice.source, "off", "no match turns subtitles off")

    ' An embedded entry whose URL is really an add-on track must not be
    ' double-counted as embedded.
    isAddonUrl = { "http://server/en.srt": true }
    skipped = session.ResolveAutoSelection("en", [], embedded, isAddonUrl)
    Harness_Equal(skipped.source, "off", "add-on URLs are excluded from embedded matches")
end sub
