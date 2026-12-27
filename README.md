# RetailFlow – Smart Retail Store Management System

A cloud-connected retail management application designed to help small retail businesses manage inventory, track sales, monitor expenses, and gain useful business insights through an AI-powered assistant.

## About the Project

RetailFlow simplifies everyday retail operations by bringing inventory management, sales tracking, expense management, and AI-powered business assistance into one application.

The project uses a Flutter mobile application connected to a FastAPI backend and a PostgreSQL cloud database.

## Key Features

- **Inventory Management** – Add, update, and manage products, prices, stock levels, and categories.
- **Sales Management** – Record sales and automatically update product stock.
- **Expense Tracking** – Record and monitor business expenses.
- **Dashboard & Reports** – View important business information and performance summaries.
- **AI Business Assistant** – Ask questions about business performance, inventory, sales, expenses, and other supported retail information.
- **Voice Interaction** – Interact with the assistant using voice input and text-to-speech.
- **Cloud Database** – Store and access business data through a cloud-hosted PostgreSQL database.
- **REST API** – Connect the Flutter frontend with backend services through FastAPI.

## Technology Stack

| Layer | Technologies |
|---|---|
| Mobile Frontend | Flutter, Dart |
| Backend | Python, FastAPI |
| Database | PostgreSQL, Neon |
| ORM | SQLAlchemy |
| AI Integration | Google Gemini API |
| Deployment | Render |
| Version Control | Git, GitHub |

## System Architecture

```text
       Flutter Mobile Application
                  |
                  | REST API
                  |
             FastAPI
                  |
        +---------+----------+
        |                    |
   PostgreSQL            Gemini API
     (Neon)             AI Assistant
        |
   Business Data
```

## Project Structure

```text
RetailFlow/
│
├── backend/
│   ├── app/
│   │   ├── routes/
│   │   ├── services/
│   │   ├── main.py
│   │   ├── models.py
│   │   ├── schemas.py
│   │   └── database.py
│   │
│   ├── tests/
│   └── requirements.txt
│
├── frontend/
│   ├── lib/
│   │   ├── screens/
│   │   ├── services/
│   │   ├── widgets/
│   │   └── main.dart
│   │
│   └── pubspec.yaml
│
├── .gitignore
└── README.md
```

## Getting Started

### Prerequisites

Make sure you have installed:

- Python 3.11 or later
- Flutter SDK
- Dart SDK
- PostgreSQL (if using a local database)
- Android Studio or VS Code

### 1. Clone the Repository

```bash
git clone https://github.com/prathamnayak5820-hue/RetailFlow.git

cd RetailFlow
```

### 2. Backend Setup

Navigate to the backend directory:

```bash
cd backend
```

Create and activate a virtual environment:

**Windows PowerShell:**

```powershell
python -m venv venv
.\venv\Scripts\Activate.ps1
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Create a `.env` file inside the backend directory:

```env
DATABASE_URL=your_postgresql_connection_string
GEMINI_API_KEY=your_gemini_api_key
```

Start the FastAPI server:

```bash
uvicorn app.main:app --reload
```

Backend API documentation:

```text
http://127.0.0.1:8000/docs
```

### 3. Frontend Setup

Open another terminal:

```bash
cd frontend
```

Install Flutter dependencies:

```bash
flutter pub get
```

Run the application:

```bash
flutter run
```

## Deployment

RetailFlow uses cloud infrastructure to make the application accessible without requiring the developer's laptop to run the backend.

| Component | Platform |
|---|---|
| Backend API | Render |
| PostgreSQL Database | Neon |
| Mobile Application | Android APK |

**Production API:** https://retailflow-a1in.onrender.com/

**Health Check:** https://retailflow-a1in.onrender.com/health

## Security

- API keys and database credentials are stored in environment variables.
- Sensitive configuration files are excluded from version control.
- Database access is handled through the backend.
- The Gemini API key is kept on the server rather than embedded in the mobile application.

Never commit your actual `.env` file or API credentials to GitHub.

## Future Improvements

- Advanced sales analytics and visual reports.
- Smart inventory recommendations.
- Improved AI-powered business insights.
- Multi-user access and role-based permissions.
- Automated inventory alerts.
- Enhanced reporting and business forecasting.

## Project Information

**Project Name:** RetailFlow  
**Category:** Smart Retail Management System  
**Frontend:** Flutter  
**Backend:** FastAPI  
**Database:** PostgreSQL  
**AI Integration:** Google Gemini

---

*RetailFlow – Making retail management smarter, simpler, and more accessible.*