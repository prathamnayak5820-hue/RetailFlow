"""Fixed, read-only business functions exposed to the assistant model."""

from sqlalchemy.orm import Session

from app.routes.assistant import answer_business_question


def create_business_tools(db: Session) -> list:
    """Build SDK-callable tools bound to this request's SQLAlchemy session.

    These functions accept no model-controlled SQL, identifiers, or filters.
    Each delegates to one predefined ORM-backed business query.
    """

    def get_revenue() -> str:
        """Return total recorded sales revenue."""
        return answer_business_question("What is total revenue?", db)["answer"]

    def get_expenses() -> str:
        """Return total recorded expenses."""
        return answer_business_question("What are my total expenses?", db)["answer"]

    def get_recent_expenses() -> str:
        """Return the ten most recently recorded expenses."""
        return answer_business_question("What are my recent expenses?", db)["answer"]

    def get_estimated_profit() -> str:
        """Return estimated profit from revenue less cost of goods and expenses."""
        return answer_business_question("What is my estimated profit?", db)["answer"]

    def get_best_selling_products() -> str:
        """Return products ranked by recorded units sold."""
        return answer_business_question("Which products sell the most?", db)["answer"]

    def get_low_stock_products() -> str:
        """Return products at or below their low-stock limits."""
        return answer_business_question("Which products are low in stock?", db)["answer"]

    def get_sales_history() -> str:
        """Return the latest recorded sales."""
        return answer_business_question("Show my recent sales history", db)["answer"]

    def get_inventory_insights() -> str:
        """Return recorded inventory totals and stock alerts."""
        return answer_business_question("Give me an inventory insight", db)["answer"]

    def get_business_performance() -> str:
        """Return recorded sales, financial, best-seller, and inventory metrics."""
        return answer_business_question("Summarize my business performance", db)["answer"]

    return [
        get_revenue,
        get_expenses,
        get_recent_expenses,
        get_estimated_profit,
        get_best_selling_products,
        get_low_stock_products,
        get_sales_history,
        get_inventory_insights,
        get_business_performance,
    ]
