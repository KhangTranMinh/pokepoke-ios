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

struct OnboardingPage {
    /// SF Symbol; nil → `PokeballIcon`.
    let symbol: String?
    let titleKey: String
    let bodyKey: String

    static let all = [
        OnboardingPage(symbol: nil, titleKey: "onboarding_page1_title", bodyKey: "onboarding_page1_body"),
        OnboardingPage(symbol: "magnifyingglass", titleKey: "onboarding_page2_title", bodyKey: "onboarding_page2_body"),
        OnboardingPage(symbol: "heart.fill", titleKey: "onboarding_page3_title", bodyKey: "onboarding_page3_body"),
    ]
}

/// View con không có ViewModel → preview được với dữ liệu tĩnh.
struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        // Vừa khung → căn giữa; chữ cỡ accessibility dài hơn khung → cuộn (không bị cắt "…").
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
                .contentMargins(.bottom, 56, for: .scrollContent)   // cuộn hết thì chữ nằm trên chấm trang
        }
    }

    private var content: some View {
        VStack(spacing: 16) {
            if let symbol = page.symbol {
                Image(systemName: symbol).font(.system(size: 80)).foregroundStyle(.tint)
            } else {
                PokeballIcon(size: 80)
            }
            Text(L10n.string(page.titleKey)).font(.title.bold()).multilineTextAlignment(.center)
            Text(L10n.string(page.bodyKey)).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .padding()
    }
}

#Preview("Page") { OnboardingPageView(page: OnboardingPage.all[0]) }
