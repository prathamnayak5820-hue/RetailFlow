# RetailFlow Project Audit

**Scope:** Read-only review of the project files. The actual Flutter app is in `frontend/`; the repository also contains a vendored Flutter SDK under `flutter/`, which is tooling rather than RetailFlow application code. No code or configuration was changed during the inspection. No runtime tests or live database/API checks were run.

## Existing architecture

- **Backend:** FastAPI application in `backend/app/main.py`; synchronous SQLAlchemy ORM and PostgreSQL engine/session setup in `database.py`; Pydantic request/response schemas; route modules for products, sales, expenses, and reports. Tables are created on application startup with `Base.metadata.create_all()`.
- **Frontend:** Flutter app in `frontend/lib/`. `MainNavigation` hosts Home, Sales, AI Assistant, and Dashboard/Reports. `ApiService` uses `package:http` and JSON to call the backend. Product data is decoded into a small `Product` model.
- **Database:** ORM models are the active schema definition. `database/schema.sql` is present but empty. There are no migration files in the inspected backend tree.
- **Android:** Standard Flutter Android wrapper under `frontend/android`, Kotlin DSL Gradle files, Java/Kotlin target 17, Internet permission, and app-specific manifest.

## Backend API endpoints

| Method | Path | Behavior |
| --- | --- | --- |
| GET | `/` | Welcome/status response |
| GET | `/health` | Health response; does not check database connectivity |
| POST | `/products/` | Validate and create a product; returns product |
| GET | `/products/` | List products, optional case-insensitive `search` against product name |
| GET | `/products/low-stock` | List products at or below their low-stock limit |
| GET | `/products/{product_id}` | Fetch one product or 404 |
| DELETE | `/products/{product_id}` | Delete product or 404 |
| POST | `/sales/` | Create a sale, validate stock, decrement stock, save sale items, return total |
| GET | `/sales/` | Return latest 100 sale headers |
| POST | `/expenses/` | Create an expense |
| GET | `/expenses/` | Return latest 100 expenses |
| GET | `/reports/dashboard` | Today's revenue/orders and product/low-stock counts |
| GET | `/reports/profit` | Today's revenue, cost, gross profit, expenses, estimated net profit |
| GET | `/reports/top-products` | Top five products by all-time units sold |

## Database models and relationships

- **Product (`products`):** `id`, `name`, `category`, `price`, `cost_price`, `stock`, `low_stock_limit`. Nonnegative checks exist for prices, stock, and limit. Product has a one-to-many ORM relationship to `SaleItem`.
- **Sale (`sales`):** `id`, `created_at`, `total_amount`. Sale has a one-to-many relationship to `SaleItem`, with delete-orphan cascade.
- **SaleItem (`sale_items`):** `id`, `sale_id`, `product_id`, `quantity`, `unit_price`, `unit_cost`. Foreign keys link to Sale and Product; sale FK declares `ON DELETE CASCADE`; quantity must be positive. Historical unit price/cost are stored on each line.
- **Expense (`expenses`):** `id`, `description`, `amount`, `created_at`. No explicit relationship to other models.

There is no customer, user, payment, or inventory movement model. Those are not implemented in the inspected code.

## Implemented Flutter screens

- **Home:** Fetches and displays inventory, local product/low-stock counts, add-product and sale shortcuts, and delete action. Has refresh and request error UI.
- **Add Product:** Form validation and POST through `ApiService`; shows saving state and success/failure snackbar.
- **Sales:** Loads products, selects quantities up to currently loaded stock, calculates a display total, and submits sale through `ApiService`; refreshes inventory after success.
- **Reports & Analytics:** Fetches dashboard, profit, and top-products endpoints concurrently; displays today's metrics and all-time top products.
- **AI Assistant:** UI and suggested prompts only. Sending a prompt shows a snackbar that integration is a future step; it does not call an AI or backend endpoint.

## API integration review

- Product listing/create/delete, sale create, dashboard, profit, and top-products calls are integrated through `ApiService`.
- The Flutter UI does not call `/health`, `GET /sales/`, or either expense endpoint. There is no expense screen or sale-history screen in navigation.
- `ProductService` duplicates product creation with a fixed host and is unused by the inspected screens. The active add-product flow correctly calls `ApiService` instead.
- API base URLs are hard-coded: web and non-Android use `127.0.0.1`; Android uses `192.168.1.16`. This is environment-specific. On Android, `127.0.0.1` would refer to the device itself; the private LAN address can change and is inaccessible outside that network.
- The product search query is supported by the backend but not exposed in the inspected UI.
- HTTP calls generally have no timeout except product create; response errors include raw response body, and JSON parse failures are not normalized.

## Working functionality evidenced in code

