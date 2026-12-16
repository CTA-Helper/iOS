# UI tests

## XCUITestKit

The target links [XCUITestKit][kit] (`2.0.0`; Swift Testing, no XCTest). Reach for it before
hand-rolling a wait, a tap or a scroll:

[kit]: https://github.com/RISCfuture/XCUITestKit

- `assertExists` / `assertHidden` / `assertNeverAppears` instead of
  `x.waitForExistence(timeout:)`. They name the element and the timeout
  themselves, so the message argument only adds what they can't know.
- Every helper that waits is `async` and suspends while it waits, so `await` it.
  Xcode 27.3's XCUIAutomation waits return `false` once an async test has gone
  about twenty seconds without suspending; don't call the raw
  `waitForExistence` or `waitForNonExistence` from a test.
- `descendant(id:)` instead of `descendants(matching: .any).matching(identifier:)`.
- `tap()` is enough for a control in a bar. `forceTap()` exists for a Liquid
  Glass bar that reports a control as not hittable and swallows a plain tap,
  which iOS 27 does not do — measured on the chart's toolbar toggle, on both an
  iPhone and an iPad. Reach for it if that returns, not by default.
- `tap(untilExists:using: XCUIElement.TapStrategy.escalating)` for a tap that
  opens something — a menu, a sheet, a pushed screen. It confirms and escalates
  rather than tapping once and hoping. (`.escalating` is a static on
  `TapStrategy`, not on the array, so it needs qualifying.)
- `scrollToElement(_:direction:maxSwipes:)` instead of counting `swipeUp()`s: it
  stops when the element's *center* clears the home indicator, so the tap after
  it lands.
- `clearAndType(_:app:doneButtonIdentifier:)` for the minimums field — it asserts
  the keyboard surfaced, and reads the value back.

`ScaledTimeouts` reads `XCUITEST_TIMEOUT_MULTIPLIER` and defaults to 1. The
`UI Tests` and `Promo` test plans both set it to 3, which is what gives a
hosted CI runner — several times slower than local hardware — room to finish.

## One test at a time

Every suite launches the same `XCUIApplication` (`Support/AppLaunch.swift`), so
the target runs serially: leave "Execute in parallel" off in the `UI Tests` and
`Promo` plans, and don't pass `-parallel-testing-enabled YES`. With it on, Swift
Testing interleaves the main-actor tests at every `await`, each relaunching the
app the others are driving, and nothing diagnoses it.

## Launch arguments

Settle everything a test needs on the command line — it drives the app from
another process and cannot reach into it. Each is a bare flag: `UserDefaults`
claims `-key value` pairs off the command line and would register a test's own
arguments as app settings. `Support/AppLaunch.swift` names them.

- `-uiTestSeed` — installs a generation holding KMSO (favorited) and KSFO
  into the test's own store directory, so nothing is downloaded.
- `-uiTestNavDataBundled` / `-uiTestNavDataUnreachable` — point
  `NavDataReleaseManifest` URLs and the prebuilt store's base URL
  at `UITestFixtures/` or at nothing, to drive the first-run download, an
  update over an expired cycle, and their failure. The fixture is committed as
  plain JSON; it is gzipped for the JSON release and, when the update first
  asks, built into an lzma-compressed store with its manifest
  (`FixtureStorePublisher`, writing through `NavDataStoreWriter`), so an
  update installs the prebuilt store the way it would a published one.
- `-uiTestLocationAuthorized` / `-uiTestLocationDenied` — inject a
  `FixedLocationStreamer`. It is the only way to reach the Nearest tab: a test
  cannot answer the system permission alert.

## Determinism

- Don't let a test depend on live weather. Under any `-uiTest…` flag,
  `CTA_HelperApp` injects a `METARLoader(serving:)` with one fixed observation
  and a `NetworkMonitor(reporting: true)`, and discards the persisted settings so
  one test's rounding or favorites cannot decide another's outcome.
- That observation reports −5 °C, which `FixListView` auto-fills as the reported
  temperature. It sits above KMSO's −11 °C restriction, so nothing is corrected
  until a test reports something colder — which is what
  the `Approach correction flow` suite's `corrects an approach from the airport list` asserts against, and what draws the
  airport list's badge in the state the marketing screenshots show. Move it
  below the restriction and both stop holding.
