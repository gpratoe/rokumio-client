' Subtitle cue parser and caption style unit tests.
'
' The renderer itself needs a SceneGraph Video and cannot run under the
' interpreter, but the two pure pieces can: SRT/VTT text becomes timed cues,
' and CaptionStyleDefaults holds every custom caption paint value in one place.

sub Test_SubtitleCues_ParsesSrtAndVtt()
    Harness_Suite("SubtitleCues parses SRT and WebVTT timing lines")
    body = "1" + chr(10) + "00:00:01,000 --> 00:00:04,000" + chr(10) + "Hello <i>world</i>" + chr(10) + "second line" + chr(10) + chr(10) + "2" + chr(10) + "00:01:02.500 --> 00:01:05.000 align:start" + chr(10) + "Later line"
    cues = SubtitleCuesParse(body)

    Harness_Equal(cues.Count(), 2, "both cues survived")
    Harness_Equal(cues[0].start, 1, "SRT comma timing reads as seconds")
    Harness_Equal(cues[0].finish, 4, "the end time is kept separately")
    Harness_Equal(cues[0].text, "Hello world" + chr(10) + "second line", "inline markup is stripped and lines are joined")
    Harness_Equal(cues[1].start, 62.5, "WebVTT dot timing reads as seconds")
    Harness_Equal(cues[1].finish, 65, "cue settings after the end time are ignored")
end sub

sub Test_SubtitleCues_HandlesBomAndMalformedCues()
    Harness_Suite("SubtitleCues ignores headers, BOMs and unusable cues")
    bom = Chr(239) + Chr(187) + Chr(191)
    body = bom + "WEBVTT" + chr(10) + chr(10) + "00:00:02.000 --> 00:00:03.000" + chr(10) + "BOM cue" + chr(10) + chr(10) + "not a timing line" + chr(10) + "00:00:09,000 --> 00:00:06,000" + chr(10) + "backwards"

    cues = SubtitleCuesParse(body)
    Harness_Equal(cues.Count(), 1, "only the usable cue is kept")
    Harness_Equal(cues[0].text, "BOM cue", "the BOM did not corrupt the first timing line")
    Harness_Equal(SubtitleCuesParse("").Count(), 0, "an empty body has no cues")
    Harness_Equal(SubtitleCuesParse("WEBVTT" + chr(10) + "no timings here").Count(), 0, "a header alone has no cues")
end sub

sub Test_SubtitleCues_HandlesShortTimestamps()
    Harness_Suite("SubtitleCues accepts MM:SS and fractional seconds")
    body = "00:12.5 --> 00:14" + chr(10) + "Short clock"
    cues = SubtitleCuesParse(body)
    Harness_Equal(cues.Count(), 1, "a two-part clock is a cue")
    Harness_Equal(cues[0].start, 12.5, "the dot fraction is converted")
    Harness_Equal(cues[0].finish, 14, "the end needs no fraction")
end sub

sub Test_CaptionStyle_KeepsNetflixDefault()
    Harness_Suite("CaptionStyle owns the Netflix-like custom default")
    defaults = CaptionStyleDefaults()
    Harness_Equal(defaults.fontUri, "pkg:/fonts/LiberationSans-Bold.ttf", "custom captions use the OFL Liberation Sans Bold")
    Harness_Equal(CaptionFontUri(), defaults.fontUri, "the font accessor reads the single style source")
    Harness_Equal(defaults.fontSize, 48, "48px is the custom Medium size")
    Harness_Equal(defaults.textColor, "0xFFFFFFFF", "white text by default")
    Harness_Equal(defaults.textOpacity, 1.0, "opaque text by default")
    Harness_Equal(defaults.backgroundColor, "0x000000FF", "the background stays black for later customization")
    Harness_Equal(defaults.backgroundOpacity, 0.0, "no background plate by default")
    Harness_Equal(defaults.windowColor, "0x000000FF", "the window stays black for later customization")
    Harness_Equal(defaults.windowOpacity, 0.0, "no window plate by default")
    Harness_Equal(defaults.shadowColor, "0x000000FF", "sharp black shadow")
    Harness_Equal(defaults.shadowOpacity, 1.0, "the shadow is fully opaque")
    Harness_Equal(defaults.shadowOffsetX, 4, "the shadow sits clearly to the right")
    Harness_Equal(defaults.shadowOffsetY, 2, "the shadow sits slightly below the text")
    Harness_Equal(defaults.subtitleYOffset, 0, "the caption group starts at its native vertical position")
    Harness_Equal(defaults.maxLines, 3, "up to three caption rows are painted")
