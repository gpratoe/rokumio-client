' PosterLoader — SceneGraph wrapper around PosterLoaderCore.

sub init()
    m.retryTimer = m.top.FindNode("retryTimer")
    if m.retryTimer <> invalid then m.retryTimer.ObserveField("fire", "onRetryTimer")
    m.loadingTimer = m.top.FindNode("loadingTimer")
    if m.loadingTimer <> invalid then m.loadingTimer.ObserveField("fire", "onLoadingTimeout")
end sub

' The state is built lazily: a parent can call into this component, or set its
' fields, during the parent's own init, before this component's init has run.
' An unset m.loaderState is Invalid, and `state.top` would then be a hard &hec
' crash on device, so every entry point goes through this accessor.
function PosterLoaderState() as object
    if m.loaderState = invalid
        if m.retryTimer = invalid then m.retryTimer = m.top.FindNode("retryTimer")
        if m.loadingTimer = invalid then m.loadingTimer = m.top.FindNode("loadingTimer")
        m.loaderState = {
            top: m.top
            retryTimer: m.retryTimer
            loadingTimer: m.loadingTimer
            observedTarget: invalid
            requestedUri: ""
            retryCount: 0
            retryPending: false
            clearing: false
        }
    end if
    return m.loaderState
end function

sub onTargetChanged()
    PosterLoaderCore_OnTargetChanged(PosterLoaderState())
end sub

sub onUriChanged()
    PosterLoaderCore_OnUriChanged(PosterLoaderState())
end sub

sub Load(uri = invalid as dynamic)
    PosterLoaderCore_Load(PosterLoaderState(), uri)
end sub

sub Retry()
    PosterLoaderCore_Retry(PosterLoaderState())
end sub

sub Clear()
    PosterLoaderCore_Clear(PosterLoaderState())
end sub

sub onTargetLoadStatus()
    PosterLoaderCore_OnTargetLoadStatus(PosterLoaderState())
end sub

sub onRetryTimer()
    PosterLoaderCore_OnRetryTimer(PosterLoaderState())
end sub

sub onLoadingTimeout()
    PosterLoaderCore_OnLoadingTimeout(PosterLoaderState())
end sub
