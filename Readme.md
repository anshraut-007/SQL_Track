# 🎫 IT Helpdesk SLA & Ticket Tracking System (T-SQL)

An enterprise-inspired **IT Helpdesk & Service Level Agreement (SLA) Tracking System** built using pure **Microsoft SQL Server (T-SQL)**. This project models support agent assignments, ticket lifecycles, automated resolution time calculation, real-time SLA breach detection, and agent performance ranking.

---

## 📌 Problem Statement

In IT support operations, tracking incoming tickets manually makes it difficult to monitor resolution speeds and enforce Service Level Agreements (SLAs). Without automated tracking, high-priority issues risk breaching time limits, and managers lack clear visibility into which support engineers resolve tickets fastest within SLA deadlines.

---

## 🛠️ Tech Stack & T-SQL Features Used

- **Database Engine:** Microsoft SQL Server (SSMS)
- **Language:** T-SQL
- **Key SQL Concepts Implemented:**
  - **Relational Schema & Constraints:** `PRIMARY KEY`, `FOREIGN KEY`, `IDENTITY`, `DEFAULT`, and `CHECK` constraints for data integrity.
  - **Computed Columns:** Dynamic calculation of `ResolutionMinutes` using `DATEDIFF`.
  - **Conditional Logic (`CASE` & `COALESCE`):** Live SLA breach evaluation for both resolved and currently open tickets.
  - **Common Table Expressions (CTEs) & Window Functions:** `DENSE_RANK()` to rank support agents by on-time ticket resolutions.

---

## 🗄️ Database Schema

The database (`IT_Helpdesk`) consists of two core relational tables:

### 1. `Agents`
Stores IT support engineer details.
| Column | Data Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `AgentID` | `INT` | `IDENTITY(1,1)`, `PRIMARY KEY` | Unique identifier for each support agent |
| `AgentName` | `VARCHAR(50)` | `NOT NULL` | Full name of the support engineer |

### 2. `Tickets`
Tracks support requests, priority levels, status, timestamps, and resolution duration.
| Column | Data Type | Constraints / Formula | Description |
| :--- | :--- | :--- | :--- |
| `TicketID` | `INT` | `IDENTITY(101,1)`, `PRIMARY KEY` | Auto-incremented ticket number starting at 101 |
| `IssueTitle` | `VARCHAR(50)` | `NOT NULL` | Summary of the reported IT issue |
| `Priority_write` | `VARCHAR(5)` | `NOT NULL`, `CHECK IN ('P1','P2','P3')` | Ticket urgency tier |
| `Status` | `VARCHAR(20)` | `NOT NULL`, `DEFAULT 'Open'` | Current ticket state (`Open` / `Resolved`) |
| `AgentID` | `INT` | `FOREIGN KEY REFERENCES Agents(AgentID)` | Assigned support engineer |
| `CreatedAt` | `DATETIME` | `DEFAULT GETDATE()` | Timestamp when the ticket was logged |
| `ResolvedAt` | `DATETIME` | `NULL` | Timestamp when the ticket was closed |
| `ResolutionMinutes` | `Computed` | `DATEDIFF(MINUTE, CreatedAt, ResolvedAt)` | Auto-calculated total minutes taken to resolve |

---

## ⏱️ SLA Policy Rules

Each ticket is evaluated against strict resolution time windows based on its priority tier:

| Priority Level | Severity | Max Allowed Resolution Time |
| :--- | :--- | :--- |
| **P1** | Critical | `60 Minutes` (1 Hour) |
| **P2** | High | `240 Minutes` (4 Hours) |
| **P3** | Normal | `480 Minutes` (8 Hours) |

---

## 🔍 Key Queries & Analytics

### 1. Real-Time SLA Monitoring (`CASE` + `COALESCE`)
Evaluates every ticket—whether already `Resolved` or still `Open`—by comparing either `ResolutionMinutes` or live elapsed time (`DATEDIFF(MINUTE, CreatedAt, GETDATE())`) against SLA limits, categorizing each ticket as **`SLA Breached`**, **`Pending`**, or **`Within Time Limits`**.

### 2. Top-Performing Engineer Ranking (`CTE` + `DENSE_RANK`)
Filters resolved tickets completed within their respective SLA thresholds (`P1 <= 60`, `P2 <= 240`, `P3 <= 480`), aggregates total on-time resolutions per agent, and uses `DENSE_RANK()` to identify the engineer with the **2nd highest** number of SLA-compliant resolutions.

---

## 🚀 How to Run This Project

1. Open **SQL Server Management Studio (SSMS)** and connect to your local SQL Server instance (e.g., `localhost\SQLEXPRESS`).
2. Open the `.sql` script file in a **New Query** window.
3. Click **Execute** (or press **F5**) to:
   - Create the `IT_Helpdesk` database and tables.
   - Insert sample support agents (`Mukesh`, `Ramesh`, `Arnav`, `Umesh`) and initial tickets.
   - Simulate ticket resolution (`TicketID = 102`) and run SLA compliance and agent ranking reports.