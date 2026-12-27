# RetailFlow Quality Review

## Scope and method

This is a source-level review of the current Flutter app, FastAPI routes, SQLAlchemy models, and Android configuration. No application files were changed. The conclusions below distinguish confirmed code-path risks from areas where the current implementation is correct.

## Findings

### Q-01 — API endpoints have no authentication or authorization

- **File location:** `backend/app/main.py:35-39`; route modules under `backend/app/routes/`
- **Severity:** Critical
- **Problem:** Every product, sales, expenses, reports, and assistant route is registered without an auth dependency. Any client able to reach the API can read business totals, create transactions, change stock, or delete records. The assistant can also expose business data to unauthenticated callers.
- **Recommended correction:** Require authenticated users for all business routes and authorize mutations by role. If multiple stores or users are expected, scope every query and mutation to a tenant/store ID. CORS is not an access-control substitute.

### Q-02 — Retried create requests can duplicate sales and expenses

- **File location:** `backend/app/routes/sales.py:34-100`; `backend/app/routes/expenses.py:21-32`; `frontend/lib/services/api_service.dart:143-155,203-216`; `frontend/lib/screens/sales_screen.dart:72-97`
- **Severity:** High
- **Problem:** The backend rejects duplicate product IDs within one sale payload, locks product rows, and commits sale, sale items, and stock changes together. Those protections do not make a request idempotent. If the backend commits but the response is lost or the Flutter 15-second request timeout fires, retrying the same sale creates another `Sale` and subtracts stock again. Expense creation has the same replay risk. The UI re-enables the submit action after a request error, so the user can unknowingly replay a committed operation.
- **Recommended correction:** Add an idempotency key to create operations and persist it with a uniqueness constraint and the original response. The client must reuse the same key when retrying the same user action. Keep the current transaction and stock-locking logic.

### Q-03 — Android API URL depends on one private LAN address

- **File location:** `frontend/lib/services/api_service.dart:16-28`; `frontend/lib/services/product_service.dart:5-6`
- **Severity:** High
- **Problem:** `API_BASE_URL` can override the URL, but the Android default is `http://192.168.1.16:8000`. That address only works when it is the reachable host address on the device’s network. The Android emulator normally reaches the host through `10.0.2.2`; a physical device needs the host’s current LAN address. Other platforms default to loopback. The unused `ProductService` also hardcodes the LAN address separately, so it would bypass the shared override if reused.
- **Recommended correction:** Make the API base URL an explicit per-build setting and validate it at startup. Use the emulator host alias for emulator builds and the reachable HTTPS service URL for production. Remove or route the unused service through the shared API client.

### Q-04 — Android permits cleartext traffic for the whole app

- **File location:** `frontend/android/app/src/main/AndroidManifest.xml:7`; default HTTP URLs in `frontend/lib/services/api_service.dart:20-28`
- **Severity:** High for release builds
- **Problem:** `android:usesCleartextTraffic="true"` allows unencrypted HTTP for the application, and the configured API URLs use HTTP. Business records and write requests can be observed or changed by an attacker on the network.
- **Recommended correction:** Serve the production API over HTTPS and disable cleartext traffic in release. If local HTTP is needed for development, scope that allowance to debug builds or a narrowly scoped network-security configuration.

### Q-05 — Release builds use the debug signing key and template package ID

- **File location:** `frontend/android/app/build.gradle.kts:17-20,32-37`
- **Severity:** High before distribution
- **Problem:** The release build is explicitly signed with the debug key and retains `applicationId = "com.example.frontend"`. Debug signing is not a production release identity and makes secure, stable app updates and ownership difficult. The template ID can also collide with or misidentify the published app.
- **Recommended correction:** Assign RetailFlow a unique application ID and configure a protected release signing key through local/CI secrets. Keep debug signing only for debug builds.

### Q-06 — “Today” analytics use UTC rather than a store timezone

- **File location:** `backend/app/routes/reports.py:14-18,21-48,51-89`; `backend/app/routes/assistant.py` uses `today_range()`
- **Severity:** Medium
- **Problem:** Daily dashboard and profit ranges are based on the UTC calendar day. A store outside UTC can see sales and expenses near local midnight attributed to the previous or next business day. The Flutter app displays these as “Today” without showing a timezone.
- **Recommended correction:** Store an explicit business timezone and derive local day boundaries in that timezone, then convert the boundaries to UTC for database filtering. Keep timestamps stored in UTC.

### Q-07 — Gemini tools do not accept a requested reporting period