- `-uiTestWeatherCold` serves −31 °C instead, for anything that has to land on
  one exact temperature: a dragged slider stops a few degrees either side of
  where it aims, and nothing in XCUITest can step it. The plate and fix list
  screenshots use it, because the creative assets quote their corrections, and
  so does the rounding test, whose two conventions agree a few degrees colder.
  `FixListScreen.assertReportsTemperature(celsius:)` waits for the reading to
  fill before anything is corrected against it.
- Wait for a row before swiping toward it. A row the list has not drawn yet is
  not a row below the fold, and a scroll aimed at one goes straight past it —
  `FixListScreen.scroll(to:_:describedAs:)` probes first for that reason, then
  hands off to `scrollToElement`.

## Two layouts, one suite

The suite runs on iPhone and iPad, and `ContentView` draws them differently: a
single drill-down stack on iPhone, two panes at once on iPad. Every failure that
has ever been iPad-only came from a helper reaching for the wrong one of several
things that all exist at once.

- **Several navigation bars coexist.** Each pane has one, a sheet presented over
  them adds another, and the ones behind stay in the hierarchy. Neither
  `navigationBars.firstMatch` nor `.last` is reliably the one wanted — the first
  is the sidebar's, which is how `popNavigationStack()` came to tap the airport
  list's button from inside the settings sheet. Use `app.navigationBar(of:)`,
  which picks the bar geometrically: within the screen's width, with its top
  nearest the screen's. Don't require the bar to sit above the screen — on
  iPhone Duo's outer display a sheet's form starts above its own title.
