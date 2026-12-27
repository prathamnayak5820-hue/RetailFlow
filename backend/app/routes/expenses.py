from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Expense
from app.schemas import ExpenseCreate, ExpenseUpdate

router = APIRouter(prefix="/expenses", tags=["Expenses"])


def _expense_response(expense: Expense) -> dict:
    return {
        "id": expense.id,
        "description": expense.description,
        "amount": str(expense.amount),
        "created_at": expense.created_at,
    }


@router.post("/", status_code=201)
def create_expense(data: ExpenseCreate, db: Session = Depends(get_db)):
    expense = Expense(**data.model_dump())
    try:
        db.add(expense)
        db.commit()
        db.refresh(expense)
        return {"message": "Expense added successfully", **_expense_response(expense)}
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=503, detail="Could not save expense") from exc


@router.get("/")
def get_expenses(
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    expenses = (
        db.query(Expense)
        .order_by(Expense.created_at.desc(), Expense.id.desc())
        .offset(offset)
        .limit(limit)
        .all()
    )
    return [_expense_response(expense) for expense in expenses]


@router.put("/{expense_id}")
def update_expense(
    expense_id: int,
    data: ExpenseUpdate,
    db: Session = Depends(get_db),
):
    expense = db.get(Expense, expense_id)
    if expense is None:
        raise HTTPException(status_code=404, detail="Expense not found")
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(expense, field, value)
    try:
        db.commit()
        db.refresh(expense)
        return _expense_response(expense)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=503, detail="Could not update expense") from exc


@router.delete("/{expense_id}")
def delete_expense(expense_id: int, db: Session = Depends(get_db)):
    expense = db.get(Expense, expense_id)
    if expense is None:
        raise HTTPException(status_code=404, detail="Expense not found")
    try:
        db.delete(expense)
        db.commit()
        return {"message": "Expense deleted successfully"}
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(status_code=503, detail="Could not delete expense") from exc
