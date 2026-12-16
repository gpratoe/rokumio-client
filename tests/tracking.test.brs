' Tracking add-on event URLs (Stremio "player" / "library" resources).

sub Test_Tracking_PlayerUrl()
    Harness_Suite("Tracking player event URL")
    url = TrackingPlayerUrl("https://track.example.com/", "series", "tt123:2:3", "start", 65000, 1800000)
    Harness_Equal(url, "https://track.example.com/player/series/tt123:2:3/action=start&currentTime=65000&duration=1800000.json", "route carries type, video id, action and times in ms")
    Harness_Equal(TrackingBaseAddress("https://track.example.com///"), "https://track.example.com", "trailing slashes are dropped")
    Harness_Equal(TrackingPlayerUrl("", "movie", "tt1", "start", 0, 0), "", "no address, no url")
    Harness_Equal(TrackingPlayerUrl("https://x", "", "tt1", "start", 0, 0), "", "no type, no url")
    Harness_Equal(TrackingPlayerUrl("https://x", "movie", "", "start", 0, 0), "", "no video id, no url")
    Harness_Equal(TrackingPlayerUrl("https://x", "movie", "tt1", "", 0, 0), "", "no action, no url")
    negative = TrackingPlayerUrl("https://x", "movie", "tt1", "pause", -5, -1)
    Harness_Equal(negative, "https://x/player/movie/tt1/action=pause&currentTime=0&duration=0.json", "negative times clamp to zero")
end sub

sub Test_Tracking_LibraryUrl()
    Harness_Suite("Tracking library event URL")
    Harness_Equal(TrackingLibraryUrl("https://track.example.com", "movie", "tt123", "libraryAdd"), "https://track.example.com/library/movie/tt123/action=libraryAdd.json", "library action")
    Harness_Equal(TrackingLibraryUrl("https://track.example.com", "series", "tt123", "watched", "tt123:1:2"), "https://track.example.com/library/series/tt123/action=watched&videoId=tt123:1:2.json", "watched carries video ids")
    Harness_Equal(TrackingLibraryUrl("", "movie", "tt123", "watched"), "", "no address, no url")
end sub

sub Test_Tracking_ActionForVideoState()
    Harness_Suite("Video states map to tracking player actions")
    Harness_Equal(TrackingActionForVideoState("playing"), "start", "playing is start/resume")
    Harness_Equal(TrackingActionForVideoState("paused"), "pause", "paused is pause")
    Harness_Equal(TrackingActionForVideoState("finished"), "", "finished is not a stop event")
    Harness_Equal(TrackingActionForVideoState("buffering"), "", "buffering is not an event")
    Harness_Equal(TrackingActionForVideoState("error"), "", "error is not an event of its own")
end sub
