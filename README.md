# Cricbuzz LiveStats

A Streamlit cricket analytics dashboard with Cricbuzz API integration, a local SQLite database, player and match-stat management, and 25 completed SQL exercises.

## Quick start

Use Python 3.11 or 3.12. From the project folder, run the following commands.

```bash
python -m venv .venv
```

Activate the environment using the command for your shell.

```powershell
.\.venv\Scripts\Activate.ps1
```

```bash
source .venv/bin/activate
```

Then install and start the app.

```bash
python -m pip install -r requirements.txt
python -m streamlit run main.py
```

Open the local URL printed by Streamlit. Configure the RapidAPI key below for live scores and player records. The local database contains fictional practice data for SQL and data management.

## Live API setup

The live integration uses the third-party [Cricbuzz Cricket API on RapidAPI](https://rapidapi.com/cricketapilive/api/cricbuzz-cricket). Subscribe to a suitable plan and obtain your own key. API calls may consume quota.

Set the environment variable before launching Streamlit.

```powershell
$env:RAPIDAPI_KEY = "your-key"
```

```bash
export RAPIDAPI_KEY="your-key"
```

Alternatively, copy `.streamlit/secrets.toml.example` to `.streamlit/secrets.toml` and replace the example value. Keep the real secrets file private. The key is never included in the submission.

Open Live matches or Player stats. Choose live, recent or upcoming matches, or a record category and format. Live scores can refresh every 60 seconds. Availability depends on the provider and subscription. API data is displayed separately from the fictional database. Authentication, rate-limit and connection errors are shown in the UI.

## Using the dashboard

Use the left sidebar to open Live matches or Player stats. Expand Advanced Tools to access SQL practice and Manage data.

- Live matches displays Cricbuzz scores when a key is configured. Select a match and innings to view batting and bowling figures.
- Player stats lets you choose a format and leaderboard. Expand Show chart for a visual comparison.
- SQL practice groups exercises by difficulty. Select Run query to see results. Open View SQL solution when you need the code.
- Manage data guides you through adding, editing or deleting a record. Browse tables are available in expandable sections.

## Dashboard

| Page | Features |
| --- | --- |
| Home | Project overview and navigation |
| Live matches | API match listings, venue and status, scorecards, batting and bowling tables, optional refresh |
| Top player stats | Most runs, highest score, wickets and economy by format, with API records and charts |
| SQL analytics | All 25 exercises, SQL display, execution, CSV download and a read-only custom query editor |
| Data management | Create, read, update and delete players and batting or bowling records through forms |

Player deletion is protected when linked records exist. A player with match records cannot be moved to another team. Deleting a batting record also removes its linked partnerships. Editing a score does not automatically recalculate other records, so review related bowling and partnership figures when making manual changes.

## Project files

```text
main.py                       Streamlit entry point
pages/                        Dashboard pages
utils/
  cricbuzz.py                 RapidAPI client and response parsing
  crud.py                     Validated database writes
  db_connection.py            Connections and read-only SQL execution
  queries.py                  Exercise loader
  seed.py                     Deterministic fictional data generator
sql/
  schema.sql                  Tables, constraints, indexes and views
  practice.sql                All 25 executable SQL answers
  sample_data.sql             SQL inserts for the practice dataset
data/cricket.sqlite3          Ready-to-use SQLite database
Cric_buzz.ipynb               Executed notebook with 25 SQL answers
notebooks/data_fetching.ipynb Optional API exploration
tests/test_project.py         Automated tests
requirements.txt              App dependencies
requirements-dev.txt          Test and notebook dependencies
```

## Database

SQLite is included with Python. On first launch, the app creates and seeds the database if it is missing. Existing records are preserved. To use a different database, set `CRICKET_DB_PATH` to an absolute file path before launching.

For a separate SQL-only installation, run `sql/schema.sql` followed by `sql/sample_data.sql` against an empty SQLite database. Do not load the sample inserts into the populated database. Back up any edits before replacing a database.

The main tables are teams, venues, series, players, matches, innings, batting, bowling, fielding and partnerships. The views `match_context`, `batting_matches`, `bowling_matches` and `player_format_stats` simplify joins and aggregate calculations. Foreign keys and indexes support integrity and common lookups. SQL inputs are bound for writes. The custom query interface permits read-only statements with a three-second execution budget and a 1,000-row display cap.

## Demo walkthrough

1. Start the app and open the Home page.
2. Open Live matches and expand an innings to inspect the batting and bowling tables.
3. Open Top player stats and switch between ODI runs and T20 wickets.
4. Expand Advanced Tools, open SQL practice, select Q21 and run it. Try a custom read-only query and download its CSV.
5. Open Data management, create a temporary player, update the record, then delete it.
6. With a configured key, explore the live match and player statistics pages.

## SQL notebook and assumptions

Open `Cric_buzz.ipynb` in Jupyter with the project folder as the working directory. The saved outputs show the first ten rows for each exercise. To rerun it, install `requirements-dev.txt` and select a Python kernel from the same environment. The notebook also works when launched from the notebooks subfolder.

The exercises use the following definitions.

- Recent dates are measured from the latest match date in the dataset. The seven-day window includes that date.
- Batting average is runs divided by dismissals. Strike rate is runs per 100 balls. Economy is runs per six legal balls.
- Home matches use the team's country and the venue country. A neutral venue counts as away for this exercise.
- Close matches have a run margin below 50 or a wicket margin below 5. Matches batted and total appearances are shown separately.
- Q14 requires at least four overs in each qualifying match and at least three qualifying matches at a venue.
- Q21 uses the specified batting and bowling weights. Fielding awards one point per catch and two per stumping or run-out. Non-bowlers receive zero bowling points.
- Q22 reports run and wicket margins separately. Venue splits show the first batting team and chasing results.
- Q23 compares match-level runs and strike rates over the last five and ten batting matches. Excellent form requires a 20% run improvement and a non-decreasing strike rate. Good form requires an improvement in runs, average form allows a decline up to 20%, and the rest is poor form.
- Q24 counts stands above 50 as successful. Q25 uses quarters with at least three batting matches and requires six qualifying quarters. A change above or below 5% marks a quarter as improving or declining. The career phase uses a linear slope of more than 0.5 or less than -0.5 runs per quarter.

## Validation

```bash
python -m pip install -r requirements-dev.txt
python -m pytest -q
```

The automated suite checks database integrity, all 25 queries, CRUD operations, query restrictions and mocked API responses. Live API access requires a valid key and an active subscription. The included data is suitable for demonstration and learning.

