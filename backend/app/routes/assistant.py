from decimal import Decimal
import logging
import re

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Expense, Product, Sale, SaleItem
from app.routes.reports import today_range
from app.schemas import AssistantQuestion

router = APIRouter(prefix="/assistant", tags=["Assistant"])
logger = logging.getLogger(__name__)


def _known_numeric_claims_only(generated: str, verified: str) -> bool:
    """Reject model output that introduces a number absent from the DB answer."""

    def numeric_values(value: str) -> set[Decimal]:
        parsed = set()
        for token in re.findall(r"\d+(?:[,.]\d+)*", value):
            try:
                parsed.add(Decimal(token.replace(",", "")))
            except Exception:
                continue
        return parsed

    return numeric_values(generated).issubset(numeric_values(verified))


def _money(value) -> str:
    return f"{Decimal(str(value or 0)):.2f}"


def _normalize_question(question: str) -> str:
    return " ".join(re.findall(r"[a-z0-9]+", question.casefold()))


def _today_filter(query, column, today: bool):
    if not today:
        return query
    start, end = today_range()
    return query.filter(column >= start, column < end)


def _is_business_performance_question(text: str) -> bool:
    has_business_context = re.search(
        r"\b(?:business|store|shop|retail|sales)\b", text
    )
    asks_for_analysis = re.search(
        r"\b(?:summary|summarize|summarise|analyze|analyse|review|assess|evaluate|performance|performing|doing|going)\b",
        text,
    )
    recognized_phrases = (
        "business performance",
        "performance summary",
        "summarize my business",
        "summarize business",
        "how is my business doing",
        "how is my business performing",
        "how is the business doing",
        "how is the business performing",
        "how is business doing",
        "how is business performing",
        "how is my store doing",
        "how is my store performing",
        "how are we doing",
        "how are sales doing",
        "how am i doing",
        "overall performance",
        "business going",
    )
    return any(phrase in text for phrase in recognized_phrases) or bool(
        has_business_context and asks_for_analysis
    )


