' StoreHost — the single owner of the app's data layer.
'
' Every store instance in this app is built HERE, once, and nowhere else. The
' store classes are plain bsc classes: an instance is an roAssociativeArray
' whose members are function references, and Roku copies that array the moment
' it crosses a component boundary — as a callFunc argument, a callFunc return
' or a declared interface field — dropping every function member. That is why
' screens could never hold a store: the copy arrived data-only and the first
' method call died with &hf4 "Member function not found".
'
' So nothing here is ever handed out. What crosses is this NODE, which Roku
' passes by reference, and what comes back over callFunc is plain data only:
' strings, numbers, booleans, arrays and assoc arrays of records. The classes
' are unchanged and still unit-tested in source/stores; this file only
' re-exports the surface the components actually use, one line per entry point.
'
' The pattern is the one the task components already use (see
' AddonsInstallTask.xml): include the store sources into the component that
' needs them and call them there. Those tasks can afford their own instance
' because they are stateless per-request wrappers; the session-aware stores
' below are not, which is exactly why they live in one place and are handed
' around as a node.

sub init()
    http = Transport()
    ' The session type is settled from the auth store BEFORE the facade is
    ' built, because the two session-aware stores below are constructed for one
    ' concrete session and must never see a blank one.
    ' The locals are named away from the classes and the function they collide
    ' with: BrightScript identifiers are case-insensitive, so a local called
    ' authStore IS the class AuthStore to the compiler, and a local called
    ' sessionType IS the function EffectiveSessionType below.
    auth = AuthStore(CreateObject("roRegistrySection", "auth"))
    bootSession = "guest"
    if auth.GetSession() = "stremio" then bootSession = "stremio"

    m.stores = {
        transport: http
        settings: SettingsStore(CreateObject("roRegistrySection", "settings"))
        auth: auth
        addons: AddonsStore(http, CreateObject("roRegistrySection", "addons"), bootSession)
        catalog: CatalogStore(http)
        episodes: EpisodesStore(http)
        library: LibraryStore(CreateObject("roRegistrySection", "library"), bootSession)
        playback: PlaybackStore(http)
        time: TimeUtil()
        texts: TextsStore(TextsLoadData())
        watch: WatchStateBuffer()
    }

    ' The session-aware stores. Long-lived — never reconstructed, only
    ' re-targeted by SwitchSession — so a new session-aware store joins this one
    ' list and every auth flow reconciles it automatically.
    m.sessionAware = [m.stores.addons, m.stores.library]
end sub

' The store session derives from the persisted auth session: guest when logged
' out or in a guest session, stremio for an account session. Never blank — the
' session-aware stores always act on a concrete session's data. This is the only
' place the answer is computed; the Scene and the stores all read it from here.
'
' The name is EffectiveSessionType and not SessionType for a reason that cost a
' build: every script in a component shares one function namespace and
' BrightScript identifiers are case-insensitive, so a function called
' SessionType here made every store's `sessionType` parameter collide with it,
' and bsc reported BS1104 in AddonsStore.bs — four files from the cause.
function EffectiveSessionType() as string
    if m.stores.auth.GetSession() = "stremio" then return "stremio"
    return "guest"
end function

' The one place a session change reaches the session-aware stores, so login,
' logout and guest-continuation can never leave one of them on the old session.
sub SwitchSession(newSession as string)
    for each store in m.sessionAware
        store.SwitchSession(newSession)
    end for
end sub

' LibraryStore keeps its session type as state rather than deriving it, so a
' screen that needs it asks here instead of reaching into the instance.
function LibrarySessionType() as string
    return m.stores.library.sessionType
end function

' addons.Get
function AddonsGet(id as string) as dynamic
    return m.stores.addons.Get(id)
end function

' addons.GetAll
function AddonsGetAll() as object
    return m.stores.addons.GetAll()
end function

' addons.HasResource
function AddonsHasResource(resources as dynamic, name as string) as boolean
    return m.stores.addons.HasResource(resources, name)
end function

' addons.HasType
function AddonsHasType(types as dynamic, metaType as string) as boolean
    return m.stores.addons.HasType(types, metaType)
end function

