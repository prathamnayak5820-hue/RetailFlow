# RetailFlow UI Implementation Plan

This plan compares each recommendation in `UI_REVIEW.md` with the current Flutter implementation. It is limited to presentation and usability changes; it keeps the existing backend, API client, navigation destinations, and working screen actions.

## Five recommendations ranked by priority

### 1. Strengthen the dashboard’s first-screen hierarchy

- **Current state:** `HomeScreen` already loads live dashboard, product, and top-product data; its KPI cards adapt from two columns to four. The screen then stacks quick actions, stock review, and best sellers, so the primary “New sale” action competes with four equally weighted metrics.
- **Essential change:** Make today’s revenue the lead card, group orders/products/low-stock as secondary metrics, and place the existing New sale action immediately after the summary. Tighten vertical gaps without removing stock or seller sections.
- **Files:** `frontend/lib/screens/home_screen.dart`
- **Presentation value:** High. The first screen communicates the business state and offers the main demo action without an early scroll.

### 2. Add an actual-data chart to Analytics

- **Current state:** `ReportsScreen` shows KPI cards, a profit breakdown, and a ranked best-seller list. There is currently no chart.
- **Essential change:** Convert the existing `getTopProducts()` values into a simple horizontal bar comparison of units sold. Keep the current profit and KPI data, empty state, and “Today” context. Do not add a time-series chart unless a real time-series endpoint exists.
- **Files:** `frontend/lib/screens/reports_screen.dart`
- **Presentation value:** High. The visual comparison makes Analytics look like an analytics screen while using only returned backend values.

### 3. Improve scanability of Inventory and Sales cards

- **Current state:** Inventory already has search, a low-stock filter, product actions, and low-stock indicators. Sales already has a New sale/History switch, a sticky sale total, stock-limited quantity buttons, and submission progress. Its fixed-width quantity control can compete with product text on narrow screens.
- **Essential change:** Give product names, price/category, and stock distinct visual roles. Show low stock with an amber text status as well as an icon. Reduce the sale stepper footprint while preserving selected quantities, available-stock display, the sticky total, and the existing submit flow.
- **Files:** `frontend/lib/screens/inventory_screen.dart`; `frontend/lib/screens/sales_screen.dart`
- **Presentation value:** High. These are the most task-heavy screens and benefit directly from faster scanning and clearer stock status.

### 4. Clarify Expenses and Assistant response presentation

- **Current state:** Expenses has a prominent summary card, but its total is for the most recent 100 loaded entries; that scope is currently in small text. The assistant has suggested prompts, chat bubbles, loading feedback, and a Gemini/fallback label.
- **Essential change:** Make the expense scope/period readable beside the amount. Style the assistant source label as a compact chip, keep suggested prompts secondary, and improve spacing for longer responses without changing the request or response handling.
- **Files:** `frontend/lib/screens/expenses_screen.dart`; `frontend/lib/screens/ai_assistant_screen.dart`
- **Presentation value:** Medium-high. This avoids confusion about what the expense figure represents and makes assistant output easier to present.

### 5. Unify the visual system and check narrow-screen navigation

- **Current state:** `main.dart` establishes the `#172554` navy and shared card/input themes. The product form uses `#1B2858` and a slightly different background. Most text styles are screen-local. Mobile navigation has six always-labeled destinations; wider layouts use a navigation rail.
- **Essential change:** Reuse `#172554`, the app background, and consistent text/spacing roles across screens. Keep semantic metric colors. Check the six destinations at 320 px and larger text scales; prefer shorter labels or careful spacing while keeping the same destination order and behavior.
- **Files:** `frontend/lib/main.dart`; `frontend/lib/screens/add_product_screen.dart`; `frontend/lib/navigation/main_navigation.dart`
- **Presentation value:** Medium-high. Small inconsistencies become obvious in a multi-screen demonstration, and narrow navigation can become crowded.

## Essential improvements for the final presentation

1. Put live revenue and **New sale** clearly above the fold on Home.
2. Add a real top-sellers bar comparison to Analytics using the existing API response.
3. Make stock and low-stock status immediately readable in Inventory and Sales.
4. Clearly identify the scope of the Expenses total.
5. Keep the navy shade consistent and verify the six-tab navigation and long values at narrow phone widths.

These changes are sufficient for a polished demo without introducing complex animations, new backend endpoints, sample statistics, or a new navigation architecture.

## API and functionality risks

- **Dashboard:** Preserve the current `ApiService.getDashboard()`, `getProducts()`, and `getTopProducts()` calls and the `RefreshBus` listener. Reorder presentation only; retain current loading, error, and empty states.
- **Analytics chart:** Use only `getTopProducts()` values (`product`, `units_sold`). Handle an empty list, zero values, long names, and ties. Do not imply a date trend because no trend data is returned.
- **Inventory and Sales:** Keep `_edit`, `_delete`, `updateQuantity`, `completeSale`, and their callbacks intact. Do not loosen the stock limit, change the sale payload, or replace the backend-returned sale total.
- **Expenses and Assistant:** Keep the existing API calls and mutation/refresh behavior. Make the recent-100 scope more visible; do not relabel it as lifetime spend.
- **Navigation:** `HomeScreen` navigates with numeric destination indexes, and widget tests use destination keys. Keep the current order unless all index mappings and tests are updated together.
- **Theme:** Changing shared styles can alter contrast or text wrapping. Keep semantic metric colors and verify buttons, chips, navigation indicators, and text at accessibility text scales.
- **Dependencies:** A basic horizontal bar visualization can be built with existing Flutter layout primitives; no chart package is required for this plan.

## Suggested implementation order

1. Establish the shared navy, background, text, and spacing tokens in `main.dart`; align the product form with them.
2. Refine Home hierarchy using the existing live dashboard data and actions.
3. Improve Inventory and Sales card layouts, then check narrow widths and long product names.
4. Add the top-sellers horizontal bar visualization to Analytics using only the current API data.
5. Clarify the Expenses scope and polish Assistant source/long-answer presentation.
6. Review bottom navigation, text scaling, and screen widths; update widget tests for visual behavior without changing API contracts.
