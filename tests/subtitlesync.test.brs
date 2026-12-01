sub Test_SubtitleSync_DelayClamp()
    Harness_Suite("Subtitle delay clamps to supported range and 0.25s grid")
    Harness_Equal(SubtitleDelayClamp(0), 0.0, "zero delay")
    Harness_Equal(SubtitleDelayClamp(1.26), 1.25, "positive delay snaps to 0.25s")
    Harness_Equal(SubtitleDelayClamp(-1.26), -1.25, "negative delay snaps to 0.25s")
    Harness_Equal(SubtitleDelayClamp(99), 10.0, "large positive delay clamps")
    Harness_Equal(SubtitleDelayClamp(-99), -10.0, "large negative delay clamps")
    Harness_Equal(SubtitleDelayClamp(invalid), 0.0, "invalid delay defaults to zero")
end sub

sub Test_SubtitleSync_DelayStep()
    Harness_Suite("Subtitle delay steps by 0.25s in both directions")
    Harness_Equal(SubtitleDelayStep(0, 1), 0.25, "step up from zero")
    Harness_Equal(SubtitleDelayStep(0, -1), -0.25, "step down from zero")
    Harness_Equal(SubtitleDelayStep(10.0, 1), 10.0, "step up clamps at max")
    Harness_Equal(SubtitleDelayStep(-10.0, -1), -10.0, "step down clamps at min")
end sub

sub Test_SubtitleSync_AdjustedPosition()
    Harness_Suite("Subtitle delay adjusts cue lookup position with positive delay showing subtitles later")
    Harness_Equal(SubtitleDelayAdjustedPosition(10.0, 0.5), 9.5, "positive delay looks earlier in cue timeline")
    Harness_Equal(SubtitleDelayAdjustedPosition(10.0, -0.5), 10.5, "negative delay looks later in cue timeline")
    Harness_Equal(SubtitleDelayAdjustedPosition(0.2, 1.0), 0, "adjusted position clamps to start")
    Harness_Equal(SubtitleDelayAdjustedPosition(invalid, 1.0), invalid, "invalid position stays invalid")
end sub

sub Test_SubtitleSync_Format()
    Harness_Suite("Subtitle delay formats as a compact signed value")
    Harness_Equal(SubtitleDelayFormat(0), "0.0", "zero formats without plus")
    Harness_Equal(SubtitleDelayFormat(0.25), "+0.25", "positive quarter second")
    Harness_Equal(SubtitleDelayFormat(-1.5), "-1.5", "negative value")
    Harness_Equal(SubtitleDelayFormat(2.04), "+2.0", "formatted value snaps to 0.25s")
end sub
