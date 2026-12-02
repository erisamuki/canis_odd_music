import 'package:flutter/material.dart';

enum PublicSection {
  home,
  music,
  booking,
  support,
}

class PublicBottomNavigationBar extends StatelessWidget {
  const PublicBottomNavigationBar({
    super.key,
    required this.currentSection,
    required this.onDestinationSelected,
  });

  final PublicSection currentSection;
  final ValueChanged<PublicSection> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.white12),
        ),
      ),
      child: NavigationBar(
        height: 68,
        selectedIndex: currentSection.index,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        backgroundColor: const Color(0xFF101010),
        indicatorColor: const Color(0x33D9A441),
        onDestinationSelected: (index) {
          onDestinationSelected(PublicSection.values[index]);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.music_note_outlined),
            selectedIcon: Icon(Icons.music_note),
            label: 'Music',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Booking',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'Support',
          ),
        ],
      ),
    );
  }
}
