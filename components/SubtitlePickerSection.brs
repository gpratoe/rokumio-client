sub init()
    m.label = m.top.FindNode("sectionLabel")
    m.measure = m.top.FindNode("sectionMeasure")
    m.rule = m.top.FindNode("sectionRule")
    palette = Theme()
    pickerLayout = SubtitlePickerLayout()
    layout = pickerLayout.language

    if m.label <> invalid
        m.label.color = palette.playerTextMuted
        m.label.opacity = 0.78
    end if
    if m.rule <> invalid
        m.rule.color = palette.playerTextMuted
        m.rule.opacity = 0.55
    end if

    m.top.ObserveField("label", "onLabelChanged")
    ApplyLayout()
    onLabelChanged()
end sub

sub onLabelChanged()
    if m.label = invalid then return
    m.label.text = m.top.label
    pickerLayout = SubtitlePickerLayout()
    layout = pickerLayout.language
    measuredWidth = Len(m.top.label) * 8
    if m.measure <> invalid
        m.measure.text = m.top.label
        try
            bounds = m.measure.boundingRect()
            if bounds <> invalid and bounds.width > 0 then measuredWidth = Int(bounds.width)
        catch e
            ' Fall back to a conservative estimate if text metrics are not ready.
        end try
    end if

    lineX = measuredWidth + layout.separatorGap
    lineWidth = layout.width - lineX - layout.separatorRightInset
    if lineWidth < 0 then lineWidth = 0
    if m.rule <> invalid
        lineY = Int((layout.rowHeight - layout.separatorLineHeight) / 2)
        m.rule.translation = [lineX, lineY]
        m.rule.width = lineWidth
        m.rule.height = layout.separatorLineHeight
    end if
end sub

sub ApplyLayout()
    pickerLayout = SubtitlePickerLayout()
    layout = pickerLayout.language
    if m.label <> invalid
        labelY = Int((layout.rowHeight - layout.sectionLabelHeight) / 2)
        m.label.translation = [0, labelY]
        m.label.width = layout.width
        m.label.height = layout.sectionLabelHeight
        m.label.font = layout.separatorFont
    end if
end sub
