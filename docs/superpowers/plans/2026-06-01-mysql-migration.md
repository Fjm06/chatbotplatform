# MySQL Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace PostgreSQL with MySQL 8.x as Open WebUI's database while keeping PostgreSQL running as an untouched fallback.

**Architecture:** Two-class fix — a global SQLAlchemy `@compiles` override in `db.py` handles all `sa.String()` DDL issues dialect-transparently; manual column-type patches in each of the 20 affected Alembic migration files fix `sa.Text()` used as primary keys or indexed/FK columns (MySQL cannot index TEXT without a prefix length). A fresh MySQL container is started via Docker, `pymysql`/`aiomysql` installed, and `DATABASE_URL` switched in `.env`. PostgreSQL config is never touched.

**Tech Stack:** MySQL 8.0 (Docker), pymysql (sync driver), aiomysql (async driver), SQLAlchemy `@compiles` hook, Alembic migrations.

---

## Files Modified

| File | Change |
|------|--------|
| `backend/open_webui/internal/db.py` | Add `@compiles(String, 'mysql')` override |
| `backend/open_webui/migrations/versions/38d63c18f30f_add_oauth_session_table.py` | Text→String(255) on id, user_id |
| `backend/open_webui/migrations/versions/3781e22d8b01_update_message_table.py` | Text→String(255) on 2 id columns |
| `backend/open_webui/migrations/versions/374d2f66af06_add_prompt_history_table.py` | Text→String(255) on id (×2), prompt_id |
| `backend/open_webui/migrations/versions/37f288994c47_add_group_member_table.py` | Text→String(255) on id, group_id, user_id |
| `backend/open_webui/migrations/versions/3e0e00844bb0_add_knowledge_file_table.py` | Text→String(255) on id, knowledge_id, file_id |
| `backend/open_webui/migrations/versions/6283dc0e4d8d_add_channel_file_table.py` | Text→String(255) on id, channel_id, file_id |
| `backend/open_webui/migrations/versions/6a39f3d8e55c_add_knowledge_table.py` | Text→String(255) on id |
| `backend/open_webui/migrations/versions/57c599a3cb57_add_channel_table.py` | Text→String(255) on 2 id columns |
| `backend/open_webui/migrations/versions/9f0c9cd09105_add_note_table.py` | Text→String(255) on id |
| `backend/open_webui/migrations/versions/b10670c03dd5_update_user_table.py` | Text→String(255) on id, user_id |
| `backend/open_webui/migrations/versions/922e7a387820_add_group_table.py` | Text→String(255) on id |
| `backend/open_webui/migrations/versions/af906e964978_add_feedback_table.py` | Text→String(255) on id |
| `backend/open_webui/migrations/versions/8452d01d26d7_add_chat_message_table.py` | Text→String(255) on id, chat_id, user_id, model_id |
| `backend/open_webui/migrations/versions/90ef40d4714e_update_channel_and_channel_members_table.py` | Text→String(255) on id, channel_id |
| `backend/open_webui/migrations/versions/c1d2e3f4a5b6_add_shared_chat_table.py` | Text→String(255) on id, chat_id |
| `backend/open_webui/migrations/versions/c440947495f3_add_chat_file_table.py` | Text→String(255) on id, chat_id, file_id |
| `backend/open_webui/migrations/versions/f1e2d3c4b5a6_add_access_grant_table.py` | Text→String(255) on id |
| `backend/open_webui/migrations/versions/d4e5f6a7b8c9_add_automation_tables.py` | Text→String(255) on 2 id columns |
| `backend/open_webui/migrations/versions/56359461a091_add_calendar_tables.py` | Text→String(255) on id (×3), calendar_id |
| `backend/open_webui/migrations/versions/4de81c2a3af1_add_pinned_note_table.py` | Text→String(255) on id, note_id |
| `.env` | DATABASE_URL → mysql+pymysql://... |
| `MYSQL_PATCHES.md` | Patch record for future upgrades |

**Not patched** (handled by global compiler override): `7e5b5dc7342b_init.py`, `1af9b942657b_migrate_tags.py`, `242a2047eae0_update_chat_table.py`, `374d2f66af06_add_prompt_history_table.py` (String() part), `6a39f3d8e55c_add_knowledge_table.py` (String() part), `b10670c03dd5_update_user_table.py` (String() part), `a1b2c3d4e5f6_add_skill_table.py`.

