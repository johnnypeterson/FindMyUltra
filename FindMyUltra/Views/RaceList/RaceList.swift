//
//  RaceList.swift
//  FindMyUltra
//
//  Created by Johnny Peterson on 10/5/23.
//

import SwiftUI

struct RaceList: View {
    @Bindable var viewModel: MapViewModel
    @State private var searchText = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    var searchResults: [Event] {
        if searchText.isEmpty {
            return viewModel.events
        } else {
            return viewModel.events.filter { $0.matchesSearch(searchText) }
        }
    }
    
    var body: some View {
        NavigationStack {
            List(searchResults) { event in
                NavigationLink(destination: RaceDetails(event: event)) {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
                    layout {
                        AsyncImage(url: event.imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            } else {
                                Image(systemName: "mountain.2.fill")
                                    .font(.title2).foregroundStyle(.indigo)
                            }
                        }
                        .frame(width: 60, height: 60)
                        .background(.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(event.eventDate).font(.subheadline.weight(.semibold)).foregroundStyle(.indigo)
                            Text(event.eventName).font(.headline).foregroundStyle(.primary)
                            Text([event.city, event.state].filter { !$0.isEmpty }.joined(separator: ", "))
                            Text(event.distances).lineLimit(2)
                            Text(event.provider).font(.caption.weight(.medium))
                        }
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 8)
                }
            }
            .overlay {
                if viewModel.loading && viewModel.events.isEmpty {
                    ProgressView()
                } else if searchResults.isEmpty {
                    ContentUnavailableView("No matching races", systemImage: "figure.run")
                }
            }
            .refreshable { await viewModel.fetchEvents() }
            .listStyle(.plain)
            .searchable(text: $searchText)
            .navigationTitle("Race List")
            .toolbar { RaceToolbar(viewModel: viewModel) }
        }
    }
}

#Preview {
    RaceList(viewModel: MapViewModel())
}
