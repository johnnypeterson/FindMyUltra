import SwiftUI

struct FilterView: View {
    let viewModel: MapViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var query = ""
    @State private var address: AddressResult?
    @State private var radius: SearchRadius
    @State private var month: Month
    @State private var distance: RaceDistance
    @State private var difficulty: Difficulty

    init(viewModel: MapViewModel) {
        self.viewModel = viewModel
        _address = State(initialValue: viewModel.selectedAddress)
        _radius = State(initialValue: viewModel.searchRadius)
        _month = State(initialValue: viewModel.month)
        _distance = State(initialValue: viewModel.raceDistance)
        _difficulty = State(initialValue: viewModel.difficulty)
    }

    var body: some View {
        Form {
            Section("Search area") {
                if let address {
                    HStack {
                        AddressRow(address: address)
                        Spacer()
                        Button("Clear location", systemImage: "xmark.circle.fill") {
                            self.address = nil
                        }
                        .labelStyle(.iconOnly)
                    }
                } else {
                    TextField("City or address", text: $query)
                        .focused($focused)
                        .autocorrectionDisabled()
                        .task(id: query) {
                            guard !query.isEmpty else { return }
                            try? await Task.sleep(for: .milliseconds(300))
                            if !Task.isCancelled { viewModel.searchAddress(query) }
                        }
                    if !query.isEmpty {
                        ForEach(viewModel.results.prefix(6)) { result in
                            Button {
                                address = result
                                query = ""
                                focused = false
                            } label: {
                                AddressRow(address: result)
                            }
                        }
                    }
                }
                Picker("Radius", selection: $radius) {
                    ForEach(SearchRadius.allCases) { Text($0.description).tag($0) }
                }
            }
            Section {
                Picker("Month", selection: $month) {
                    ForEach(Month.allCases) { Text($0.description).tag($0) }
                }
                Picker("Distance", selection: $distance) {
                    ForEach(RaceDistance.allCases) { Text($0.description).tag($0) }
                }
                Picker("Difficulty", selection: $difficulty) {
                    ForEach(Difficulty.allCases) {
                        Text($0 == .unranked ? "Any" : $0.description).tag($0)
                    }
                }
            } header: {
                Text("Race preferences")
            } footer: {
                if difficulty != .unranked {
                    Text("Difficulty ratings are available only for UltraSignup races.")
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Filters")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Apply") {
                    viewModel.searchRadius = radius
                    viewModel.month = month
                    viewModel.raceDistance = distance
                    viewModel.difficulty = difficulty
                    viewModel.selectedAddress = address
                    dismiss()
                    if let address {
                        viewModel.getPlace(from: address)
                    } else {
                        viewModel.annotationItems = []
                        Task { await viewModel.fetchEvents() }
                    }
                }
                .disabled(!query.isEmpty && address == nil)
            }
        }
    }
}

#Preview {
    NavigationStack { FilterView(viewModel: MapViewModel()) }
}
