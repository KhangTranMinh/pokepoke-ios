/// Màu của trang (docs/host-api.md, mục "Màu"): mỗi vai là màu đặc `0xRRGGBB`, byte cao hơn bị bỏ qua.
/// App chính chịu trách nhiệm tương phản.
public struct CollectionColors: Sendable, Equatable {
    public var background: Int32
    public var surface: Int32
    public var inset: Int32
    public var text: Int32
    public var muted: Int32
    public var outline: Int32
    public var accent: Int32
    public var onAccent: Int32
    public var container: Int32
    public var onContainer: Int32
    public var gold: Int32
    public var error: Int32

    public init(
        background: Int32, surface: Int32, inset: Int32, text: Int32, muted: Int32, outline: Int32,
        accent: Int32, onAccent: Int32, container: Int32, onContainer: Int32, gold: Int32, error: Int32
    ) {
        self.background = background
        self.surface = surface
        self.inset = inset
        self.text = text
        self.muted = muted
        self.outline = outline
        self.accent = accent
        self.onAccent = onAccent
        self.container = container
        self.onContainer = onContainer
        self.gold = gold
        self.error = error
    }

    var flutterValue: [String: Int32] {
        [
            "background": background,
            "surface": surface,
            "inset": inset,
            "text": text,
            "muted": muted,
            "outline": outline,
            "accent": accent,
            "onAccent": onAccent,
            "container": container,
            "onContainer": onContainer,
            "gold": gold,
            "error": error,
        ]
    }
}
