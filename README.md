\# RetailFlow



\*\*Smart Retail Store Management System\*\*



RetailFlow is a mobile-based retail management application designed to help small retail businesses manage inventory, sales, expenses, and business performance.



\## Features



\- \*\*Dashboard:\*\* View important business metrics.

\- \*\*Inventory Management:\*\* Add and manage products, prices, and stock levels.

\- \*\*Sales Management:\*\* Record sales and automatically update inventory.

\- \*\*Expense Tracking:\*\* Record and monitor business expenses.

\- \*\*Analytics:\*\* Understand revenue, expenses, and estimated profit.

\- \*\*AI Business Assistant:\*\* Ask questions about business performance using Gemini AI and actual PostgreSQL data.

\- \*\*Voice Interaction:\*\* Ask business questions using speech and hear spoken responses.



\## Technology Stack



\### Frontend

\- Flutter

\- Dart



\### Backend

\- Python

\- FastAPI

\- SQLAlchemy

\- Pydantic



\### Database

\- PostgreSQL



\### AI Integration

\- Google Gemini API



\## Project Structure



```text

RetailFlow/

â”œâ”€â”€ backend/

â”‚   â”œâ”€â”€ app/

â”‚   â”‚   â”œâ”€â”€ routes/

â”‚   â”‚   â”œâ”€â”€ services/

â”‚   â”‚   â”œâ”€â”€ main.py

â”‚   â”‚   â”œâ”€â”€ models.py

â”‚   â”‚   â”œâ”€â”€ schemas.py

â”‚   â”‚   â””â”€â”€ database.py

â”‚   â”œâ”€â”€ tests/

â”‚   â””â”€â”€ requirements.txt

â”œâ”€â”€ database/

â”œâ”€â”€ frontend/

â”‚   â”œâ”€â”€ lib/

â”‚   â”œâ”€â”€ android/

â”‚   â”œâ”€â”€ ios/

â”‚   â””â”€â”€ pubspec.yaml

â””â”€â”€ README.md

```



\## Local Development



\### Backend



1\. Navigate to the backend directory.

2\. Create and activate a Python virtual environment.

3\. Install dependencies:



```bash

pip install -r requirements.txt

```



4\. Configure the required environment variables in `backend/.env`. Never commit this file.



5\. Start the FastAPI server:



```bash

uvicorn app.main:app --host 0.0.0.0 --port 8000

```



API documentation:



```text

http://localhost:8000/docs

```



\### Frontend



Navigate to `frontend/` and run:



```bash

flutter pub get

flutter run

```



Configure the backend API URL for your development environment before running the application.



\## Security



\- API credentials are stored in environment variables.

\- Gemini API requests are handled by the backend.

\- The AI assistant uses predefined business functions to retrieve business data rather than generating arbitrary SQL queries.



\## Project Status



Core application development and local integration testing completed. Cloud deployment is the next step.



\---



\*\*RetailFlow â€” Smarter Retail Management.\*\*