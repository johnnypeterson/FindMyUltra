//
//  Event.swift
//  UltraMapper
//
//  Created by Johnny Peterson on 10/4/23.
//

import Foundation

// MARK: - Event
struct Event: Codable, Identifiable {
    let bannerID: String
    let cancelled: Bool
    let city: String
    let distanceCategories: DistanceCategories
    let distances, eventDate: String
    let eventDateEnd: String?
    let eventDateID: Int
    let eventDateOriginal: String
    let eventDistances: String?
    let id: Int
    let eventImages: [EventImage]
    let eventName: String
    let eventType: Int
    let eventWebsite: String
    let groupID: Int
    let groupName: String?
    let latitude, location, longitude: String
    let postponed: Bool
    let state: String
    let virtualEvent: Bool


    // UltraSignup uses positive IDs. Reserve negative IDs for RunSignup.
    var isRunSignup: Bool { id < 0 }
    // Local enrichment only. Keep the original UltraSignup record and pin.
    var alternateRegistration: (name: String, link: String)?
    var provider: String {
        if alternateRegistration != nil { return "UltraSignup · RunSignup" }
        return isRunSignup ? "RunSignup" : "UltraSignup"
    }
    var ultraSignupURL: URL? {
        isRunSignup ? nil : URL(string: "https://ultrasignup.com/register.aspx?eid=\(id)")
    }
    var runSignupURL: URL? {
        guard let link = isRunSignup ? eventWebsite : alternateRegistration?.link else { return nil }
        return RunSignup.registration(link, token: RunSignup.token)
    }
    func matchesSearch(_ text: String) -> Bool {
        eventName.localizedCaseInsensitiveContains(text)
            || alternateRegistration?.name.localizedCaseInsensitiveContains(text) == true
    }
    var imageURL: URL? {
        if isRunSignup {
            guard let url = URL(string: bannerID), url.scheme == "https" else { return nil }
            return url
        }
        return URL(string: "https://s3.amazonaws.com/img.ultrasignup.com/event/banner/\(bannerID).jpg")
    }

    enum CodingKeys: String, CodingKey {
        case bannerID = "BannerId"
        case cancelled = "Cancelled"
        case city = "City"
        case distanceCategories = "DistanceCategories"
        case distances = "Distances"
        case eventDate = "EventDate"
        case eventDateEnd = "EventDateEnd"
        case eventDateID = "EventDateId"
        case eventDateOriginal = "EventDateOriginal"
        case eventDistances = "EventDistances"
        case id = "EventId"
        case eventImages = "EventImages"
        case eventName = "EventName"
        case eventType = "EventType"
        case eventWebsite = "EventWebsite"
        case groupID = "GroupId"
        case groupName = "GroupName"
        case latitude = "Latitude"
        case location = "Location"
        case longitude = "Longitude"
        case postponed = "Postponed"
        case state = "State"
        case virtualEvent = "VirtualEvent"
    }
}

enum DistanceCategories: String, Codable {
    case non = " non"
    case nonUltra = " non ultra"
    case ultra = " ultra"
}

// MARK: - EventImage
struct EventImage: Codable {
    let imageID: String
    let imageLabel: String?

    enum CodingKeys: String, CodingKey {
        case imageID = "ImageId"
        case imageLabel = "ImageLabel"
    }
}

typealias Events = [Event]

extension Event {
    private struct RaceKey: Hashable {
        let year, month, day: Int
        let state: String

        init?(_ race: Event) {
            let parts = race.eventDate.split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 3, let month = Int(parts[0]), let day = Int(parts[1]),
                  let year = Int(parts[2]), (1...12).contains(month), (1...31).contains(day),
                  !race.cancelled, !race.postponed, !race.virtualEvent else { return nil }
            self.year = year
            self.month = month
            self.day = day
            state = race.state.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !state.isEmpty else { return nil }
        }
    }

    private func matches(_ other: Event, year: Int) -> Bool {
        func words(_ text: String) -> [String] {
            text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
                .split { !$0.isLetter && !$0.isNumber }.map(String.init)
        }
        func name(_ text: String) -> [String] {
            words(text).filter { $0 != String(year) && $0 != "and" }
        }
        let lhs = name(eventName), rhs = name(other.eventName)
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        let sameCity = !words(city).isEmpty && words(city) == words(other.city)
        if sameCity && lhs == rhs { return true }
        guard let lat = Double(latitude), let lon = Double(longitude),
              let otherLat = Double(other.latitude), let otherLon = Double(other.longitude),
              RunSignup.Point(lat: lat, lon: lon).miles(to: .init(lat: otherLat, lon: otherLon)) <= 15
        else { return false }
        if lhs == rhs { return lhs.count >= 2 }
        // A provider may append a venue subtitle. Never match two different subtitles.
        guard sameCity else { return false }
        func hasSubtitle(_ title: String, after base: [String]) -> Bool {
            guard base.count >= 3, let colon = title.firstIndex(of: ":") else { return false }
            return name(String(title[..<colon])) == base
        }
        return hasSubtitle(eventName, after: rhs) || hasSubtitle(other.eventName, after: lhs)
    }

    static func merged(ultra: Events, run: Events) -> Events {
        let byDate = Dictionary(grouping: ultra.indices) { RaceKey(ultra[$0]) }
        var candidates = [Int: [Int]]()
        var counts = [Int: Int]()
        for index in run.indices {
            guard let key = RaceKey(run[index]) else { continue }
            for i in byDate[key] ?? [] where ultra[i].matches(run[index], year: key.year) {
                candidates[index, default: []].append(i)
                counts[i, default: 0] += 1
            }
        }
        var result = ultra
        for (index, race) in run.enumerated() {
            // Only collapse a unique match in both directions.
            if let choices = candidates[index], choices.count == 1, let i = choices.first,
               counts[i] == 1, race.runSignupURL != nil {
                result[i].alternateRegistration = (race.eventName, race.eventWebsite)
            } else {
                result.append(race)
            }
        }
        return result
    }
}
