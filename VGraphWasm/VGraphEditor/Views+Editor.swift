//
//  Views+Editor.swift
//  VGraphEditor
//

import App
import EditorCore
import JavaScriptKit
import VGraph
import VGraphSVG

// MARK: - Views

extension ViewOption {
    /// Stable across a relabel of another view, so only the changed row rebuilds.
    var key: String { (name ?? "") + "|" + title }
}

/// What the picker offers, mirrored from the session by `refreshViews`.
nonisolated(unsafe) var viewPickerOptions: [ViewOption] = []

/// Mirror the session's views into the model, so the view button and the status
/// line follow it. Called by every render, which is every way the views can change.
func refreshViews() {
    guard let session = graphSession else { return }
    viewPickerOptions = EditorCore.viewOptions(in: session)
    let shown = EditorCore.shownView(in: viewPickerOptions)
    editorModel.shownView = shown.name
    editorModel.shownViewTitle = shown.title
    editorModel.layout = session.layout()
}

/// Switching is navigation: the text is folded in first, as every command that
/// reads the graph does, and nothing is written to the document.
func viewPicked(_ name: String) {
    guard let session = sessionSyncedToText() else { return }
    try? session.selectView(name.isEmpty ? nil : name)
    performRender()
}

/// The View menu's rows, read when the menu is drawn.
func viewMenuRows() -> [MenuItem] {
    guard let session = graphSession else { return [] }
    return EditorCore.viewMenu(in: session)
}

func toggleViewMenu() {
    editorModel.viewMenuAt = toggledMenu(editorModel.viewMenuAt, under: DOMId.viewMenuButton)
}

/// A View menu row opens its question where the menu was. The target is the
/// view the row is about; "New view" and "Duplicate view" have none of their
/// own to name.
func performViewCommand(_ command: VCommandID) {
    editorModel.menuAt = editorModel.viewMenuAt ?? .zero
    editorModel.viewMenuAt = nil
    let target = editorModel.shownView.isEmpty ? "view" : editorModel.shownView
    openConversation(command, on: target, forcingChoice: false)
}

// MARK: - Layout

func layoutMenuRows() -> [MenuItem] {
    graphSession.map { EditorCore.layoutMenu(in: $0) } ?? []
}

func toggleLayoutMenu() {
    editorModel.layoutMenuAt = toggledMenu(editorModel.layoutMenuAt, under: DOMId.layoutMenuButton)
}

func performLayoutCommand(_ row: MenuItem) {
    editorModel.menuAt = editorModel.layoutMenuAt ?? .zero
    editorModel.layoutMenuAt = nil
    openConversation(row.id, on: row.target ?? "", forcingChoice: false)
}
