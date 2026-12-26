import AnalyticsDomain
import FeatureAuth
import Foundation
import Navigation

/// Mọi URL đi vào app: callback đăng nhập Google, deeplink, bấm notification (navigation.md §2, §3).
@MainActor
public final class LinkOpener {
    private let config: AppConfig
    private let google: any GoogleSignInProviding
    private let router: Router
    private let events: EventTracker

    init(config: AppConfig, google: any GoogleSignInProviding, router: Router, events: EventTracker) {
        self.config = config
        self.google = google
        self.router = router
        self.events = events
    }

    /// URL từ `.onOpenURL` (deeplink) hoặc notification.
    public func open(_ url: URL) {
        if google.handle(url) { return }  // callback đăng nhập Google, không phải deeplink
        guard let link = DeepLinkParser.parse(url, scheme: config.deeplinkScheme),
            let destination = DeepLinkParser.destination(for: link)
        else { return }
        router.open(destination)
    }

    /// Payload notification hợp lệ → "<scheme>://pokemon/<id>" qua đường deeplink.
    public func openNotification(_ fields: [String: String]) {
        guard let id = RandomPokemonPush.pokemonId(from: fields),
            let url = DeepLinkParser.pokemonURL(id: id, scheme: config.deeplinkScheme)
        else { return }
        events.pushOpened(topic: "random-pokemon-\(config.envName)")  // api.md §10.1
        open(url)
    }
}
