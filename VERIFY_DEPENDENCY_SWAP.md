# Verify the Dependency Swap Actually Worked

Run this **after** `docker compose up -d` and starting the backend.

The goal of every check: prove the **new** backend (MySQL / Qdrant / local Ollama)
is really being used — and prove the **old** bundled one (SQLite / Chroma / Cloud)
stayed dead. OpenWebUI can silently fall back if a connection fails or a variable
name is wrong, so "the app loaded" is NOT proof. "Data showed up in the new backend" is.

---

## Check 1 — MySQL is the database (not SQLite)

**First-boot log watch (most important moment):**
On the first backend start after the swap, watch the logs for Alembic migrations
running against the empty MySQL DB, ending at head `a0b1c2d3e4f5`, with no errors,
then `Application startup complete`. Migration errors here = wrong `DATABASE_URL`
or missing `pymysql`.

**Look inside MySQL** (after creating an account + sending one chat):
```
docker exec -it <mysql_container> mysql -uaskari -paskari openwebui -e "SHOW TABLES; SELECT COUNT(*) FROM user; SELECT COUNT(*) FROM chat;"
```
Expect OpenWebUI's tables, and user/chat counts that climb as you use the app.

**Confirm SQLite stayed dead:**
Check the timestamp of the old `webui.db` (under `backend/open_webui/data/`).
It should be frozen at before the swap. If it keeps updating as you use the app,
you fell back to SQLite.

---

## Check 2 — Qdrant is the vector store (not Chroma)

**Open the Qdrant dashboard:** http://localhost:6333/dashboard
Before uploading anything: no real collections.

**Upload a test document** in OpenWebUI, then ask a question about it
(forces embedding + retrieval).

**Refresh the dashboard:** a collection should now appear with points/vectors in it.
Vectors landing in Qdrant after an upload = proof the data went to Qdrant.

**Confirm Chroma stayed dead:**
OpenWebUI's Chroma data lived under `backend/open_webui/data/vector_db/`.
After your upload, its timestamp should stay frozen. A new/updated Chroma file = fell back.

---

## Check 3 — local Ollama is wired (not Cloud)

- `ollama list` shows your model (e.g. `llama3.2:3b`).
- http://localhost:11434 responds with "Ollama is running".
- Send a test chat in OpenWebUI. If it answers → local Ollama is live.
- If it errors about a missing model → a Cloud-only model name is still configured;
  pull the right model or select `llama3.2:3b`.

---

## Check 4 — what the app THINKS it's using

On startup the backend logs usually name the configured vector DB and database.
Look for `qdrant` and your MySQL host. If you see `chroma` or a `sqlite://` path,
the env var didn't take (wrong name, or `.env` not loaded).

---

## Fall-back red flags (any one = it silently reverted, stop and fix config)

- [ ] `webui.db` timestamp keeps updating as you use the app
- [ ] New/updated Chroma folder after a document upload
- [ ] Empty MySQL tables after creating a user and chatting
- [ ] Empty Qdrant dashboard after uploading + querying a doc
- [ ] Logs name `chroma` or `sqlite://` instead of `qdrant` / `mysql`
- [ ] Chat errors about a missing model (Cloud-only model still set)

---

## The four pieces, all local when done

| Piece  | Before            | After                          |
|--------|-------------------|--------------------------------|
| DB     | SQLite (bundled)  | MySQL @ localhost:3306         |
| Vector | Chroma (bundled)  | Qdrant @ localhost:6333        |
| LLM    | Ollama Cloud      | local Ollama @ localhost:11434 |
| Docker | —                 | runs MySQL + Qdrant            |
