import Testing
import XCUIAutomation
import XCUITestKit

/// The station's METAR, pushed on top of the fix list.
struct WeatherScreen {
  let app: XCUIApplication

  func assertReportsStation(_ stationID: String) async throws {
    await app.descendant(id: "weatherScreen").assertExists("Weather screen did not appear")

    let station = await app.descendant(id: "weatherStation")
      .assertExists("Weather screen names no station")
    // The station row carries the identifier it filed under as its accessibility value.
    try #require(
      station.value as? String == stationID,
      "Weather screen reports a station other than \(stationID)"
    )
  }

  @discardableResult
  func goBack() async -> FixListScreen {
    await app.popNavigationStack(in: .trailing)
    return FixListScreen(app: app)
  }
}