' addons.SupportsResource — the stream provider gate. Only the fields the
' matcher needs cross the boundary; the record's catalogs stay behind.
function AddonsSupportsResource(resources as dynamic, types as dynamic, idPrefixes as dynamic, name as string, metaType as string, id as string) as boolean
    return m.stores.addons.SupportsResource(resources, types, idPrefixes, name, metaType, id)
end function

' addons.MetaAddresses — ordered addon addresses eligible to provide `meta` for
' (metaType, metaId), preferring the source addon when it matches, then Cinemeta,
' then other matching providers. Used for meta fallback.
function AddonsMetaAddresses(metaType as dynamic, metaId as dynamic, preferredAddress = "" as dynamic) as object
    return m.stores.addons.MetaAddresses(metaType, metaId, preferredAddress)
end function

' addons.CatalogCapabilities
function AddonsCatalogCapabilities(catalog as dynamic) as object
    return m.stores.addons.CatalogCapabilities(catalog)
end function

' addons.CatalogTitle
function AddonsCatalogTitle(catalog as dynamic, addonName as dynamic) as string
    return m.stores.addons.CatalogTitle(catalog, addonName)
end function

' addons.IsBuiltin
'
' Rank providers on this, never on a record's builtin flag: the account sync
' stamps every record it adopts with builtin: false, so on a stremio session the
' flag is a constant while the id is not.
function AddonsIsBuiltin(id as string) as boolean
    return m.stores.addons.IsBuiltin(id)
end function

' addons.InstallFromDescriptor
function AddonsInstallFromDescriptor(transportUrl as dynamic, manifest as dynamic) as object
    return m.stores.addons.InstallFromDescriptor(transportUrl, manifest)
end function

' addons.Register
function AddonsRegister(record as object) as boolean
    return m.stores.addons.Register(record)
end function

' addons.Uninstall
function AddonsUninstall(id as string, builtin = false as boolean) as boolean
    return m.stores.addons.Uninstall(id, builtin)
end function

' addons.UpdateDisplayMetadata
function AddonsUpdateDisplayMetadata(id as string, address as string, description as dynamic, logo as dynamic, version as dynamic) as boolean
    return m.stores.addons.UpdateDisplayMetadata(id, address, description, logo, version)
end function

' addons.SyncAccountCollection — adopt the successful pull's verbatim entries.
function AddonsSyncAccountCollection(accountAddons as object) as void
    m.stores.addons.SyncAccountCollection(accountAddons)
end function

' addons.CurrentAccountStamp
function AddonsAccountStamp() as integer
    return m.stores.addons.CurrentAccountStamp()
end function

' addons.AccountPutAddons
function AddonsAccountPutAddons() as dynamic
    return m.stores.addons.AccountPutAddons()
end function

' addons.AccountRemoveAddon
function AddonsAccountRemoveAddon(id as string) as object
    return m.stores.addons.AccountRemoveAddon(id)
end function

' addons.AccountAddAddon
function AddonsAccountAddAddon(transportUrl as dynamic, manifest as dynamic) as object
    return m.stores.addons.AccountAddAddon(transportUrl, manifest)
end function

' addons.PruneAddonsOutOfAccount
function AddonsPruneOutOfAccount(keepIds as object) as integer
    return m.stores.addons.PruneAddonsOutOfAccount(keepIds)
end function

' auth.GetAuthKey
function AuthGetAuthKey() as string
    return m.stores.auth.GetAuthKey()
end function

' auth.GetSession
function AuthGetSession() as string
    return m.stores.auth.GetSession()
end function

' auth.GetUser
function AuthGetUser() as dynamic
    return m.stores.auth.GetUser()
end function

' auth.IsLoggedIn
function AuthIsLoggedIn() as boolean
    return m.stores.auth.IsLoggedIn()
end function

' auth.LoginGuest
function AuthLoginGuest() as object
    return m.stores.auth.LoginGuest()
end function

' auth.LoginStremio
function AuthLoginStremio(authKey as string, user as dynamic) as object
    return m.stores.auth.LoginStremio(authKey, user)
end function

' auth.Logout
function AuthLogout() as boolean
    return m.stores.auth.Logout()
end function

