
from datetime import datetime, time, timedelta, timezone

from fastapi import APIRouter, Depends
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Product, Sale, SaleItem, Expense

router = APIRouter(prefix="/reports", tags=["Reports"])


def today_range():
    now = datetime.now(timezone.utc)
    start = datetime.combine(now.date(), time.min, tzinfo=timezone.utc)
    end = start + timedelta(days=1)
    return start, end


@router.get("/dashboard")
def dashboard(db: Session = Depends(get_db)):
    start, end = today_range()

    revenue = db.query(
        func.coalesce(func.sum(Sale.total_amount), 0)
    ).filter(
        Sale.created_at >= start,
        Sale.created_at < end
    ).scalar()

    sales_count = db.query(func.count(Sale.id)).filter(
        Sale.created_at >= start,
        Sale.created_at < end
    ).scalar()

    product_count = db.query(func.count(Product.id)).scalar()

    low_stock_count = db.query(func.count(Product.id)).filter(
        Product.stock <= Product.low_stock_limit
    ).scalar()

    return {
        "today_revenue": str(revenue),
        "today_orders": sales_count,
        "total_products": product_count,
        "low_stock_products": low_stock_count
    }


@router.get("/profit")
def profit_summary(db: Session = Depends(get_db)):
    start, end = today_range()

    revenue = db.query(
        func.coalesce(
            func.sum(SaleItem.quantity * SaleItem.unit_price), 0
        )
    ).join(Sale).filter(
        Sale.created_at >= start,
        Sale.created_at < end
    ).scalar()

    cost = db.query(
        func.coalesce(
            func.sum(SaleItem.quantity * SaleItem.unit_cost), 0
        )
    ).join(Sale).filter(
        Sale.created_at >= start,
        Sale.created_at < end
    ).scalar()

    expenses = db.query(
        func.coalesce(func.sum(Expense.amount), 0)
    ).filter(
        Expense.created_at >= start,
        Expense.created_at < end
    ).scalar()

    gross_profit = revenue - cost
    estimated_net_profit = gross_profit - expenses

    return {
        "revenue": str(revenue),
        "cost_of_goods_sold": str(cost),
        "gross_profit": str(gross_profit),
        "expenses": str(expenses),
        "estimated_net_profit": str(estimated_net_profit)
    }


@router.get("/top-products")
def top_products(db: Session = Depends(get_db)):
    results = (
        db.query(
            Product.name,
            func.sum(SaleItem.quantity).label("units_sold")
        )
        .join(SaleItem, Product.id == SaleItem.product_id)
        .join(Sale, Sale.id == SaleItem.sale_id)
        .group_by(Product.id, Product.name)
        .order_by(func.sum(SaleItem.quantity).desc(), Product.name.asc())
        .limit(5)
        .all()
    )

    return [
        {"product": row.name, "units_sold": row.units_sold}
        for row in results
    ]