---

## Task 1: Start Docker Desktop + Spin Up MySQL Container

**Files:**
- Create: `docker-compose.mysql.yml` (project root)

- [ ] **Step 1: Start Docker Desktop service**

```powershell
Start-Service "com.docker.service"
Start-Sleep -Seconds 5
# Then launch Docker Desktop app to initialize the engine:
Start-Process "D:\Docker\Docker Desktop.exe"
```

Wait ~30 seconds for Docker Desktop to fully start, then verify:
```powershell
docker ps
```
Expected: empty table (no containers yet), no connection error.

- [ ] **Step 2: Create `docker-compose.mysql.yml`**

```yaml
services:
  mysql:
    image: mysql:8.0
    container_name: openwebui-mysql
    restart: unless-stopped
    environment:
      MYSQL_ROOT_PASSWORD: rootpassword
      MYSQL_DATABASE: openwebui
      MYSQL_USER: askari
      MYSQL_PASSWORD: askari
    ports:
      - "3306:3306"
    command: >
      --character-set-server=utf8mb4
      --collation-server=utf8mb4_unicode_ci
      --default-authentication-plugin=mysql_native_password
    volumes:
      - openwebui_mysql_data:/var/lib/mysql

volumes:
  openwebui_mysql_data:
```

Save to `C:\Users\momih\projects\open-webui\docker-compose.mysql.yml`.

- [ ] **Step 3: Start MySQL container**

```powershell
cd C:\Users\momih\projects\open-webui
docker compose -f docker-compose.mysql.yml up -d
```

Expected output: `Container openwebui-mysql  Started`

- [ ] **Step 4: Wait for MySQL to be ready (~20s), then verify**

```powershell
Start-Sleep -Seconds 20
docker exec openwebui-mysql mysql -uaskari -paskari -e "SELECT VERSION(); SHOW DATABASES;" openwebui
```

Expected: MySQL version 8.0.x and `openwebui` in the database list.

---

## Task 2: Class 1 Fix — Global `@compiles` Override in `db.py`

**Files:**
- Modify: `backend/open_webui/internal/db.py` (add after existing imports, before engine creation)

- [ ] **Step 1: Add the MySQL String compiler override**

In `backend/open_webui/internal/db.py`, add these lines immediately after the `from sqlalchemy import Dialect, create_engine, MetaData, event, types` import line (line 29), inserting them before the `from sqlalchemy.ext.asyncio` line:

```python
from sqlalchemy.ext.compiler import compiles
from sqlalchemy import String as _SAString

@compiles(_SAString, 'mysql')
def _mysql_varchar(element, compiler, **kw):
    """Make bare String() emit VARCHAR(255) on MySQL instead of invalid bare VARCHAR."""
    if not element.length:
        element = element.copy()
        element.length = 255
    return compiler.visit_VARCHAR(element, **kw)
```

This is dialect-specific — PostgreSQL and SQLite are completely unaffected. The hook fires only when Alembic or SQLAlchemy generates DDL for the MySQL dialect.

---

## Task 3: Class 2 Patches — Migration Files (Batch 1: Tables with PKs + FKs)

### 3a: `38d63c18f30f_add_oauth_session_table.py`

- [ ] **Change `id` PK and `user_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/38d63c18f30f_add_oauth_session_table.py`

Change line 48:
```python
# OLD:
        sa.Column('id', sa.Text(), primary_key=True, nullable=False, unique=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True, nullable=False, unique=True),
```

Change line 50–53 (the user_id column):
```python
# OLD:
        sa.Column(
            'user_id',
            sa.Text(),
            sa.ForeignKey('user.id', ondelete='CASCADE'),
# NEW:
        sa.Column(
            'user_id',
            sa.String(255),
            sa.ForeignKey('user.id', ondelete='CASCADE'),
```

### 3b: `3781e22d8b01_update_message_table.py`

- [ ] **Change 2 `id` PKs from Text to String(255)**

File: `backend/open_webui/migrations/versions/3781e22d8b01_update_message_table.py`