- Product create/list/get/delete routes and basic schema validation.
- Sale creation validates duplicate product IDs, checks stock, locks product rows during processing, saves sale lines with price/cost snapshots, and reduces stock in the transaction.
- Today's dashboard/profit aggregation and all-time top-product aggregation.
- Flutter inventory display, product creation, stock-limited sale selection, and report views are wired to the corresponding backend APIs.
- Several screens show loading, retry, and/or request failure states. The home screen supports pull-to-refresh.

This is a source review, so “working” means implemented and connected in code; live operation was not verified.

## Incomplete functionality

- AI Assistant has no backend integration and does not answer prompts.
- Expenses can be created/listed by API but have no Flutter workflow.
- Sale history endpoint is not presented in Flutter; sale detail retrieval is not implemented.
- Product edit/update endpoint and UI are absent; current inventory action only deletes.
- No database migration workflow; startup `create_all()` creates missing tables but does not evolve existing schemas.
- No pagination/filtering for sales and expenses beyond fixed latest-100 caps; reports are fixed to today's range except top products, which is all-time.
- No visible authentication or user/session model.

## Bugs and operational risks

1. **Delete may fail for sold products:** `sale_items.product_id` has no `ON DELETE` action and its relationship has no delete cascade. Deleting a product referenced by a sale is likely rejected by PostgreSQL; the route does not translate that integrity error, so clients receive a server error.
2. **Dashboard refresh is asynchronous but not awaited:** `RefreshIndicator` callbacks call `refreshReports()` and return immediately, so the indicator can finish before requests complete. The same pattern appears in Home refresh. This is a UX issue, not necessarily a data correctness issue.
3. **Potential stale quantities after inventory refresh:** Sales quantity selections remain in memory when products are refreshed. If stock has fallen below a selected quantity, the existing selection can still be submitted; the backend correctly rejects it, but the user must recover manually.
4. **Date/time assumptions:** Models use timezone-aware columns but defaults are naive `datetime.utcnow`; report range is based on the server's local timezone. Deployment timezone and PostgreSQL conversion behavior should be made explicit to avoid day-boundary surprises.
5. **Amount precision mismatch:** Flutter uses `double` for prices/totals while the backend uses `Decimal`/numeric columns. Display totals may differ by rounding from server totals in edge cases.
6. **Errors are coarse:** Database errors outside sale creation are not caught/translated; client errors expose raw response bodies. Network timeouts are inconsistent. `testConnection()` catches all causes and returns only `false`.

## Security and Android findings

- **No authentication or authorization** on product, sales, expense, or reporting endpoints. Anyone who can reach the API can read and mutate store data.
- **CORS allows all origins** (`allow_origins=["*"]`, all methods/headers). This is marked development-only in source; it should be restricted for deployment.
- **Cleartext HTTP is enabled** in Android manifest and both configured mobile endpoints are plain HTTP. Credentials/data would be unencrypted on a network; currently there is no auth token, but business data and mutations remain exposed to network interception.
- **Backend host is hard-coded in Flutter**, including a private LAN IP. This harms portability and may route traffic to an unintended host; use environment/build configuration and HTTPS for deployed builds.
- **Android release signing uses the debug key**, and `applicationId`/namespace are template values `com.example.frontend`; release identity/signing are not ready for distribution.
- Internet permission is present. `usesCleartextTraffic="true"` is present. No Android network security config is present. `targetSdk` and `minSdk` inherit Flutter defaults rather than being pinned in the app Gradle file.
- The backend's `DATABASE_URL` is externalized through environment loading; no secret value was found in the inspected source. Keep deployment secrets out of source control.

## Critical missing features

- API authentication and authorization, plus HTTPS deployment configuration.
- Durable schema migration/versioning and a defined production database startup process.
- Product update and safe deletion behavior for products referenced by sales.
- Expense entry/view in Flutter and sale history/detail UI if those API capabilities are intended for users.
- AI backend/service integration or removal/clear labeling of the nonfunctional assistant entry.
- Configurable API host per build/runtime, production Android application ID, and release signing configuration.

## Recommended implementation order

1. Establish deployment security and connectivity: authenticated access, HTTPS, restrictive CORS, and configurable Flutter API base URL.
2. Introduce database migrations and verify timestamp/timezone conventions; preserve existing data during schema changes.
3. Resolve product deletion behavior for historical sales and add product editing with server-side validation.
4. Add client workflows for existing expense and sales-history APIs, with pagination/date filters where needed.
5. Standardize API error mapping, timeouts, retry/refresh behavior, and money representation.
6. Decide the AI Assistant scope and either connect it to a defined service/API or remove/disable the send interaction until available.
7. Prepare Android release identity/signing and confirm target SDK, cleartext policy, and release build configuration.

---

**Approval boundary:** This file records findings only. No implementation changes were made; code changes should wait for the user's approval.
