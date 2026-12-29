# FindMyUltra

FindMyUltra is an iOS application that helps ultra marathon runners discover races nearby. The project is organised as a standard Xcode project and includes several SwiftUI views, a lightweight networking layer and a small collection of unit tests.

## Project Structure

```
FindMyUltra/           - Application source code
|-- Helpers/           - Shared constants and utilities
|-- Model/             - Codable models and view models
|-- Network/           - Networking client used to fetch race data
|-- Views/             - SwiftUI views
|   |-- MapViews/      - Map view and its view model
|   |-- RaceList/      - List view of upcoming races
|   |-- RaceDetails/   - Race detail view
|   |-- FilterView/    - UI for filtering search results
|-- Home.swift         - Main tab view
|-- FindMyUltraApp.swift - App entry point

FindMyUltraTests/      - Unit tests
```

### Key Components

- **Networking** – `Network/` defines `GenericApi` and `Client` used to perform network requests. `ApiError` enumerates possible error states.
- **Models** – `Model/` contains data structures for events, locations and search filters. Many models conform to `Codable` so data from the API can be decoded easily.
- **Map and List** – `MapView` and `RaceList` provide map and list based browsing of races. Both rely on `MapViewModel` which manages fetching events, requesting user location and applying filters.
- **Filtering** – `FilterView` allows users to search for an address and adjust difficulty, distance and month filters. It uses `MapViewModel` to update results.
- **Unit Tests** – Basic tests live in `FindMyUltraTests/` and cover parts of the networking code and query creation in `MapViewModel`.

## Running the App

Open `FindMyUltra.xcodeproj` in Xcode and run the `FindMyUltra` scheme on an iOS simulator or device. Location services must be enabled to view races relative to your current position.

## Running Tests

The repository contains unit tests located in `FindMyUltraTests`. Run them using Xcode's **Product → Test** menu. Command line testing via `xcodebuild` is also possible on macOS environments that have Xcode installed.

## Contributing

Contributions are welcome! Feel free to open issues or submit pull requests if you find bugs or would like to add features.


### RunSignup listings and referrals

The app calls the [public Get Races endpoint](https://runsignup.com/API/races) without account credentials. It requests up to 20 pages of 50 races over the next year and displays open U.S. races with an eligible running distance over 26.22 miles. Timed events without a qualifying distance and races without a matching ZIP are omitted. Difficulty ratings are specific to UltraSignup, so selecting a difficulty excludes RunSignup. When both feeds return the same race, FindMyUltra combines unambiguous pairs before building map pins and list rows. It requires the same calendar day and state, then checks normalized names and city or proximity. A matching venue subtitle variant also requires the same city and nearby coordinates. Ambiguous matches stay separate. Combined entries keep UltraSignup's pin and race details, are searchable by either name, and offer both registration links. Only the RunSignup button includes the affiliate token.

Debug and Release use the Johnny Swift Apps public referral token in the FindMyUltra target’s `RUNSIGNUP_AFFILIATE_TOKEN` build setting. Use only the public token from [Affiliate Information](https://runsignup.com/Affiliate/Doc). The value is visible in the built app and outgoing links. Never use an API key or secret here. With the setting empty, registration links work without tracking. With it set, the detail screen discloses the potential commission and appends `aflt_token` to the RunSignup race URL. RunSignup handles registration and payment. Confirm attribution in the affiliate dashboard.

The app sends the nearest ZIP and a rounded search radius to RunSignup. Map pins use approximate ZIP locations. Directions use the address supplied by the race. The bundled `FindMyUltra/zcta.csv` contains GEOID, INTPTLAT and INTPTLONG from the [2024 U.S. Census Gazetteer ZCTA file](https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2024_Gazetteer/2024_Gaz_zcta_national.zip), with leading zeros retained.

### Registration clicks in Firebase Analytics

Each registration tap logs `registration_click` before opening the provider. Repeated taps count separately. Directions, page views and completed purchases are outside this event. The payload omits referral tokens, URLs, search terms and device coordinates.

1. In Firebase project settings, use the Apple app registered for `com.johnnyswiftapps.FindMyUltra`. Verify the bundled GoogleService-Info.plist matches and the project is linked to Google Analytics.
2. In Google Analytics, open Admin → Custom definitions. Create event-scoped dimensions with the exact parameter names `race_name`, `registration_provider`, `provider_options`, and `affiliate_link`. Optional parameters `race_date` and `race_id` distinguish editions and listings. Both buttons on a merged race share its UltraSignup ID. RunSignup-only results use the RunSignup ID.
3. In Explore → Free form, filter Event name to `registration_click`. Use race name as rows, registration provider as columns and Event count as values. Include all results for race popularity. Filter provider options to `both` for a choice comparison. Divide RunSignup clicks by the sum of both columns in that filtered view. RunSignup appears first, so the share reflects that layout. Filter affiliate link to `yes` to count tagged outbound clicks.
4. For testing, launch with the Xcode argument `-FIRDebugEnabled` and inspect Firebase DebugView. Tap each registration option on a shared race and confirm the same race ID with different providers. Disable debug mode with `-FIRDebugDisabled`. Verify actual conversions and earnings in RunSignup.