' auth.SaveFailed
function AuthSaveFailed() as boolean
    return m.stores.auth.SaveFailed()
end function

' auth.SaveFailureReason
function AuthSaveFailureReason() as string
    return m.stores.auth.SaveFailureReason()
end function

' episodes.EpisodesForSeason
function EpisodesEpisodesForSeason(meta as object, season as integer) as object
    return m.stores.episodes.EpisodesForSeason(meta, season)
end function

' episodes.SeriesData — all season groups and the ordered bitfield ids from
' one pass over the series meta.
function EpisodesSeriesData(seriesId as dynamic, meta as object) as object
    return m.stores.episodes.SeriesData(StringOf(seriesId), meta)
end function

' episodes.MergeMeta
function EpisodesMergeMeta(provided as object, fetched as object) as object
    return m.stores.episodes.MergeMeta(provided, fetched)
end function

' episodes.NeedsMetaFetch
function EpisodesNeedsMetaFetch(meta as object) as boolean
    return m.stores.episodes.NeedsMetaFetch(meta)
end function

' episodes.OrderedSeasons
function EpisodesOrderedSeasons(allSeasons as object) as object
    return m.stores.episodes.OrderedSeasons(allSeasons)
end function

' episodes.OrderedVideoIds
function EpisodesOrderedVideoIds(seriesId as dynamic, meta as object) as object
    return m.stores.episodes.OrderedVideoIds(StringOf(seriesId), meta)
end function

' episodes.ResolveVideoId
' The Details play/resume path hands this m.meta.id straight from the add-on's
' meta; untyped + coerced like the library id adapters, so a non-text id
' degrades to "" and answers "no video" instead of a cast crash on the most
' used path in the app. Season/episode are dynamic for the same reason: bad
' add-on data must not crash at the callFunc boundary.
function EpisodesResolveVideoId(seriesId as dynamic, season as dynamic, episode as dynamic) as string
    return m.stores.episodes.ResolveVideoId(StringOf(seriesId), season, episode)
end function

' episodes.EpisodeVideoId
' Canonical id for an episode object: prefer video.id, else derive from valid
' seriesId/season/episode. Returns "" when unresolvable.
function EpisodesEpisodeVideoId(seriesId as dynamic, video as object) as string
    return m.stores.episodes.EpisodeVideoId(StringOf(seriesId), video)
end function

' episodes.ResolveEpisodeSelection
' { videoId, season, episode } for a resolvable episode object, else invalid.
function EpisodesResolveEpisodeSelection(seriesId as dynamic, video as object) as dynamic
    return m.stores.episodes.ResolveEpisodeSelection(StringOf(seriesId), video)
end function

' episodes.FirstPlayableEpisodeSelection
' First addressable episode in a series meta (id-first, tolerant), else invalid.
function EpisodesFirstPlayableEpisodeSelection(seriesId as dynamic, meta as object) as dynamic
    return m.stores.episodes.FirstPlayableEpisodeSelection(StringOf(seriesId), meta)
end function

' episodes.FirstRegularEpisodeSelection
' First regular-season episode for "Play S1E1", specials last.
function EpisodesFirstRegularEpisodeSelection(seriesId as dynamic, meta as object) as dynamic
    return m.stores.episodes.FirstRegularEpisodeSelection(StringOf(seriesId), meta)
end function

' episodes.HasPlayableVideos
' Does the meta itself carry an episode the play path can address?
function EpisodesHasPlayableVideos(meta as object) as boolean
    return m.stores.episodes.HasPlayableVideos(meta)
end function

' episodes.NeedsEpisodesMeta
' Series with no local playable episode need a full meta; movies never do.
function EpisodesNeedsEpisodesMeta(meta as object) as boolean
    return m.stores.episodes.NeedsEpisodesMeta(meta)
end function

' episodes.PlaybackVideos
' Local playable videos, else cached full-meta videos, else invalid.
function EpisodesPlaybackVideos(meta as object, cached as object) as dynamic
    return m.stores.episodes.PlaybackVideos(meta, cached)
end function

' episodes.Seasons
function EpisodesSeasons(meta as object) as object
    return m.stores.episodes.Seasons(meta)
