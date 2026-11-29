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
