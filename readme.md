# UR Laundry

A group project to help University of Rochester students check laundry machine availability, track wash and dry cycles, and send pickup reminders.

## Running the server

From the repo root:

```
cd server
rm -rf .venv
python3 -m venv .venv
.venv/bin/python3 -m pip install -r requirements.txt
.venv/bin/python3 -m uvicorn app:app --reload --host 0.0.0.0 --port 8000
```
