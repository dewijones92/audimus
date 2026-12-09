# audimus_flutter

The Flutter companion to [`audimus`](https://pub.dev/packages/audimus), the
headless feedback client. It adds, in a few lines, what every Flutter app would
otherwise write itself:

- a feedback sheet and a button that opens it,
- a settings section with the status of what was sent and the choice about crash
  reports,
- a screenshot of the app for the person to attach if they tick it,
- crash capture, with the ask-once choice and a crash kept for the next start,
- a file store for Android, iOS and desktop, and an IndexedDB store for the web,
- a request sender for each, and
- the background work: sending what is waiting at launch, when the app returns to
  the front, when the connection comes back and on a slow poll.

All wording comes from the kit's strings. Everything specific to your app, such
as colours, widgets, the app name, routing and analytics, is a parameter or a
builder.

## Install

```yaml
dependencies:
  audimus_flutter: ^0.1.0
```

The package depends on `audimus` and on Flutter, and on nothing else. It does not
bring a package for finding a directory or opening a link, so your app passes a
function for each.

Customising the setup uses types from the kit itself, such as `AudimusStrings`,
`CrashChoice`, `ReportPlatform`, `AudimusStore` and `SendFunction`. To name them,
add `audimus` to your own dependencies and import `package:audimus/audimus.dart`.

## Add it

Wrap `main` in `runAudimusGuarded`, start the runtime with your app's identity,
and put `AudimusShell` around your navigator.

```dart
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

const String _endpoint = String.fromEnvironment('AUDIMUS_ENDPOINT');

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

void main() {
  runAudimusGuarded((start) async {
    WidgetsFlutterBinding.ensureInitialized();
    final runtime = await start(
      AudimusSetup(
        endpoint: _endpoint,
        app: 'example-app',
        displayName: 'Example App',
        appVersion: '1.0.0',
        githubRepo: 'example-org/example-app',
        nativeDirectory:
            () async => (await getApplicationSupportDirectory()).path,
        openUrl: (url) async {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        },
      ),
    );
    runApp(MyApp(runtime: runtime));
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.runtime});

  final AudimusRuntime? runtime;

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigatorKey,
    builder:
        (context, child) => AudimusShell(
          runtime: runtime,
          navigatorKey: _navigatorKey,
          child: child!,
        ),
    home: const Home(),
  );
}
```

Then place the entry points wherever they belong:

```dart
AppBar(actions: const [AudimusButton()]);

AudimusItemTarget(
  kind: 'lesson',
  id: lesson.id,
  title: lesson.title,
  child: LessonTile(lesson),
);

ListView(children: const [AudimusSettingsSection()]);
```

A long press on an `AudimusItemTarget` opens the sheet about that item. A sheet
opened from `AudimusButton` is about the app.

The example in `example/` is a complete app. It needs the platform folders that
`flutter create .` adds.

## Things to know

- **Call `WidgetsFlutterBinding.ensureInitialized()` inside the function you give
  to `runAudimusGuarded`**, not before it. `runApp` and the guard must share one
  zone, or errors in your app are not captured.
- **An empty endpoint switches the feature off.** `start` returns `null`, and
  `AudimusShell`, `AudimusButton`, `AudimusItemTarget` and
  `AudimusSettingsSection` then show nothing extra, so you can ship the code and
  turn it on with a build setting. The endpoint must follow the kit's rule: `https`,
  or `http` to `localhost` for development.
- **The GitHub link needs `openUrl`.** Without it the sheet leaves the link out
  and says so in the log. The same function opens the issue link on a receipt.
- **Native platforms need `nativeDirectory`.** It returns the directory the store
  may use. Without it, `start` fails, which is logged and leaves the feature off.
  The web ignores it.
- **The device needs permission to reach the network.** On Android that is the
  `INTERNET` permission in your manifest.
- **The kit's rules for the screen are built in**: the public notice, the
  keep-private tick on a trusted device, the opt-in ticks for diagnostics and
  screenshots, the ask-once crash question and what is shown after sending. See
  "Before you ship" in the kit's README for what each is for.
- **A crash's stack trace goes into the private report, not the public note.**
  When crash reports are on (the choice is "always", or the person answers yes in
  the crash sheet), the stack trace is in the private report that is sent, and
  private reports are never public. In a feedback sheet it goes into the
  diagnostics attachment only if the person ticks diagnostics, and it is never
  put in the note. Choosing "never" also deletes a crash kept for the next start.
- **Reconnection is detected differently on each platform.** The web listens for
  the browser's `online` event. Native platforms have no such event, so a send
  that stopped for lack of a connection is retried on the slow poll (every 60
  seconds by default, `pollInterval`), which first checks that the endpoint's
  host resolves. Every platform also sends when the app returns to the front.
- **On the web, waiting notes live in IndexedDB.** If the browser cannot open it,
  the store falls back to memory and logs it, and what is waiting does not
  survive a reload.
- **Everything your app prints inside the guarded zone, with `print` or
  `debugPrint`, is copied into the diagnostics log.** The log leaves the device
  only when the person ticks diagnostics, so keep personal data out of what you
  print.
- **On the web, the endpoint must allow cross-origin requests (CORS)** from your
  app's origin and answer the preflight request. Otherwise the browser blocks
  every send.
- **Redirects are not followed**, so a report is never sent on to another host.
  Point the endpoint at its final address.

## What `AudimusSetup` takes

| Parameter | What it is |
|---|---|
| `endpoint` | Where reports are sent. Empty turns the feature off. |
| `app`, `displayName` | The app's identifier and the name shown to people. |
| `appVersion`, `build`, `osVersion`, `device` | Sent with each report and in diagnostics. |
| `githubRepo` | `owner/name`, for the "post with my own account" link. |
| `trustedDevice` | Shows the keep-private tick, on by default. |
| `platform` | Overrides the detected platform. |
| `nativeDirectory`, `storeName` | Where the file store lives. |
| `store`, `send` | Replace the store or the request sender, for tests or a custom stack. |
| `openUrl` | Opens a link. |
| `routeOf` | Names the current route, added to diagnostics. |
| `diagnosticsExtras` | Extra diagnostics your app adds. It can never replace the standard ones. |
| `onCrashChoice` | Told the stored crash choice when it is read. |
| `strings` | Another `AudimusStrings`, for another language. |
| `pollInterval`, `maxCrashesPerSession`, `screenshotMaxPixelRatio` | Tuning. |

## Making it look like your app

Pass an `AudimusPresentation` to `AudimusShell`, or to a single widget, to replace
the pieces. Each builder is told a tone, `primary`, `caution` or `neutral`, and
not a colour, so you map the tone to your own style.

```dart
AudimusShell(
  runtime: runtime,
  navigatorKey: _navigatorKey,
  presentation: AudimusPresentation(
    sheet: (context, builder) => showMyBottomSheet(context, builder),
    button: (context, {required label, required tone, onPressed}) =>
        MyButton(label: label, kind: tone.name, onPressed: onPressed),
  ),
  child: child!,
);
```

`sheet` shows the content, `header` draws a title with an emoji, `card` wraps a
block, `button` draws a button, and `row` draws a settings row. Any you leave out
use the Material default.

## Public API

| Name | What it does |
|---|---|
| `runAudimusGuarded` | Runs your start-up in a guarded zone that records uncaught errors as crashes. |
| `AudimusSetup` | Everything the package needs from your app to start. |
| `createAudimusRuntime` | Builds the runtime from a setup, or `null` for an empty endpoint. |
| `AudimusRuntime` | Owns the client, the status, the crash flow and the background work. |
| `AudimusStatus` | What is waiting, whether a send is running, the receipts and the crash choice. |
| `AudimusShell` | Wraps your navigator: the scope, the screenshot boundary and the lifecycle. |
| `AudimusLifecycle` | Sends at launch and on return to the front, and shows a crash prompt. |
| `AudimusScope` | Gives widgets below it the runtime and the presentation. |
| `AudimusButton` | An icon button that opens the sheet. |
| `AudimusItemTarget` | Opens the sheet about an item on a long press. |
| `AudimusSettingsSection` | The send row, the status row and the crash switch. |
| `showAudimusSheet`, `AudimusSheet` | Opens the feedback sheet, or the sheet widget itself. |
| `showAudimusReceipts`, `AudimusReceiptList` | The list of what was sent and how it is getting on. |
| `audimusStatusLine` | The one-line status for a settings row of your own. |
| `AudimusPresentation`, `AudimusTone` | The builders for the look, and the tones they are told. |
| `AudimusSheetPresenter`, `AudimusHeaderBuilder`, `AudimusCardBuilder`, `AudimusButtonBuilder`, `AudimusRowBuilder` | The types of the builders in `AudimusPresentation`. |
| `openAudimusStore` | The file store or the IndexedDB store, by platform. |
| `sendAudimusRequest`, `audimusGzip` | The request sender and the gzip encoder, by platform. |
| `audimusLooksOnline`, `listenForAudimusOnline` | The connectivity check and the online listener, by platform. |
| `CrashCapture`, `installCrashHandlers`, `logTeeZone` | Crash capture, for an app that wires it by hand. |
| `PendingCrashStore` | Keeps a crash for the next start when there is no choice yet. |
| `audimusInstallId` | The random, anonymous id for this install. |
| `buildAudimusDiagnostics` | Builds the diagnostics object. |
| `captureBoundaryScreenshot` | Captures a repaint boundary as a png. |
| `audimusPlatform` | Maps the target platform to the kit's `ReportPlatform`. |
| `AudimusStarter`, `AudimusDirectoryResolver` | The types of the function `runAudimusGuarded` gives you and of `nativeDirectory`. |
| `AudimusUrlOpener`, `AudimusRouteReader`, `AudimusCrashChoiceListener`, `AudimusDiagnosticsBuilder` | The types of the callbacks `AudimusSetup` and `AudimusRuntime` take. |
| `AudimusOnlineProbe`, `AudimusOnlineListener`, `AudimusScreenshotCapturer` | The types of the connectivity and screenshot functions `AudimusRuntime` takes. |
| `CrashSink`, `CrashHandlerRestore` | The types `CrashCapture` and `installCrashHandlers` use. |

Nothing else in `lib/src` is public. The package's own tests import those files
directly.

## Developing this package

The package depends on the published `audimus`. To try it against changes to the
kit in this repository that are not released yet, put a file named
`pubspec_overrides.yaml` next to `pubspec.yaml`:

```yaml
dependency_overrides:
  audimus:
    path: ../dart
```

It is ignored by git and left out of the published archive. Then:

```sh
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter test --platform chrome test/store_web_test.dart
```

## Licence

Apache-2.0. See `LICENSE`.
