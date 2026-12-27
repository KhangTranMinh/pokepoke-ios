/// api.md §21.2.
public enum InAppAction: String, Codable, Sendable {
    case shown, clicked, dismissed
}