Both `id` columns that have `primary_key=True` — change `sa.Text()` → `sa.String(255)`:
```python
# OLD (appears twice, line ~37 and ~46):
        sa.Column('id', sa.Text(), nullable=False, primary_key=True, unique=True),
# NEW (both occurrences):
        sa.Column('id', sa.String(255), nullable=False, primary_key=True, unique=True),
```

### 3c: `374d2f66af06_add_prompt_history_table.py`

- [ ] **Change 2 `id` PKs and `prompt_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/374d2f66af06_add_prompt_history_table.py`

Lines ~57 and ~75 (id as Text PK):
```python
# OLD:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW (both occurrences):
        sa.Column('id', sa.String(255), primary_key=True),
```

Line ~76 (prompt_id with index=True):
```python
# OLD:
        sa.Column('prompt_id', sa.Text(), nullable=False, index=True),
# NEW:
        sa.Column('prompt_id', sa.String(255), nullable=False, index=True),
```

### 3d: `37f288994c47_add_group_member_table.py`

- [ ] **Change `id` PK and FK columns `group_id`, `user_id` from Text to String(255)**

File: `backend/open_webui/migrations/versions/37f288994c47_add_group_member_table.py`

```python
# OLD id:
        sa.Column('id', sa.Text(), primary_key=True, unique=True, nullable=False),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True, unique=True, nullable=False),

# OLD group_id FK:
        sa.Column('group_id', sa.Text(), sa.ForeignKey('group.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('group_id', sa.String(255), sa.ForeignKey('group.id', ondelete='CASCADE'), nullable=False),

# OLD user_id FK:
        sa.Column('user_id', sa.Text(), sa.ForeignKey('user.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('user_id', sa.String(255), sa.ForeignKey('user.id', ondelete='CASCADE'), nullable=False),
```

### 3e: `3e0e00844bb0_add_knowledge_file_table.py`

- [ ] **Change `id` PK and FK columns `knowledge_id`, `file_id` from Text to String(255)**

File: `backend/open_webui/migrations/versions/3e0e00844bb0_add_knowledge_file_table.py`

```python
# OLD id:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),

# OLD knowledge_id FK:
        sa.Column('knowledge_id', sa.Text(), sa.ForeignKey('knowledge.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('knowledge_id', sa.String(255), sa.ForeignKey('knowledge.id', ondelete='CASCADE'), nullable=False),

# OLD file_id FK:
        sa.Column('file_id', sa.Text(), sa.ForeignKey('file.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('file_id', sa.String(255), sa.ForeignKey('file.id', ondelete='CASCADE'), nullable=False),
```

### 3f: `6283dc0e4d8d_add_channel_file_table.py`

- [ ] **Change `id` PK and FK columns `channel_id`, `file_id` from Text to String(255)**

File: `backend/open_webui/migrations/versions/6283dc0e4d8d_add_channel_file_table.py`

```python
# OLD id:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),

# OLD channel_id FK:
        sa.Column('channel_id', sa.Text(), sa.ForeignKey('channel.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('channel_id', sa.String(255), sa.ForeignKey('channel.id', ondelete='CASCADE'), nullable=False),

# OLD file_id FK:
        sa.Column('file_id', sa.Text(), sa.ForeignKey('file.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('file_id', sa.String(255), sa.ForeignKey('file.id', ondelete='CASCADE'), nullable=False),
```

### 3g: `6a39f3d8e55c_add_knowledge_table.py`

- [ ] **Change `id` PK from Text to String(255)**

File: `backend/open_webui/migrations/versions/6a39f3d8e55c_add_knowledge_table.py`

```python
# OLD:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),
```

(The `sa.String()` columns in this file are handled by the @compiles override — do not touch them.)

---

## Task 4: Class 2 Patches — Migration Files (Batch 2: Remaining Tables)

### 4a: `57c599a3cb57_add_channel_table.py`

- [ ] **Change 2 `id` PKs from Text to String(255)**

File: `backend/open_webui/migrations/versions/57c599a3cb57_add_channel_table.py`

Both `id` columns that have `primary_key=True`:
```python
# OLD (both occurrences):
        sa.Column('id', sa.Text(), nullable=False, primary_key=True, unique=True),
# NEW (both occurrences):
        sa.Column('id', sa.String(255), nullable=False, primary_key=True, unique=True),
```