end function

' episodes.CacheFullMeta
sub EpisodesCacheFullMeta(meta as object)
    m.stores.episodes.CacheFullMeta(meta)
end sub

' episodes.DisplayMeta
function EpisodesDisplayMeta(meta as object) as object
    return m.stores.episodes.DisplayMeta(meta)
end function

' episodes.FullMeta
function EpisodesFullMeta(metaType as dynamic, metaId as dynamic) as object
    return m.stores.episodes.FullMeta(metaType, metaId)
end function

' library.AddSaved
' Id/type/name ride in from the raw Details meta (the "+ Library" action), so
' the same untyped+coerced policy as the rest of the id-carrying adapters
' applies; the store's AddSaved keeps its HasText id guard.
function LibraryAddSaved(metaId as dynamic, metaType as dynamic, name as dynamic, poster = "" as string, posterShape = "" as string) as boolean
    return m.stores.library.AddSaved(StringOf(metaId), StringOf(metaType), StringOf(name), poster, posterShape)
end function

' library.BuildLibraryChangeItem
function LibraryBuildLibraryChangeItem(metaId as string, metaType as string, name as string, poster as string, added as boolean, now = "" as string) as dynamic
    return m.stores.library.BuildLibraryChangeItem(metaId, metaType, name, poster, added, now)
end function

' library.BuildWatchStateItem
function LibraryBuildWatchStateItem(packet as dynamic, now = "" as string) as dynamic
    return m.stores.library.BuildWatchStateItem(packet, now)
end function

' library.BuildWatchedStateItem
function LibraryBuildWatchedStateItem(packet as dynamic, now = "" as string) as dynamic
    return m.stores.library.BuildWatchedStateItem(packet, now)
end function

' library.ContinueWatching
function LibraryContinueWatching() as object
    return m.stores.library.ContinueWatching()
end function

' library.EpisodeMark
' The id-carrying library adapters are untyped + coerced (StringOf → "") as one
' policy, for one reason: their arguments ride in from raw add-on metas
' (Details/Episodes are entered with the catalog meta the tile shipped), and a
' meta can carry an id that is missing or not text at all. A typed String
' parameter rejects the roInvalid at the callFunc boundary (&h18 "Unable to
' cast") — the crash class that killed the whole channel on v0.3.1 from one bad
' meta in any installed add-on's catalog. Every id below degrades to "" and the
' store answers "nothing saved / no marks / no-op" for it. The store methods
' behind these are untyped with the same guards, so the store stays callable
' directly in tests with invalid too.
function LibraryEpisodeMark(metaId as dynamic, season as integer, ep as object, orderedEpisodes as object, nowIso as dynamic) as object
    return m.stores.library.EpisodeMark(StringOf(metaId), season, ep, orderedEpisodes, nowIso)
end function

' library.EpisodeMarks — the watched marks for a whole run of episodes, in the
' order of the episodes. One decode of the account's bitfield for the run,
' instead of one per episode.
function LibraryEpisodeMarks(metaId as dynamic, season as integer, episodes as object, orderedEpisodes as object, nowIso as dynamic) as object
    return m.stores.library.EpisodeMarks(StringOf(metaId), season, episodes, orderedEpisodes, nowIso)
end function

' library.EpisodeMarksForSeries — all watched marks, with one bitfield decode
' for the series.
function LibraryEpisodeMarksForSeries(metaId as dynamic, seasonRuns as object, orderedEpisodes as object, nowIso as dynamic) as object
    return m.stores.library.EpisodeMarksForSeries(StringOf(metaId), seasonRuns, orderedEpisodes, nowIso)
end function

' library.IsSaved
function LibraryIsSaved(metaId as dynamic) as boolean
    return m.stores.library.IsSaved(StringOf(metaId))
end function

' library.LibraryView
function LibraryLibraryView(typeFilter as string, sort as string) as object
    return m.stores.library.LibraryView(typeFilter, sort)
end function

' library.MarkAllIfDone
function LibraryMarkAllIfDone(metaId as dynamic, anyRegular as boolean, allDone as boolean) as void
    m.stores.library.MarkAllIfDone(StringOf(metaId), anyRegular, allDone)
