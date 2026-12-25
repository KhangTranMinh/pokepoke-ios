import DesignSystem
import Localization
import SwiftUI

public struct OnboardingView: View {
    @Bindable var viewModel: OnboardingViewModel

    public init(viewModel: OnboardingViewModel) { self.viewModel = viewModel }

    public var body: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                Button(L10n.string("onboarding_skip")) { viewModel.finish() }
                    .opacity(viewModel.isLastPage ? 0 : 1)
                    .accessibilityIdentifier("onboarding_skip")
            }
            TabView(selection: $viewModel.page) {
                ForEach(OnboardingPage.all.indices, id: \.self) { index in
                    OnboardingPageView(page: OnboardingPage.all[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button(L10n.string(viewModel.isLastPage ? "onboarding_get_started" : "onboarding_next")) { viewModel.next() }
                .pokeProminentButton()
                .controlSize(.large)
                .accessibilityIdentifier("onboarding_next")
        }
        .padding()
    }
}
