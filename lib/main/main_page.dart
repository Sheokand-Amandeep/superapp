import 'package:material_ui/material_ui.dart';

class FirstPage extends StatelessWidget {
  const FirstPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Main')),
      body: const Center(
        child: Text('First Page !!!', style: TextStyle(fontSize: 24)),
      ),
    );
  }
}