- **File location:** `backend/app/services/business_tools.py:11-50`; `backend/app/routes/assistant.py:75-146,230-255`
- **Severity:** Medium
- **Problem:** The read-only tools have no period arguments and call deterministic questions that return all-time totals. The deterministic route separately recognizes “today” and can return today-only values. A date-specific question can therefore give Gemini all-time tool results while the verified answer is for today. The numeric guard checks numbers only; it does not verify the model’s date wording or named products, so conflicting prose can precede the verified answer.
- **Recommended correction:** Give the fixed tools a validated period enum (for example, `today` or `all_time`) and use the same period for deterministic and model tool results. Validate generated dates and product names against returned records, or constrain Gemini’s generated portion to non-factual framing and render all facts from verified data.

### Q-08 — Deterministic intent gating still blocks some natural-language questions

- **File location:** `backend/app/routes/assistant.py:49-210,232-240`
- **Severity:** Medium
- **Problem:** `query_assistant` does not call Gemini when the deterministic phrase matcher returns `unsupported`. Common performance wording was added, but other equivalent questions (for example, “How did the shop do this month?”) can still be rejected before Gemini interprets them. Time-range questions also have no matching period support today.
- **Recommended correction:** Separate “is this about supported store data?” from exact answer intent matching. Send in-domain natural-language questions to Gemini with only the fixed business tools, and keep the deterministic response for missing-key/provider fallback. Add explicit period handling before claiming period-specific support.

### Q-09 — Database constraints do not protect all financial values

- **File location:** `backend/app/models.py:33-38,58-77,80-90`; request-level validation in `backend/app/schemas.py:57-94`
- **Severity:** Medium
- **Problem:** Pydantic rejects non-positive API expense amounts and validates sale quantities, but the database has no checks for `Expense.amount`, `Sale.total_amount`, or `SaleItem.unit_price`/`unit_cost`. A direct SQL import or a future write path can persist negative financial values and distort revenue or profit reports. Model constraints currently cover product values and positive sale-item quantity only.
- **Recommended correction:** Add database `CHECK` constraints for non-negative totals/prices/costs and positive expense amounts, alongside the existing request validation. Apply them through a migration and check for invalid existing rows first.

### Q-10 — `create_all()` is being used instead of schema migrations

- **File location:** `backend/app/main.py:14-17`
- **Severity:** Medium for an existing PostgreSQL deployment
- **Problem:** `Base.metadata.create_all()` creates missing tables but does not safely migrate existing tables when columns, constraints, or indexes change. A deployed database can remain out of sync with the SQLAlchemy models without startup reporting a migration problem.
- **Recommended correction:** Add versioned Alembic migrations and run them as a controlled release step. Keep startup focused on app initialization and health checks.

### Q-11 — Wildcard CORS is enabled for the business API

- **File location:** `backend/app/main.py:27-32`
- **Severity:** Medium
- **Problem:** The middleware allows every origin, method, and header. Credentials are disabled, but any website can still make cross-origin requests to these unauthenticated endpoints and read responses. This broadens browser access without providing useful protection.
- **Recommended correction:** Set the allowed origins to the deployed RetailFlow web origins and restrict methods and headers to those the app uses. Continue to enforce authentication independently.

### Q-12 — Flutter pull-to-refresh completes before its API request

- **File location:** `frontend/lib/screens/home_screen.dart:45-55,124`; `frontend/lib/screens/inventory_screen.dart:43-47,142`; `frontend/lib/screens/reports_screen.dart:37-47,79`; `frontend/lib/screens/expenses_screen.dart:37-41,169`; `frontend/lib/screens/sales_screen.dart:48-51,292`
- **Severity:** Low
- **Problem:** Each refresh callback invokes a `void` method that replaces a `FutureBuilder` future, then returns immediately. `RefreshIndicator` stops spinning before the network request completes, so the loading feedback does not reflect the actual refresh.
- **Recommended correction:** Make refresh methods return and await the relevant future, then pass that future directly to `onRefresh`. Preserve the current `FutureBuilder` error and empty states.

### Q-13 — UI displays raw exception and response text

- **File location:** `frontend/lib/services/api_service.dart:35-50`; `frontend/lib/screens/sales_screen.dart:92-97,145-149,280-285`; `frontend/lib/screens/inventory_screen.dart:128`; `frontend/lib/screens/expenses_screen.dart:148-153,73-77`; `frontend/lib/screens/reports_screen.dart:74`
- **Severity:** Low to Medium
- **Problem:** Non-JSON error bodies are passed through by `_handleResponse`, and screens render `error.toString()` directly. Proxy HTML, framework details, internal hostnames, or implementation messages can appear to end users. Network exceptions also produce inconsistent text between screens.
- **Recommended correction:** Map known HTTP/network failures to short user-facing messages and log diagnostic details separately on the backend. Avoid rendering raw response bodies or exception objects in production UI.