### 4b: `9f0c9cd09105_add_note_table.py`

- [ ] **Change `id` PK from Text to String(255)**

File: `backend/open_webui/migrations/versions/9f0c9cd09105_add_note_table.py`

```python
# OLD:
        sa.Column('id', sa.Text(), nullable=False, primary_key=True, unique=True),
# NEW:
        sa.Column('id', sa.String(255), nullable=False, primary_key=True, unique=True),
```

### 4c: `b10670c03dd5_update_user_table.py`

- [ ] **Change `id` PK and `user_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/b10670c03dd5_update_user_table.py`

```python
# OLD id PK (~line 131):
        sa.Column('id', sa.Text(), primary_key=True, unique=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True, unique=True),

# OLD user_id FK (~line 132):
        sa.Column('user_id', sa.Text(), sa.ForeignKey('user.id', ondelete='CASCADE')),
# NEW:
        sa.Column('user_id', sa.String(255), sa.ForeignKey('user.id', ondelete='CASCADE')),
```

(The `sa.String()` add_column calls in this file are handled by the @compiles override.)

### 4d: `922e7a387820_add_group_table.py`

- [ ] **Change `id` PK from Text to String(255)**

File: `backend/open_webui/migrations/versions/922e7a387820_add_group_table.py`

```python
# OLD:
        sa.Column('id', sa.Text(), nullable=False, primary_key=True, unique=True),
# NEW:
        sa.Column('id', sa.String(255), nullable=False, primary_key=True, unique=True),
```

### 4e: `af906e964978_add_feedback_table.py`

- [ ] **Change `id` PK from Text to String(255)**

File: `backend/open_webui/migrations/versions/af906e964978_add_feedback_table.py`

```python
# OLD:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),
```

### 4f: `8452d01d26d7_add_chat_message_table.py`

- [ ] **Change `id` PK and 3 indexed columns from Text to String(255)**

File: `backend/open_webui/migrations/versions/8452d01d26d7_add_chat_message_table.py`

```python
# OLD id PK:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),

# OLD chat_id (index=True):
        sa.Column('chat_id', sa.Text(), nullable=False, index=True),
# NEW:
        sa.Column('chat_id', sa.String(255), nullable=False, index=True),

# OLD user_id (index=True):
        sa.Column('user_id', sa.Text(), index=True),
# NEW:
        sa.Column('user_id', sa.String(255), index=True),

# OLD model_id (index=True):
        sa.Column('model_id', sa.Text(), nullable=True, index=True),
# NEW:
        sa.Column('model_id', sa.String(255), nullable=True, index=True),
```

### 4g: `90ef40d4714e_update_channel_and_channel_members_table.py`

- [ ] **Change `id` PK and `channel_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/90ef40d4714e_update_channel_and_channel_members_table.py`

```python
# OLD id PK:
        sa.Column('id', sa.Text(), primary_key=True, unique=True, nullable=False),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True, unique=True, nullable=False),

# OLD channel_id FK:
        sa.Column('channel_id', sa.Text(), sa.ForeignKey('channel.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('channel_id', sa.String(255), sa.ForeignKey('channel.id', ondelete='CASCADE'), nullable=False),
```

### 4h: `c1d2e3f4a5b6_add_shared_chat_table.py`

- [ ] **Change `id` PK and `chat_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/c1d2e3f4a5b6_add_shared_chat_table.py`

```python
# OLD id PK:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),

# OLD chat_id FK:
        sa.Column('chat_id', sa.Text(), sa.ForeignKey('chat.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('chat_id', sa.String(255), sa.ForeignKey('chat.id', ondelete='CASCADE'), nullable=False),
```

### 4i: `c440947495f3_add_chat_file_table.py`

- [ ] **Change `id` PK and FK columns `chat_id`, `file_id` from Text to String(255)**

File: `backend/open_webui/migrations/versions/c440947495f3_add_chat_file_table.py`

```python
# OLD id PK:
        sa.Column('id', sa.Text(), primary_key=True),
# NEW:
        sa.Column('id', sa.String(255), primary_key=True),

# OLD chat_id FK:
        sa.Column('chat_id', sa.Text(), sa.ForeignKey('chat.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('chat_id', sa.String(255), sa.ForeignKey('chat.id', ondelete='CASCADE'), nullable=False),

# OLD file_id FK:
        sa.Column('file_id', sa.Text(), sa.ForeignKey('file.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('file_id', sa.String(255), sa.ForeignKey('file.id', ondelete='CASCADE'), nullable=False),
```

