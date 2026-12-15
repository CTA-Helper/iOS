import Testing

/**
 The four ways an approach plate is reached: the airports the pilot has starred, the ones they
 last opened, the ones around them, and the one they can name.

 Each tab sources its airports differently, and only the list that results is the pilot's way
 in — so each is driven to the point of opening an airport rather than merely rendering one.
 */
@MainActor
struct `Airport picker` {
  /// Search reaches an airport that was never starred — the only way to a cold field far away.
  @Test
  func `searches for an airport by identifier`() async {
    defer { terminateApp() }
    let airports = await launchSeededApp()
      .selectTab(.search)
      .search(for: "KSFO")

    await airports.assertListsAirport("KSFO")
    await airports.assertDoesNotListAirport("KMSO")

    await airports.openAirport("KSFO")
  }

  /// A query too short to search on leaves the prompt standing rather than listing everything.
  @Test
  func `waits for enough of a query to search on`() async {
    defer { terminateApp() }
    await launchSeededApp()
      .selectTab(.search)
      .search(for: "K")
      .assertDoesNotListAirport("KSFO")
      .assertDoesNotListAirport("KMSO")
  }

  /// Opening an airport files it under Recents, which is what makes the tab worth having.
  @Test
  func `records an opened airport as recent`() async {
    defer { terminateApp() }
    let airports = await launchSeededApp()

    await airports.selectTab(.recents).assertDoesNotListAirport("KMSO")

    await airports.selectTab(.favorites).openAirport("KMSO").goBack()

    await airports.selectTab(.recents).assertListsAirport("KMSO").openAirport("KMSO")
  }

  /// Starring an airport puts it on the Favorites tab, and clearing the star takes it off again.
  @Test
  func `adds a favorited airport to favorites`() async {
    defer { terminateApp() }
    let airports = await launchSeededApp()

    await airports.selectTab(.favorites).assertDoesNotListAirport("KSFO")

    await airports
      .selectTab(.search)
      .search(for: "KSFO")
      .assertListsAirport("KSFO")
      .toggleFavorite("KSFO")

    await airports.selectTab(.favorites).assertListsAirport("KSFO").toggleFavorite("KSFO")

    await airports.selectTab(.search).selectTab(.favorites).assertDoesNotListAirport("KSFO")
  }

  /**
   With location authorized, Nearest lists the field the device is beside and leaves out the one
   700 NM away.
   */
  @Test
  func `lists the airports around the device`() async {
    defer { terminateApp() }
    let airports = await launchSeededApp(LaunchArgument.authorizedLocation).selectTab(.nearest)

    await airports.assertListsAirport("KMSO")
    await airports.assertDoesNotListAirport("KSFO")

    await airports.openAirport("KMSO")
  }

  /// Refused location, the tab says why it is empty rather than reading as an airport-free world.
  @Test
  func `explains an empty nearest tab without location`() async {
    defer { terminateApp() }
    await launchSeededApp(LaunchArgument.deniedLocation)
      .selectTab(.nearest)
      .assertExplainsLocationIsOff()
  }
}