end function

' library.MarkEpisodeUnwatched
function LibraryMarkEpisodeUnwatched(metaId as dynamic, videoId as dynamic) as void
    m.stores.library.MarkEpisodeUnwatched(StringOf(metaId), StringOf(videoId))
end function

' library.MarkEpisodeWatched
function LibraryMarkEpisodeWatched(metaId as dynamic, videoId as dynamic) as void
    m.stores.library.MarkEpisodeWatched(StringOf(metaId), StringOf(videoId))
end function

' library.MarkUpToUnwatched
function LibraryMarkUpToUnwatched(metaId as dynamic, orderedEpisodeIds as object, lastIndex as integer) as void
    m.stores.library.MarkUpToUnwatched(StringOf(metaId), orderedEpisodeIds, lastIndex)
end function

' library.MarkUpToWatched
function LibraryMarkUpToWatched(metaId as dynamic, orderedEpisodeIds as object, lastIndex as integer) as void
    m.stores.library.MarkUpToWatched(StringOf(metaId), orderedEpisodeIds, lastIndex)
end function

' library.MarkWatchedIfFinished
function LibraryMarkWatchedIfFinished(metaId as dynamic, videoId as dynamic, position as integer, duration as integer) as boolean
    return m.stores.library.MarkWatchedIfFinished(StringOf(metaId), StringOf(videoId), position, duration)
end function

' library.ProgressFraction
' The screens hand this whatever the meta or entry carries — raw add-on catalog
' metas included — and a meta can ship without an id. A typed String parameter
' would reject the roInvalid at the callFunc boundary (&h18 "Unable to cast"),
' which is the crash that killed the whole channel on v0.3.1. Coerce here, so
' invalid degrades to "" and the store answers "no bar" for it.
function LibraryProgressFraction(metaId as dynamic) as dynamic
    return m.stores.library.ProgressFraction(StringOf(metaId))
end function

' library.RemoveSaved
function LibraryRemoveSaved(metaId as dynamic) as boolean
    return m.stores.library.RemoveSaved(StringOf(metaId))
end function

' library.ResumeFor
function LibraryResumeFor(metaId as dynamic) as dynamic
    return m.stores.library.ResumeFor(StringOf(metaId))
end function

' library.IsChannelType
' The metaType comes from the playback meta, which can carry an id but no type
' (an add-on is free to omit it); invalid must answer "not a channel", not a
' cast crash.
function LibraryIsChannelType(metaType as dynamic) as boolean
    return m.stores.library.IsChannelType(StringOf(metaType))
end function

' library.SetPosition
function LibrarySetPosition(videoId as string, metaId as string, metaType as string, season as integer, episode as integer, name as string, poster = "" as string, position = 0 as integer, duration = 0 as integer, posterShape = "" as string) as void
    m.stores.library.SetPosition(videoId, metaId, metaType, season, episode, name, poster, position, duration, posterShape)
end function

' library.SyncFromStremio
function LibrarySyncFromStremio(items as dynamic) as void
    m.stores.library.SyncFromStremio(items)
end function

' library.WatchedGlyph
' Untyped + coerced for the same reason as LibraryProgressFraction: a catalog
' meta with no id/type must not die in the adapter before the store's own
' invalid guards can run — every tile of every catalog row goes through here.
function LibraryWatchedGlyph(metaId as dynamic, metaType as dynamic) as string
    return m.stores.library.WatchedGlyph(StringOf(metaId), StringOf(metaType))
end function

' settings.ClearServerAddress
function SettingsClearServerAddress() as void
    m.stores.settings.ClearServerAddress()
end function

' settings.GetAudioPassthrough
function SettingsGetAudioPassthrough() as boolean
    return m.stores.settings.GetAudioPassthrough()
end function

' settings.GetAudioTransmux
function SettingsGetAudioTransmux() as boolean
    return m.stores.settings.GetAudioTransmux()
end function

' settings.GetDirectPlayMode
function SettingsGetDirectPlayMode() as string
    return m.stores.settings.GetDirectPlayMode()
end function

' settings.GetLanguage
function SettingsGetLanguage() as string
    return m.stores.settings.GetLanguage()
