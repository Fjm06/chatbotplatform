# MySQL Migration Patch Record — Open WebUI v0.9.5

This file documents every change made to migrate from PostgreSQL to MySQL 8.0.
On a future upgrade, apply the same patches to any new migration files that contain
`sa.Text()` on a column that is a primary key, indexed, unique-constrained, or a
foreign key (MySQL cannot index TEXT without a prefix length).

---

## Infrastructure changes (permanent — apply once)

### `backend/open_webui/internal/db.py` — Peewee URL translation

In `handle_peewee_migration()`, changed:
```python
db = register_connection(normalized_url.replace('postgresql://', 'postgres://'))
```
to:
```python
peewee_url = (normalized_url
    .replace('postgresql://', 'postgres://')
    .replace('mysql+pymysql://', 'mysql://')
    .replace('mysql+aiomysql://', 'mysql://'))
db = register_connection(peewee_url)
```
Peewee only understands `mysql://`, not SQLAlchemy's `mysql+pymysql://`.

### `backend/open_webui/internal/db.py` — MySQL String compiler override

Added after the `from sqlalchemy import ...` block:
```python
from sqlalchemy import String as _SAString
from sqlalchemy.ext.compiler import compiles

@compiles(_SAString, 'mysql')
def _mysql_varchar(element, compiler, **kw):
    """Make bare String() emit VARCHAR(255) on MySQL — PostgreSQL/SQLite unaffected."""
    if not element.length:
        element = element.copy()
        element.length = 255
    return compiler.visit_VARCHAR(element, **kw)
```
Handles all bare `sa.String()` (no length) calls in every migration file.

### `backend/open_webui/internal/wrappers.py` — MySQL support in `register_connection`

Added MySQL branch (after the SQLite branch):
```python
elif isinstance(db, MySQLDatabase):
    db.autoconnect = True
    db.reuse_if_open = True
    log.info('Connected to MySQL database')
```

---

## Class 2 — Alembic migration patches

### Identifying new patches after an upgrade

Run this grep on newly added migration files:
```bash
grep -rn "sa\.Text().*primary_key\|primary_key.*sa\.Text()\|sa\.Text().*unique=True\|unique=True.*sa\.Text()\|sa\.Text().*index=True\|index=True.*sa\.Text()\|sa\.Text(),\s*sa\.ForeignKey" backend/open_webui/migrations/versions/
```

Also check for `sa.Text()` columns whose names appear in:
- `PrimaryKeyConstraint(...)` calls in the same file
- `sa.UniqueConstraint(...)` calls
- `op.create_index(...)` calls (including composite indexes — see `provider`, `parent_id` examples below)
- `sa.Index(...)` calls inside `op.create_table()` blocks

### Complete Alembic patch table

