import Foundation
import Testing
import XCUITestKit
import XCUIAutomation
import XCUIPromoKit

/**
 Captures the stills `promo/storyboard.json` sets as App Store screenshots and cuts the creative
 assets from, walking the app's showcase screens against the same seeded, offline store the flow
 tests use. `promokit stills` runs it; anywhere else, the suite is skipped.

 These are not assertion tests. Every `assert…` below is there to synchronise a capture with the
 screen it means to photograph — a shot taken mid-push or before a correction has been computed
 is a wasted one — and the screen objects already own that waiting, so the flow reuses them
 rather than sleeping.

 The journeys never navigate backwards. On a two-pane layout — iPad, or iPhone Duo's inner display
 — the airport list, its approaches and the fix list are on screen at once, where "the back
 button" is ambiguous; each chapter runs forwards from its own launch, so one flow serves every
 layout.
 */
@MainActor
@Suite("Store screenshots", .terminatesApp, .tags(.promo))
struct StoreScreenshots {
  init() throws {
    if ProcessInfo.processInfo.environment[PromoStill.directoryVariable] == nil {
      try Test.cancel("Only `promokit stills` captures the App Store stills.")
    }
  }

  @Test("captures the stills")
  func capturesTheStills() async throws {
    try await captureApproachPlate()
    try await captureCorrectedApproach()
    try await captureApproachList()
    try await captureAirportPicker()
    try await captureSettings()
  }

  /**
   The approach plate with the corrected altitudes down its trailing edge — the one thing no chart
   app can show.

   The plate is fetched rather than served from `-uiTestChartsBundled`: the fixture draws the words
   "UI TEST PLATE" on a blank page, which is not something to publish on a product page. So this is
   the one capture that touches the network, and it fails rather than photographing a placeholder.
   */
  private func captureApproachPlate() async throws {
    let fixes = await launchSeededApp(LaunchArgument.coldWeather)
      .openAirport("KMSO")
      .openApproach("R12-Y")

    try await fixes.assertCorrectsCodedFixes()
    await fixes.openChart().assertIsShowing()
    try capture(.chart)
  }

  /// The corrected approach the app exists for, fix by fix.
  private func captureCorrectedApproach() async throws {
    let fixes = await launchSeededApp(LaunchArgument.coldWeather)
      .openAirport("KMSO")
      .openApproach("R12-Y")

    try await fixes.assertCorrectsCodedFixes()
    try capture(.corrections)
  }

  /// An airport's approaches, grouped by the runway they serve.
  private func captureApproachList() async throws {
    let airports = await launchSeededApp()
    guard !airports.isBesideDetailPane else { return }

    await airports
      .openAirport("KMSO")
      .assertListsApproach("R12-Y")
    try capture(.approaches)
  }

  /**
   The airports a pilot has starred.

   KSFO is starred first so the list has more than the one airport the store seeds a favorite
   with, which is what makes it read as a picker rather than as an empty screen.
   */
  private func captureAirportPicker() async throws {
    let airports = await launchSeededApp()
    guard !airports.isBesideDetailPane else { return }

    await airports
      .selectTab(.search)
      .search(for: "KSFO")
      .assertListsAirport("KSFO")
      .toggleFavorite("KSFO")
      .dismissKeyboard()

    await airports.selectTab(.favorites).assertListsAirport("KMSO").assertListsAirport("KSFO")
    try capture(.airports)
  }

  /// The correction preferences ENR 1.8 leaves to the operator.
  private func captureSettings() async throws {
    await launchSeededApp().openSettings().assertIsShowing()
    try capture(.settings)
  }

  private func capture(_ shot: Shot) throws {
    try PromoStill.capture(shot.rawValue)
  }

  /**
   The stills the storyboard and the creative templates name. The approach list and the airport
   picker fill only the leading pane, so a two-pane layout leaves them out: beside them the detail
   pane shows only the prompt to select an approach.
   */
  private enum Shot: String {
    case chart, corrections, approaches, airports, settings
  }
}
