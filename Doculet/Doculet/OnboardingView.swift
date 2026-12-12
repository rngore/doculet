import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void
    var onImport: () -> Void

    @State private var page = 0
    @Environment(\.colorScheme) private var scheme

    private let pages: [(symbol: String, title: String, detail: String)] = [
        ("doc.text.viewfinder", "Your documents,\nin one calm place.", "Keep important files close at hand, stored privately on this device."),
        ("square.grid.2x2", "A little more\norder, naturally.", "Bring related documents together in collections that make sense to you."),
        ("lock.shield", "Private by\ndesign.", "Your originals stay unchanged. Your library stays on your device.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "leaf.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                    Text("DOCULET").font(.system(size: 12, weight: .bold, design: .rounded)).tracking(1.8).foregroundStyle(DoculetTheme.ink(scheme))
                }
                Spacer()
                Button("Skip") { onFinish() }.font(.system(size: 15, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            }
            .padding(.horizontal, 24).padding(.top, 14)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    onboardingPage(pages[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut(duration: 0.28), value: page)
            .sensoryFeedback(.selection, trigger: page)

            HStack(spacing: 7) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule().fill(index == page ? DoculetTheme.accent(scheme) : DoculetTheme.line.opacity(0.55))
                        .frame(width: index == page ? 22 : 6, height: 6)
                }
            }
            .padding(.bottom, 26)
            .accessibilityElement()
            .accessibilityLabel("Onboarding page \(page + 1) of \(pages.count)")

            VStack(spacing: 11) {
                if page < pages.count - 1 {
                    Button("Continue") { withAnimation(.easeInOut(duration: 0.24)) { page += 1 } }
                        .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button(action: onImport) {
                        Label("Import documents", systemImage: "plus")
                    }.buttonStyle(PrimaryButtonStyle())
                    Button("I’ll do this later", action: onFinish)
                        .font(.system(size: 15, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).padding(.vertical, 9)
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 18)
        }
        .background(DoculetTheme.background(scheme).ignoresSafeArea())
    }

    private func onboardingPage(_ page: (symbol: String, title: String, detail: String)) -> some View {
        ScrollView(showsIndicators: false) {
          VStack(spacing: 0) {
            Spacer(minLength: 12)
            ZStack {
                RoundedRectangle(cornerRadius: 42, style: .continuous)
                    .fill(DoculetTheme.surface(scheme))
                    .frame(width: 184, height: 198)
                    .rotationEffect(.degrees(-7))
                RoundedRectangle(cornerRadius: 38, style: .continuous)
                    .fill(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.22 : 0.7))
                    .frame(width: 166, height: 180)
                    .rotationEffect(.degrees(5))
                Image(systemName: page.symbol)
                    .font(.system(size: 48, weight: .light))
                    .foregroundStyle(DoculetTheme.accent(scheme))
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(height: 218)
            .padding(.bottom, 23)

            Text(page.title)
                .doculetFont(size: 31, weight: .semibold, design: .rounded, relativeTo: .largeTitle)
                .tracking(-0.7).lineSpacing(1)
                .foregroundStyle(DoculetTheme.ink(scheme))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)
            Text(page.detail)
                .doculetFont(size: 16, relativeTo: .body).lineSpacing(4)
                .foregroundStyle(DoculetTheme.secondaryInk(scheme))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)
            Spacer(minLength: 12)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 8)
        }
        .padding(.horizontal, 24)
    }
}