| File | Table | Column | Old | New | Reason |
|------|-------|--------|-----|-----|--------|
| `7e5b5dc7342b_init` | `chat` | `share_id` | `Text()` | `String(255)` | `UniqueConstraint('share_id')` |
| `7e5b5dc7342b_init` | `model` | `id` | `Text()` | `String(255)` | `PrimaryKeyConstraint('id')` |
| `7e5b5dc7342b_init` | `user` | `oauth_sub` | `Text()` | `String(255)` | `UniqueConstraint('oauth_sub')` |
| `1af9b942657b_migrate_tags` | `chat` | `meta` | `JSON NOT NULL DEFAULT '{}'` | `JSON nullable=True` on MySQL | MySQL JSON columns cannot have string-literal server_default |
| `57c599a3cb57_add_channel_table` | `channel` | `id` | `Text()` | `String(255)` | PK |
| `57c599a3cb57_add_channel_table` | `message` | `id` | `Text()` | `String(255)` | PK |
| `922e7a387820_add_group_table` | `group` | `id` | `Text()` | `String(255)` | PK |
| `af906e964978_add_feedback_table` | `feedback` | `id` | `Text()` | `String(255)` | PK |
| `c69f45358db4_add_folder_table` | `folder` | `id` | `Text()` | `String(255)` | `PrimaryKeyConstraint('id','user_id')` |
| `c69f45358db4_add_folder_table` | `folder` | `user_id` | `Text()` | `String(255)` | `PrimaryKeyConstraint('id','user_id')` |
| `c69f45358db4_add_folder_table` | `chat` | `folder_id` | `Text()` | `String(255)` | indexed by `018012973d35` (`folder_id_idx`) |
| `38d63c18f30f_add_oauth_session_table` | `oauth_session` | `id` | `Text()` | `String(255)` | PK |
| `38d63c18f30f_add_oauth_session_table` | `oauth_session` | `user_id` | `Text()` | `String(255)` | FK + `idx_oauth_session_user_id` |
| `38d63c18f30f_add_oauth_session_table` | `oauth_session` | `provider` | `Text()` | `String(255)` | composite index `idx_oauth_session_user_provider` |
| `9f0c9cd09105_add_note_table` | `note` | `id` | `Text()` | `String(255)` | PK |
| `3781e22d8b01_update_message_table` | `message_reaction` | `id` | `Text()` | `String(255)` | PK |
| `3781e22d8b01_update_message_table` | `channel_member` | `id` | `Text()` | `String(255)` | PK |
| `b10670c03dd5_update_user_table` | `api_key` | `id` | `Text()` | `String(255)` | PK |
| `b10670c03dd5_update_user_table` | `api_key` | `user_id` | `Text()` | `String(255)` | FK |
| `b10670c03dd5_update_user_table` | `api_key` | `key` | `Text()` | `String(255)` | `unique=True` |
| `90ef40d4714e_update_channel_and_members` | `channel_webhook` | `id` | `Text()` | `String(255)` | PK |
| `90ef40d4714e_update_channel_and_members` | `channel_webhook` | `channel_id` | `Text()` | `String(255)` | FK |
| `6a39f3d8e55c_add_knowledge_table` | `knowledge` | `id` | `Text()` | `String(255)` | PK |
| `81cc2ce44d79_update_channel_file_and_knowledge` | `channel_file` | `message_id` | `Text()` | `String(255)` | FK to `message.id` |
| `6283dc0e4d8d_add_channel_file_table` | `channel_file` | `id` | `Text()` | `String(255)` | PK |
| `6283dc0e4d8d_add_channel_file_table` | `channel_file` | `user_id` | `Text()` | `String(255)` | `sa.Index('ix_channel_file_user_id', ...)` |
| `6283dc0e4d8d_add_channel_file_table` | `channel_file` | `channel_id` | `Text()` | `String(255)` | FK + `ix_channel_file_channel_id` |
| `6283dc0e4d8d_add_channel_file_table` | `channel_file` | `file_id` | `Text()` | `String(255)` | FK + `ix_channel_file_file_id` |
| `3e0e00844bb0_add_knowledge_file_table` | `knowledge_file` | `id` | `Text()` | `String(255)` | PK |
| `3e0e00844bb0_add_knowledge_file_table` | `knowledge_file` | `user_id` | `Text()` | `String(255)` | `sa.Index('ix_knowledge_file_user_id', ...)` |
| `3e0e00844bb0_add_knowledge_file_table` | `knowledge_file` | `knowledge_id` | `Text()` | `String(255)` | FK + `ix_knowledge_file_knowledge_id` |
| `3e0e00844bb0_add_knowledge_file_table` | `knowledge_file` | `file_id` | `Text()` | `String(255)` | FK + `ix_knowledge_file_file_id` |
| `37f288994c47_add_group_member_table` | `group_member` | `id` | `Text()` | `String(255)` | PK |
| `37f288994c47_add_group_member_table` | `group_member` | `group_id` | `Text()` | `String(255)` | FK |
| `37f288994c47_add_group_member_table` | `group_member` | `user_id` | `Text()` | `String(255)` | FK |
| `8452d01d26d7_add_chat_message_table` | `chat_message` | `id` | `Text()` | `String(255)` | PK |
| `8452d01d26d7_add_chat_message_table` | `chat_message` | `parent_id` | `Text()` | `String(255)` | composite index `chat_message_chat_parent_idx` |
| `8452d01d26d7_add_chat_message_table` | `chat_message` | `chat_id` | `Text()` | `String(255)` | `index=True` |
| `8452d01d26d7_add_chat_message_table` | `chat_message` | `user_id` | `Text()` | `String(255)` | `index=True` |
| `8452d01d26d7_add_chat_message_table` | `chat_message` | `model_id` | `Text()` | `String(255)` | `index=True` |
| `374d2f66af06_add_prompt_history_table` | `prompt_new` | `id` | `Text()` | `String(255)` | PK |
| `374d2f66af06_add_prompt_history_table` | `prompt_history` | `id` | `Text()` | `String(255)` | PK |
| `374d2f66af06_add_prompt_history_table` | `prompt_history` | `prompt_id` | `Text()` | `String(255)` | `index=True` |
| `f1e2d3c4b5a6_add_access_grant_table` | `access_grant` | `id` | `Text()` | `String(255)` | PK |
| `f1e2d3c4b5a6_add_access_grant_table` | `access_grant` | `resource_type` | `Text()` | `String(100)` | composite unique + index (see note) |
| `f1e2d3c4b5a6_add_access_grant_table` | `access_grant` | `resource_id` | `Text()` | `String(100)` | composite unique + index |
| `f1e2d3c4b5a6_add_access_grant_table` | `access_grant` | `principal_type` | `Text()` | `String(100)` | composite unique + index |
| `f1e2d3c4b5a6_add_access_grant_table` | `access_grant` | `principal_id` | `Text()` | `String(100)` | composite unique + index |
| `f1e2d3c4b5a6_add_access_grant_table` | `access_grant` | `permission` | `Text()` | `String(100)` | composite unique (5-col constraint) |
| `a1b2c3d4e5f6_add_skill_table` | `skill` | `name` | `Text()` | `String(255)` | `unique=True` |
| `c440947495f3_add_chat_file_table` | `chat_file` | `id` | `Text()` | `String(255)` | PK |
| `c440947495f3_add_chat_file_table` | `chat_file` | `user_id` | `Text()` | `String(255)` | `sa.Index('ix_chat_file_user_id', ...)` |
| `c440947495f3_add_chat_file_table` | `chat_file` | `chat_id` | `Text()` | `String(255)` | FK + index |
| `c440947495f3_add_chat_file_table` | `chat_file` | `file_id` | `Text()` | `String(255)` | FK + index |
| `c440947495f3_add_chat_file_table` | `chat_file` | `message_id` | `Text()` | `String(255)` | `sa.Index('ix_chat_file_message_id', ...)` |
| `c1d2e3f4a5b6_add_shared_chat_table` | `shared_chat` | `id` | `Text()` | `String(255)` | PK |
| `c1d2e3f4a5b6_add_shared_chat_table` | `shared_chat` | `chat_id` | `Text()` | `String(255)` | FK |
| `d4e5f6a7b8c9_add_automation_tables` | `automation` | `id` | `Text()` | `String(255)` | PK |
| `d4e5f6a7b8c9_add_automation_tables` | `automation_run` | `id` | `Text()` | `String(255)` | PK |
| `d4e5f6a7b8c9_add_automation_tables` | `automation_run` | `automation_id` | `Text()` | `String(255)` | `op.create_index(...)` |
| `56359461a091_add_calendar_tables` | `calendar` | `id` | `Text()` | `String(255)` | PK |
| `56359461a091_add_calendar_tables` | `calendar` | `user_id` | `Text()` | `String(255)` | `ix_calendar_user` |
| `56359461a091_add_calendar_tables` | `calendar_event` | `id` | `Text()` | `String(255)` | PK |
| `56359461a091_add_calendar_tables` | `calendar_event` | `calendar_id` | `Text()` | `String(255)` | `ix_calendar_event_calendar` |
| `56359461a091_add_calendar_tables` | `calendar_event` | `user_id` | `Text()` | `String(255)` | `ix_calendar_event_user_date` |
| `56359461a091_add_calendar_tables` | `calendar_event_attendee` | `id` | `Text()` | `String(255)` | PK |
| `56359461a091_add_calendar_tables` | `calendar_event_attendee` | `event_id` | `Text()` | `String(255)` | `uq_event_attendee` |
| `56359461a091_add_calendar_tables` | `calendar_event_attendee` | `user_id` | `Text()` | `String(255)` | unique + `ix_calendar_event_attendee_user` |
| `56359461a091_add_calendar_tables` | `calendar_event_attendee` | `status` | `Text()` | `String(255)` | `ix_calendar_event_attendee_user` |
| `4de81c2a3af1_add_pinned_note_table` | `pinned_note` | `id` | `Text()` | `String(255)` | PK |
| `4de81c2a3af1_add_pinned_note_table` | `pinned_note` | `user_id` | `Text()` | `String(255)` | `uq_pinned_note` |
| `4de81c2a3af1_add_pinned_note_table` | `pinned_note` | `note_id` | `Text()` | `String(255)` | FK + `uq_pinned_note` |

