import 'package:flutter/material.dart';
import 'package:cascade_animate/cascade_animate.dart';

void main() => runApp(const DemoApp());

class DemoApp extends StatelessWidget {
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'cascade_animate demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final controller = SequenceController();
  bool _busy = false;
  AnimationPreset preset = AnimationPreset.fadeSlideUp;

  Future<void> _openDetail(String id) async {
    if (_busy || controller.isAnimating) return;
    setState(() => _busy = true);
    try {
      await SequencerNavigator.reverseThenPush(
        context,
        controller: controller,
        route: PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 240),
          pageBuilder: (_, __, ___) => DetailScreen(itemId: id),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
      if (!mounted) return;
      await controller.replay(); // replay when back
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          PopupMenuButton<AnimationPreset>(
            initialValue: preset,
            onSelected: (p) => setState(() => preset = p),
            itemBuilder: (context) => AnimationPreset.values.map((p) {
              return PopupMenuItem(value: p, child: Text(p.name));
            }).toList(),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: controller.isAnimating,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Sequencer(
            controller: controller,
            preset: preset,
            duration: const Duration(milliseconds: 700),
            stagger: const Duration(milliseconds: 120),
            initialDelay: const Duration(milliseconds: 120),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Card('Widget A', onTap: () => _openDetail('A')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Card('Widget B', onTap: () => _openDetail('B')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _openDetail('title'),
                child: Text(
                  'Dashboard Overview',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Card('Widget C', onTap: () => _openDetail('C')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Card('Widget D', onTap: () => _openDetail('D')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: controller.replay,
        label: const Text('Replay'),
        icon: const Icon(Icons.replay),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.title, {this.onTap});
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: 'card-$title',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Card(
          elevation: 2,
          child: SizedBox(
            height: 120,
            child: Center(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Detail $itemId')),
      body: Center(
        child: Hero(
          tag: 'card-$itemId',
          child: Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Details of item $itemId',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
