import Testing
import XCUITestKit

/**
 The approach plate, and the corrected altitudes laid over it.

 Drawing a PDF is PDFKit's business and is not tested here. What is tested is the claim the
 screen exists to make — that the column over the plate carries the same corrections the fix
 list computed — and the promise the app makes about having no network.
 */
@MainActor
struct `Approach chart` {
  /**
   The overlay shows the fix list's own corrections, over the plate.

   The reading is taken from the fix list first and compared against the overlay's, because a
   column that merely lists altitudes would pass an assertion that only checked it was populated
   — and would still be wrong if it showed published values, or values from another transition,
   or the correction for a temperature the pilot has since moved off.
   */
  @Test
  func `lays the fix list's corrections over the plate`() async throws {
    defer { terminateApp() }
    let fixes = await launchSeededApp(LaunchArgument.bundledCharts)
      .openAirport("KMSO")
      .openApproach("R12-Y")

    await fixes.reportColdTemperature()
    try await fixes.assertCorrectsCodedFixes()
    let onTheFixList = await fixes.reading(of: "CHARL")

    let chart = await fixes.openChart().assertIsShowing()

    let onTheChart = await chart.reading(of: "CHARL")
    try #require(
      onTheChart == onTheFixList,
      "The overlay reads out a different correction for CHARL than the fix list does"
    )
  }

  /**
   What the pilot set survives a trip to the plate and back.

   The entries belong to the approach being flown rather than to one appearance of the screen,
   and pushing the chart makes the fix list disappear and appear again. Reading the same fix
   before and after is what catches the reported temperature being pulled back to the station's
   METAR, or the typed minimums being blanked, the moment the plate is dismissed — leaving the
   pilot looking at a correction for a temperature they never reported.
   */
  @Test
  func `keeps what the pilot set after the chart is dismissed`() async throws {
    defer { terminateApp() }
    let fixes = await launchSeededApp(LaunchArgument.bundledCharts)
      .openAirport("KMSO")
      .openApproach("R12-Y")

    await fixes.reportColdTemperature()
    try await fixes.assertCorrectsCodedFixes()
    try await fixes.enterMinimums("4520")

    let correctionBefore = await fixes.reading(of: "CHARL")
    let minimumsBefore = await fixes.correctedMinimumsLabel

    let backOnTheFixList = await fixes.openChart().assertIsShowing().goBack()
    await backOnTheFixList.assertIsShowing("RNAV (GPS) Y RWY 12")

    let correctionAfter = await backOnTheFixList.reading(of: "CHARL")
    try #require(
      correctionAfter == correctionBefore,
      "CHARL is corrected differently after the plate was dismissed, so the reported temperature did not survive the trip"
    )
    let minimumsAfter = await backOnTheFixList.correctedMinimumsLabel
    try #require(
      minimumsAfter == minimumsBefore,
      "Dismissing the plate cleared the minimums the pilot had entered"
    )
  }

  /// A plate is dense, so whatever the panel covers has to be reachable.
  @Test
  func `hides the altitudes to uncover the plate`() async {
    defer { terminateApp() }
    await launchSeededApp(LaunchArgument.bundledCharts)
      .openAirport("KMSO")
      .openApproach("R12-Y")
      .openChart()
      .assertIsShowing()
      .assertAltitudesCanBeHidden()
  }

  /**
   A bulk download reports what it fetched, and the report survives long enough to read.

   It is the pilot's only account of a run they were told the size of before starting. The
   summary is raised as the progress view leaves the toolbar, which is the moment a presentation
   can be dropped rather than queued, so this covers the summary staying as well as arriving.
   The plates are paced because a run that finishes at once never reaches that overlap.
   */
  @Test
  func `reports what a download fetched`() async throws {
    defer { terminateApp() }
    try await launchSeededApp(LaunchArgument.bundledCharts, LaunchArgument.pacedCharts)
      .openAirport("KMSO")
      .downloadCharts()
      .assertReportsWhatItFetched()
  }

  /**
   With every plate already on the device, the download stops being offered.

   A run with nothing to fetch finishes with nothing to report, so the control would take the
   pilot through a confirmation and then appear to do nothing at all.
   */
  @Test
  func `stops offering the download once the plates are there`() async throws {
    defer { terminateApp() }
    let approaches = await launchSeededApp(LaunchArgument.bundledCharts).openAirport("KMSO")
    try await approaches.downloadCharts().assertReportsWhatItFetched()
    try await approaches.assertChartsNeedNoDownload()
  }

  /**
   With no network and nothing cached, the button says so before it is pressed and the screen
   explains once it is.

   This is the promise the whole chart cache exists to keep: a control that looked the same
   whether or not it could produce a chart would be making one the app cannot honor.
   */
  @Test
  func `says a chart is not downloaded before it is tapped`() async throws {
    defer { terminateApp() }
    let fixes = await launchSeededApp(LaunchArgument.bundledCharts, LaunchArgument.offline)
      .openAirport("KMSO")
      .openApproach("R12-Y")

    let chartButtonLabel = await fixes.chartButtonLabel()
    try #require(
      chartButtonLabel.contains("Not Downloaded"),
      "The chart button gives no sign it has no chart to open: “\(chartButtonLabel)”"
    )

    await fixes.openChart().assertExplainsWhyThereIsNoChart()
  }
}
