' HomeRowsScreen — choose which installed add-on catalogs appear on Home.
'
' Catalog declarations come from add-on manifests. CatalogSourcesTask resolves
' missing manifests away from the render thread; this screen owns only the
' remote-control picker, while SettingsStore owns the persisted hidden set.

sub init()
    m.title = m.top.FindNode("homeRowsTitle")
    m.status = m.top.FindNode("homeRowsStatus")
    m.list = m.top.FindNode("homeRowsList")

    palette = Theme()
    m.title.color = palette.textPrimary
    ' Neutral status text; red only for a fault. Green is a brand detail.
    m.status.color = palette.textSecondary
    m.top.FindNode("homeRowsHeaderRule").color = palette.borderSoft

    m.list.ObserveField("rowItemSelected", "onRowSelected")
    m.rows = []
    m.sourcesTask = invalid
    m.loading = false
    m.loadFailed = false
end sub


function OnEnter(params as object) as void
    RefreshTexts()
    m.title.text = Lang("homeRows", "title")
    CancelSources()
    m.rows = []
    m.loading = true
    m.loadFailed = false
    m.status.text = Lang("homeRows", "loading")
    ClearList()
    StartCatalogDiscovery()
    m.list.callFunc("SetListFocus")
end function


function OnExit() as void
    CancelSources()
end function

function OnBackPressed() as boolean
    return false
end function

sub ClearList()
    content = CreateObject("roSGNode", "ContentNode")
    m.list.focusRow = 0
    m.list.content = content
end sub

' Send only plain add-on descriptors to the shared background manifest resolver.
sub StartCatalogDiscovery()
    if m.stores = invalid
        m.loading = false
        m.loadFailed = true
        m.status.text = Lang("homeRows", "loadFailed")
        return
    end if

    addons = m.stores.addons.callFunc("AddonsGetAll")
    if addons = invalid then addons = []
    packets = []
    for each addon in addons
        if addon.address = invalid or addon.address = "" then continue for
        name = addon.name
        if name = invalid then name = ""
        packets.Push({
            address: addon.address
            name: name
            resources: addon.resources
            catalogs: addon.catalogs
        })
    end for

    m.sourcesTask = AsyncTask_Launch(m.top, "CatalogSourcesTask", "onSourcesLoaded", {
        addons: packets
    }, "homeRowsSources")
end sub

' The shared source task may first notify its empty alwaysNotify result. Wait for
' its explicit done marker so that notification cannot tear down a live worker.
sub onSourcesLoaded(event as object)
    if m.sourcesTask = invalid or event = invalid then return
    result = event.GetData()
    if result = invalid or result.done <> true then return

    task = m.sourcesTask
    m.sourcesTask = invalid
    AsyncTask_Reap(task, m.top, false)
    m.loading = false

    if result.sources = invalid or Type(result.sources) <> "roArray"
        m.loadFailed = true
        m.status.text = Lang("homeRows", "loadFailed")
        return
    end if

    m.rows = CatalogRowsFromSources(result.sources)
    m.loadFailed = result.error <> invalid and result.error <> ""
    BuildRows()

    if m.loadFailed
        if m.rows.Count() > 0
            m.status.text = Lang("homeRows", "partialLoad")
        else
            m.status.text = Lang("homeRows", "loadFailed")
        end if
    else if m.rows.Count() = 0
        m.status.text = Lang("homeRows", "noCatalogs")
    else
        m.status.text = ""
    end if
end sub

' Convert resolved manifests to exactly the same browsable-catalog set Home uses.
' Convert resolved manifests to the same browsable-catalog set Home uses,
' grouped by provider so one header can toggle a whole add-on.
function CatalogRowsFromSources(sources as object) as object
    rows = []
    providers = {}
    for each source in sources
        if source.catalogs = invalid or Type(source.catalogs) <> "roArray" then continue for
        address = source.address
        if address = invalid or address = "" then continue for
        addonName = source.name
        if addonName = invalid or addonName = "" then addonName = Lang("common", "unknown")

        provider = providers[address]
        if provider = invalid
            provider = { kind: "provider", addonAddress: address, addonName: addonName, catalogs: [] }
            providers[address] = provider
            rows.Push(provider)
        end if

        for each catalog in source.catalogs
            if not HomeCatalogBrowsable(catalog) then continue for
            if CatalogAlreadyListed(provider.catalogs, address, catalog.type, catalog.id) then continue for
            entry = {
                kind: "catalog"
                addonAddress: address
                addonName: addonName
                catalogId: catalog.id
                metaType: catalog.type
                title: m.stores.addons.callFunc("AddonsCatalogTitle", catalog, addonName)
            }
            provider.catalogs.Push(entry)
            rows.Push(entry)
        end for
    end for
    ' A provider with no browsable catalogs contributes only an empty header.
    trimmed = []
    for each row in rows
        if row.kind = "provider" and row.catalogs.Count() = 0 then continue for
        trimmed.Push(row)
    end for
    return trimmed
