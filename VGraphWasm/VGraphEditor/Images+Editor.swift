//
//  Images+Editor.swift
//  VGraphEditor
//
//  Showing the images a document names (ADR-0051). A page cannot read the folder a
//  document lies in, so its reader picks each file once and the host remembers it.
//

import App
import EditorCore
import JavaScriptKit
import VGraph
import VGraphSVG

/// The host's side, which can wait for a file, a store or a website.
private var imageShelf: JSObject? { JSObject.global.__vgraphImages.object }

/// By key; `nil` for one the host was asked for and has not handed over.
nonisolated(unsafe) private var images: [String: ImageFile?] = [:]
nonisolated(unsafe) private(set) var imageFailures: [ImageFailure] = []
/// What the open file dialog is for, and then the address of the file it gave.
nonisolated(unsafe) private var picking: (node: String, address: ImageAddress?)?

/// The images a document came with: those in the drawing or the archive it was opened from.
nonisolated(unsafe) private var brought: (ImageAddress) -> ImageFile? = { _ in nil }

/// Knows an image once the host has handed it over, which draws the diagram again.
public struct EditorImages: ForReadImages {
    public init() {}

    public func image(at address: ImageAddress) -> ImageFile? {
        let own = ownImageKey(address, inDocument: documentBaseName)
        if images[own] == nil, let image = brought(address) {
            images[own] = image
            _ = imageShelf?.keep?(own.jsValue, image.dataAddress.jsValue)
        }
        for key in imageKeys(address, inDocument: documentBaseName) {
            if let known = images[key] {
                if let known { return known }
            } else if let shelf = imageShelf {
                images[key] = .some(nil)
                _ = shelf.recall?(key.jsValue)
            }
        }
        return nil
    }
}

/// Before a document is shown.
func startImages(with brought: @escaping (ImageAddress) -> ImageFile?) {
    images = [:]
    imageFailures = []
    picking = nil
    VGraphEditor.brought = brought
}

/// Also those that the shown view leaves out, so that a save finds them: the host needs a moment to answer.
func gatherImages(of session: some ForEditAGraphVisually) {
    for address in session.imageAddresses { _ = EditorImages().image(at: address) }
}

// MARK: - Finding one

func findMissingImage(_ node: String) {
    guard let shelf = imageShelf, let session = graphSession else { return }
    switch EditorCore.search(forImageOf: node, failed: imageFailures, in: session) {
    case .load(let url):
        editorModel.status = "Loading \(url)"
        _ = shelf.load?(url.jsValue, node.jsValue)
    case .chooseFile:
        pickImage(for: node)
    }
}

/// Rides the click that led here, as `openFile` does.
func pickImage(for node: String) {
    guard imageShelf != nil else {
        editorModel.status = "This page cannot show images"
        return
    }
    picking = (node, nil)
    _ = element(DOMId.imageInput)?.click?()
}

func handleImagePicked() {
    guard let input = element(DOMId.imageInput), let file = input.files.item(0).object, let name = file.name.string,
        let node = picking?.node, let shelf = imageShelf
    else { return }
    // Read before the input is cleared, which is what lets the same file be picked again.
    if let address = ImageAddress(EditorCore.address(forFile: name, replacing: graphSession?.imageAddress(of: node))) {
        picking = (node, address)
        _ = shelf.take?(ownImageKey(address, inDocument: documentBaseName).jsValue, file)
    }
    input.value = "".jsValue
}

private func imageFile(_ bytes: JSObject) -> ImageFile? {
    ImageFile(JSTypedArray<UInt8>(unsafelyWrapping: bytes).withUnsafeBytes { Array($0) })
}

public func editorImageArrived(name: String, bytes: JSObject) -> String {
    let picked = picking.flatMap { picked in
        picked.address.flatMap { ownImageKey($0, inDocument: documentBaseName) == name ? (node: picked.node, address: $0) : nil }
    }
    if picked != nil { picking = nil }
    guard let image = imageFile(bytes) else {
        editorModel.status = "That file \(ImageFile.refusal)"
        return ""
    }
    guard let picked, graphSession?.imageAddress(of: picked.node) != picked.address else {
        images[name] = image
        imageFailures.removeAll { imageKeys(.web($0.url), inDocument: documentBaseName).contains(name) }
        performRender()
        return name
    }
    let address = freeAddress(picked.address, for: image) { images[ownImageKey($0, inDocument: documentBaseName)] ?? nil }
    let key = ownImageKey(address, inDocument: documentBaseName)
    images[key] = image
    runNamed { s throws(VError) in try s.setImage(of: picked.node, to: address.written, size: image.size) }
    if address != picked.address {
        editorModel.status = "Named \(address.written): the diagram has another image called \(picked.address.written)"
    }
    return key
}

/// Unless a newer one took its place meanwhile. Draws nothing: `editorImagesRecalled` does, once for all.
public func editorImageRecalled(name: String, bytes: JSObject) {
    if case .some(.none) = images[name] { images[name] = imageFile(bytes) }
}

public func editorImagesRecalled() { performRender() }

public func editorImageNotFound(url: String, node: String) {
    imageFailed(ImageFailure(node: node, url: url, reason: .notFound))
}

public func editorImageRefused(url: String, node: String) {
    imageFailed(ImageFailure(node: node, url: url, reason: .refused))
}

private func imageFailed(_ failure: ImageFailure) {
    imageFailures.append(failure)
    performRender()
    if let warning = graphSession.flatMap({ failure.warning(in: $0) }) { editorModel.status = warning.message }
}

public func editorImageOffline() {
    editorModel.status = "No connection: click the box again once there is one"
}

// MARK: - Its size

private func resized(_ node: String, by offset: VPoint) -> (size: VSize, scale: Double)? {
    guard let size = graphSession?.drawnImageSize(of: node), let scale = drawnScale() else { return nil }
    return (size.resized(byDraggingCorner: onCanvas(offset) * (1 / scale)), scale)
}

/// On screen, for a corner dragged this far.
func imageOutline(_ node: String, by offset: VPoint) -> VRect? {
    guard let (size, scale) = resized(node, by: offset),
        let image = drawnElement(for: node)?.querySelector?("image, .\(SVGElementId.missingImageClass)").object,
        let shown = clientRect(of: image)
    else { return nil }
    return VRect(origin: shown.origin, size: VSize(width: size.width * scale, height: size.height * scale))
}

func performResize(_ node: String, by offset: VPoint) {
    guard let (size, _) = resized(node, by: offset) else { return }
    runNamed { s throws(VError) in try s.setImageSize(of: node, to: ImageSize(size).asString) }
    selectionChanged()
}