- **Say which pane a pop belongs to.** Both panes can hold a pushed screen at
  once, so both carry a back button, and the sidebar's comes first in the
  hierarchy. `popNavigationStack(in:)` takes `.leading` or `.trailing` and only
  takes a back button on that side of the edge between the panes (the trailing
  edge of the sidebar's bar), so a pane with nothing to pop fails rather than
  popping the other. On iPhone a single stack fills the screen and either answer
  names the only button. Popping without naming the pane unwound the leading
  pane instead and left the detail pane on its "Select an Approach" placeholder.
- **A bar can be vertical.** On iPhone Duo's outer display the back button and
  the toolbar items stand in a `Toolbar` down the trailing edge, and the
  `NavigationBar` holds only the title. Look for a back button by identifier
  across the app, never inside `navigationBars`.
- **Don't pop what is already beside you.** On iPad the fix list is the trailing
  pane and the approaches are in the leading one, so `FixListScreen.goBack()`
  must do nothing: popping unwinds the *leading* pane and takes the approach
  list with it. It checks `ApproachListScreen.isShowing` first.
- **Pop a screen pushed inside a sheet with the back-swipe.** A drag from the
  screen's own leading edge pops the stack it belongs to, which is what
  `AboutScreen.goBack()` does. This does not carry over to the detail pane: a
  pushed detail screen reports the whole window as its frame, so its leading edge
  is the sidebar's and the drag would pop that instead. Name the pane there.
- **A sheet is a form sheet on iPad.** It floats over the split view, and a drag
  on its bar does not always carry it off; tapping outside it does.
  `SettingsScreen.close()` tries both, and tries again — a pull short of the
  dismissal threshold slides the sheet back rather than carrying it off. It reads
  which layout is showing *before* the first pull: a sheet caught part-way down
  is inset from the top on either device, so a frame measured afterwards calls an
  iPhone's full-screen sheet a card and taps a point still inside it.
- **`XCUIElement.frame` raises when the element is not in the hierarchy** rather
  than returning zero, so check `exists` before measuring one.

## Make a control prove it moved

A tap that lands on the wrong thing usually does nothing at all, and nothing is
indistinguishable from success until an assertion three screens later reads a
number it cannot explain. Every helper that changes a control now reads the
control back:

- `toggleExtrapolation` checks the switch's `value` flipped. A `Toggle` in a
  `Form` publishes the whole row, so a centre tap lands on the label; the switch
  is at the trailing edge.
- `selectRounding` checks the rounding picker reads the chosen convention. The
  menu closes on the tap whether or not the choice registered, and the sheet is
  dismissed straight after.
- `selectTransition` checks the picker moved, and matches its options as
  `app.buttons`. A collapsed menu picker carries the selected name as its own
  label, so an `.any` match resolves to the picker before the menu has opened.
- `AboutScreen.goBack` checks Settings came back.

This is also why `Correction settings`' `changes a correction above the table with extrapolation` was
unfixable for so long: the toggle never moved, so it compared a value with
itself and blamed the correction engine.

## Assertions

- Don't assert a rounding convention changes a correction without checking the
  raw value isn't within 10 ft below a multiple of 100 — both conventions round
  the DA/MDA up to the same value there. `Correction settings` enters 4,000 ft
  at −31 °C for that reason.
- Don't reach for `clearAndType` in `assertRetypingReplacesMinimums`. It clears
  the field first, which is the behaviour that test exists to prove, so it would
  pass whatever the field did.
- Read a merged row off the row. `FixRow` merges its subtree into one element, so
  `fixAltitude-<id>` no longer exists and counting the texts under a row cannot
  say whether it was corrected. `FixListScreen.reading(of:)` takes the row's
  accessibility `value`, and a correction is proved by that reading moving —
  `lets the correction method decide which segments are corrected` compares JENKI across
  the two methods with SUPPY, in a segment the restriction marks, as the control
  that fails if the corrector merely stopped correcting. What was published and
  what was added are `AXCustomContent`, which XCUITest does not expose.
- A screen object owns its elements and its waiting, and every method that
  navigates returns the next screen's object. Keep what is being proved in the
  test body and how it is checked on the object.

## Screenshots

`Store screenshots` captures the stills `promo/storyboard.json` captions as App
Store screenshots, off the same seeded store the flow tests use. Under
XCUIPromoKit's `promokit stills`, which `bundle exec fastlane screenshots` runs
through the `Promo` plan on the iPhone 18 Pro Max, the 13" iPad and iPhone Duo,
`capture(_:)` writes each with `PromoStill`; anywhere else the suite is
cancelled in its `init()` before the app launches, which reports as skipped. The
storyboard sets the order on the product page, and `promo/creative/` and the site's `SITE_SCREENS` name stills
by the same ids, so renaming a shot means renaming it there too.

- It asserts only to synchronise a capture with the screen it means to
  photograph. Reuse the screen objects' assertions for that rather than adding
  waits of your own, and don't add an assertion a flow test should be making.
- Don't navigate backwards in it. On iPad the airport list, its approaches and
  the fix list are laid out across two panes at once, where `popNavigationStack`
  has no single answer; each chapter runs forwards from its own launch instead,
  so one flow serves iPhone and iPad alike.
- The screens that fill only the leading pane — the airport picker and the
  approach list — are captured on single-pane layouts alone. On iPad and on
  iPhone Duo's inner display they leave the detail pane showing the prompt to
  select an approach, which is a screenshot mostly of empty space.
  `airports.isBesideDetailPane` leaves them out. It measures the layout rather
  than the idiom, because the Duo's inner display is two panes wide and still
  reports itself a phone.
- Nothing scrolls before a capture. A screen photographed part-way down reads as
  a fragment on the product page, and scrolling away from the top of the fix list
  puts the weather link out of reach of the tap that opens it.

## App preview

`Preview recording` plays the App Store preview's take while XCUIPromoKit's
`promokit record cold-approach` films the simulator; `bundle exec fastlane
preview` records, renders and checks it. `promo/storyboard.json` cuts the
scenes the take files with `PromoTake`, and outside `promokit record` the test
is cancelled in its `init()` before the app launches, which reports as skipped.
`Promo.xctestplan` selects the capture suites by their `.promo` tag, because
plan-level identifiers do not resolve Swift Testing suites, and `promokit`
narrows that set with `-only-testing`.

- It deliberately holds where every other test races: the holds are what a
  viewer reads. Don't reuse them in a flow test.
- Everything before `startRolling()` is off camera: fetching the plate, so the
  take never shows it loading, and starring KSFO beside the seeded KMSO.
- A tap keeps its `settle` after the screen stops changing, so a tap's settle
  is how long the screen it lands on holds. The approach list, which the take
  only passes through, settles for less than the screens it dwells on.
- Don't give the storyboard a transition into a scene that opens on a tap that
  navigates. The transition lands on the screen the last scene showed, and the
  push straight after it reads as skipping a screen; cut instead.
- Drag the slider with `PromoTake.drag`, not
  `adjust(toNormalizedSliderPosition:)`, which jumps the thumb. The drag starts
  from wherever the thumb sits, so the take reads the slider's position rather
  than assuming the one it set off camera.
