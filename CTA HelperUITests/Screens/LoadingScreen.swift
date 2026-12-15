import Testing
import XCUIAutomation
import XCUITestKit

/**
 The screen that stands between the pilot and their data: the one-time first-run download, the
 replacement an expired cycle asks for, and whatever came of asking.
 */
struct LoadingScreen {
  /// The element whose presence means this screen is up.
  static let landingID = "downloadNavDataButton"

  /// How long the whole update may take before the airport list appears.
  private static let importTimeout = ScaledTimeouts.scaled(60)

  let app: XCUIApplication

  private var downloadButton: XCUIElement { app.descendant(id: Self.landingID) }
  private var deferButton: XCUIElement { app.descendant(id: "deferNavDataButton") }

  @discardableResult
  func assertOffersTheDownload() async -> Self {
    await downloadButton.assertExists(
      "First run offers no way to download the navigation data",
      timeout: ScaledTimeouts.launch
    )
    return self
  }

  /// An expired cycle offers the same download, plus the choice to fly the stored one for now.
  @discardableResult
  func assertOffersToUpdate() async -> Self {
    await downloadButton.assertExists(
      "An expired cycle offers no way to download its replacement",
      timeout: ScaledTimeouts.launch
    )
    await deferButton.assertExists("An expired cycle offers no way to defer the update")
    return self
  }

  /// The airport picker the pilot reaches by flying the expired cycle for now.
  func deferUpdate() async -> AirportListScreen {
    let airports = app.descendant(id: AirportListScreen.landingID)
    await deferButton.tap(untilExists: airports, using: XCUIElement.TapStrategy.escalating)
    await airports.assertExists("Deferring the update did not reach the stored airports")
    return AirportListScreen(app: app)
  }

  @discardableResult
  func startDownload() -> Self {
    downloadButton.tap()
    return self
  }

  /**
   The airport picker the loading screen gives way to once the downloaded cycle has been swapped
   in for whatever the app was reading.
   */
  func awaitAirportList() async -> AirportListScreen {
    await app.descendant(id: AirportListScreen.landingID)
      .assertExists(
        "The loading screen stayed up after the navigation data was installed",
        timeout: Self.importTimeout
      )
    return AirportListScreen(app: app)
  }

  /// A failed download blocks: the pilot has no data, and nothing to do but read why and retry.
  @discardableResult
  func assertReportsAFailure() async throws -> Self {
    let description = await app.descendant(id: "errorDescription")
      .assertExists("A failed download reported nothing", timeout: Self.importTimeout)
    try #require(!description.label.isEmpty, "The error sheet is blank")
    return self
  }

  @discardableResult
  func dismissFailure() async -> Self {
    await app.descendant(id: "errorDismissButton")
      .assertExists("No way to dismiss the error")
      .tap()
    return self
  }
}
