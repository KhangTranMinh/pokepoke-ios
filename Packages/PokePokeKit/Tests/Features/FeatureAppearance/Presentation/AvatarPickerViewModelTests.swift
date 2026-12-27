import Foundation
import PokemonDomain
import TestSupport
import Testing
import Types

@testable import FeatureAppearance

private func pokemon(_ id: Int) -> PokemonSummary {
    let url = URL(fileURLWithPath: "/\(id).png")
    return PokemonSummary(id: id, name: "p\(id)", imageURL: url, thumbnailURL: url)
}

@Suite("Avatar picker")
@MainActor struct AvatarPickerViewModelTests {
    let repository = FakePokemonRepository()

    @Test("pages the list and searches it")
    func pageAndSearch() async {
        repository.pages[0] = .success(PokemonPage(items: [pokemon(1)], isOffline: false, endReached: false))
        repository.pages[1] = .success(PokemonPage(items: [pokemon(2)], isOffline: false, endReached: true))
        repository.searchResult = .success(.found([pokemon(25)], isOffline: false))
        let viewModel = AvatarPickerViewModel(repository: repository)
        await viewModel.load()
        await viewModel.itemAppeared(pokemon(1))
        await viewModel.itemAppeared(pokemon(2))
        #expect(viewModel.shown.map(\.id) == [1, 2])
        #expect(repository.pageCalls == [0, 1])
        viewModel.query = "pika"
        await viewModel.search()
        #expect(viewModel.shown.map(\.id) == [25])
        viewModel.query = ""
        #expect(viewModel.shown.map(\.id) == [1, 2])
    }

    @Test("a failed first page can be retried")
    func failure() async {
        repository.pages[0] = .failure(.noConnection)
        let viewModel = AvatarPickerViewModel(repository: repository)
        await viewModel.load()
        #expect(viewModel.phase == .failed(.noConnection))
        repository.pages[0] = .success(PokemonPage(items: [pokemon(1)], isOffline: false, endReached: true))
        await viewModel.load()
        #expect(viewModel.phase == .loaded)
    }
}
