import 'package:material_ui/material_ui.dart';

class Controls extends StatelessWidget {
  const Controls({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Main')),
      body: const Center(
        child: Text('Controls !!!', style: TextStyle(fontSize: 24)),
      ),
    );
  }
}