**Note on `f1e2d3c4b5a6` access_grant columns**: The 5-column composite unique constraint
`uq_access_grant_grant(resource_type, resource_id, principal_type, principal_id, permission)`
with utf8mb4 charset would produce 5×255×4 = 5100 bytes, exceeding MySQL's 3072-byte key
limit. Changed to `String(100)` (5×100×4 = 2000 bytes). Actual values are UUIDs (36 chars)
or short strings, so 100 chars is sufficient.

---

## Additional raw SQL fixes — Alembic migrations

### `b10670c03dd5_update_user_table.py` — `"user"` quoting

Raw SQL used PostgreSQL double-quote identifier quoting. Fixed in `upgrade()` and `downgrade()`:
```python
conn = op.get_bind()
_user = '`user`' if conn.dialect.name == 'mysql' else '"user"'
# All 6 raw SQL statements now use f-string: f'... {_user} ...'
```

### `1af9b942657b_migrate_tags.py` — JSON default + idempotency

Changed `chat.meta` ADD COLUMN to be dialect-aware and idempotent:
```python
_chat_cols = [c['name'] for c in inspector.get_columns('chat')]
_conn = op.get_bind()
if 'pinned' not in _chat_cols:
    op.add_column('chat', sa.Column('pinned', sa.Boolean(), nullable=True))
if 'meta' not in _chat_cols:
    if _conn.dialect.name == 'mysql':
        op.add_column('chat', sa.Column('meta', sa.JSON(), nullable=True))
    else:
        op.add_column('chat', sa.Column('meta', sa.JSON(), nullable=False, server_default='{}'))
```
MySQL does not support string-literal `DEFAULT '{}'` for JSON columns (error 1101).

