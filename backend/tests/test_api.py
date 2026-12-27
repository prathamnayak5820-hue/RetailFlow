import os
import unittest
from decimal import Decimal

# Configure the import-time application engine before importing the backend.
os.environ.setdefault("DATABASE_URL", "sqlite://")
# Prevent a developer's local Gemini key from triggering real API calls in the
# deterministic backend test suite. Live Gemini checks are run separately.
os.environ["GEMINI_API_KEY"] = ""

from fastapi import HTTPException
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import models
from app.database import Base, get_db
from app.main import app
from app.routes import assistant, expenses, products, reports, sales
from app.schemas import AssistantQuestion, ExpenseCreate, ExpenseUpdate, ProductCreate, ProductUpdate, SaleCreate


class BackendEndpointTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.engine = create_engine(
            "sqlite://",
            connect_args={"check_same_thread": False},
            poolclass=StaticPool,
        )
        cls.Session = sessionmaker(bind=cls.engine, autoflush=False, autocommit=False)

    def setUp(self):
        Base.metadata.drop_all(bind=self.engine)
        Base.metadata.create_all(bind=self.engine)
        self.db = self.Session()

    def tearDown(self):
        self.db.close()

    @classmethod
    def tearDownClass(cls):
        cls.engine.dispose()

    def test_route_registration(self):
        paths = {
            (method.upper(), path)
            for path, operations in app.openapi()["paths"].items()
            for method in operations
        }
        for endpoint in (
            ("POST", "/products/"), ("GET", "/products/"),
            ("GET", "/products/low-stock"), ("GET", "/products/{product_id}"),
            ("PUT", "/products/{product_id}"), ("DELETE", "/products/{product_id}"),
            ("POST", "/sales/"), ("GET", "/sales/"), ("GET", "/sales/{sale_id}"),
            ("POST", "/expenses/"), ("GET", "/expenses/"),
            ("PUT", "/expenses/{expense_id}"), ("DELETE", "/expenses/{expense_id}"),
            ("GET", "/reports/dashboard"), ("GET", "/reports/profit"),
            ("GET", "/reports/top-products"), ("GET", "/health"),
            ("POST", "/assistant/query"),
        ):
            self.assertIn(endpoint, paths)

    def make_product(self, name="Tea", stock=8, price="4.25", cost="2.00"):
        return products.create_product(
            ProductCreate(name=name, category="Grocery", price=Decimal(price),
                          cost_price=Decimal(cost), stock=stock, low_stock_limit=2),
            self.db,
        )

    def test_product_crud_search_low_stock_and_safe_delete(self):
        tea = self.make_product()
        self.assertEqual(products.get_product(tea.id, self.db).name, "Tea")
        self.assertEqual(len(products.get_products(search="te", db=self.db)), 1)
        updated = products.update_product(tea.id, ProductUpdate(stock=1), self.db)
        self.assertEqual(updated.stock, 1)
        self.assertEqual([item.id for item in products.get_low_stock(self.db)], [tea.id])
        self.assertEqual(products.delete_product(tea.id, self.db)["message"], "Product deleted successfully")
        with self.assertRaises(HTTPException) as missing:
            products.get_product(tea.id, self.db)
        self.assertEqual(missing.exception.status_code, 404)

    def test_sale_transaction_updates_stock_and_rejects_oversell(self):
        tea = self.make_product(stock=3)
        result = sales.create_sale(SaleCreate(items=[{"product_id": tea.id, "quantity": 2}]), self.db)
        self.assertEqual(result["total_amount"], "8.50")
        self.assertEqual(self.db.get(models.Product, tea.id).stock, 1)
        history = sales.get_sales(limit=100, offset=0, db=self.db)
        detail = sales.get_sale(result["sale_id"], self.db)
        self.assertEqual(len(history), 1)
        self.assertEqual(detail["items"][0]["quantity"], 2)
        with self.assertRaises(HTTPException) as insufficient:
            sales.create_sale(SaleCreate(items=[{"product_id": tea.id, "quantity": 2}]), self.db)
        self.assertEqual(insufficient.exception.status_code, 400)
        self.assertEqual(self.db.get(models.Product, tea.id).stock, 1)
        with self.assertRaises(HTTPException) as referenced:
            products.delete_product(tea.id, self.db)
        self.assertEqual(referenced.exception.status_code, 409)

    def test_expense_management_and_live_analytics(self):
        product = self.make_product(stock=5)
        sales.create_sale(SaleCreate(items=[{"product_id": product.id, "quantity": 2}]), self.db)
        created = expenses.create_expense(ExpenseCreate(description="Rent", amount=Decimal("1.50")), self.db)
        listed = expenses.get_expenses(limit=100, offset=0, db=self.db)
        self.assertEqual(listed[0]["description"], "Rent")
        changed = expenses.update_expense(created["id"], ExpenseUpdate(amount=Decimal("2.00")), self.db)
        self.assertEqual(changed["amount"], "2.00")
        dashboard = reports.dashboard(self.db)
        profit = reports.profit_summary(self.db)
        tops = reports.top_products(self.db)
        self.assertEqual(dashboard["today_orders"], 1)
        self.assertEqual(dashboard["total_products"], 1)
        self.assertEqual(profit["revenue"], "8.50")
        self.assertEqual(profit["cost_of_goods_sold"], "4.00")
        self.assertEqual(profit["expenses"], "2.00")
        self.assertEqual(tops[0], {"product": "Tea", "units_sold": 2})
        self.assertEqual(expenses.delete_expense(created["id"], self.db)["message"], "Expense deleted successfully")

    def test_validation_rejects_blank_text_invalid_amount_and_empty_updates(self):
        with self.assertRaises(ValueError):
            ProductCreate(name="  ", category="Food", price=1, cost_price=0, stock=0)
        with self.assertRaises(ValueError):
            ExpenseCreate(description="Rent", amount=0)
        with self.assertRaises(ValueError):
            ProductUpdate()
        with self.assertRaises(ValueError):
            ExpenseUpdate()
        with self.assertRaises(ValueError):
            ProductUpdate(stock=None)
        with self.assertRaises(ValueError):
            ExpenseUpdate(amount=None)

    def test_assistant_answers_only_from_database_records(self):
        product = self.make_product(stock=3)
        sales.create_sale(SaleCreate(items=[{"product_id": product.id, "quantity": 2}]), self.db)
        expenses.create_expense(ExpenseCreate(description="Rent", amount=Decimal("1.50")), self.db)

        def ask(question):
            return assistant.query_assistant(AssistantQuestion(question=question), self.db)

        self.assertIn("₹8.50", ask("What is total revenue?")["answer"])
        self.assertIn("₹1.50", ask("What are my total expenses?")["answer"])
        self.assertIn("₹3.00", ask("What is my estimated profit?")["answer"])
        financials = ask("Show total revenue and expenses")
        self.assertEqual(financials["intent"], "financial_summary")
        self.assertIn("revenue ₹8.50", financials["answer"])
        self.assertIn("expenses ₹1.50", financials["answer"])
        self.assertIn("Tea: 2 units", ask("Which products sell the most?")["answer"])
        self.assertIn("Tea: 1 left", ask("Which products are low in stock?")["answer"])
        self.assertIn("#1 at", ask("Show my sales history")["answer"])
        inventory = ask("Give me an inventory insight")
        self.assertIn("1 total unit(s) on hand", inventory["answer"])
        self.assertEqual(inventory["data_source"], "postgresql")
        unsupported = ask("Tell me a joke")
        self.assertEqual(unsupported["intent"], "unsupported")
        self.assertEqual(unsupported["data_source"], "none")


if __name__ == "__main__":
    unittest.main()
