sub Test_PlaybackControls_ModeTransitions()
    Harness_Suite("Playback controls move between video, action, and progress modes")
    Harness_Equal(PlaybackControlsModeAfterKey("actions", "up"), "video", "up from actions returns to video")
    Harness_Equal(PlaybackControlsModeAfterKey("actions", "down"), "progress", "down from actions focuses progress")
    Harness_Equal(PlaybackControlsModeAfterKey("progress", "up"), "actions", "up from progress focuses actions")
    Harness_Equal(PlaybackControlsModeAfterKey("progress", "OK"), "video", "OK from progress returns to video")
    Harness_Equal(PlaybackControlsModeAfterKey("actions", "left"), "actions", "horizontal action navigation stays in row")
    Harness_Equal(PlaybackControlsModeAfterKey("video", "up"), "video", "unknown video-mode transition is stable")
end sub

sub Test_PlaybackControls_ActionWheelWraps()
    Harness_Suite("Playback action focus wraps through the three actions")
    Harness_Equal(PlaybackControlsNextAction(0, -1, 3), 2, "left from Replay wraps to Audio")
    Harness_Equal(PlaybackControlsNextAction(2, 1, 3), 0, "right from Audio wraps to Replay")
    Harness_Equal(PlaybackControlsNextAction(1, 1, 3), 2, "right from Subtitles moves to Audio")
    Harness_Equal(PlaybackControlsNextAction(0, 1, 0), -1, "empty action set has no focus")
end sub

sub Test_PlaybackControls_SeekTargetsClamp()
    Harness_Suite("Playback seek targets use configured steps and clamp to duration")
    Harness_Equal(PlaybackControlsSeekTarget(50, 120, 1, 10), 60, "right advances by configured step")
    Harness_Equal(PlaybackControlsSeekTarget(50, 120, -1, 10), 40, "left retreats by configured step")
    Harness_Equal(PlaybackControlsSeekTarget(5, 120, -1, 10), 0, "left clamps to start")
    Harness_Equal(PlaybackControlsSeekTarget(115, 120, 1, 10), 120, "right clamps to end")
    Harness_Equal(PlaybackControlsSeekTarget(50, 120, 1, 0), 51, "invalid step is made safe")
    Harness_Equal(PlaybackControlsSeekTarget(50, 0, 1, 10), 0, "unknown duration does not seek")
end sub

sub Test_PlaybackControls_ProgressFractionClamps()
    Harness_Suite("Playback progress fraction stays within the timeline")
    Harness_Equal(PlaybackControlsProgressFraction(0, 100), 0.0, "timeline start")
    Harness_Equal(PlaybackControlsProgressFraction(50, 100), 0.5, "timeline midpoint")
    Harness_Equal(PlaybackControlsProgressFraction(-5, 100), 0.0, "negative position clamps")
    Harness_Equal(PlaybackControlsProgressFraction(120, 100), 1.0, "position beyond duration clamps")
    Harness_Equal(PlaybackControlsProgressFraction(10, 0), 0.0, "unknown duration draws empty timeline")
end sub

sub Test_PlaybackControls_FormatTime()
    Harness_Suite("Playback elapsed and remaining time labels format consistently")
    Harness_Equal(PlaybackControlsFormatTime(0), "00:00", "zero time")
    Harness_Equal(PlaybackControlsFormatTime(754), "12:34", "minutes and seconds")
    Harness_Equal(PlaybackControlsFormatTime(3600), "1:00:00", "hours, minutes, and seconds")
    Harness_Equal(PlaybackControlsFormatTime(invalid), "--:--", "unknown time placeholder")
end sub

sub Test_PlaybackControls_TrickPlayRates()
    Harness_Suite("Trick-play preview rates step up clearly and stop at configured levels")
    rates = [60, 180, 540]
    Harness_Equal(PlaybackControlsTrickPlayRate(1, rates), 60, "x1 uses the former x2 rate")
    Harness_Equal(PlaybackControlsTrickPlayRate(2, rates), 180, "x2 uses the former x3 rate")
    Harness_Equal(PlaybackControlsTrickPlayRate(3, rates), 540, "x3 increases beyond the former x3 rate")
    Harness_Equal(PlaybackControlsTrickPlayRate(4, rates), 0, "levels above x3 are unavailable")
end sub
