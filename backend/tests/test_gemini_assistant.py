import os
import unittest
from decimal import Decimal
from types import SimpleNamespace
from unittest.mock import patch

os.environ.setdefault("DATABASE_URL", "sqlite://")
os.environ["GEMINI_API_KEY"] = ""

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base
from app.models import Expense, Product
from app.routes import assistant, sales
from app.schemas import AssistantQuestion, SaleCreate
from app.services.business_tools import create_business_tools
from app.services.gemini_service import (
    DEFAULT_GEMINI_MODEL,
    GeneratedBusinessAnswer,
    _safe_error_message,
    generate_business_answer,
)


class GeminiAssistantTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.engine = create_engine(
            "sqlite://",
            connect_args={"check_same_thread": False},
            poolclass=StaticPool,
        )
        cls.Session = sessionmaker(bind=cls.engine, autoflush=False)

    @classmethod
    def tearDownClass(cls):
        cls.engine.dispose()

    def setUp(self):
        Base.metadata.drop_all(bind=self.engine)
        Base.metadata.create_all(bind=self.engine)
        self.db = self.Session()
        product = Product(
            name="Tea", category="Grocery", price=Decimal("4.25"),
            cost_price=Decimal("2.00"), stock=3, low_stock_limit=2,
        )
        self.db.add(product)
        self.db.commit()
        sales.create_sale(SaleCreate(items=[{"product_id": product.id, "quantity": 2}]), self.db)
        self.db.add(Expense(description="Rent", amount=Decimal("1.50")))
        self.db.commit()

    def tearDown(self):
        self.db.close()

    def test_fixed_tools_return_actual_database_values(self):
        tools = {fn.__name__: fn for fn in create_business_tools(self.db)}
        self.assertIn("₹8.50", tools["get_revenue"]())
        self.assertIn("₹1.50", tools["get_expenses"]())
        self.assertIn("Rent: ₹1.50", tools["get_recent_expenses"]())
        self.assertIn("₹3.00", tools["get_estimated_profit"]())
        self.assertIn("Tea: 2 units", tools["get_best_selling_products"]())
        self.assertIn("Tea: 1 left", tools["get_low_stock_products"]())
        self.assertIn("#1", tools["get_sales_history"]())
        self.assertIn("1 total unit(s) on hand", tools["get_inventory_insights"]())
        self.assertIn("estimated net profit ₹3.00", tools["get_business_performance"]())

    def test_sdk_adapter_calls_model_and_exposes_only_fixed_tools(self):
        observed = {}

        class FakeChat:
            def __init__(self, config):
                self.config = config

            def send_message(self, question):
                observed["question"] = question
                tools = {fn.__name__: fn for fn in self.config.tools}
                exact_data = tools["get_revenue"]()
                return SimpleNamespace(text=f"I checked the sales records. {exact_data}")

        class FakeChats:
            def create(self, **kwargs):
                observed.update(kwargs)
                return FakeChat(kwargs["config"])

        def factory(**kwargs):
            observed["client_kwargs"] = kwargs
            return SimpleNamespace(chats=FakeChats())

        answer = generate_business_answer(
            "How much revenue did I generate?", self.db,
            api_key="test-only", client_factory=factory,
            return_evidence=True,
        )
        self.assertIsInstance(answer, GeneratedBusinessAnswer)
        self.assertIn("₹8.50", answer.answer)
        self.assertIn("get_revenue:", answer.tool_evidence)
        self.assertIn("₹8.50", answer.tool_evidence)
        self.assertEqual(observed["model"], DEFAULT_GEMINI_MODEL)
        self.assertEqual(observed["client_kwargs"]["api_key"], "test-only")
        self.assertEqual(observed["client_kwargs"]["http_options"].timeout, 60_000)
        self.assertEqual(len(observed["config"].tools), 9)
        self.assertEqual(
            observed["config"].automatic_function_calling.maximum_remote_calls,
            4,
        )

    def test_gemini_dispatches_supported_questions_to_fixed_database_tools(self):
        observed = {}

        class FakeChat:
            def __init__(self, config):
                self.tools = {tool.__name__: tool for tool in config.tools}

            def send_message(self, question):
                observed["question"] = question
                tool = self.tools[observed["expected_tool"]]
                observed["called_tool"] = tool.__name__
                result = tool()
                return SimpleNamespace(text=f"Store records show: {result}")

        class FakeChats:
            def create(self, **kwargs):
                return FakeChat(kwargs["config"])

        def client_factory(**_):
            return SimpleNamespace(chats=FakeChats())

        def mocked_gemini(question, db, *, return_evidence=False):
            return generate_business_answer(
                question,
                db,
                api_key="test-only",
                client_factory=client_factory,
                return_evidence=return_evidence,
            )

        cases = (
            (
                "Which product sells the most?",
                "get_best_selling_products",
                "Tea: 2 units",
            ),
            (
                "Which products are running low?",
                "get_low_stock_products",
                "Tea: 1 left",
            ),
            (
                "What are your recent expenses?",
                "get_recent_expenses",
                "Rent: ₹1.50",
            ),
            (
                "How is my business performing overall?",
                "get_business_performance",
                "estimated net profit ₹3.00",
            ),
        )
        for question, expected_tool, expected_data in cases:
            with self.subTest(question=question):
                observed["expected_tool"] = expected_tool
                with patch(
                    "app.services.gemini_service.generate_business_answer",
                    side_effect=mocked_gemini,
                ):
                    result = assistant.query_assistant(
                        AssistantQuestion(question=question), self.db
                    )
                self.assertEqual(observed["called_tool"], expected_tool)
                self.assertEqual(result["mode"], "gemini")
                self.assertIn(expected_data, result["answer"])

    def test_missing_key_skips_client(self):
        with patch.dict(os.environ, {"GEMINI_API_KEY": ""}):
            self.assertIsNone(
                generate_business_answer(
                    "What is revenue?", self.db, client_factory=lambda **_: self.fail("client called")
                )
            )

    def test_diagnostic_error_redacts_secrets(self):
        error = Exception(
            "api_key='private-key' Authorization: Bearer token-value "
            "postgresql://retail:db-password@localhost/store"
        )
        safe = _safe_error_message(error, "private-key")
        self.assertNotIn("private-key", safe)
        self.assertNotIn("token-value", safe)
        self.assertNotIn("db-password", safe)
        self.assertIn("[REDACTED]", safe)

    def test_provider_failure_uses_deterministic_fallback(self):
        def broken_factory(**kwargs):
            raise RuntimeError("provider unavailable")

        with patch("app.services.gemini_service.os.getenv", side_effect=lambda name, default="": "secret" if name == "GEMINI_API_KEY" else default):
            generated = generate_business_answer(
                "What is total revenue?", self.db, client_factory=broken_factory
            )
        self.assertIsNone(generated)
        result = assistant.query_assistant(AssistantQuestion(question="What is total revenue?"), self.db)
        self.assertEqual(result["mode"], "fallback")
        self.assertIn("₹8.50", result["answer"])

    def test_unsupported_question_does_not_call_gemini(self):
        for question in (
            "Tell me a joke",
            "What is the weather in Paris?",
            "Analyze my wardrobe.",
        ):
            with self.subTest(question=question):
                with patch("app.services.gemini_service.generate_business_answer") as generate:
                    result = assistant.query_assistant(
                        AssistantQuestion(question=question), self.db
                    )
                generate.assert_not_called()
                self.assertEqual(result["mode"], "fallback")
                self.assertEqual(result["intent"], "unsupported")

    def test_general_business_performance_questions_use_existing_database_tools(self):
        for question in (
            "How is my business doing?",
            "Give me a summary of my store's performance.",
            "How is my business doing overall?",
            "Analyze my store.",
            "How is my business performing overall?",
            "How is the business doing?",
            "How's my store doing?",
            "Give me an overall performance summary",
        ):
            with self.subTest(question=question):
                result = assistant.answer_business_question(question, self.db)
                self.assertEqual(result["intent"], "business_performance")
                self.assertEqual(result["data_source"], "postgresql")
                self.assertIn("1 sale(s)", result["answer"])
                self.assertIn("revenue ₹8.50", result["answer"])
                self.assertIn("cost of goods sold ₹4.00", result["answer"])
                self.assertIn("expenses ₹1.50", result["answer"])
                self.assertIn("estimated net profit ₹3.00", result["answer"])
                self.assertIn("Tea: 2 units", result["answer"])
                self.assertIn("1 unit(s) on hand", result["answer"])

    def test_supported_question_variants_route_to_postgres_with_stable_api_shape(self):
        cases = (
            ("Which product sells the most?", "best_sellers", "Tea: 2 units"),
            ("What is my best-selling product?", "best_sellers", "Tea: 2 units"),
            ("Show me the top-selling products.", "best_sellers", "Tea: 2 units"),
            ("Which item has sold the most?", "best_sellers", "Tea: 2 units"),
            ("Tell me my best sellers.", "best_sellers", "Tea: 2 units"),
            ("Which products are running low?", "low_stock", "Tea: 1 left"),
            ("Show products with low stock.", "low_stock", "Tea: 1 left"),
            ("Which items need restocking?", "low_stock", "Tea: 1 left"),
            ("How much did I spend?", "expenses", "₹1.50"),
            ("Show my total expenses.", "expenses", "₹1.50"),
            ("What are your recent expenses?", "recent_expenses", "Rent: ₹1.50"),
            (
                "Give me a summary of my store's performance.",
                "business_performance",
                "revenue ₹8.50",
            ),
            (
                "How is my business performing overall?",
                "business_performance",
                "revenue ₹8.50",
            ),
            ("What is total revenue?", "revenue", "₹8.50"),
            ("What is my estimated profit?", "estimated_profit", "₹3.00"),
            ("Show me recent sales.", "sales_history", "#1"),
            ("Give me an inventory insight.", "inventory", "1 total unit(s) on hand"),
        )
        for question, intent, expected_data in cases:
            with self.subTest(question=question):
                with patch(
                    "app.services.gemini_service.generate_business_answer",
                    return_value=None,
                ) as generate:
                    result = assistant.query_assistant(
                        AssistantQuestion(question=question), self.db
                    )
                generate.assert_called_once_with(
                    question,
                    self.db,
                    return_evidence=True,
                )
                self.assertEqual(
                    set(result), {"answer", "intent", "data_source", "mode"}
                )
                self.assertEqual(result["intent"], intent)
                self.assertEqual(result["data_source"], "postgresql")
                self.assertEqual(result["mode"], "fallback")
                self.assertIn(expected_data, result["answer"])

    def test_requested_performance_questions_reach_gemini_and_keep_api_shape(self):
        answer = (
            "The store recorded 1 sale with revenue ₹8.50 and estimated profit ₹3.00."
        )
        for question in (
            "Give me a summary of my store's performance.",
            "How is my business doing overall?",
            "Analyze my store.",
            "How is my business performing overall?",
        ):
            with self.subTest(question=question):
                with patch(
                    "app.services.gemini_service.generate_business_answer",
                    return_value=answer,
                ) as generate:
                    result = assistant.query_assistant(
                        AssistantQuestion(question=question), self.db
                    )
                generate.assert_called_once_with(
                    question,
                    self.db,
                    return_evidence=True,
                )
                self.assertEqual(
                    set(result), {"answer", "intent", "data_source", "mode"}
                )
                self.assertEqual(result["intent"], "business_performance")
                self.assertEqual(result["data_source"], "postgresql")
                self.assertEqual(result["mode"], "gemini")
                self.assertIn("Verified store data:", result["answer"])

    def test_gemini_cannot_override_database_financial_figures(self):
        with patch("app.services.gemini_service.generate_business_answer", return_value="Revenue is ₹999.00."):
            result = assistant.query_assistant(AssistantQuestion(question="What is total revenue?"), self.db)
        self.assertEqual(result["mode"], "fallback")
        self.assertIn("₹8.50", result["answer"])
        self.assertNotIn("₹999.00", result["answer"])

    def test_gemini_response_includes_verified_database_answer(self):
        with patch("app.services.gemini_service.generate_business_answer", return_value="I checked the recorded total: ₹8.50."):
            result = assistant.query_assistant(AssistantQuestion(question="What is total revenue?"), self.db)
        self.assertEqual(result["mode"], "gemini")
        self.assertIn("₹8.50", result["answer"])
        self.assertIn("Verified store data:", result["answer"])


if __name__ == "__main__":
    unittest.main()
