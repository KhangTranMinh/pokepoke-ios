/// api.md §21.2.
public enum InAppMessageAction: String, Codable, Sendable {
    case shown, clicked, dismissed
}
