//
//  MapView.swift
//  FindMyUltra
//
//  Created by Johnny Peterson on 10/5/23.
//

import SwiftUI
import MapKit

struct MapView: View {

    @Bindable var viewModel: MapViewModel
    @State private var selectedEvent: Event?
    @State private var nearbyRaces: [Event] = []
    @State private var choosingRace = false
    private var annotations: [CombinedAnnotation] {
        let groups = Dictionary(grouping: viewModel.locations) { "\($0.coordinate.latitude),\($0.coordinate.longitude)" }
        let eventAnnotations = groups.values.compactMap { group in
            group.first.map { CombinedAnnotation.event($0, group.map(\.event)) }
        }
        let homeAnnotations = viewModel.annotationItems.map { CombinedAnnotation.home($0) }
        return eventAnnotations + homeAnnotations
    }

    var body: some View {
        NavigationStack {
            Map(position: $viewModel.cameraPosition) {
                ForEach(annotations) { annotation in
                    switch annotation {
                    case .event(let location, let races):
                        let title = races.count > 1 ? "\(races.count) races" : location.name
                        Annotation(title, coordinate: annotation.coordinate) {
                            Button {
                                if races.count == 1 {
                                    selectedEvent = location.event
                                } else {
                                    nearbyRaces = races
                                    choosingRace = true
                                }
                            } label: {
                                Group {
                                    if races.count > 1 {
                                        Text(String(races.count)).font(.headline)
                                    } else {
                                        Image(systemName: "figure.run").font(.headline)
                                    }
                                }
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(.indigo, in: Circle())
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                                .shadow(radius: 2)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(title)
                        }
                    case .home:
                        Annotation("Home", coordinate: annotation.coordinate) {
                            Image(systemName: "house.circle.fill")
                                .font(.title)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .orange)
                                .shadow(radius: 2)
                                .accessibilityLabel("Home")
                        }
                    }
                }
            }
            .onMapCameraChange { context in
                viewModel.region = context.region
            }
            .confirmationDialog("Choose a race", isPresented: $choosingRace, titleVisibility: .visible) {
                ForEach(nearbyRaces) { race in
                    Button("\(race.eventName) · \(race.eventDate) · \(race.provider)") { selectedEvent = race }
                }
            }
            .sheet(item: $selectedEvent) { event in
                NavigationStack {
                    RaceDetails(event: event)
                        .toolbar {
                            Button("Done") { selectedEvent = nil }
                        }
                }
            }
            .mapStyle(.hybrid)
            .navigationTitle("Race map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { RaceToolbar(viewModel: viewModel) }
            .overlay(alignment: .top) {
                if viewModel.loading {
                    ProgressView("Finding races")
                        .padding(12)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
    }
}

private enum CombinedAnnotation: Identifiable {
    case event(Location, [Event])
    case home(AnnotationItem)

    var id: UUID {
        switch self {
        case .event(let location, _):
            return location.id
        case .home(let annotationItem):
            return annotationItem.id
        }
    }

    var coordinate: CLLocationCoordinate2D {
        switch self {
        case .event(let location, _):
            return location.coordinate
        case .home(let annotationItem):
            return annotationItem.coordinate
        }
    }
}

#Preview {
    MapView(viewModel: MapViewModel())
        
}



