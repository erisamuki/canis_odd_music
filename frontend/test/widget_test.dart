import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:canis_odd_music/app.dart';
import 'package:canis_odd_music/models/music.dart';
import 'package:canis_odd_music/screens/music_screen.dart';

void main() {
  testWidgets('Music app renders its home screen', (tester) async {
    await tester.pumpWidget(const CanisOddMusicApp());

    expect(find.text('Latest releases'), findsOneWidget);
    expect(find.text('Sound from Teso.\nMade to be heard.'), findsOneWidget);
  });

  testWidgets('mobile home shows the public bottom navigation', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CanisOddMusicApp());

    final navigationBar = find.byType(NavigationBar);
    expect(navigationBar, findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    expect(
      find.descendant(of: navigationBar, matching: find.text('Home')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navigationBar, matching: find.text('Music')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navigationBar, matching: find.text('Booking')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navigationBar, matching: find.text('Support')),
      findsOneWidget,
    );
    expect(find.text('BROWSE & BUY MUSIC'), findsOneWidget);
    expect(
      find.text('Pay with MTN or Airtel Mobile Money.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text('Booking')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Send a booking request to Canis Odd.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('featured track opens its purchase dialog', (tester) async {
    final track = Music(
      id: 1,
      title: 'Featured track',
      artist: 'Canis Odd',
      audioUrl: '/audio/featured.mp3',
      price: 700,
      isPublished: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MusicScreen(
          initialMusicFuture: Future.value([track]),
          initialPurchaseMusicId: track.id,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Buy Featured track'), findsOneWidget);
    expect(find.text('CONTINUE TO PAYMENT'), findsOneWidget);
  });
}
