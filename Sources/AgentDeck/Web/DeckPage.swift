import Foundation

/// Loads `deck.html`: from the app bundle when packaged, from the source tree during `swift run`.
enum DeckPage {
    static let html: Data = {
        if let url = Bundle.main.url(forResource: "deck", withExtension: "html"),
           let data = try? Data(contentsOf: url) {
            return data
        }
        let source = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "deck.html")
        return (try? Data(contentsOf: source)) ?? Data("deck.html is missing".utf8)
    }()
}
