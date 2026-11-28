' VideoIdCodec unit tests — the "{imdbId}:{season}:{episode}" convention's single
' translator. Build constructs the id every episode path keys on (stream lookups,
' watched state, the OrderedVideoIds list the account bitfield indexes); Parse
' reads one back so ParseLibraryItem can classify a library item exactly the way
' the id was built, without re-implementing the format. When Parse comes back
' invalid, callers keep the id as an opaque bare/prefixed id rather than reading
' every colon as a malformed episode id. Series ids are opaque and may contain
' colons, so Parse reads the last two integer segments instead of requiring
' exactly three parts.

sub Test_VideoIdCodec_Build()
    Harness_Suite("VideoIdCodec.Build constructs the {seriesId}:{season}:{episode} id")
    codec = VideoIdCodec()
    Harness_Equal(codec.Build("tt1234567", 1, 1), "tt1234567:1:1", "season 1 episode 1")
    Harness_Equal(codec.Build("tt1234567", 2, 12), "tt1234567:2:12", "multi-digit episode")
    Harness_Equal(codec.Build("tt9", 0, 0), "tt9:0:0", "zero season/episode round-trips")
    Harness_Equal(codec.Build("yt_id:UCq-Fj5jknLsUf-MWSy4_brA", 2, 3), "yt_id:UCq-Fj5jknLsUf-MWSy4_brA:2:3", "a prefixed series id is carried whole")
    Harness_Equal(codec.Build("faya:aIRdTO", 1, 4), "faya:aIRdTO:1:4", "another prefixed series id is carried whole")
    Harness_Equal(codec.Build("tt9", "2", "12"), "tt9:2:12", "digit-only ordinal text is accepted")
    Harness_Equal(codec.Build("tt9", "S2", "12"), "", "non-numeric ordinal text stays unresolvable")
end sub

sub Test_VideoIdCodec_Parse()
    Harness_Suite("VideoIdCodec.Parse reads ordinals from the right of an opaque id")
    codec = VideoIdCodec()
    parsed = codec.Parse("tt1234567:2:12")
    Harness_Ok(parsed <> invalid, "3-part id parses")
    Harness_Equal(parsed.season, 2, "season decoded")
    Harness_Equal(parsed.episode, 12, "episode decoded")

    yt = codec.Parse("yt_id:UCq-Fj5jknLsUf-MWSy4_brA:1:3")
    Harness_Ok(yt <> invalid, "a prefixed youtube episode id parses")
    Harness_Equal(yt.season, 1, "prefixed youtube season decoded")
    Harness_Equal(yt.episode, 3, "prefixed youtube episode decoded")

    faya = codec.Parse("faya:aIRdTO:2:4")
    Harness_Ok(faya <> invalid, "a prefixed faya episode id parses")
    Harness_Equal(faya.season, 2, "prefixed faya season decoded")
    Harness_Equal(faya.episode, 4, "prefixed faya episode decoded")

    Harness_Equal(codec.Parse("tt5"), invalid, "a bare movie id is not an episode id")
    Harness_Equal(codec.Parse("yt_id:UCq-Fj5jknLsUf-MWSy4_brA"), invalid, "a bare prefixed id is not an episode id")
    Harness_Equal(codec.Parse("tt2:5"), invalid, "a 2-part id has no ordinal pair")
    Harness_Equal(codec.Parse("a:b:c:d"), invalid, "trailing non-integer parts are malformed")
    Harness_Equal(codec.Parse("yt_id:abc:S1:E2"), invalid, "text ordinals are malformed")
    Harness_Equal(codec.Parse(""), invalid, "an empty id has no ordinal pair")
    Harness_Equal(codec.Parse(invalid), invalid, "invalid input yields invalid")
end sub