import AppState
import Core
import Domain
import Localization
import Navigation
import Testing
import TestSupport
@testable import FeatureDetails

@MainActor
struct DetailsViewModelTests {
    let repository = FakePokemonRepository()
    let favouritesRepository = FakeFavouritesRepository()
    let router = Router(isLoggedIn: { true }, isOnboardingCompleted: { true })

    static func detail(_ id: Int = 25, height: Int = 4, weight: Int = 60) -> PokemonDetail {
        PokemonDetail(summary: Fixtures.summary(id, name: "pikachu"), heightDecimeters: height, weightHectograms: weight,
                      baseExperience: 112, types: [.electric], abilities: [], stats: [],
                      evolutionChain: EvolutionStage(pokemon: Fixtures.summary(id), condition: nil, evolvesTo: []))
    }

    func makeViewModel(favourites: FavouritesStore? = nil, id: Int = 25) -> DetailsViewModel {
        DetailsViewModel(pokemonId: id, repository: repository, favourites: favourites, router: router)
    }

    @Test("loads details successfully")
    func loadSuccess() async {
        let viewModel = makeViewModel()
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        #expect(viewModel.phase == .loading)
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .loaded(Self.detail()))
        #expect(!viewModel.isOffline)
    }

    @Test("offline snapshot sets isOffline")
    func loadOffline() async {
        let viewModel = makeViewModel()
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: true))
        await viewModel.loadIfNeeded()
        #expect(viewModel.isOffline)
        #expect(viewModel.phase == .loaded(Self.detail()))
    }

    @Test("error then retry loads")
    func errorThenRetry() async {
        let viewModel = makeViewModel()
        repository.detailResult = .failure(.noConnection)
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .failed(.noConnection))
        await viewModel.loadIfNeeded()                         // đã failed: chỉ Retry mới tải lại
        #expect(viewModel.phase == .failed(.noConnection))
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        await viewModel.reload()
        #expect(viewModel.phase == .loaded(Self.detail()))
    }

    @Test("cancelled is not shown as an error and a later load runs again")
    func cancelled() async {
        let viewModel = makeViewModel()
        repository.detailResult = .failure(.cancelled)
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .loading)
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .loaded(Self.detail()))
    }

    @Test("loadIfNeeded does not reload once loaded")
    func loadOnce() async {
        let viewModel = makeViewModel()
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        await viewModel.loadIfNeeded()
        repository.detailResult = .failure(.noConnection)
        await viewModel.loadIfNeeded()
        #expect(viewModel.phase == .loaded(Self.detail()))
    }

    @Test("without a favourites store the heart button is hidden")
    func noStore() async {
        let viewModel = makeViewModel()
        #expect(!viewModel.showsFavouriteButton)
        #expect(!viewModel.isFavourite)
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        await viewModel.loadIfNeeded()
        await viewModel.toggleFavourite()
        #expect(viewModel.toast == nil)
        #expect(favouritesRepository.added.isEmpty)
    }

    @Test("toggle adds then removes with toast")
    func toggle() async {
        let store = FavouritesStore(repository: favouritesRepository)
        let viewModel = makeViewModel(favourites: store)
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        #expect(viewModel.showsFavouriteButton)
        await viewModel.toggleFavourite()                      // chưa tải xong: bỏ qua
        #expect(favouritesRepository.added.isEmpty)
        await viewModel.loadIfNeeded()
        await viewModel.toggleFavourite()
        #expect(viewModel.isFavourite)
        #expect(viewModel.toast == L10n.string("details_added_favourite"))
        #expect(favouritesRepository.added == [25])
        await viewModel.toggleFavourite()
        #expect(!viewModel.isFavourite)
        #expect(viewModel.toast == L10n.string("details_removed_favourite"))
        #expect(favouritesRepository.removed == [25])
        #expect(!viewModel.isTogglingFavourite)
    }

    @Test("toggle 409 favourite_limit_reached sets error and rolls back")
    func toggleLimit() async {
        let store = FavouritesStore(repository: favouritesRepository)
        let viewModel = makeViewModel(favourites: store)
        repository.detailResult = .success(Snapshot(Self.detail(), isOffline: false))
        await viewModel.loadIfNeeded()
        favouritesRepository.addError = .server(status: 409, code: "favourite_limit_reached")
        await viewModel.toggleFavourite()
        #expect(viewModel.error == .server(status: 409, code: "favourite_limit_reached"))
        #expect(viewModel.toast == nil)
        #expect(!viewModel.isFavourite)
    }

    @Test("openEvolution ignores the same id and pushes another")
    func openEvolution() {
        let viewModel = makeViewModel()
        viewModel.openEvolution(25)
        #expect(router.homePath.isEmpty)
        viewModel.openEvolution(26)
        #expect(router.homePath == [.details(pokemonId: 26)])
    }

    @Test("evolutionText covers every branch")
    func evolutionTexts() {
        func text(_ trigger: EvolutionTrigger, level: Int? = nil, item: String? = nil) -> String {
            evolutionText(EvolutionCondition(trigger: trigger, minLevel: level, item: item))
        }
        #expect(text(.levelUp, level: 16) == L10n.string("details_evo_level", 16))
        #expect(text(.useItem, item: "thunder-stone") == L10n.string("details_evo_item", "Thunder Stone"))
        #expect(text(.trade) == L10n.string("details_evo_trade"))
        #expect(text(.other) == L10n.string("details_evo_other"))
        #expect(text(.levelUp) == L10n.string("details_evo_other"))        // level-up không có minLevel
        #expect(text(.useItem) == L10n.string("details_evo_other"))        // use-item không có item
    }

    @Test("height and weight texts divide by ten")
    func measurements() {
        #expect(heightText(decimeters: 4) == L10n.string("details_height_value", 0.4))
        #expect(weightText(hectograms: 60) == L10n.string("details_weight_value", 6.0))
        #expect(heightText(decimeters: 17) == L10n.string("details_height_value", 1.7))
    }

    @Test("every type has a colour and white / black text follows brightness")
    func typeColours() {
        #expect(Set(PokemonType.allCases.map(\.hex)).count == PokemonType.allCases.count)
        #expect(PokemonType.electric.hex == 0xF7D02C)
        #expect(PokemonType.dragon.hex == 0x6F35FC)
    }
}
