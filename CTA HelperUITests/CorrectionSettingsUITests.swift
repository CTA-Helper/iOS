import Testing

/**
 The preferences that decide what the correction comes to, driven the only way that proves they
 are wired to anything: by changing one and reading the altitude off the fix list again.

 Each is worth a whole flow because each is a number the pilot flies. A setting that is written
 but never read, or read from a stale copy, would be invisible on the settings screen and wrong
 only on the plate.
 */
@MainActor
struct `Correction settings` {
  /**
   The DA/MDA the seeded approach is corrected from.

   Chosen so the two rounding conventions part company: 794 ft above the field at
   ``coldWeatherC``, the raw correction is 151 ft — which rounds up to 160 ft one way and to
   200 ft the other. A raw correction within 10 ft below a multiple of 100 would round
   identically and prove nothing.
   */
  private static let enteredMinimumsFt = "4000"

  /**
   The temperature ``LaunchArgument/coldWeather`` reports, which the rounding test corrects at.

   A dragged slider stops a few degrees either side of where it aims, and at −41 °C the raw
   correction is 192 ft, which both conventions round to 200 ft.
   */
  private static let coldWeatherC = -31

  /// The final segment is never rounded down, but how far up it goes is the pilot's to choose.
  @Test
  func `changes the corrected minimums with the rounding convention`() async throws {
    defer { terminateApp() }
    let airports = await launchSeededApp(LaunchArgument.coldWeather)

    try await airports.openSettings().selectRounding(.nearestHundred).close()
    let toNearestHundred = try await correctedMinimums(from: airports)

    try await airports.openSettings().selectRounding(.roundUp).close()
    let roundedUp = try await correctedMinimums(from: airports)

    try #require(
      toNearestHundred != roundedUp,
      "Rounding always up gave the same DA/MDA as rounding to the nearest 100 ft"
    )
  }

  /**
   Above the table's 5,000 ft ceiling the correction is either capped there or evaluated at the
   true height, and CHARL's initial segment is where the two part company.

   The height that decides this is the segment's *reference* altitude above the field, not
   CHARL's own published one. Under the All Segments Method every segment corrects off the FAF
   at 6,200 ft — 2,994 ft above KMSO — which is inside the table, and extrapolating would change
   nothing. The Individual Segments Method gives the initial segment its own reference of
   9,400 ft, 6,194 ft up, and only there does the ceiling bind.
   */
  @Test
  func `changes a correction above the table with extrapolation`() async throws {
    defer { terminateApp() }
    let airports = await launchSeededApp()

    let capped = try await correctedAltitude(
      of: "CHARL",
      from: airports,
      method: .individualSegments
    )

    try await airports.openSettings().toggleExtrapolation().close()
    let extrapolated = try await correctedAltitude(
      of: "CHARL",
      from: airports,
      method: .individualSegments
    )

    try #require(
      capped != extrapolated,
      "Extrapolating above the table left CHARL’s correction at its capped value"
    )
  }

  /**
   KMSO's restriction marks the initial, intermediate and final segments and not the missed one,
   so correcting individual segments leaves the missed approach holding altitude as published —
   where correcting all segments carries it down to the holding fix.
   */
  @Test
  func `lets the correction method decide which segments are corrected`() async throws {
    defer { terminateApp() }
    let fixes = await launchSeededApp()
      .openAirport("KMSO")
      .openApproach("R12-Y")
      .reportColdTemperature()

    // SUPPY is the FAF, in the intermediate segment the restriction does mark. It is the control:
    // a corrector that simply stopped correcting would move JENKI too, and prove nothing.
    await fixes.selectCorrectionMethod(.allSegments)
    let missed = await fixes.reading(of: "JENKI")
    let marked = await fixes.reading(of: "SUPPY")

    await fixes.selectCorrectionMethod(.individualSegments)
    let missedNow = await fixes.reading(of: "JENKI")
    try #require(
      missed != missedNow,
      "Correcting individual segments still corrected the missed approach"
    )
    let markedNow = await fixes.reading(of: "SUPPY")
    try #require(
      marked == markedNow,
      "Correcting individual segments changed a segment the restriction marks"
    )
    await fixes.assertExplains(.missed)
  }

  /// The advisory-use disclaimer and the build the pilot is flying are both reachable.
  @Test
  func `names the app version in About`() async throws {
    defer { terminateApp() }
    let settings = await launchSeededApp().openSettings().assertIsShowing()

    try await settings.openAbout().assertNamesItsVersion().goBack().close()
  }

  /**
   Correct the seeded approach at the cold weather's temperature with the settings as they stand,
   and report the DA/MDA it gives.
   */
  private func correctedMinimums(from airports: AirportListScreen) async throws -> String {
    let fixes =
      try await airports
      .openAirport("KMSO")
      .openApproach("R12-Y")
      .assertReportsTemperature(celsius: Self.coldWeatherC)
    try await fixes.enterMinimums(Self.enteredMinimumsFt)
    let corrected = await fixes.correctedMinimumsLabel
    await leave(fixes)
    return corrected
  }

  /// Correct the seeded approach under a given method, and report what a fix's row reads out.
  private func correctedAltitude(
    of identifier: String,
    from airports: AirportListScreen,
    method: FixListScreen.Method
  ) async throws -> String {
    let fixes = await openSeededApproach(from: airports)
    await fixes.selectCorrectionMethod(method)
    let altitude = await fixes.reading(of: identifier)
    await leave(fixes)
    return altitude
  }

  private func openSeededApproach(from airports: AirportListScreen) async -> FixListScreen {
    await airports.openAirport("KMSO").openApproach("R12-Y").reportColdTemperature()
  }

  /// Unwind to the airport picker, which is where Settings is reached from.
  private func leave(_ fixes: FixListScreen) async {
    await fixes.goBack().goBack()
  }
}