end sub

sub Test_CaptionStyle_ResolvesFontByTrackLanguage()
    Harness_Suite("Caption font selection is per track language, not per cue")
    defaultFont = CaptionDefaultFontUri()

    Harness_Equal(ResolveCaptionFontUri("eng"), defaultFont, "English uses Liberation default")
    Harness_Equal(ResolveCaptionFontUri("spa"), defaultFont, "Spanish uses Liberation default")
    Harness_Equal(ResolveCaptionFontUri("ara"), "pkg:/fonts/NotoSansArabic-Bold.ttf", "Arabic uses bundled Arabic font")
    Harness_Equal(ResolveCaptionFontUri("heb"), "pkg:/fonts/NotoSansHebrew-Bold.ttf", "Hebrew uses bundled Hebrew font")
    Harness_Equal(ResolveCaptionFontUri("hin"), "pkg:/fonts/NotoSansDevanagari-Bold.ttf", "Hindi uses bundled Devanagari font")

    ' Missing/unknown language: fall back to system font. No cue-text detection.
    Harness_Equal(ResolveCaptionFontUri(""), "system", "missing language falls back to system")
    Harness_Equal(ResolveCaptionFontUri("und"), "system", "und falls back to system")
    Harness_Equal(ResolveCaptionFontUri("unknown"), "system", "unknown falls back to system")
    Harness_Equal(ResolveCaptionFontUri("mul"), "system", "mul falls back to system")
    Harness_Equal(ResolveCaptionFontUri("zxx"), "system", "zxx falls back to system")

    ' System fallback role is validated structurally in run.js; brs runtime
    ' coverage here focuses on the per-track language resolution contract.
end sub

sub Test_CaptionStyle_SizesOverlayGeometry()
    Harness_Suite("CaptionStyle sizes the overlay around the text")
    defaults = CaptionStyleDefaults()
    geometry = CaptionGeometry(defaults)

    Harness_Equal(geometry.lineHeight, 57, "48px text gets a 57px fallback row before the Label measures it")
    Harness_Equal(geometry.yOffset, defaults.subtitleYOffset, "the group offset comes from the one style source")
    Harness_Equal(geometry.gap, 0, "rows still touch so a future background plate reads as one block")
    Harness_Equal(geometry.maxWidth, 1760, "a cue can use the full caption window")
    Harness_Ok(CaptionBoxWidth("Hello world", defaults) > 200, "short cues get a snug box")
    Harness_Ok(CaptionBoxWidth("a rather long subtitle line that goes on and on and on", defaults) <= 1760, "long cues stay inside the window")

    maxChars = CaptionMaxChars(defaults)
    wrapped = CaptionWrapLine("one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen", maxChars)
    Harness_Ok(wrapped.Count() > 1, "long single lines wrap before they reach the renderer")
end sub

sub Test_CaptionStyle_FollowsSettings()
    Harness_Suite("CaptionStyle follows the subtitle settings")
    medium = CaptionStyleForSettings("medium", "default", "white")
    Harness_Equal(medium.fontSize, 48, "medium keeps the tuned 48px size")
    Harness_Equal(medium.backgroundOpacity, 0.0, "the default style has no plate")
    Harness_Equal(medium.textColor, "0xFFFFFFFF", "white text")

    small = CaptionStyleForSettings("small", "default", "white")
    large = CaptionStyleForSettings("large", "default", "white")
    Harness_Ok(small.fontSize < medium.fontSize, "small is smaller than medium")
    Harness_Ok(large.fontSize > medium.fontSize, "large is larger than medium")

    boxed = CaptionStyleForSettings("medium", "box", "yellow")
    Harness_Equal(boxed.backgroundOpacity, 1.0, "black box turns the plate on")
    Harness_Equal(boxed.textColor, "0xFFFF00FF", "yellow tints the text")
    Harness_Equal(boxed.backgroundColor, "0x000000FF", "the plate is black")
    Harness_Equal(boxed.fontUri, CaptionStyleDefaults().fontUri, "the font still comes from the single default")

    unknown = CaptionStyleForSettings("huge", "fancy", "green")
    Harness_Equal(unknown.fontSize, 48, "an unknown size falls back to medium")
    Harness_Equal(unknown.backgroundOpacity, 0.0, "an unknown style falls back to plain text")
    Harness_Equal(unknown.textColor, "0xFFFFFFFF", "an unknown color falls back to white")