### 4j: `f1e2d3c4b5a6_add_access_grant_table.py`

- [ ] **Change `id` PK from Text to String(255)**

File: `backend/open_webui/migrations/versions/f1e2d3c4b5a6_add_access_grant_table.py`

```python
# OLD:
            sa.Column('id', sa.Text(), nullable=False, primary_key=True),
# NEW:
            sa.Column('id', sa.String(255), nullable=False, primary_key=True),
```

### 4k: `d4e5f6a7b8c9_add_automation_tables.py`

- [ ] **Change 2 `id` PKs from Text to String(255)**

File: `backend/open_webui/migrations/versions/d4e5f6a7b8c9_add_automation_tables.py`

```python
# OLD (appears twice, ~line 22 and ~line 37):
        sa.Column('id', sa.Text(), primary_key=True),
# NEW (both occurrences):
        sa.Column('id', sa.String(255), primary_key=True),
```

### 4l: `56359461a091_add_calendar_tables.py`

- [ ] **Change 3 `id` PKs and `calendar_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/56359461a091_add_calendar_tables.py`

All `id` columns defined as `sa.Text(), nullable=False` with a `PrimaryKeyConstraint('id')`:
```python
# OLD (3 occurrences in 3 different create_table calls):
        sa.Column('id', sa.Text(), nullable=False),
# NEW:
        sa.Column('id', sa.String(255), nullable=False),

# OLD calendar_id (FK column used in index):
        sa.Column('calendar_id', sa.Text(), nullable=False),
# NEW:
        sa.Column('calendar_id', sa.String(255), nullable=False),
```

### 4m: `4de81c2a3af1_add_pinned_note_table.py`

- [ ] **Change `id` PK and `note_id` FK from Text to String(255)**

File: `backend/open_webui/migrations/versions/4de81c2a3af1_add_pinned_note_table.py`

```python
# OLD id PK:
        sa.Column('id', sa.Text(), nullable=False),   # has PrimaryKeyConstraint('id')
# NEW:
        sa.Column('id', sa.String(255), nullable=False),

# OLD note_id FK:
        sa.Column('note_id', sa.Text(), sa.ForeignKey('note.id', ondelete='CASCADE'), nullable=False),
# NEW:
        sa.Column('note_id', sa.String(255), sa.ForeignKey('note.id', ondelete='CASCADE'), nullable=False),
```

---

## Task 5: Install MySQL Python Drivers

- [ ] **Install pymysql and aiomysql into the venv**

```powershell
C:\Users\momih\projects\open-webui\backend\.venv\Scripts\pip.exe install pymysql aiomysql
```

Expected output: `Successfully installed pymysql-x.x.x aiomysql-x.x.x`

- [ ] **Verify imports work**

```powershell
C:\Users\momih\projects\open-webui\backend\.venv\Scripts\python.exe -c "import pymysql; import aiomysql; print('pymysql', pymysql.__version__); print('aiomysql OK')"
```

Expected: version strings printed, no ImportError.

---

## Task 6: Switch DATABASE_URL in `.env`

- [ ] **Update `.env` — change DATABASE_URL, keep PostgreSQL line commented as fallback**

File: `C:\Users\momih\projects\open-webui\.env`

Replace the existing `DATABASE_URL` line:
```dotenv
# MySQL (active)
DATABASE_URL=mysql+pymysql://askari:askari@127.0.0.1:3306/openwebui?charset=utf8mb4

# PostgreSQL fallback — do NOT delete; revert to this line if MySQL has issues
# DATABASE_URL=postgresql://askari:askari@localhost:5432/openwebui
```