end function


' A duplicate manifest entry with the same identity is one selectable Home row.
function CatalogAlreadyListed(rows as object, addonAddress as string, metaType as string, catalogId as string) as boolean
    for each row in rows
        if row.addonAddress = addonAddress and row.metaType = metaType and row.catalogId = catalogId then return true
    end for
    return false
end function

sub BuildRows(focusRow = 0 as integer)
    content = CreateObject("roSGNode", "ContentNode")
    for each row in m.rows
        entry = content.CreateChild("ContentNode")
        item = entry.CreateChild("HomeCatalogContent")
        item.kind = row.kind
        item.title = CatalogRowTitle(row)
        item.description = RowDescription(row)
        item.visibleOnHome = IsRowVisible(row)
    end for
    if focusRow < 0 or focusRow >= m.rows.Count() then focusRow = 0
    m.list.focusRow = focusRow
    m.list.content = content
    if m.rows.Count() > 0 then m.list.callFunc("SetListFocus")
end sub


function CatalogRowTitle(row as object) as string
    if row.kind = "provider" then return row.addonName
    return row.title
end function



' The pill state: a catalog's own visibility, or for a provider "all of them".
function IsRowVisible(row as object) as boolean
    if row.kind = "provider" then return AllCatalogsVisible(row.catalogs)
    return IsCatalogVisible(row)
end function

function AllCatalogsVisible(catalogs as object) as boolean
    if catalogs = invalid or catalogs.Count() = 0 then return false
    for each catalog in catalogs
        if not IsCatalogVisible(catalog) then return false
    end for
    return true
end function


function RowDescription(row as object) as string
    if row.kind = "provider" then return Fill(Lang("homeRows", "providerCount"), { count: row.catalogs.Count().ToStr() })
    return ""
end function

function IsCatalogVisible(row as object) as boolean
    if m.stores = invalid then return true
    return m.stores.settings.callFunc("SettingsIsHomeCatalogVisible", row.addonAddress, row.metaType, row.catalogId)
end function









sub onRowSelected()
    data = m.list.rowItemSelected
    if data = invalid or data.Count() < 1 then return
    index = data[0]
    if index < 0 or index >= m.rows.Count() or m.stores = invalid then return

    row = m.rows[index]
    ' Optimistic paint: flip the pill now, before the registry writes, so the
    ' switch is instant. The store stays the authority - a refusal repaints
    ' from it below.
    if row.kind = "provider"
        target = not AllCatalogsVisible(row.catalogs)
        SetRowPill(index, target)
        for i = 0 to m.rows.Count() - 1
            if m.rows[i].kind = "catalog" and m.rows[i].addonAddress = row.addonAddress then SetRowPill(i, target)
        end for
    else
        SetRowPill(index, not IsCatalogVisible(row))
    end if

    accepted = true
    if row.kind = "provider"
        ' One store call and one save for the whole provider, not one per
        ' catalog: 30+ saves on the render thread is the hang.
        accepted = m.stores.settings.callFunc("SettingsSetHomeCatalogsVisible", row.addonAddress, row.catalogs, target)
    else
        accepted = m.stores.settings.callFunc("SettingsSetHomeCatalogVisible", row.addonAddress, row.metaType, row.catalogId, not IsCatalogVisible(row))
    end if
    if not accepted
        ' Roll the optimistic paint back to whatever the store actually holds.
        RepaintPillsFromStore()
        scene = m.top.getScene()
        if scene <> invalid then scene.callFunc("Notify", Lang("homeRows", "toggleFailed"), "error")
        return
    end if
    ReportSettingsSaveFault()
    ' Confirm against the store; no list rebuild, so focus never moves.
    RepaintPillsFromStore()
end sub

' Write one row's pill without rebuilding the list. The row component watches
' its content node's visibleOnHome field.
sub SetRowPill(index as integer, visible as boolean)
    content = m.list.content
    if content = invalid then return
    entry = content.GetChild(index)
    if entry = invalid or entry.GetChildCount() = 0 then return
    item = entry.GetChild(0)
    if item <> invalid then item.visibleOnHome = visible
end sub

sub RepaintPillsFromStore()
    for i = 0 to m.rows.Count() - 1
        SetRowPill(i, IsRowVisible(m.rows[i]))
    end for
end sub



' A refused registry write lands as a Scene toast; the setting remains
' active for this session.
sub ReportSettingsSaveFault()
    if m.stores = invalid then return
    failed = m.stores.settings.callFunc("SettingsSaveFailed")
    scene = m.top.getScene()
    if scene <> invalid and failed then scene.callFunc("Notify", "settings could not be saved", "error")
end sub

sub CancelSources()
    if m.sourcesTask = invalid then return
    task = m.sourcesTask
    m.sourcesTask = invalid
    AsyncTask_Reap(task, m.top, true)
end sub
