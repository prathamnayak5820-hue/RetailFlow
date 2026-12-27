from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session, joinedload

from app.database import get_db
from app.models import Product, Sale, SaleItem
from app.schemas import SaleCreate

router = APIRouter(prefix="/sales", tags=["Sales"])


def _sale_response(sale: Sale, include_items: bool = False) -> dict:
    result = {
        "id": sale.id,
        "created_at": sale.created_at,
        "total_amount": str(sale.total_amount),
    }
    if include_items:
        result["items"] = [
            {
                "product_id": item.product_id,
                "product_name": item.product.name,
                "quantity": item.quantity,
                "unit_price": str(item.unit_price),
                "unit_cost": str(item.unit_cost),
            }
            for item in sale.items
        ]
    return result


@router.post("/", status_code=201)
def create_sale(data: SaleCreate, db: Session = Depends(get_db)):
    try:
        quantities = {item.product_id: item.quantity for item in data.items}
        if len(quantities) != len(data.items):
            raise HTTPException(
                status_code=400,
                detail="A product should appear only once in a sale.",
            )

        # Lock rows in a stable order so concurrent sales cannot oversell stock.
        products = (
            db.query(Product)
            .filter(Product.id.in_(sorted(quantities)))
            .order_by(Product.id)
            .with_for_update()
            .all()
        )
        by_id = {product.id: product for product in products}
        missing = sorted(set(quantities) - set(by_id))
        if missing:
            raise HTTPException(
                status_code=404,
                detail=f"Product {missing[0]} not found",
            )

        total = Decimal("0.00")
        sale = Sale(total_amount=Decimal("0.00"))
        db.add(sale)
        db.flush()

        for product_id in sorted(quantities):
            product = by_id[product_id]
            quantity = quantities[product_id]
            if product.stock < quantity:
                raise HTTPException(
                    status_code=400,
                    detail=f"Insufficient stock for {product.name}",
                )
            line_total = product.price * quantity
            total += line_total
            product.stock -= quantity
            db.add(
                SaleItem(
                    sale_id=sale.id,
                    product_id=product.id,
                    quantity=quantity,
                    unit_price=product.price,
                    unit_cost=product.cost_price,
                )
            )

        sale.total_amount = total
        db.commit()
        db.refresh(sale)
        return {
            "message": "Sale recorded successfully",
            "sale_id": sale.id,
            "total_amount": str(total),
            "items": len(quantities),
        }
    except HTTPException:
        db.rollback()
        raise
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=503, detail="Could not record sale") from exc


@router.get("/")
def get_sales(
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    sales = (
        db.query(Sale)
        .order_by(Sale.created_at.desc(), Sale.id.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    return [_sale_response(sale) for sale in sales]


@router.get("/{sale_id}")
def get_sale(sale_id: int, db: Session = Depends(get_db)):
    sale = (
        db.query(Sale)
        .options(joinedload(Sale.items).joinedload(SaleItem.product))
        .filter(Sale.id == sale_id)
        .first()
    )
    if sale is None:
        raise HTTPException(status_code=404, detail="Sale not found")
    return _sale_response(sale, include_items=True)
