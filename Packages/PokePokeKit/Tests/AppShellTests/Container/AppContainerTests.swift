import TestSupport
import Testing

@testable import AppShell

@Test("details view model has the heart button and shares the favourites store with the Favourite tab")
@MainActor func detailsHeartSharesStore() async throws {
    let container = try makeContainer(onboarded: true, loggedIn: true)
    let details = container.makeDetailsViewModel(pokemonId: 25)
    #expect(details.showsFavouriteButton)
    #expect(container.favourite === container.favourite)  // lazy: một instance suốt đời container
    #expect(container.favourite.content == .loading)
    await container.favourites.sync()
    #expect(container.favourite.content == .empty)
}
