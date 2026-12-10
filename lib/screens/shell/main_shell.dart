import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/chat_service.dart';
import '../../state/session.dart';
import '../account/account_screen.dart';
import '../auth/auth_guard.dart';
import '../chat/chats_screen.dart';
import '../home/home_screen.dart';
import '../search/search_screen.dart';
import '../sell/listing_form_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // Tabs: 0 Home, 1 Search, (2 Sell is an action), 3 Chats, 4 Account.
  int _index = 0;
  final _chatService = ChatService();

  static const _pages = [
    HomeScreen(),
    SearchScreen(),
    SizedBox.shrink(),
    ChatsScreen(),
    AccountScreen(),
  ];

  Future<void> _onSelect(int i) async {
    if (i == 2) {
      final ok = await requireAccount(
        context,
        reason: 'Sign in to list your property.',
        verified: true,
      );
      if (!ok || !mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const ListingFormScreen()));
      return;
    }
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    return PopScope(
      // Back from another tab returns Home instead of closing the app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: _pages),
        bottomNavigationBar: StreamBuilder<int>(
          stream: uid == null ? Stream.value(0) : _chatService.watchUnreadTotal(uid),
          builder: (context, snap) {
            final unread = snap.data ?? 0;
            return NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _onSelect,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.search_rounded),
                  selectedIcon: Icon(Icons.manage_search_rounded),
                  label: 'Search',
                ),
                NavigationDestination(
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.add_rounded, color: Colors.white),
                  ),
                  label: 'Sell',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text(unread > 99 ? '99+' : '$unread'),
                    child: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text(unread > 99 ? '99+' : '$unread'),
                    child: const Icon(Icons.chat_bubble_rounded),
                  ),
                  label: 'Chats',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Account',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
