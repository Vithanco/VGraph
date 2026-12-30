import App
import VGraph

/// What the document calls an image whose file was picked in a browser, which tells a
/// page the file's name and not its folder. An address that ends in that name is
/// taken to mean this file.
public func address(forFile name: String, replacing written: ImageAddress?) -> String {
    if let written, written.name == name { return written.written }
    guard ImageAddress(name) == nil else { return name }
    return String(name.map { $0 == ":" || $0 == "/" || $0 == "\\" || $0 == "~" ? "-" : $0 })
}

/// Under what a browser remembers an image, the first one it has being the one to show.
/// Two documents may each have a `photo.jpg`, and what a document says a website's image
/// looks like holds for that document alone.
public func imageKeys(_ address: ImageAddress, inDocument document: String) -> [String] {
    switch address {
    case .file: return [ownImageKey(address, inDocument: document)]
    case .web(let url): return [ownImageKey(address, inDocument: document), url]
    }
}

public func ownImageKey(_ address: ImageAddress, inDocument document: String) -> String {
    document + "\n" + address.written
}

public enum ImageSearch: Sendable, Equatable {
    case load(String)
    case chooseFile
}

/// What a click on the box of a missing image does. Nothing else leads to `load`:
/// opening a diagram must not tell a website who reads it.
public func search(
    forImageOf node: String, failed: [ImageFailure], in session: some ForEditAGraphVisually
) -> ImageSearch {
    guard case .web(let url)? = session.imageAddress(of: node), !failed.contains(where: { $0.url == url }) else { return .chooseFile }
    return .load(url)
}

/// A browser gives a file's name and not its folder, so two different files may share one.
public func freeAddress(_ address: ImageAddress, for image: ImageFile, known: (ImageAddress) -> ImageFile?) -> ImageAddress {
    func isFree(_ address: ImageAddress) -> Bool { known(address).map { $0 == image } ?? true }
    let end = address.written.lastIndex(of: ".") ?? address.written.endIndex
    var free = address
    var number = 2
    while !isFree(free) {
        free = .file("\(address.written[..<end]) \(number)\(address.written[end...])")
        number += 1
    }
    return free
}