def answer_business_question(question: str, db: Session) -> dict:
    text = _normalize_question(question)
    today = "today" in text

    asks_low_stock = re.search(
        r"\blow (?:in )?(?:stock|inventory)\b"
        r"|\bstock alert\b"
        r"|\bout of stock\b"
        r"|\b(?:reorder|replenish|restock)(?:ing|ed)?\b"
        r"|\b(?:products?|items?)\b.*\brunning low\b",
        text,
    )
    if asks_low_stock:
        count = (
            db.query(func.count(Product.id))
            .filter(Product.stock <= Product.low_stock_limit)
            .scalar()
            or 0
        )
        products = (
            db.query(Product)
            .filter(Product.stock <= Product.low_stock_limit)
            .order_by(Product.stock.asc(), Product.name.asc())
            .limit(25)
            .all()
        )
        if count == 0:
            answer = "No products are currently at or below their low-stock limit."
        else:
            details = "; ".join(
                f"{product.name}: {product.stock} left (alert at {product.low_stock_limit})"
                for product in products
            )
            suffix = " Showing the first 25." if count > len(products) else ""
            answer = f"{count} product(s) need stock attention: {details}.{suffix}"
        return {"answer": answer, "intent": "low_stock", "data_source": "postgresql"}

    asks_best_sellers = re.search(
        r"\b(?:best selling|best sellers?|bestsellers?|top selling|top sellers?)\b"
        r"|\b(?:products?|items?)\b.*\bsell(?:s|ing)? (?:the )?most\b"
        r"|\b(?:products?|items?)\b.*\bsold the most\b"
        r"|\bmost popular (?:products?|items?)\b"
        r"|\b(?:fastest|quickest) selling\b",
        text,
    )
    if asks_best_sellers:
        rows = (
            db.query(Product.name, func.sum(SaleItem.quantity).label("units_sold"))
            .join(SaleItem, SaleItem.product_id == Product.id)
            .join(Sale, Sale.id == SaleItem.sale_id)
            .group_by(Product.id, Product.name)
            .order_by(func.sum(SaleItem.quantity).desc(), Product.name.asc())
            .limit(5)
            .all()
        )
        answer = (
            "There are no completed sales to rank yet."
            if not rows
            else "Best-selling products by recorded units sold: "
            + "; ".join(f"{row.name}: {row.units_sold} units" for row in rows)
            + "."
        )
        return {"answer": answer, "intent": "best_sellers", "data_source": "postgresql"}

    if re.search(
        r"\b(?:sales history|recent sales|last sales|transactions|transaction history|sale history)\b",
        text,
    ):
        query = db.query(Sale)
        query = _today_filter(query, Sale.created_at, today)
        rows = query.order_by(Sale.created_at.desc(), Sale.id.desc()).limit(10).all()
        qualifier = "today" if today else "recent"
        answer = (
            f"There are no recorded sales {qualifier}."
            if not rows
            else f"Latest {len(rows)} sale(s) {qualifier}: "
            + "; ".join(
                f"#{sale.id} at {sale.created_at.isoformat()}: ₹{_money(sale.total_amount)}"
                for sale in rows
            )
            + "."
        )
        return {"answer": answer, "intent": "sales_history", "data_source": "postgresql"}

    if re.search(r"\b(?:profit|profitable)\b", text):
        revenue_query = db.query(func.coalesce(func.sum(Sale.total_amount), 0))
        revenue = _today_filter(revenue_query, Sale.created_at, today).scalar()
        cogs_query = (
            db.query(func.coalesce(func.sum(SaleItem.quantity * SaleItem.unit_cost), 0))
            .join(Sale, Sale.id == SaleItem.sale_id)
        )
        cogs = _today_filter(cogs_query, Sale.created_at, today).scalar()
        expense_query = db.query(func.coalesce(func.sum(Expense.amount), 0))
        expenses = _today_filter(expense_query, Expense.created_at, today).scalar()
        estimated_profit = Decimal(str(revenue or 0)) - Decimal(str(cogs or 0)) - Decimal(str(expenses or 0))
        period = "today" if today else "across all recorded sales and expenses"
        answer = (
            f"Estimated net profit {period}: ₹{_money(estimated_profit)} "
            f"(revenue ₹{_money(revenue)} minus cost of goods ₹{_money(cogs)} "
            f"and expenses ₹{_money(expenses)})."
        )
        return {"answer": answer, "intent": "estimated_profit", "data_source": "postgresql"}

    asks_revenue = re.search(
        r"\b(?:revenue|total sales|sales total|income|brought in)\b", text
    )
    asks_expenses = re.search(r"\b(?:expenses?|spending|spend|spent)\b", text)
    asks_summary = _is_business_performance_question(text)
    if asks_summary:
        revenue = _today_filter(
            db.query(func.coalesce(func.sum(Sale.total_amount), 0)), Sale.created_at, today
        ).scalar()
        cogs_query = db.query(func.coalesce(func.sum(SaleItem.quantity * SaleItem.unit_cost), 0)).join(
            Sale, Sale.id == SaleItem.sale_id
        )
        cogs = _today_filter(cogs_query, Sale.created_at, today).scalar()
        expenses = _today_filter(
            db.query(func.coalesce(func.sum(Expense.amount), 0)), Expense.created_at, today
        ).scalar()
        profit = Decimal(str(revenue or 0)) - Decimal(str(cogs or 0)) - Decimal(str(expenses or 0))
        sales_count = (
            _today_filter(db.query(func.count(Sale.id)), Sale.created_at, today).scalar()
            or 0
        )
        top_products = (
            db.query(Product.name, func.sum(SaleItem.quantity).label("units_sold"))
            .join(SaleItem, SaleItem.product_id == Product.id)
            .join(Sale, Sale.id == SaleItem.sale_id)
            .group_by(Product.id, Product.name)
            .order_by(func.sum(SaleItem.quantity).desc(), Product.name.asc())
            .limit(3)
            .all()
        )
        product_count = db.query(func.count(Product.id)).scalar() or 0
        units_on_hand = db.query(func.coalesce(func.sum(Product.stock), 0)).scalar() or 0
        low_stock_count = (
            db.query(func.count(Product.id))
            .filter(Product.stock <= Product.low_stock_limit)
            .scalar()
            or 0
        )
        out_of_stock_count = (
            db.query(func.count(Product.id)).filter(Product.stock == 0).scalar() or 0
        )
        best_sellers = (
            "No completed sales are recorded for product rankings."
            if not top_products
            else "Best sellers across recorded sales: "
            + "; ".join(
                f"{row.name}: {row.units_sold} units" for row in top_products
            )
            + "."
        )
        return {
            "answer": (
                f"Business performance {'today' if today else 'across all recorded records'}: "
                f"{sales_count} sale(s), revenue ₹{_money(revenue)}, "
                f"cost of goods sold ₹{_money(cogs)}, expenses ₹{_money(expenses)}, "
                f"estimated net profit ₹{_money(profit)}. {best_sellers} "
                f"Current inventory: {product_count} product(s), {units_on_hand} "
                f"unit(s) on hand, {low_stock_count} at or below low-stock limits, "
                f"and {out_of_stock_count} out of stock."
            ),
            "intent": "business_performance",
            "data_source": "postgresql",
        }
    if asks_revenue and asks_expenses:
        revenue_query = db.query(func.coalesce(func.sum(Sale.total_amount), 0))
        revenue = _today_filter(revenue_query, Sale.created_at, today).scalar()
        expense_query = db.query(func.coalesce(func.sum(Expense.amount), 0))
        expenses = _today_filter(expense_query, Expense.created_at, today).scalar()
        period = "today" if today else "across all recorded records"
        return {
            "answer": f"Recorded {period}: revenue ₹{_money(revenue)} and expenses ₹{_money(expenses)}.",
            "intent": "financial_summary",
            "data_source": "postgresql",
        }

    if asks_expenses:
        if re.search(r"\b(?:recent|latest|last) expenses?\b", text):
            rows = (
                db.query(Expense)
                .order_by(Expense.created_at.desc(), Expense.id.desc())
                .limit(10)
                .all()
            )
            answer = (
                "There are no recorded expenses yet."
                if not rows
                else "Recent expenses: "
                + "; ".join(
                    f"{expense.description}: ₹{_money(expense.amount)} "
                    f"at {expense.created_at.isoformat()}"
                    for expense in rows
                )
                + "."
            )
            return {
                "answer": answer,
                "intent": "recent_expenses",
                "data_source": "postgresql",
            }
        query = db.query(func.coalesce(func.sum(Expense.amount), 0))
        query = _today_filter(query, Expense.created_at, today)
        total = query.scalar()
        period = "today" if today else "across all recorded expenses"
        answer = f"Recorded expenses {period}: ₹{_money(total)}."
        return {"answer": answer, "intent": "expenses", "data_source": "postgresql"}

    if asks_revenue or re.search(r"\bsales made\b", text):
        query = db.query(func.coalesce(func.sum(Sale.total_amount), 0))
        total = _today_filter(query, Sale.created_at, today).scalar()
        period = "today" if today else "across all recorded sales"
        return {
            "answer": f"Recorded revenue {period}: ₹{_money(total)}.",
            "intent": "revenue",
            "data_source": "postgresql",
        }

    if re.search(r"\b(?:inventory|stock|on hand)\b", text):
        product_count = db.query(func.count(Product.id)).scalar() or 0
        units_on_hand = db.query(func.coalesce(func.sum(Product.stock), 0)).scalar() or 0
        low_stock_count = (
            db.query(func.count(Product.id))
            .filter(Product.stock <= Product.low_stock_limit)
            .scalar()
            or 0
        )
        out_of_stock_count = db.query(func.count(Product.id)).filter(Product.stock == 0).scalar() or 0
        answer = (
            f"Inventory records show {product_count} product(s), {units_on_hand} total unit(s) on hand, "
            f"{low_stock_count} at or below their low-stock limit, and {out_of_stock_count} out of stock."
        )
        return {"answer": answer, "intent": "inventory", "data_source": "postgresql"}

    return {
        "answer": "I can answer questions about revenue, expenses, estimated profit, best sellers, low-stock products, recent sales, and inventory levels.",
        "intent": "unsupported",
        "data_source": "none",
    }


