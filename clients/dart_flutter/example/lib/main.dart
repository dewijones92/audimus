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
        build: '1',
        githubRepo: 'example-org/example-app',
        nativeDirectory:
            () async => (await getApplicationSupportDirectory()).path,
        openUrl: (url) async {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        },
      ),
    );
    runApp(ExampleApp(runtime: runtime));
  });
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, required this.runtime});

  final AudimusRuntime? runtime;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Example App',
    navigatorKey: _navigatorKey,
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    builder:
        (context, child) => AudimusShell(
          runtime: runtime,
          navigatorKey: _navigatorKey,
          child: child!,
        ),
    home: const HomePage(),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Example App'),
      actions: const [AudimusButton()],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        AudimusItemTarget(
          kind: 'sample',
          id: 'first',
          title: 'The first sample',
          child: ListTile(
            title: Text('The first sample'),
            subtitle: Text('Press and hold to send feedback about this item.'),
          ),
        ),
        AudimusSettingsSection(),
      ],
    ),
  );
}
