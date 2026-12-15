import Testing
import XCUIAutomation

/**
 Drives the whole airport → approach → fixes flow against a seeded, offline store, and
 confirms the fixes screen corrects an approach once the temperature calls for it, listing
 whichever transition of the initial segment the pilot selects.
 */
@MainActor
struct `Approach correction flow` {
  @Test
  func `corrects an approach from the airport list`() async throws {
    defer { terminateApp() }
    let fixes = await launchSeededApp()
      .openAirport("KMSO")
      .openApproach("R12-Y")

    // The reported temperature the fix list auto-fills (−5 °C) is warmer than KMSO's −11 °C
    // restriction, so there is nothing to correct until the pilot reports a colder one.
    await fixes.assertNoCorrectionNecessary()
    attach(fixes.app.screenshot(), named: "NoCorrectionNecessary")

    await fixes.reportColdTemperature()
    try await fixes.assertCorrectsCodedFixes()

    try await fixes.selectTransition("JENKI")
    try await fixes.assertListsFix("LANNY", butNot: "CHARL")
    try await fixes.selectTransition("CHARL")
    try await fixes.assertListsFix("CHARL", butNot: "LANNY")

    try await fixes.enterMinimums("4520")
    try fixes.assertCorrectsMinimums(enteredFt: "4520")
    attach(fixes.app.screenshot(), named: "FixListScreen")

    try await fixes.assertRetypingReplacesMinimums("3200")
  }

  /**
   The weather screen pushes on top of the fix list rather than replacing it, and popping it
   unwinds the stack a screen at a time with every later selection still navigating.

   Each pane needs a navigation stack of its own for that to hold: a link in a bare split view
   column has nothing to push onto, and once it overwrites the column instead, the selection is
   out of step with what is on screen and no further approach opens.
   */
  @Test
  func `pushes the weather over the fix list without unsettling the stack`() async throws {
    defer { terminateApp() }
    let approaches = await launchSeededApp().openAirport("KMSO")
    let fixes = await approaches.openApproach("R12-Y")

    let weather = await fixes.openWeather()
    try await weather.assertReportsStation("KMSO")
    await weather.goBack().assertIsShowing("RNAV (GPS) Y RWY 12")

    await fixes.goBack().openApproach("R30").assertIsShowing("RNAV (GPS) RWY 30")
  }

  /// Keep a screenshot of one of the fix list's two modes with the test results.
  private func attach(_ screenshot: XCUIScreenshot, named name: String) {
    Attachment.record(screenshot.pngRepresentation, named: "\(name).png")
  }
}