end sub

sub Test_SubtitleLanguages_NormalizesRegionalCodes()
    Harness_Suite("SubtitleLanguages normalizes OpenSubtitles regional codes")
    brazil = SubtitleLanguageInfo({ lang: "pob", langName: "Portuguese" })
    Harness_Equal(brazil.key, "pob", "pob keeps Stremio's canonical Brazilian Portuguese identity")
    Harness_Equal(brazil.label, "Português (Brasil)", "pob reads with Stremio's local language name")

    latin = SubtitleLanguageInfo({ lang: "spl", langName: "Spanish" })
    Harness_Equal(latin.key, "spl", "spl keeps Stremio's canonical Latin American Spanish identity")
    Harness_Equal(latin.label, "Español (América Latina)", "spl reads with Stremio's local language name")
    brazilGroup = SubtitleLanguageGroupInfo({ lang: "pob" })
    latinGroup = SubtitleLanguageGroupInfo({ lang: "es-419" })
    Harness_Equal(brazilGroup.key, "por", "Brazilian Portuguese variants share the Portuguese language row")
    Harness_Equal(brazilGroup.label, "Português", "the language row uses the base language name")
    Harness_Equal(latinGroup.key, "spa", "Latin American Spanish shares the Spanish language row")
    Harness_Equal(latinGroup.label, "Español", "the language row does not split out the region")

    underscored = SubtitleLanguageInfo({ lang: "pt_BR" })
    Harness_Equal(underscored.key, "pob", "underscore spellings collapse to Stremio's Brazilian Portuguese code")
    Harness_Equal(underscored.label, "Português (Brasil)", "and get the same local language name")

    european = SubtitleLanguageInfo({ lang: "pt-PT", langName: "Portuguese" })
    Harness_Equal(european.key, "por", "pt-PT normalizes to Stremio's Portuguese code")
    Harness_Equal(european.label, "Português", "with Stremio's local name")

    unknown = SubtitleLanguageInfo({ lang: "zz", langName: "Klingon" })
    Harness_Equal(unknown.key, "zz", "an unknown code remains distinct instead of being guessed from a provider name")
    Harness_Equal(unknown.label, "zz", "an unknown code stays verbatim in the picker")
    human = SubtitleLanguageInfo({ lang: "Klingon" })
    Harness_Equal(human.label, "Klingon", "an invalid language value is shown verbatim per the Stremio add-on contract")
end sub

sub Test_SubtitleLanguages_KeepsTrackLabelsUseful()
    Harness_Suite("SubtitleLanguages paints track squares as plain numbers")
    english = SubtitleLanguageInfo({ lang: "eng", langName: "English" })
    Harness_Equal(english.key, "eng", "three-letter English stays in Stremio's canonical ISO 639-2 form")
    Harness_Equal(english.label, "English", "with the canonical display name")

    portugal = SubtitleLanguageInfo({ lang: "ptb", langName: "Portuguese" })
    Harness_Equal(portugal.key, "pob", "ptb is another Brazilian Portuguese spelling")

    malayalam = SubtitleLanguageInfo({ lang: "mal" })
    Harness_Equal(malayalam.key, "mal", "mal is Malayalam, not Malay")
    Harness_Equal(malayalam.label, "മലയാളം", "and gets the proper local language name")
    malay = SubtitleLanguageInfo({ lang: "msa" })
    Harness_Equal(malay.key, "msa", "msa is Malay")
    Harness_Equal(malay.label, "Bahasa Melayu", "and stays distinct from Malayalam")

    Harness_Equal(SubtitleTextValue(42), "", "a non-string track field never reaches Trim")
    Harness_Equal(SubtitleNormalizeCode("ES_419"), "es-419", "normalization lowercases and unifies separators")

    Harness_Equal(SubtitleTrackOptionLabel(4), "4", "a track square is just its ordinal")
    Harness_Equal(SubtitleTrackOptionLabel(3), "3", "the numbered row no longer carries a provider id")
end sub
