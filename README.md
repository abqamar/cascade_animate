# cascade_animate

Tiny, no-dependency staggered animations for Flutter.
Animate *any* list of children in sequence, choose a preset, and even **reverse the whole sequence before navigating** using `SequencerNavigator.reverseThenPush(...)`.

[![pub package](https://img.shields.io/pub/v/cascade_animate.svg)](https://pub.dev/packages/cascade_animate)
[![license](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/licenses/MIT)

## Highlights

- 🎚️ One line to animate a whole list in sequence
- 🎬 Presets: `fade`, `slide` (all directions), `scaleIn`, `rotateIn`, `fadeScale`, `fadeSlideUp`
- ⏱️ Per-item `duration`, global `stagger`, `initialDelay`, `curve`
- ♿ Honors platform reduced-motion (optional)
- 🔁 `SequenceController` is awaitable: `await controller.reverse()` etc.
- 🧭 `SequencerNavigator.reverseThenPush(...)` to reverse-out, then `Navigator.push(...)`

---

## Quick start

```dart
Sequencer(
  preset: AnimationPreset.fadeSlideUp,
  duration: const Duration(milliseconds: 700),
  stagger: const Duration(milliseconds: 120),
  initialDelay: const Duration(milliseconds: 120),
  children: [
    Text('Hello'),
    Text('World'),
    ElevatedButton(onPressed: () {}, child: const Text('Go')),
  ],
);
```

### Reverse then navigate

```dart
final controller = SequenceController();

await SequencerNavigator.reverseThenPush(
  context,
  controller: controller,
  route: MaterialPageRoute(builder: (_) => const DetailsPage()),
);
// Optionally replay on return:
await controller.replay();
```

### Let users choose an animation type

```dart
AnimationPreset preset = AnimationPreset.fadeSlideUp;

Sequencer(
  controller: controller,
  preset: preset,
  children: [...],
);
```

## API surface

- `Sequencer` — core widget (Column layout) that staggers its children
- `SequencedRow` — Row convenience wrapper using the same sequence engine
- `AnimationPreset` — built-in presets
- `SequenceController` — awaitable controller (replay, forward, reverse)
- `SequencerNavigator` — helpers:
  - `reverseThenPush`
  - `reverseThenPushNamed`
  - `reverseThenPushReplacement`

### Key parameters

- `duration` — per-child animation duration
- `stagger` — time between child starts
- `initialDelay` — delay before first child
- `curve` — easing for each child
- `wrapEachWith` — builder to wrap each child (padding, semantics, etc.)
- `respectReducedMotion` — if true, shortens to quick fade when the OS asks for reduced animations

## Example

See `/example/lib/main.dart` for a complete Home → Detail flow with
- sequenced entrance
- reverse-out on tap
- return replay

## FAQ

**Does reverse play in the correct order?**
  Yes. Calling reverse() on the single timeline naturally plays late children first (D, C, B, A).

**Can I mix presets per child?**
  Use wrapEachWith to detect the index and return different child widgets (e.g., nest a mini FadeTransition).

**Does it work in lists / scrolling?**
  Yes—just ensure each sequenced section mounts once (e.g., not recycled aggressively). For “animate on scroll into view” you can add a visibility detector and call controller.replay().

## License

MIT License - see [LICENSE](LICENSE) for details.