import 'package:material_ui/material_ui.dart';
import 'package:rusttest4/src/home/widgets/home_widget.dart';

void main() {
  runApp(App());
}

/// {@template main}
/// App widget.
/// {@endtemplate}
class App extends StatelessWidget {
  /// {@macro main}
  const App({
    super.key, // ignore: unused_element_parameter
  });

  @override
  Widget build(BuildContext context) => MaterialApp(home: HomeWidget());
}
