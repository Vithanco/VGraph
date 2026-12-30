//
//  LayoutMenu.swift
//  EditorCore
//
//  Its button names the layout that is on: whether a drag moves a node depends
//  on it, so it has to be readable before the drag (ADR-0049).
//

import App
import VGraph

/// A row's `target` is the layout it switches to, or the canvas for the direction.
public func layoutMenu(in session: some ForEditAGraphVisually) -> [MenuItem] {
    let current = session.layout()
    let choices = session.layoutChoices()
    return Layout.allCases.map { layout in
        let offered = choices.contains(layout)
        return MenuItem(
            id: .layout, title: (layout == current ? "✓ " : "") + layout.readableName,
            availability: offered ? .available : .notApplicable, enabled: offered, target: layout.value)
    } + [
        MenuItem(
            id: .layoutDirection, title: "Layout direction…", availability: .available, enabled: true,
            target: session.rootGroupId())
    ]
}
