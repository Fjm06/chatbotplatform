# Askari Copilot — Intern Setup Guide

## What you're building
An HR chatbot built on Open WebUI. You'll add features and submit PRs back.

---

## Step 0 — Install these first

| Tool | Why you need it | Get it |
|------|-----------------|--------|
| Git | Clone the repo | https://git-scm.com |
| Node.js 18+ | Frontend | https://nodejs.org |
| Python 3.11 | Backend | https://www.python.org/downloads/release/python-3119 |
| Docker Desktop | MySQL + Qdrant databases | https://www.docker.com/products/docker-desktop |
| Ollama | Local AI embeddings (bge-m3) | https://ollama.com |

---

## Step 1 — Start the databases

Open a terminal in **this folder** (openwebui-handoff) and run:

```
docker compose up -d
```

This starts two containers: MySQL on port 3306 and Qdrant on port 6333. They run silently in the background. You only need to do this once per machine restart.

You also need a `.env` file in this folder for Docker credentials:

```
MYSQL_ROOT_PASSWORD=<ask project owner>
MYSQL_USER=<ask project owner>
MYSQL_PASSWORD=<ask project owner>
```

---

## Step 2 — Clone the repo

```
git clone <repo-url>
cd open-webui
```

---

## Step 3 — Set up environment variables

Copy the example env file and fill it in:

```
copy .env.example .env
```

Open `.env` and replace `<user>` and `<password>` in `DATABASE_URL` with the credentials the project owner gave you. Leave everything else as-is.

---

## Step 4 — Install frontend dependencies

From the open-webui folder:

```
npm install
```

---

## Step 5 — Set up the Python backend

```
python -m venv backend\.venv
backend\.venv\Scripts\pip install -r backend\requirements.txt
```

This takes 5–10 minutes the first time.

---

## Step 6 — Pull the embedding model

```
ollama pull bge-m3
```

This downloads a 1.2 GB model used for document search. One-time download.

---

## Step 7 — Run the app

```
.\start-all.ps1
```

Wait about 30 seconds, then open **http://localhost:5174** in your browser.

The first startup also runs database migrations automatically — this is normal and takes a few extra seconds.

---

## Daily workflow

Once everything is installed, your daily routine is:

1. Make sure Docker Desktop is running
2. Run `docker compose up -d` (from this handoff folder) if containers stopped
3. Run `.\start-all.ps1` (from the open-webui folder)
4. Open http://localhost:5174

---

## Submitting your work

1. Create a branch: `git checkout -b feature/your-feature-name`
2. Make your changes, commit them
3. Push and open a PR against `main`

If you added new database tables or columns, include the Alembic migration files in your PR. The project owner's database will pick them up automatically on next restart.

---

## Troubleshooting

**"Database connection failed"**
Docker containers aren't running. Run `docker compose up -d` from this handoff folder.

**"Failed to embed / model not found"**
Run `ollama pull bge-m3` and make sure Ollama is running (`ollama serve`).

**"Python venv missing"**
Redo Step 5.

**Want to see errors?**
- Backend: `open-webui\backend\backend-err.log`
- Frontend: `open-webui\frontend.log`