### Q-14 — Expense screen total covers only the first 100 records

- **File location:** `backend/app/routes/expenses.py:34-47`; `frontend/lib/services/api_service.dart:191-200`; `frontend/lib/screens/expenses_screen.dart:155-160,203-209`
- **Severity:** Low (scope is labelled)
- **Problem:** The expense screen sums the default first 100 recent expenses, not lifetime spending. The UI does label it “Recent total · up to 100 entries,” so the displayed figure is scoped rather than a wrong lifetime total. The screen has no pagination to inspect older records, though the API supports offset/limit.
- **Recommended correction:** Keep the recent-total label if that is intentional; otherwise add a server-side aggregate endpoint for lifetime/period totals and pagination for the list.

### Q-15 — Every navigation destination loads data at application startup

- **File location:** `frontend/lib/navigation/main_navigation.dart:22-29,109-111`; each data screen’s `initState()`
- **Severity:** Low
- **Problem:** `IndexedStack` keeps all six screens mounted. Their `initState()` methods issue requests even when the screen is not selected. Home and Analytics both request dashboard and top-products data, so startup creates redundant calls and each store change refreshes hidden screens too.
- **Recommended correction:** Load screen data on first selection and refresh it when its screen becomes active, or share a small cached repository/state layer for common dashboard data.

### Q-16 — Product API configuration has a stale second implementation

- **File location:** `frontend/lib/services/product_service.dart:1-35`; shared API client in `frontend/lib/services/api_service.dart:8-51`
- **Severity:** Low
- **Problem:** `ProductService` hardcodes its own base URL and throws the full HTTP response body. Current screen code uses `ApiService`, so this is not an active request-path failure today, but future code can silently bypass the build-time URL and common error handling.
- **Recommended correction:** Remove the unused service or delegate it to `ApiService`; maintain one URL and error policy.

### Q-17 — Flutter’s assistant request timeout is shorter than the backend AI request budget

- **File location:** `frontend/lib/services/api_service.dart:303-314`; `backend/app/services/gemini_service.py:68-116`
- **Severity:** Medium
- **Problem:** Flutter times out assistant calls after 20 seconds. The backend allows 60 seconds per Gemini request and automatic function calling can make multiple remote calls. The backend can therefore finish and return a valid response after Flutter has already reported a network failure. This is a read-only request, so it does not duplicate writes, but it makes the assistant look unreliable and can encourage unnecessary retries.
- **Recommended correction:** Align the client timeout with the complete backend request budget, or return an asynchronous job/progress response for multi-call AI requests. Keep the deterministic fallback for actual provider failures.

### Q-18 — Product form uses a different navy shade from the app theme

- **File location:** `frontend/lib/main.dart:12-20`; `frontend/lib/screens/add_product_screen.dart:42`
- **Severity:** Low
- **Problem:** The app-wide seed color is `#172554`, while the product form uses `#1B2858`. The mismatch is small but visible in the AppBar and form action compared with the rest of the app.
- **Recommended correction:** Use the app theme color token consistently instead of a screen-local shade.

## Areas that checked out

- **Sales and stock transaction:** `create_sale` rejects duplicate product IDs within one payload, locks product rows in stable order, checks available stock, creates the sale and item snapshots, decrements stock, and commits in one transaction. Failure paths roll back. The database also checks `Product.stock >= 0` and `SaleItem.quantity > 0`.
- **Revenue and profit arithmetic:** Sale totals are calculated server-side using `Decimal`. Revenue snapshots and the sale total are written from the same product prices. Profit uses item price less item cost and recorded expenses; the reports endpoint explicitly returns today’s estimated net profit. No arithmetic error was found in these write/read paths.
- **Relationships:** `Sale` owns `SaleItem` rows with delete-orphan cascade; `SaleItem` references `Sale` and `Product`; product deletion is rejected when sales history exists. These relationships preserve historical price/cost snapshots.
- **Validation:** Product and expense request schemas trim required text and validate positive/non-negative amounts; the product form validates numeric and integer inputs; the sale form caps selected quantities to the last loaded stock value. The backend remains authoritative for stock checks.
- **Dashboard values:** Dashboard figures are queried from PostgreSQL; no hardcoded business statistics were found. Dashboard revenue, product count, orders, and low-stock count are computed by `reports.dashboard`.

## Review limitations

This review is based on source inspection and existing test files. No app code was changed, no test suite was run, and no Android build was produced as part of this review.
