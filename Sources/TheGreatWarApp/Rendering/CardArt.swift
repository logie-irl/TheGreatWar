import AppKit
import GameCore

/// User-supplied card pictures and deck, loaded from
/// ~/Library/Application Support/TheGreatWar/CardArt/
///
///   <card-id>.png / .jpg / .jpeg / .heic   picture for that card definition
///   cards.json                              optional deck replacing the built-in placeholder deck
///
/// These files stay on the user's Mac and are never bundled or committed (see ASSET_LICENSES.md).
@MainActor
final class CardArt {
    static let shared = CardArt()

    let folder: URL
    private(set) var deck: [CardDefinition] = CardLibrary.standard
    private(set) var deckNote: String = "Built-in placeholder deck"
    private var cache: [String: NSImage] = [:]
    private var missing: Set<String> = []

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        folder = base.appendingPathComponent("TheGreatWar/CardArt", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        reload()
    }

    func reload() {
        cache = [:]
        missing = []
        let url = folder.appendingPathComponent("cards.json")
        if FileManager.default.fileExists(atPath: url.path) {
            do {
                deck = try CardLibrary.load(from: url)
                deckNote = "Custom deck: \(deck.count) card types from cards.json"
            } catch {
                deck = CardLibrary.standard
                deckNote = "cards.json could not be read (\(error.localizedDescription)); using placeholder deck"
            }
        } else {
            deck = CardLibrary.standard
            deckNote = "Built-in placeholder deck"
        }
    }

    func image(for definitionID: String) -> NSImage? {
        if let img = cache[definitionID] { return img }
        if missing.contains(definitionID) { return nil }
        for ext in ["png", "jpg", "jpeg", "heic"] {
            let url = folder.appendingPathComponent("\(definitionID).\(ext)")
            if let img = NSImage(contentsOf: url) {
                cache[definitionID] = img
                return img
            }
        }
        missing.insert(definitionID)
        return nil
    }

    func revealFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }

    /// Writes a starter cards.json listing the current deck so the user can edit ids/names/counts.
    func exportTemplate() {
        let url = folder.appendingPathComponent("cards.template.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(deck) { try? data.write(to: url) }
        revealFolder()
    }
}