@router.post("/query")
def query_assistant(data: AssistantQuestion, db: Session = Depends(get_db)):
    try:
        fallback = answer_business_question(data.question, db)
        if fallback["intent"] == "unsupported":
            logger.warning(
                "Assistant fallback stage=intent_classification reason=unsupported_question"
            )
            return {**fallback, "mode": "fallback"}

        from app.services.gemini_service import (
            GeneratedBusinessAnswer,
            generate_business_answer,
        )

        generated_result = generate_business_answer(
            data.question,
            db,
            return_evidence=True,
        )
        if isinstance(generated_result, GeneratedBusinessAnswer):
            generated = generated_result.answer
            tool_evidence = generated_result.tool_evidence
        else:
            # Keep compatibility with tests or integrations that return the
            # historical plain-string service result.
            generated = generated_result
            tool_evidence = ""
        verified_data = f"{fallback['answer']}\n{tool_evidence}"
        if generated and _known_numeric_claims_only(generated, verified_data):
            return {
                **fallback,
                "answer": f"{generated}\n\nVerified store data: {fallback['answer']}",
                "mode": "gemini",
            }
        if generated:
            logger.warning(
                "Assistant fallback stage=response_validation reason=unverified_numeric_claim"
            )
        else:
            logger.info(
                "Assistant fallback stage=response_validation reason=gemini_returned_no_answer"
            )
        return {**fallback, "mode": "fallback"}
    except SQLAlchemyError as exc:
        logger.error(
            "Assistant request failed stage=database_query exception_type=%s",
            type(exc).__name__,
        )
        raise HTTPException(
            status_code=503,
            detail="Business records are temporarily unavailable. Please try again.",
        ) from exc
