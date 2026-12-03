# DonateTrack - Community Donation Tracking and Distribution System

IMDBSYS / DBSYS32, University of Cebu - Banilad, College of Computer Studies
Student: Newzel John C. Manginsay | ID 26244558 | Section: NonBlocked
Case Study 14: Community Donation Tracking | Stack: PHP + mysqli + Bootstrap 5 + MySQL

## What is in this folder

| Path | Purpose |
|---|---|
| `database/01_schema.sql` | Database, 6 tables, keys, constraints, indexes |
| `database/02_sample_data.sql` | Sample data |
| `database/03_functions.sql` | `fn_remaining_quantity`, `fn_category_total` |
| `database/04_procedures.sql` | `sp_record_donation`, `sp_distribute_donation` |
| `database/05_triggers.sql` | Status, release and audit triggers |
| `database/06_app_user.sql` | Least-privilege application account |
| `config/config.php` | Database settings (copy of `config.sample.php`) |
| `audit.php`, `reports.php` | Audit Trail screen and complex query reports |
| `tests/run_tests.py` | 92 automated tests; output in `tests/test_results.txt` |
| `docs/` | Phase 2, 3 and 4 PDFs and screenshots |

## Setup (XAMPP on Windows)

1. Start **Apache** and **MySQL** in the XAMPP Control Panel. PHP 8.1 or newer is required.
2. Copy this folder to `C:\xampp\htdocs\donatetrack`.
3. Open `http://localhost/phpmyadmin` -> **Import** and run, in this order:
   the six files in `database/` from `01_` to `06_`, in numeric order.
   (Or in a terminal: `for f in database/0*.sql; do mysql -u root < $f; done`.)
   `01_schema.sql` drops and recreates the database, so back up existing data first.
4. Check `config/config.php`. The defaults match `06_app_user.sql`
   (user `donatetrack_app`). For a quick start you can instead use user `root` with an empty password.
5. Open `http://localhost/donatetrack/` and log in.

Running without XAMPP: `php -S 127.0.0.1:8080 -t .` from this folder, then open `http://127.0.0.1:8080/`.

## Demo accounts (password for all: `DonateTrack#2026`)

| Username | Role | Notes |
|---|---|---|
| `coordinator` | COORDINATOR | Full access: verify, cancel, distribute, totals, categories, users |
| `volunteer1`, `volunteer2` | VOLUNTEER | Donors, record donations, edit own RECORDED donations, view lists |
| `volunteer3` | VOLUNTEER | Deactivated (cannot log in) |
| `donor1`, `donor2`, `donor3` | DONOR | Read-only "My Donations" for their linked donor record |

Change these passwords before any real use.

## Running the tests

```
pip install requests beautifulsoup4
php -S 127.0.0.1:8080 -t .            # in one terminal
python3 tests/run_tests.py            # in another (needs the mysql client and root access)
```

The test run drops and recreates the `donatetrack` database from the six SQL scripts, so run it
only on a development machine. Results are written to `tests/test_results.txt`.

## Phases

| Phase | Status |
|---|---|
| 1 - Proposal and design | Proposal prepared; keep proof of instructor approval |
| 2 - Core application | Built; see Phase 2 report |
| 3 - Advanced SQL | Built and integrated; see Phase 3 report |
| 4 - Testing and defense | Test report, technical documentation and defense guide prepared; manual checks, demonstration and defense still to be done |

Tested on MySQL 8.0.46 with PHP 8.3.6. XAMPP on Windows was not tested.
