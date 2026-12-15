import Testing
import XCUIAutomation
import XCUITestKit

/**
 The leading pane: the Favorites / Recents / Nearest / Search tabs over the airports each of
 them lists, and the way through to Settings.
 */
struct AirportListScreen {
  /// The element whose presence means this screen is up.
  static let landingID = "airportTabPicker"

  /// How long a debounced search may take to put its results on screen.
  private static let searchTimeout = ScaledTimeouts.slowElement

  /// The share of the window's width below which the airport list is a sidebar beside a detail pane.
  private static let sidebarWidthFraction = 0.75

  let app: XCUIApplication

  /**
   Whether the airport list sits in a sidebar beside a detail pane rather than filling the window.

   Read from the layout rather than the device idiom: iPhone Duo's inner display lays the app out
   in two panes while still reporting itself a phone.
   */
  var isBesideDetailPane: Bool {
    let list = app.descendant(id: Self.landingID).frame.width
    let window = app.windows.firstMatch.frame.width
    return list < window * Self.sidebarWidthFraction
  }

  @discardableResult
  func selectTab(_ tab: Tab) async -> Self {
    await app.descendant(id: "airportTab-\(tab.rawValue)")
      .assertExists("No \(tab.rawValue) tab in the picker")
      .tap()
    return self
  }

  /// Type into the Search tab's field. Results arrive debounced, so nothing waits here.
  @discardableResult
  func search(for query: String) async -> Self {
    let field = await searchField()
    field.tap()
    field.typeText(query)
    return self
  }

  /**
   The Search tab's field. In a window too short to show it outright — iPhone Duo's outer display —
   the system minimizes it to a toolbar button, which expands it.
   */
  private func searchField() async -> XCUIElement {
    let field = app.searchFields.firstMatch
    let minimized = app.toolbars.buttons["Search"]
    if await !field.wait(timeout: ScaledTimeouts.short), minimized.exists {
      minimized.tap()
    }
    return await field.assertExists("No search field on the Search tab")
  }

  /// Put the soft keyboard away, so it neither covers the list nor swallows the next tap.
  @discardableResult
  func dismissKeyboard() async -> Self {
    await app.dismissKeyboardStable()
    return self
  }

  @discardableResult
  func openAirport(_ identifier: String) async -> ApproachListScreen {
    await airportRow(identifier)
      .assertExists("Airport \(identifier) not found")
      .tap()
    return ApproachListScreen(app: app)
  }

  func openSettings() async -> SettingsScreen {
    let settings = SettingsScreen(app: app)
    await app.descendant(id: "settingsButton")
      .assertExists("No way through to Settings")
      .tap(untilExists: settings.landing, using: XCUIElement.TapStrategy.escalating)
    return settings
  }

  /// Tap an airport's star, favoriting it or dropping it from the favorites.
  @discardableResult
  func toggleFavorite(_ identifier: String) async -> Self {
    await app.descendant(id: "favoriteButton-\(identifier)")
      .assertExists("No favorite star on \(identifier)'s row")
      .tap()
    return self
  }

  @discardableResult
  func assertListsAirport(_ identifier: String) async -> Self {
    await airportRow(identifier).assertExists(
      "\(identifier) is not listed",
      timeout: Self.searchTimeout
    )
    return self
  }

  /**
   Waits out the debounced search before deciding an airport is absent, so a list still on its
   way cannot read as one that left the airport out.
   */
  @discardableResult
  func assertDoesNotListAirport(_ identifier: String) async -> Self {
    await airportRow(identifier).assertNeverAppears(
      "\(identifier) is listed where it should not be"
    )
    return self
  }

  /// The Nearest tab's account of itself where the pilot has refused location.
  @discardableResult
  func assertExplainsLocationIsOff() async -> Self {
    await app.descendant(id: "locationOffNotice")
      .assertExists("Nearest offers no explanation with location refused")
    return self
  }

  func airportRow(_ identifier: String) -> XCUIElement {
    app.descendant(id: "airportRow-\(identifier)")
  }

  /// One of the picker's tabs, by the name the app identifies it with.
  enum Tab: String {
    case favorites, recents, nearest, search
  }
}