### `38d63c18f30f_add_oauth_session_table.py` — conditional primary key creation

Fixed unconditional `create_primary_key` that would fail with "Multiple primary key defined":
```python
# Only create primary key if id is not already the PK
if not pk_columns or set(pk_columns) != {'id'}:
    batch_op.create_primary_key('pk_user_id', ['id'])
```

---

## Peewee legacy migration patches

### `backend/open_webui/internal/migrations/007_add_user_last_active_at.py` — `"user"` quoting

Fixed `migrator.sql()` calls in both `migrate()` and `rollback()`:
```python
_q = '`' if isinstance(database, pw.MySQLDatabase) else '"'
migrator.sql(f'UPDATE {_q}user{_q} SET created_at = timestamp, ...')
```

### `pw.TextField(unique=True)` → `pw.CharField(max_length=255, unique=True)`

MySQL cannot create a unique index on a TEXT column (error 1170).

| File | Model | Field | Old | New |
|------|-------|-------|-----|-----|
| `009_add_models.py` | `Model` | `id` | `TextField(unique=True)` | `CharField(max_length=255, unique=True)` |
| `012_add_tools.py` | `Tool` | `id` | `TextField(unique=True)` | `CharField(max_length=255, unique=True)` |
| `014_add_files.py` | `File` | `id` | `TextField(unique=True)` | `CharField(max_length=255, unique=True)` |
| `015_add_functions.py` | `Function` | `id` | `TextField(unique=True)` | `CharField(max_length=255, unique=True)` |
| `017_add_user_oauth_sub.py` | `User` | `oauth_sub` | `TextField(null=True, unique=True)` | `CharField(max_length=255, null=True, unique=True)` |

---

## Known limitations

### `f1e2d3c4b5a6_add_access_grant_table.py` — raw SQL double-quote quoting

`upgrade()` and `downgrade()` use `f'SELECT ... FROM "{table_name}"'` which fails on MySQL.
**Upgrade impact**: SELECT failures are caught by `try/except Exception: continue`. No data
to backfill on fresh install, `drop_column` calls use SQLAlchemy (dialect-aware). Schema
changes succeed. No migration error raised.
**Downgrade impact**: `downgrade()` UPDATE statements will fail on MySQL. Downgrade past
`f1e2d3c4b5a6` on MySQL is not supported without patching the raw SQL to backtick quoting.

---

## DATABASE_URL

```
# PostgreSQL (preserved as fallback)
# DATABASE_URL=postgresql://askari:askari@localhost:5432/openwebui

# MySQL (active)
DATABASE_URL=mysql+pymysql://askari:askari@127.0.0.1:3306/openwebui?charset=utf8mb4
```

## Python driver versions

- `pymysql==1.1.2`
- `aiomysql==0.3.2`

## Migration head at time of this patch

`a0b1c2d3e4f5` (add_memory_user_id_index)
