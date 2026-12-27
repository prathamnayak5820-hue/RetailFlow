import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:retailflow/main.dart';
import 'package:retailflow/screens/add_product_screen.dart';
import 'package:retailflow/screens/expenses_screen.dart';
import 'package:retailflow/screens/inventory_screen.dart';
import 'package:retailflow/screens/reports_screen.dart';
import 'package:retailflow/services/api_service.dart';
import 'package:retailflow/services/refresh_bus.dart';

String _mockProductName = 'Green Tea';
String _mockTopProductName = 'Green Tea';
String _mockExpenseDescription = 'Shop supplies';
String _mockAssistantAnswer =
    '1 product(s) need stock attention: Green Tea: 1 left (alert at 2).';
String _mockAssistantMode = 'fallback';
String _mockEstimatedNetProfit = '11.50';

Map<String, dynamic> _product({int stock = 6}) => {
  'id': 41,
  'name': _mockProductName,
  'category': 'Grocery',
  'price': '4.25',
  'cost_price': '2.00',
  'stock': stock,
  'low_stock_limit': 2,
};

void _installApiMock() {
  ApiService.setClientForTesting(
    MockClient((request) async {
      final path = request.url.path;
      dynamic data;
      if (path == '/products/low-stock') {
        data = [_product(stock: 1)];
      } else if (path == '/products/' && request.method == 'GET') {
        data = [_product()];
      } else if (path == '/products/' && request.method == 'POST') {
        data = _product();
      } else if (path == '/products/41') {
        data = _product(stock: 8);
      } else if (path == '/sales/' && request.method == 'POST') {
        data = {
          'message': 'Sale recorded successfully',
          'sale_id': 9,
          'total_amount': '4.25',
          'items': 1,
        };
      } else if (path == '/sales/') {
        data = [
          {
            'id': 9,
            'created_at': '2025-01-01T12:00:00Z',
            'total_amount': '4.25',
          },
        ];
      } else if (path == '/expenses/' && request.method == 'GET') {
        data = [
          {
            'id': 3,
            'description': _mockExpenseDescription,
            'amount': '12.50',
            'created_at': '2025-01-01T12:00:00Z',
          },
        ];
      } else if (path == '/expenses/' && request.method == 'POST') {
        data = {
          'message': 'Expense added successfully',
          'id': 3,
          'description': 'Shop supplies',
          'amount': '12.50',
        };
      } else if (path == '/expenses/3') {
        data = {'id': 3, 'description': 'Shop supplies', 'amount': '12.50'};
      } else if (path == '/reports/dashboard') {
        data = {
          'today_revenue': '24.50',
          'today_orders': 3,
          'total_products': 1,
          'low_stock_products': 1,
        };
      } else if (path == '/reports/profit') {
        data = {
          'revenue': '24.50',
          'cost_of_goods_sold': '11.00',
          'gross_profit': '13.50',
          'expenses': '2.00',
          'estimated_net_profit': _mockEstimatedNetProfit,
        };
      } else if (path == '/reports/top-products') {
        data = [
          {'product': _mockTopProductName, 'units_sold': 4},
        ];
      } else if (path == '/assistant/query') {
        data = {
          'answer': _mockAssistantAnswer,
          'intent': 'low_stock',
          'data_source': 'postgresql',
          'mode': _mockAssistantMode,
        };
      } else {
        data = {'message': 'ok'};
      }
      final status = request.method == 'POST' ? 201 : 200;
      return http.Response(
        jsonEncode(data),
        status,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

void main() {
  setUp(() {
    _mockProductName = 'Green Tea';
    _mockTopProductName = 'Green Tea';
    _mockExpenseDescription = 'Shop supplies';
    _mockAssistantAnswer =
        '1 product(s) need stock attention: Green Tea: 1 left (alert at 2).';
    _mockAssistantMode = 'fallback';
    _mockEstimatedNetProfit = '11.50';
    _installApiMock();
  });

  testWidgets('all primary navigation destinations open', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> open(String label) async {
      await tester.tap(find.byKey(ValueKey('nav-$label')));
      await tester.pump(const Duration(milliseconds: 250));
    }

    await open('Home');
    expect(find.text('RetailFlow'), findsOneWidget);
    await open('Inventory');
    expect(find.text('Inventory'), findsWidgets);
    await open('Sales');
    expect(find.text('Sales'), findsWidgets);
    await open('Expenses');
    expect(find.text('Expenses'), findsWidgets);
    await open('Assistant');
    expect(find.text('Retail insights, on demand'), findsOneWidget);
    await open('Analytics');
    expect(find.text('Analytics'), findsWidgets);
    expect(find.text("Today's performance"), findsOneWidget);
    expect(find.text('Best-selling products'), findsOneWidget);
    expect(find.text('₹24.50'), findsWidgets);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('negative estimated profit uses warning styling', (tester) async {
    _mockEstimatedNetProfit = '-8.50';
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-Analytics')));
    await tester.pumpAndSettle();

    final amount = tester.widget<Text>(find.text('₹-8.50'));
    expect(amount.style?.color, const Color(0xFFB42318));
    expect(find.byIcon(Icons.trending_down_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
    'primary screens fit at phone widths and keep controls reachable',
    (tester) async {
      const widths = [320.0, 360.0, 393.0, 430.0];
      const destinations = [
        'Home',
        'Inventory',
        'Sales',
        'Expenses',
        'Assistant',
        'Analytics',
      ];
      _mockProductName =
          'Extra Long Product Name for Checking Responsive Wrapping';
      _mockTopProductName =
          'Extra Long Best Selling Product Name for Responsive Layout';
      _mockExpenseDescription = 'A longer store expense description to check that the card remains readable on narrow phones';
      _mockAssistantAnswer = List.filled(
        12,
        'Business records are summarized in a readable assistant response.',
      ).join(' ');
      _mockAssistantMode = 'gemini';

      for (final width in widths) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(RetailFlowApp(key: ValueKey(width)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Home at $width px');

        for (final label in destinations) {
          final destination = find.byKey(ValueKey('nav-$label'));
          expect(destination, findsOneWidget, reason: '$label at $width px');
          final destinationLabel = find.descendant(
            of: destination,
            matching: find.text(label),
          );
          expect(destinationLabel, findsOneWidget);
          final labelRect = tester.getRect(destinationLabel);
          expect(labelRect.left, greaterThanOrEqualTo(0));
          expect(labelRect.right, lessThanOrEqualTo(width + 0.1));

          await tester.tap(destination);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$label layout at $width px',
          );
        }

        await tester.tap(find.byKey(const ValueKey('nav-Sales')));
        await tester.pumpAndSettle();
        final addQuantity = find.byTooltip('Add one');
        expect(addQuantity, findsOneWidget, reason: 'Sales controls at $width');
        await tester.tap(addQuantity);
        await tester.pumpAndSettle();
        expect(find.text('1 items selected'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('nav-Assistant')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).last,
          'Summarize business',
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Send question'));
        await tester.pumpAndSettle();
        expect(find.text('Gemini · database tools'), findsOneWidget);
        expect(find.text(_mockAssistantAnswer), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets('product and expense forms remain accessible at phone widths', (
    tester,
  ) async {
    for (final width in [320.0, 360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const MaterialApp(home: AddProductScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(6));
      expect(tester.takeException(), isNull, reason: 'Product form at $width');

      final refreshBus = RefreshBus();
      await tester.pumpWidget(
        MaterialApp(home: ExpensesScreen(refreshBus: refreshBus)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(tester.takeException(), isNull, reason: 'Expense form at $width');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      refreshBus.dispose();
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
    'wider layout uses the rail and larger text remains layout-safe',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.physicalSize = const Size(900, 1000);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const RetailFlowApp());
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
      for (final label in const [
        'Home',
        'Inventory',
        'Sales',
        'Expenses',
        'Assistant',
        'Analytics',
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$label at larger text');
      }

      tester.view.physicalSize = const Size(320, 900);
      await tester.pumpWidget(
        const RetailFlowApp(key: ValueKey('scaled-phone')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Scaled phone Home');
      for (final label in const [
        'Home',
        'Inventory',
        'Sales',
        'Expenses',
        'Assistant',
        'Analytics',
      ]) {
        await tester.tap(find.byKey(ValueKey('nav-$label')));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$label at 320 px with larger text',
        );
      }

      await tester.pumpWidget(const MaterialApp(home: AddProductScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(6));
      expect(tester.takeException(), isNull, reason: 'Scaled product form');

      final refreshBus = RefreshBus();
      await tester.pumpWidget(
        MaterialApp(home: ExpensesScreen(refreshBus: refreshBus)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(tester.takeException(), isNull, reason: 'Scaled expense form');
      await tester.pumpWidget(const SizedBox.shrink());
      refreshBus.dispose();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets('product form shows validation errors before submitting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const MaterialApp(home: AddProductScreen()));
    await tester.pump();

    final saveButton = find.widgetWithText(ElevatedButton, 'Add Product');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Please enter product name'), findsOneWidget);
    expect(find.text('Please enter category'), findsOneWidget);
    expect(find.text('Please enter selling price'), findsOneWidget);
    expect(find.text('Please enter purchase price'), findsOneWidget);
    expect(find.text('Please enter stock quantity'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Green Tea');
    await tester.enterText(fields.at(1), 'Grocery');
    await tester.enterText(fields.at(2), '4.25');
    await tester.enterText(fields.at(3), '2.00');
    await tester.enterText(fields.at(4), '6');
    await tester.enterText(fields.at(5), '2');
    await tester.tap(saveButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Product added successfully!'), findsOneWidget);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('expense form validates description and amount', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    final refreshBus = RefreshBus();
    await tester.pumpWidget(
      MaterialApp(home: ExpensesScreen(refreshBus: refreshBus)),
    );
    await tester.pump();
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(find.text('Enter a description'), findsOneWidget);
    expect(find.text('Enter an amount greater than 0'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Shop supplies');
    await tester.enterText(find.byType(TextFormField).at(1), '12.50');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Expense added'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    refreshBus.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('sale submission records a transaction and refreshes stock', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-Sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add one'));
    await tester.pump();
    await tester.tap(find.text('Complete sale'));
    await tester.pumpAndSettle();

    expect(find.text('Sale recorded · ₹4.25'), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Sale #9'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('assistant answers with live low-stock data', (tester) async {
    expect((await ApiService.getLowStockProducts()).single.stock, 1);
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-Assistant')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Which products are low in stock?'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Green Tea: 1 left'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('assistant reports backend failures without inventing values', (
    tester,
  ) async {
    ApiService.setClientForTesting(
      MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'Business records unavailable'}),
          503,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-Assistant')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'What is my revenue?');
    await tester.pump();
    await tester.tap(find.byTooltip('Send question'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('I could not reach the store records'),
      findsOneWidget,
    );
    expect(find.textContaining('₹0.00'), findsNothing);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('inventory edit action opens a populated product form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-Inventory')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit product'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Product'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Save Changes'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(4), '8');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Product updated successfully!'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
    'inventory stock states and filter chips remain safe at 320px and 1.5x text',
    (tester) async {
      ApiService.setClientForTesting(
        MockClient((request) async {
          dynamic data;
          if (request.url.path == '/products/') {
            data = [
              {
                'id': 1,
                'name': 'Premium Organic Himalayan Green Tea Tin',
                'category': 'Beverages & Specialty Grocery',
                'price': '12450.50',
                'cost_price': '8200.00',
                'stock': 0,
                'low_stock_limit': 3,
              },
              {
                'id': 2,
                'name': 'Cold Brew Concentrate',
                'category': 'Beverages',
                'price': '299.00',
                'cost_price': '180.00',
                'stock': 2,
                'low_stock_limit': 4,
              },
              {
                'id': 3,
                'name': 'Oat Biscuits',
                'category': 'Snacks',
                'price': '85.00',
                'cost_price': '50.00',
                'stock': 18,
                'low_stock_limit': 5,
              },
            ];
          } else if (request.url.path == '/reports/dashboard') {
            data = {
              'today_revenue': '24.50',
              'today_orders': 3,
              'total_products': 3,
              'low_stock_products': 2,
            };
          } else if (request.url.path == '/reports/top-products') {
            data = [];
          } else {
            data = [];
          }
          return http.Response(
            jsonEncode(data),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(const RetailFlowApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Home at 320px 1.5x');

      await tester.tap(find.byKey(const ValueKey('nav-Inventory')));
      await tester.pumpAndSettle();
      expect(find.text('All · 3'), findsOneWidget);
      expect(find.text('Low stock · 2'), findsOneWidget);
      expect(find.textContaining('Out of stock'), findsWidgets);
      expect(find.textContaining('Low stock'), findsWidgets);
      expect(tester.takeException(), isNull, reason: 'Inventory 320px 1.5x');

      final inventoryScrollable = find
          .descendant(
            of: find.byType(InventoryScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.tap(find.text('Low stock · 2'));
      await tester.pumpAndSettle();
      expect(find.text('Oat Biscuits'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Cold Brew Concentrate'),
        200,
        scrollable: inventoryScrollable,
      );
      expect(find.text('Cold Brew Concentrate'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Filtered Inventory');

      await tester.scrollUntilVisible(
        find.text('All · 3'),
        -200,
        scrollable: inventoryScrollable,
      );
      await tester.tap(find.text('All · 3'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Oat Biscuits'),
        200,
        scrollable: inventoryScrollable,
      );
      expect(find.text('Oat Biscuits'), findsOneWidget);
      expect(find.textContaining('In stock'), findsOneWidget);

      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets('sales disables out-of-stock items and shows line subtotal', (
    tester,
  ) async {
    ApiService.setClientForTesting(
      MockClient((request) async {
        dynamic data;
        if (request.url.path == '/products/') {
          data = [
            {
              'id': 11,
              'name': 'Espresso Beans',
              'category': 'Coffee',
              'price': '450.00',
              'cost_price': '280.00',
              'stock': 3,
              'low_stock_limit': 2,
            },
            {
              'id': 12,
              'name': 'Ceramic Mug',
              'category': 'Homeware',
              'price': '300.00',
              'cost_price': '150.00',
              'stock': 0,
              'low_stock_limit': 2,
            },
          ];
        } else if (request.url.path == '/reports/dashboard') {
          data = {
            'today_revenue': '450.00',
            'today_orders': 1,
            'total_products': 2,
            'low_stock_products': 1,
          };
        } else if (request.url.path == '/reports/top-products') {
          data = [];
        } else {
          data = [];
        }
        return http.Response(
          jsonEncode(data),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-Sales')));
    await tester.pumpAndSettle();

    final addButtons = find.byTooltip('Add one');
    expect(addButtons, findsNWidgets(2));
    // Out-of-stock item's add button should be disabled.
    final outOfStockButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.add_rounded).at(1),
    );
    expect(outOfStockButton.onPressed, isNull);
    await tester.tap(find.text('Ceramic Mug'));
    await tester.pumpAndSettle();
    expect(find.text('0 items selected'), findsOneWidget);

    await tester.tap(addButtons.first);
    await tester.pumpAndSettle();
    await tester.tap(addButtons.first);
    await tester.pumpAndSettle();
    expect(find.text('2 items selected'), findsOneWidget);
    expect(find.text('Subtotal  ₹900.00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('expenses empty state keeps summary header and scope visible', (
    tester,
  ) async {
    ApiService.setClientForTesting(
      MockClient(
        (_) async => http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    final refreshBus = RefreshBus();
    await tester.pumpWidget(
      MaterialApp(home: ExpensesScreen(refreshBus: refreshBus)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Store spending'), findsOneWidget);
    expect(find.text('Up to 100 most recent'), findsOneWidget);
    expect(find.text('0 loaded entries'), findsOneWidget);
    expect(find.text('No expenses recorded'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    refreshBus.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('sales supports card tap, clear cart, and view history action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const RetailFlowApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-Sales')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Green Tea'));
    await tester.pumpAndSettle();
    expect(find.text('1 items selected'), findsOneWidget);
    expect(find.text('Clear cart'), findsOneWidget);

    await tester.tap(find.text('Clear cart'));
    await tester.pumpAndSettle();
    expect(find.text('0 items selected'), findsOneWidget);
    expect(find.text('Clear cart'), findsNothing);

    await tester.tap(find.text('Green Tea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete sale'));
    await tester.pumpAndSettle();
    expect(find.text('Sale recorded · ₹4.25'), findsOneWidget);
    expect(find.text('View history'), findsOneWidget);

    await tester.tap(find.text('View history'));
    await tester.pumpAndSettle();
    expect(find.text('Sale #9'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
    'inventory filter empty state resets cleanly and card tap edits',
    (tester) async {
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const RetailFlowApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-Inventory')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'NoSuchItem');
      await tester.pumpAndSettle();
      expect(find.text('No matching products'), findsOneWidget);
      expect(find.text('Showing 0 of 1'), findsOneWidget);

      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Green Tea'), findsOneWidget);

      await tester.tap(find.text('Green Tea'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Product'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'assistant disables empty send, retries after error, and confirms clear',
    (tester) async {
      var callCount = 0;
      ApiService.setClientForTesting(
        MockClient((request) async {
          if (request.url.path == '/assistant/query') {
            callCount++;
            if (callCount == 1) {
              return http.Response(
                jsonEncode({'detail': 'Temporary outage'}),
                503,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'answer': 'Green Tea has 6 units in stock.',
                'intent': 'inventory',
                'data_source': 'postgresql',
                'mode': 'gemini',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode(
              request.url.path == '/reports/dashboard'
                  ? {
                      'today_revenue': '24.50',
                      'today_orders': 3,
                      'total_products': 1,
                      'low_stock_products': 1,
                    }
                  : [],
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const RetailFlowApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-Assistant')));
      await tester.pumpAndSettle();

      final emptySend = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.send_rounded),
      );
      expect(emptySend.onPressed, isNull);

      await tester.enterText(find.byType(TextField).last, 'Check Green Tea');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send question'));
      await tester.pumpAndSettle();

      expect(find.text('Connection issue'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Green Tea has 6 units in stock.'), findsOneWidget);
      expect(find.text('Gemini · database tools'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear conversation'));
      await tester.pumpAndSettle();
      expect(find.text('Clear conversation?'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Retail insights, on demand'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'analytics displays inventory health, profit breakdown, and fits across widths and text scales',
    (tester) async {
      ApiService.setClientForTesting(
        MockClient((request) async {
          dynamic data;
          if (request.url.path == '/reports/dashboard') {
            data = {
              'today_revenue': '1250.00',
              'today_orders': 6,
              'total_products': 4,
              'low_stock_products': 2,
            };
          } else if (request.url.path == '/reports/profit') {
            data = {
              'revenue': '1250.00',
              'cost_of_goods_sold': '900.00',
              'gross_profit': '350.00',
              'expenses': '420.00',
              'estimated_net_profit': '-70.00',
            };
          } else if (request.url.path == '/reports/top-products') {
            data = [
              {'product': 'Specialty Green Tea', 'units_sold': 14},
              {'product': 'Artisan Coffee Beans', 'units_sold': 9},
            ];
          } else if (request.url.path == '/products/') {
            data = [
              {
                'id': 1,
                'name': 'Green Tea',
                'category': 'Tea',
                'price': '200.00',
                'cost_price': '100.00',
                'stock': 20,
                'low_stock_limit': 5,
              },
              {
                'id': 2,
                'name': 'Coffee Beans',
                'category': 'Coffee',
                'price': '400.00',
                'cost_price': '250.00',
                'stock': 12,
                'low_stock_limit': 5,
              },
              {
                'id': 3,
                'name': 'Matcha Tin',
                'category': 'Tea',
                'price': '500.00',
                'cost_price': '350.00',
                'stock': 3,
                'low_stock_limit': 5,
              },
              {
                'id': 4,
                'name': 'Ceramic Infuser',
                'category': 'Home',
                'price': '300.00',
                'cost_price': '150.00',
                'stock': 0,
                'low_stock_limit': 2,
              },
            ];
          } else {
            data = [];
          }
          return http.Response(
            jsonEncode(data),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      for (final config in const [
        (width: 320.0, scale: 1.5),
        (width: 360.0, scale: 1.0),
        (width: 393.0, scale: 1.3),
        (width: 430.0, scale: 1.0),
        (width: 900.0, scale: 1.3),
      ]) {
        tester.platformDispatcher.textScaleFactorTestValue = config.scale;
        tester.view.physicalSize = Size(config.width, 1000);
        tester.view.devicePixelRatio = 1;

        await tester.pumpWidget(
          RetailFlowApp(
            key: ValueKey('analytics-${config.width}-${config.scale}'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          config.width >= 760
              ? find.descendant(
                  of: find.byType(NavigationRail),
                  matching: find.text('Analytics'),
                )
              : find.byKey(const ValueKey('nav-Analytics')),
        );
        await tester.pumpAndSettle();

        final reportsScrollable = find
            .descendant(
              of: find.byType(ReportsScreen),
              matching: find.byType(Scrollable),
            )
            .first;

        expect(find.text("TODAY'S REVENUE"), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('Net loss'),
          200,
          scrollable: reportsScrollable,
        );
        expect(find.text('Net loss'), findsOneWidget);
        final netLoss = tester.widget<Text>(find.text('₹-70.00'));
        expect(netLoss.style?.color, const Color(0xFFB42318));
        expect(find.byIcon(Icons.trending_down_rounded), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Ranked by total units sold'),
          200,
          scrollable: reportsScrollable,
        );
        expect(find.text('Ranked by total units sold'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Inventory health'),
          200,
          scrollable: reportsScrollable,
        );
        expect(find.text('Inventory health'), findsOneWidget);
        expect(find.text('4 SKUs'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Analytics at ${config.width}px @ ${config.scale}x',
        );
      }

      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
