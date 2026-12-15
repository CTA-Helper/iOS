import Testing

/**
 The screen that stands between the pilot and their data, driven end to end: an app with an empty
 store can do nothing until a cycle has been downloaded, and one whose cycle has expired asks
 before it replaces it.
 */
@MainActor
struct `First run` {
  /// The download the app cannot start without, and the approaches it makes reachable.
  @Test
  func `downloads and imports navigation data`() async throws {
    defer { terminateApp() }
    let airports = await launchFirstRunApp(navData: LaunchArgument.bundledNavData)
      .assertOffersTheDownload()
      .startDownload()
      .awaitAirportList()

    // Nothing is favorited on a first run, so the imported airport is reached the way a pilot
    // reaches one they have never opened.
    let fixes = await airports.selectTab(.search)
      .search(for: "KMSO")
      .assertListsAirport("KMSO")
      .openAirport("KMSO")
      .openApproach("R12-Y")

    try await fixes.reportColdTemperature().assertCorrectsCodedFixes()

    // Off the Search tab before reaching for Settings: an open search field takes the bar the
    // settings button sits in.
    try await fixes
      .goBack()
      .goBack()
      .selectTab(.favorites)
      .openSettings()
      .assertReportsCycle("2607")
  }

  /**
   A first-run download that fails leaves the pilot with no data and nothing to do but read why
   and try again, so it blocks — and it has to let go of the screen again afterwards.
   */
  @Test
  func `reports a failed download`() async throws {
    defer { terminateApp() }
    try await launchFirstRunApp(navData: LaunchArgument.unreachableNavData)
      .assertOffersTheDownload()
      .startDownload()
      .assertReportsAFailure()
      .dismissFailure()
      .assertOffersTheDownload()
  }

  /**
   An expired cycle asks before it spends a download, and a pilot who would rather fly the data
   they already have can — with Settings left saying that data is out of date.
   */
  @Test
  func `defers an expired cycle onto the stored data`() async {
    defer { terminateApp() }
    await launchExpiredCycleApp()
      .assertOffersToUpdate()
      .deferUpdate()
      .openSettings()
      .assertReportsAnExpiredCycle()
  }

  /**
   Updating an expired cycle swaps the downloaded one in for the data the app was reading, and
   leaves the pilot's favorites where they were.
   */
  @Test
  func `replaces an expired cycle with the downloaded one`() async throws {
    defer { terminateApp() }
    try await launchExpiredCycleApp(LaunchArgument.bundledNavData)
      .assertOffersToUpdate()
      .startDownload()
      .awaitAirportList()
      .selectTab(.favorites)
      .assertListsAirport("KMSO")
      .openSettings()
      .assertReportsCycle("2607")
  }
}
