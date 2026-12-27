import 'package:material_ui/material_ui.dart';

import '../screens/ai_assistant_screen.dart';
import '../screens/expenses_screen.dart';
import '../screens/home_screen.dart';
import '../screens/inventory_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/sales_screen.dart';
import '../services/refresh_bus.dart';
import '../theme/app_tokens.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with SingleTickerProviderStateMixin {
  int selectedIndex = 0;
  final RefreshBus refreshBus = RefreshBus();
  late final AnimationController _transitionController = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    value: 1.0,
  );
  late final Animation<double> _fadeAnimation = CurvedAnimation(
    parent: _transitionController,
    curve: AppMotion.curve,
  ).drive(Tween<double>(begin: 0.92, end: 1.0));
  late final Animation<Offset> _slideAnimation = CurvedAnimation(
    parent: _transitionController,
    curve: AppMotion.curve,
  ).drive(Tween<Offset>(begin: const Offset(0, 0.012), end: Offset.zero));

  late final List<Widget> screens = [
    HomeScreen(refreshBus: refreshBus, onNavigate: _select),
    InventoryScreen(refreshBus: refreshBus),
    SalesScreen(refreshBus: refreshBus),
    ExpensesScreen(refreshBus: refreshBus),
    AiAssistantScreen(),
    ReportsScreen(refreshBus: refreshBus),
  ];

  void _select(int index) {
    if (index == selectedIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    AppFeedback.tap();
    setState(() => selectedIndex = index);
    if (!MediaQuery.disableAnimationsOf(context)) {
      _transitionController.forward(from: 0);
    } else {
      _transitionController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    refreshBus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 760;
    final destinations = const [
      NavigationDestination(
        key: ValueKey('nav-Home'),
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      NavigationDestination(
        key: ValueKey('nav-Inventory'),
        icon: Icon(Icons.inventory_2_outlined),
        selectedIcon: Icon(Icons.inventory_2_rounded),
        label: 'Inventory',
      ),
      NavigationDestination(
        key: ValueKey('nav-Sales'),
        icon: Icon(Icons.point_of_sale_outlined),
        selectedIcon: Icon(Icons.point_of_sale_rounded),
        label: 'Sales',
      ),
      NavigationDestination(
        key: ValueKey('nav-Expenses'),
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long_rounded),
        label: 'Expenses',
      ),
      NavigationDestination(
        key: ValueKey('nav-Assistant'),
        icon: Icon(Icons.auto_awesome_outlined),
        selectedIcon: Icon(Icons.auto_awesome_rounded),
        label: 'Assistant',
      ),
      NavigationDestination(
        key: ValueKey('nav-Analytics'),
        icon: Icon(Icons.analytics_outlined),
        selectedIcon: Icon(Icons.analytics_rounded),
        label: 'Analytics',
      ),
    ];

    return Scaffold(
      body: Row(
        children: [
          if (wide) ...[
            NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              backgroundColor: AppTokens.surface,
              indicatorColor: AppTokens.indigoTint,
              selectedIconTheme: const IconThemeData(
                color: AppTokens.navy,
                size: 22,
              ),
              unselectedIconTheme: const IconThemeData(
                color: AppTokens.inkSubtle,
                size: 21,
              ),
              selectedLabelTextStyle: const TextStyle(
                color: AppTokens.navy,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelTextStyle: const TextStyle(
                color: AppTokens.inkMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
              leading: Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 20),
                child: Semantics(
                  label: 'RetailFlow',
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: AppTokens.heroGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                ),
              ),
              destinations: destinations
                  .map(
                    (item) => NavigationRailDestination(
                      icon: item.icon,
                      selectedIcon: item.selectedIcon,
                      label: Text(item.label),
                    ),
                  )
                  .toList(),
            ),
            const VerticalDivider(width: 1, color: AppTokens.border),
          ],
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: IndexedStack(index: selectedIndex, children: screens),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                color: AppTokens.surface,
                border: Border(top: BorderSide(color: AppTokens.border)),
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  backgroundColor: AppTokens.surface,
                  surfaceTintColor: Colors.transparent,
                  indicatorColor: AppTokens.indigoTint,
                  iconTheme: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return IconThemeData(
                      color: selected ? AppTokens.navy : AppTokens.inkSubtle,
                      size: 21,
                    );
                  }),
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return TextStyle(
                      color: selected ? AppTokens.navy : AppTokens.inkMuted,
                      fontSize: width < 360 ? 10.5 : 11.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    );
                  }),
                ),
                child: NavigationBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: _select,
                  destinations: destinations,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                ),
              ),
            ),
    );
  }
}