**Note:** `DATABASE_SCHEMA` must NOT be set (MySQL doesn't support PostgreSQL-style schemas). Verify it's absent from `.env` — it defaults to `None` in `env.py` which is correct.

---

## Task 7: Write `MYSQL_PATCHES.md` Patch Record

- [ ] **Create `MYSQL_PATCHES.md` at project root**

This file must be complete enough for a future engineer to re-apply patches after an OpenWebUI upgrade.

```markdown
# MySQL Compatibility Patches — Open WebUI

Recorded for re-application after each OpenWebUI upgrade.
Applied to: **v0.9.5**  
Date: **2026-06-01**

---

## Background

Open WebUI targets PostgreSQL/SQLite. MySQL fails on two DDL patterns:
1. `sa.String()` without length → MySQL requires `VARCHAR(n)` 
2. `sa.Text()` as primary key or indexed column → MySQL cannot index TEXT without prefix length

---

## Class 1 Fix — Global Compiler Override (upgrade-safe, no file edits needed)

**File:** `backend/open_webui/internal/db.py`

Add after the `from sqlalchemy import ...` import block:

```python
from sqlalchemy.ext.compiler import compiles
from sqlalchemy import String as _SAString

@compiles(_SAString, 'mysql')
def _mysql_varchar(element, compiler, **kw):
    """Make bare String() emit VARCHAR(255) on MySQL instead of invalid bare VARCHAR."""
    if not element.length:
        element = element.copy()
        element.length = 255
    return compiler.visit_VARCHAR(element, **kw)
```

**Re-apply after upgrade:** Only if the db.py import section changes. Check: `grep -n "from sqlalchemy import" backend/open_webui/internal/db.py`.

**Covers these migration files (no file edit needed):**
- `7e5b5dc7342b_init.py` — 21 bare String() columns
- `1af9b942657b_migrate_tags.py` — 6 bare String() columns
- `242a2047eae0_update_chat_table.py` — 2 bare String() columns
- `374d2f66af06_add_prompt_history_table.py` — 8 bare String() columns
- `6a39f3d8e55c_add_knowledge_table.py` — 3 bare String() columns
- `b10670c03dd5_update_user_table.py` — 4 bare String() columns
- `a1b2c3d4e5f6_add_skill_table.py` — 2 bare String() columns

---

## Class 2 Fix — File-by-File Patches (must re-check on each upgrade)

**Rule for re-applying:** After each upgrade, run:
```
grep -rn "sa\.Text().*primary_key\|primary_key.*sa\.Text()" backend/open_webui/migrations/versions/
grep -rn "sa\.Text().*index=True\|index=True.*sa\.Text()" backend/open_webui/migrations/versions/
```
Any hits in NEW migration files need the same Text→String(255) treatment below.

### `38d63c18f30f_add_oauth_session_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `user_id` (FK + index) | `sa.Text()` | `sa.String(255)` |

### `3781e22d8b01_update_message_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK, table 1) | `sa.Text()` | `sa.String(255)` |
| `id` (PK, table 2) | `sa.Text()` | `sa.String(255)` |

### `374d2f66af06_add_prompt_history_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK, table 1) | `sa.Text()` | `sa.String(255)` |
| `id` (PK, table 2) | `sa.Text()` | `sa.String(255)` |
| `prompt_id` (index=True) | `sa.Text()` | `sa.String(255)` |

### `37f288994c47_add_group_member_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `group_id` (FK) | `sa.Text()` | `sa.String(255)` |
| `user_id` (FK) | `sa.Text()` | `sa.String(255)` |

### `3e0e00844bb0_add_knowledge_file_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `knowledge_id` (FK + index) | `sa.Text()` | `sa.String(255)` |
| `file_id` (FK + index) | `sa.Text()` | `sa.String(255)` |

### `6283dc0e4d8d_add_channel_file_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `channel_id` (FK + index) | `sa.Text()` | `sa.String(255)` |
| `file_id` (FK + index) | `sa.Text()` | `sa.String(255)` |

### `6a39f3d8e55c_add_knowledge_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |

### `57c599a3cb57_add_channel_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK, channel table) | `sa.Text()` | `sa.String(255)` |
| `id` (PK, channel_member table) | `sa.Text()` | `sa.String(255)` |

### `9f0c9cd09105_add_note_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |

### `b10670c03dd5_update_user_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK, new table) | `sa.Text()` | `sa.String(255)` |
| `user_id` (FK, new table) | `sa.Text()` | `sa.String(255)` |

### `922e7a387820_add_group_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |

### `af906e964978_add_feedback_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |

### `8452d01d26d7_add_chat_message_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `chat_id` (index=True) | `sa.Text()` | `sa.String(255)` |
| `user_id` (index=True) | `sa.Text()` | `sa.String(255)` |
| `model_id` (index=True) | `sa.Text()` | `sa.String(255)` |

### `90ef40d4714e_update_channel_and_channel_members_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `channel_id` (FK) | `sa.Text()` | `sa.String(255)` |

### `c1d2e3f4a5b6_add_shared_chat_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `chat_id` (FK) | `sa.Text()` | `sa.String(255)` |

### `c440947495f3_add_chat_file_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `chat_id` (FK + index) | `sa.Text()` | `sa.String(255)` |
| `file_id` (FK + index) | `sa.Text()` | `sa.String(255)` |

### `f1e2d3c4b5a6_add_access_grant_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |

### `d4e5f6a7b8c9_add_automation_tables.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK, automation table) | `sa.Text()` | `sa.String(255)` |
| `id` (PK, automation_action table) | `sa.Text()` | `sa.String(255)` |

### `56359461a091_add_calendar_tables.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK, calendar table) | `sa.Text()` | `sa.String(255)` |
| `id` (PK, calendar_event table) | `sa.Text()` | `sa.String(255)` |
| `id` (PK, calendar_event_attendee table) | `sa.Text()` | `sa.String(255)` |
| `calendar_id` (FK) | `sa.Text()` | `sa.String(255)` |

### `4de81c2a3af1_add_pinned_note_table.py`
| Column | Old | New |
|--------|-----|-----|
| `id` (PK) | `sa.Text()` | `sa.String(255)` |
| `note_id` (FK) | `sa.Text()` | `sa.String(255)` |

---

## Post-Upgrade Checklist

After any `git pull` / OpenWebUI version bump:
1. `grep -n "sa\.Text().*primary_key\|primary_key.*sa\.Text()" backend/open_webui/migrations/versions/*.py` → patch new hits
2. `grep -n "sa\.Text().*index=True\|ForeignKey.*sa\.Text()" backend/open_webui/migrations/versions/*.py` → patch new hits
3. Check if `db.py` import block changed → re-add @compiles override if lost
4. Restart backend against empty MySQL dev DB to confirm migrations run clean before deploying
```

---

## Task 8: Kill Old Backend + Start Fresh, Watch Migrations

- [ ] **Step 1: Kill any running backend process**

```powershell
Get-Process -Name python -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq "" } | Stop-Process -Force
```

- [ ] **Step 2: Clear the Alembic version table (fresh MySQL DB has none — this is a no-op, but confirm DB is empty)**

```powershell
docker exec openwebui-mysql mysql -uaskari -paskari openwebui -e "SHOW TABLES;"
```

Expected: `Empty set` — no tables yet. If any tables exist, the DB is not fresh. In that case, drop and recreate:
```powershell
docker exec openwebui-mysql mysql -uroot -prootpassword -e "DROP DATABASE openwebui; CREATE DATABASE openwebui CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
```

- [ ] **Step 3: Start backend and watch migration output in real-time**

```powershell
C:\Users\momih\projects\open-webui\backend\.venv\Scripts\python.exe start.py 2>&1
```

Run this in a visible terminal (not hidden) so you can read every line.

**Watch for:**
- `INFO [alembic.runtime.migration] Running upgrade ...` lines — one per migration step, from `7e5b5dc7342b` to `a0b1c2d3e4f5`
- **STOP condition:** Any `ERROR`, `OperationalError`, `sqlalchemy.exc`, or `ProgrammingError` line — copy the full traceback and stop
- **Success condition:** `INFO: Application startup complete.` — all migrations ran clean

- [ ] **Step 4: Verify health endpoint**

```powershell
# In a second PowerShell window after startup completes:
Invoke-RestMethod http://localhost:8080/health
```

Expected: `@{status=True}`

- [ ] **Step 5: Verify MySQL has tables**

```powershell
docker exec openwebui-mysql mysql -uaskari -paskari openwebui -e "SHOW TABLES; SELECT COUNT(*) as table_count FROM information_schema.tables WHERE table_schema='openwebui';"
```

Expected: 20+ tables listed, table_count > 0.
```
