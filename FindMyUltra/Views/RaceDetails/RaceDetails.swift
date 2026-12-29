//
//  RaceDetails.swift
//  FindMyUltra
//
//  Created by Johnny Peterson on 10/6/23.
//

import SwiftUI
import StoreKit
import FirebaseAnalytics

enum RegistrationProvider: String {
    case runSignup = "RunSignup"
    case ultraSignup = "UltraSignup"
}

enum RegistrationAnalytics {
    static func click(_ race: Event, provider: RegistrationProvider,
                      log: (String, [String: Any]) -> Void = { Analytics.logEvent($0, parameters: $1) }) {
        let run = race.runSignupURL
        let ultra = race.ultraSignupURL
        guard let destination = provider == .runSignup ? run : ultra else { return }
        let affiliate = provider == .runSignup &&
            URLComponents(url: destination, resolvingAgainstBaseURL: false)?.queryItems?.contains {
                $0.name == "aflt_token" && $0.value?.isEmpty == false
            } == true
        let source = race.isRunSignup ? "rs" : "us"
        log("registration_click", [
            "race_id": "\(source)_\(race.id.magnitude)",
            "race_name": String(race.eventName.prefix(100)),
            "race_date": race.eventDate,
            "registration_provider": provider.rawValue,
            "provider_options": run != nil && ultra != nil ? "both" : "single",
            "affiliate_link": affiliate ? "yes" : "no"
        ])
    }
}

struct RaceDetails: View {
    var event: Event
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("reviewPromptActionCount") private var reviewPromptActionCount = 0
    @AppStorage("lastReviewPromptedAppVersion") private var lastReviewPromptedAppVersion = ""
    @AppStorage("hasPendingReviewPrompt") private var hasPendingReviewPrompt = false

    private let reviewPromptThreshold = 2

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 680 && !typeSize.isAccessibilitySize
            let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 28))
                              : AnyLayout(VStackLayout(spacing: 20))
            ScrollView {
                layout {
                    AsyncImage(url: event.imageURL) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else {
                            Image(systemName: "mountain.2.fill")
                                .font(.largeTitle)
                                .foregroundStyle(.indigo)
                                .frame(maxWidth: .infinity, minHeight: 90)
                                .background(.indigo.opacity(0.08))
                        }
                    }
                    .frame(maxWidth: wide ? geometry.size.width * 0.38 : .infinity, maxHeight: wide ? 300 : 180)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityHidden(true)
                    information
                }
                .frame(maxWidth: 880)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Race details")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: scenePhase) {
            requestReviewIfReady()
        }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var information: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(event.eventName).font(.title2.bold())
            Label(event.eventDate, systemImage: "calendar")
            Label([event.city, event.state].filter { !$0.isEmpty }.joined(separator: ", "), systemImage: "mappin.and.ellipse")
            Label(event.distances, systemImage: "figure.run")
            if event.isRunSignup {
                Text("Approximate map pin · " + event.location)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Directions", systemImage: "arrow.triangle.turn.up.right.diamond") {
                var maps = URLComponents(string: "https://maps.apple.com/")
                let destination = event.isRunSignup ? event.location : "\(event.latitude),\(event.longitude)"
                maps?.queryItems = [URLQueryItem(name: "daddr", value: destination)]
                if let url = maps?.url {
                    trackReviewPromptAction()
                    openURL(url)
                }
            }
            .buttonStyle(.borderless)
            Divider()
            if let url = event.runSignupURL {
                registrationButton(.runSignup, url: url)
                    .buttonStyle(.borderedProminent)
                if !RunSignup.token.isEmpty {
                    Text("FindMyUltra may earn a commission if you register through the RunSignup link.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                if let alternative = event.ultraSignupURL {
                    registrationButton(.ultraSignup, url: alternative)
                        .buttonStyle(.bordered)
                }
            } else if let url = event.ultraSignupURL {
                registrationButton(.ultraSignup, url: url)
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .controlSize(.large)
    }

    private func registrationButton(_ provider: RegistrationProvider, url: URL) -> some View {
        Button {
            RegistrationAnalytics.click(event, provider: provider)
            trackReviewPromptAction()
            openURL(url)
        } label: {
            Text("Register on " + provider.rawValue)
                .frame(maxWidth: .infinity)
        }
        .tint(.indigo)
    }

    private func trackReviewPromptAction() {
        reviewPromptActionCount += 1

        if shouldRequestReview {
            hasPendingReviewPrompt = true
        }
    }

    private func requestReviewIfReady() {
        guard scenePhase == .active, shouldRequestReview, hasPendingReviewPrompt else { return }

        hasPendingReviewPrompt = false
        lastReviewPromptedAppVersion = Bundle.main.appVersion

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            requestReview()
        }
    }

    private var shouldRequestReview: Bool {
        reviewPromptActionCount >= reviewPromptThreshold
        && lastReviewPromptedAppVersion != Bundle.main.appVersion
    }
}

#Preview {
    RaceDetails(event: Event(bannerID: "9c07ee03-42c6-45be-9a66-3fe7c8e4611c", cancelled: false, city: "Mount plesant", distanceCategories: .ultra, distances: "24hrs, 12hrs, 6hrs", eventDate: "10/7/2023", eventDateEnd: nil, eventDateID: 52918, eventDateOriginal: "10/7/2023", eventDistances: nil, id: 16544, eventImages: [EventImage(imageID: "ff519604-2edb-4ca8-b86e-93f94c92f2d9", imageLabel: nil)], eventName: "The Midnight Dreary", eventType: 0, eventWebsite: "https://jsmossservices.wixsite.com/intentionalmovement", groupID: 0, groupName: nil, latitude: "32.8013", location: "", longitude: "-79.8888", postponed: false, state: "SC", virtualEvent: false))
}
