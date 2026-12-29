import Foundation

enum RunSignup {
    static var token: String {
        let value = Bundle.main.object(forInfoDictionaryKey: "RunSignupAffiliateToken") as? String ?? ""
        return value.hasPrefix("$(") ? "" : value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func registration(_ link: String, token: String) -> URL? {
        guard var parts = URLComponents(string: link), parts.scheme == "https",
              ["runsignup.com", "www.runsignup.com"].contains(parts.host?.lowercased()),
              parts.user == nil, parts.password == nil, parts.port == nil else { return nil }
        var items = (parts.queryItems ?? []).filter { $0.name != "aflt_token" }
        if !token.isEmpty { items.append(URLQueryItem(name: "aflt_token", value: token)) }
        parts.queryItems = items.isEmpty ? nil : items
        return parts.url
    }

    struct Point {
        let lat, lon: Double
        func miles(to other: Point) -> Double {
            let rad = Double.pi / 180
            let a = pow(sin((lat - other.lat) * rad / 2), 2)
                + cos(lat * rad) * cos(other.lat * rad) * pow(sin((lon - other.lon) * rad / 2), 2)
            return 7918 * asin(sqrt(min(1, a)))
        }
    }

    // Census ZIP Code Tabulation Area internal points, not start-line locations.
    static let points: [String: Point] = {
        guard let url = Bundle.main.url(forResource: "zcta", withExtension: "csv"),
              let csv = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        return parse(csv)
    }()

    static func parse(_ csv: String) -> [String: Point] {
        var result = [String: Point]()
        for line in csv.split(separator: "\n") {
            let row = line.split(separator: ",")
            if row.count == 3, let lat = Double(row[1]), let lon = Double(row[2]) {
                result[String(row[0])] = Point(lat: lat, lon: lon)
            }
        }
        return result
    }

    struct Page: Decodable {
        let races: [Entry]
        struct Entry: Decodable { let race: Race }
    }

    struct Race: Decodable {
        struct Address: Decodable {
            let street, street2, city, state, zipcode, country_code: String?
        }
        struct Course: Decodable {
            let distance, event_type: String?
            var miles: Double? {
                guard let distance, let event_type,
                      ["running_race", "running_only", "trail_race", "ultra"].contains(event_type)
                else { return nil }
                let number = distance.prefix { $0.isNumber || $0 == "." }
                guard let value = Double(number) else { return nil }
                switch distance.dropFirst(number.count).lowercased().trimmingCharacters(in: .whitespaces) {
                case "miles", "mile", "mi": return value
                case "k", "km", "kilometers": return value / 1.609344
                case "meters", "m": return value / 1609.344
                default: return nil
                }
            }
        }
        let race_id: Int
        let name, url: String
        let next_date, logo_url, is_registration_open: String?
        let address: Address?
        let events: [Course]?

        func event(points: [String: Point], center: Point, radius: Double, month: Int, bucket: Int) -> Event? {
            guard race_id > 0, is_registration_open == "T", let date = next_date,
                  month == 0 || Int(date.prefix { $0 != "/" }) == month,
                  let address, address.country_code == "US", let zip = address.zipcode,
                  let point = points[String(zip.prefix(5))], center.miles(to: point) <= radius,
                  registration(url, token: "") != nil else { return nil }
            var labels = [String]()
            for course in events ?? [] {
                guard let miles = course.miles, miles > 26.22, let label = course.distance else { continue }
                let category = miles <= 40 ? 3 : miles <= 60 ? 4 : miles <= 90 ? 5 : miles <= 100 ? 6 : 7
                if bucket == 7 && miles <= 110 { continue }
                if (bucket == 0 || bucket == category) && !labels.contains(label) { labels.append(label) }
            }
            guard !labels.isEmpty else { return nil }
            let place = [address.street, address.street2, address.city, address.state, zip]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
            return Event(bannerID: logo_url ?? "", cancelled: false, city: address.city ?? "",
                         distanceCategories: .ultra, distances: labels.joined(separator: ", "),
                         eventDate: date, eventDateEnd: nil, eventDateID: race_id,
                         eventDateOriginal: date, eventDistances: nil, id: -race_id, eventImages: [],
                         eventName: name, eventType: 0, eventWebsite: url, groupID: 0, groupName: nil,
                         latitude: String(point.lat), location: place, longitude: String(point.lon),
                         postponed: false, state: address.state ?? "", virtualEvent: false)
        }
    }

    static func fetch(center: Point, radius: Double, month: Int, bucket: Int) async throws -> Events {
        guard bucket != 1, bucket != 2 else { return [] }
        guard !points.isEmpty else { throw URLError(.fileDoesNotExist) }
        let nearest = points.lazy.map { ($0.key, center.miles(to: $0.value)) }.min { $0.1 < $1.1 }
        guard let (zip, offset) = nearest, offset <= radius else { return [] }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let end = Calendar(identifier: .gregorian).date(byAdding: .year, value: 1, to: Date())!
        var results = Events()
        var seen = Set<Int>()
        for page in 1...20 {
            try Task.checkCancellation()
            var url = URL(string: "https://runsignup.com/Rest/races")!
            let query = ["format": "json", "events": "T", "min_distance": "42.196",
                         "distance_units": "K", "zipcode": zip, "radius": String(Int(ceil(radius + offset))),
                         "end_date": formatter.string(from: end), "sort": "date ASC",
                         "page": String(page), "results_per_page": "50"]
            url.append(queryItems: query.map { URLQueryItem(name: $0.key, value: $0.value) })
            let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let entries = try JSONDecoder().decode(Page.self, from: data).races
            let previous = seen.count
            for entry in entries where seen.insert(entry.race.race_id).inserted {
                if let race = entry.race.event(points: points, center: center, radius: radius, month: month, bucket: bucket) {
                    results.append(race)
                }
            }
            if entries.count < 50 || seen.count == previous { break }
        }
        return results
    }
}