end function

' settings.GetHiddenHomeCatalogs
function SettingsGetHiddenHomeCatalogs() as object
    return m.stores.settings.GetHiddenHomeCatalogs()
end function

' settings.IsHomeCatalogVisible
function SettingsIsHomeCatalogVisible(addonAddress as string, metaType as string, catalogId as string) as boolean
    return m.stores.settings.IsHomeCatalogVisible(addonAddress, metaType, catalogId)
end function

' settings.GetServerAddress
function SettingsGetServerAddress() as string
    return m.stores.settings.GetServerAddress()
end function

' settings.GetSubtitleSize
function SettingsGetSubtitleSize() as string
    return m.stores.settings.GetSubtitleSize()
end function

' settings.GetSubtitleStyle
function SettingsGetSubtitleStyle() as string
    return m.stores.settings.GetSubtitleStyle()
end function

' settings.GetSubtitleColor
function SettingsGetSubtitleColor() as string
    return m.stores.settings.GetSubtitleColor()
end function

' settings.SaveFailed
function SettingsSaveFailed() as boolean
    return m.stores.settings.SaveFailed()
end function

' settings.SetAudioPassthrough
function SettingsSetAudioPassthrough(value as boolean) as boolean
    return m.stores.settings.SetAudioPassthrough(value)
end function

' settings.SetAudioTransmux
function SettingsSetAudioTransmux(value as boolean) as boolean
    return m.stores.settings.SetAudioTransmux(value)
end function

' settings.SetDirectPlayMode
function SettingsSetDirectPlayMode(value as string) as boolean
    return m.stores.settings.SetDirectPlayMode(value)
end function

' settings.SetLanguage
function SettingsSetLanguage(value as string) as boolean
    return m.stores.settings.SetLanguage(value)
end function

' settings.SetHomeCatalogsVisible
function SettingsSetHomeCatalogsVisible(addonAddress as string, catalogs as object, visible as boolean) as boolean
    return m.stores.settings.SetHomeCatalogsVisible(addonAddress, catalogs, visible)
end function

' settings.SetHomeCatalogVisible
function SettingsSetHomeCatalogVisible(addonAddress as string, metaType as string, catalogId as string, visible as boolean) as boolean
    return m.stores.settings.SetHomeCatalogVisible(addonAddress, metaType, catalogId, visible)
end function

' settings.SetServerAddress
function SettingsSetServerAddress(url as string) as boolean
    return m.stores.settings.SetServerAddress(url)
end function

' settings.SetSubtitleSize
function SettingsSetSubtitleSize(value as string) as boolean
    return m.stores.settings.SetSubtitleSize(value)
end function

' settings.SetSubtitleStyle
function SettingsSetSubtitleStyle(value as string) as boolean
    return m.stores.settings.SetSubtitleStyle(value)
end function

' settings.SetSubtitleColor
function SettingsSetSubtitleColor(value as string) as boolean
    return m.stores.settings.SetSubtitleColor(value)
end function

' texts.ForLanguage — one language's whole slice of the UI-text table. The
' language code comes from the caller (RefreshTexts reads SettingsGetLanguage
' first); the host stays a forwarder, so the choice of language is made where
' the setting is read.
function TextsFor(language as string) as object
    return m.stores.texts.ForLanguage(language)
end function

' time.NowIso
function TimeNowIso() as string
    return m.stores.time.NowIso()
end function

' time.AirDateParts — the parts of an episode's air date and whether it is
' still to come. The numbers and the verdict, not a sentence: the words are
' the UI's, and the UI paints them from the table.
function TimeAirDateParts(ep as object) as object
    return m.stores.time.AirDateParts(ep)
end function

' time.AirDatePartsBatch — the parts for a whole series run in one call, so the
' Episodes cards' date lines cost one boundary crossing instead of one per episode.
function TimeAirDatePartsBatch(eps as object) as object
    return m.stores.time.AirDatePartsBatch(eps)
end function

' watch.Latest
function WatchLatest() as dynamic
    return m.stores.watch.Latest()
end function

' watch.Record
function WatchRecord(packet as dynamic) as void
    m.stores.watch.Record(packet)
end function
