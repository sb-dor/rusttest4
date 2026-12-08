import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rusttest4/src/wrappers/counter_wrapper.dart';
import 'package:rusttest4/src/wrappers/native_wrapper.dart';
import 'package:rusttest4/src/wrappers/work_wrapper.dart';

/// {@template home_widget}
/// HomeWidget widget.
/// {@endtemplate}
class HomeWidget extends StatefulWidget {
  /// {@macro home_widget}
  const HomeWidget({
    super.key, // ignore: unused_element_parameter
  });

  @override
  State<HomeWidget> createState() => _HomeWidgetState();
}

/// State for widget HomeWidget.
class _HomeWidgetState extends State<HomeWidget> {
  int? _counter;
  int? _simple;
  int? _work;

  /* #region Lifecycle */
  @override
  void initState() {
    super.initState();
    _initCounter();
    _initSimple();
    _addWork();
  }

  @override
  void dispose() {
    // Permanent removal of a tree stent
    super.dispose();
  }
  /* #endregion */

  void _initCounter() {
    _counter = Counter.value;
  }

  void _initSimple() {
    _simple = Simple.add(0, 0);
  }

  void _incrementCounter() {
    _counter = Counter.add(1);
    setState(() {});
  }

  void _addWork() async {
    final rnd = Random();

    // stops the main isolate if you use sumSync
    // _work =  Work.sumSync(rnd.nextInt(50), ms: 2000);

    // Since all the methods are synchronous, we have to run the async Rust function in a separate isolate.
    // This means that on the Dart side, we're waiting for the sync function to complete, while Rust executes it asynchronously.
    // To avoid blocking the main Dart isolate, we need to execute the function in a separate isolate and wait for the result.
    _work = await Work.sum(rnd.nextInt(50), ms: 2000);
    setState(() {});
  }

  void _sumTwoNumbers() {
    final rnd = Random();
    _simple = Simple.add(rnd.nextInt(10), rnd.nextInt(10));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SizedBox.expand(
      child: Column(
        crossAxisAlignment: .center,
        mainAxisAlignment: .center,
        children: [
          TextButton(
            onPressed: _incrementCounter,
            child: Text('Counter: ${_counter ?? ''}'),
          ),
          TextButton(
            onPressed: _sumTwoNumbers,
            child: Text('Simple: ${_simple ?? ''}'),
          ),
          TextButton(onPressed: _addWork, child: Text('Work: ${_work ?? ''}')),
        ],
      ),
    ),
  );
}
