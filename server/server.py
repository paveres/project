"""Mates API: аккаунты, посты с фото/видео, лайки, комментарии, профили, подписки.

Данные лежат в MATES_DATA:
  db/mates.db   — база SQLite
  media/        — загруженные фото, видео и превью (отдаёт Caddy по /media/...)
"""
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import time
import uuid
from typing import List, Optional

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from pydantic import BaseModel

DATA = os.environ.get("MATES_DATA", "/opt/matesapp/data")
PUBLIC_URL = os.environ.get("MATES_PUBLIC_URL", "https://app.mates.wtf").rstrip("/")
MEDIA_DIR = os.path.join(DATA, "media")
DB_DIR = os.path.join(DATA, "db")
DB_PATH = os.path.join(DB_DIR, "mates.db")

MAX_FILE_BYTES = 300 * 1024 * 1024
MAX_FILES = 10
USERNAME_RE = re.compile(r"^[A-Za-z0-9_]{3,20}$")
SPAN_TYPES = {"b", "i", "u", "s", "code", "formula"}

os.makedirs(MEDIA_DIR, exist_ok=True)
os.makedirs(DB_DIR, mode=0o700, exist_ok=True)

SCHEMA = """
CREATE TABLE IF NOT EXISTS users(
  id INTEGER PRIMARY KEY,
  username TEXT UNIQUE NOT NULL COLLATE NOCASE,
  name TEXT NOT NULL DEFAULT '',
  bio TEXT NOT NULL DEFAULT '',
  avatar TEXT,
  pw_salt BLOB NOT NULL,
  pw_hash BLOB NOT NULL,
  created_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions(
  token TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS posts(
  id INTEGER PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  text TEXT NOT NULL DEFAULT '',
  spans TEXT NOT NULL DEFAULT '[]',
  created_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS media(
  id INTEGER PRIMARY KEY,
  post_id INTEGER NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  kind TEXT NOT NULL,
  file TEXT NOT NULL,
  thumb TEXT,
  width INTEGER,
  height INTEGER
);
CREATE TABLE IF NOT EXISTS post_likes(
  post_id INTEGER NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at REAL NOT NULL,
  PRIMARY KEY(post_id, user_id)
);
CREATE TABLE IF NOT EXISTS comments(
  id INTEGER PRIMARY KEY,
  post_id INTEGER NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  text TEXT NOT NULL,
  created_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS comment_likes(
  comment_id INTEGER NOT NULL REFERENCES comments(id) ON DELETE CASCADE,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  PRIMARY KEY(comment_id, user_id)
);
CREATE TABLE IF NOT EXISTS follows(
  follower_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  followee_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at REAL NOT NULL,
  PRIMARY KEY(follower_id, followee_id)
);
CREATE INDEX IF NOT EXISTS posts_user ON posts(user_id, id);
CREATE INDEX IF NOT EXISTS media_post ON media(post_id, position);
CREATE INDEX IF NOT EXISTS comments_post ON comments(post_id, id);
"""


def connect() -> sqlite3.Connection:
    conn = sqlite3.connect(DB_PATH, timeout=10)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


with connect() as _conn:
    _conn.execute("PRAGMA journal_mode = WAL")
    _conn.executescript(SCHEMA)

app = FastAPI(title="Mates API", docs_url=None, redoc_url=None, openapi_url=None)


# ---------- общие помощники ----------

def get_db():
    conn = connect()
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def fail(status: int, message: str):
    raise HTTPException(status_code=status, detail=message)


def media_url(name: Optional[str]) -> Optional[str]:
    return f"{PUBLIC_URL}/media/{name}" if name else None


def hash_password(password: str, salt: bytes) -> bytes:
    return hashlib.scrypt(password.encode(), salt=salt, n=2 ** 14, r=8, p=1, dklen=32)


def user_from_token(conn: sqlite3.Connection, authorization: Optional[str]):
    if not authorization or not authorization.startswith("Bearer "):
        return None
    token = authorization[len("Bearer "):].strip()
    return conn.execute(
        "SELECT u.* FROM sessions s JOIN users u ON u.id = s.user_id WHERE s.token = ?",
        (token,),
    ).fetchone()


def current_user(authorization: Optional[str] = Header(None), conn=Depends(get_db)):
    user = user_from_token(conn, authorization)
    if user is None:
        fail(401, "Нужно войти в аккаунт")
    return user


def user_json(row) -> dict:
    return {
        "id": row["id"],
        "username": row["username"],
        "name": row["name"],
        "bio": row["bio"],
        "avatar_url": media_url(row["avatar"]),
    }


def save_upload(upload: UploadFile, allowed_prefixes=("image/", "video/")) -> str:
    content_type = (upload.content_type or "").lower()
    if not content_type.startswith(allowed_prefixes):
        fail(400, "Можно загружать только фото и видео")
    ext = os.path.splitext(upload.filename or "")[1].lower()
    if not re.fullmatch(r"\.[a-z0-9]{1,5}", ext or ""):
        ext = ".mp4" if content_type.startswith("video/") else ".jpg"
    name = f"{uuid.uuid4().hex}{ext}"
    path = os.path.join(MEDIA_DIR, name)
    size = 0
    with open(path, "wb") as out:
        while chunk := upload.file.read(1024 * 1024):
            size += len(chunk)
            if size > MAX_FILE_BYTES:
                out.close()
                os.remove(path)
                fail(413, "Файл слишком большой (максимум 300 МБ)")
            out.write(chunk)
    os.chmod(path, 0o644)
    return name


def remove_files(names):
    for name in names:
        if name:
            try:
                os.remove(os.path.join(MEDIA_DIR, name))
            except FileNotFoundError:
                pass


def clean_spans(raw: str, text_length: int) -> list:
    try:
        spans = json.loads(raw or "[]")
    except json.JSONDecodeError:
        fail(400, "Неверное форматирование текста")
    if not isinstance(spans, list) or len(spans) > 500:
        fail(400, "Неверное форматирование текста")
    result = []
    for span in spans:
        if not isinstance(span, dict) or span.get("type") not in SPAN_TYPES:
            continue
        start, length = span.get("start"), span.get("length")
        if not isinstance(start, int) or not isinstance(length, int):
            continue
        if start < 0 or length <= 0 or start + length > text_length:
            continue
        item = {"type": span["type"], "start": start, "length": length}
        if span["type"] == "formula":
            latex = span.get("latex")
            if not isinstance(latex, str) or not latex or len(latex) > 1000:
                continue
            item["latex"] = latex
        result.append(item)
    return result


def utf16_length(text: str) -> int:
    return len(text.encode("utf-16-le")) // 2


# ---------- посты ----------

POST_SELECT = """
SELECT p.id, p.text, p.spans, p.created_at,
       u.id AS u_id, u.username, u.name, u.bio, u.avatar,
       (SELECT COUNT(*) FROM post_likes l WHERE l.post_id = p.id) AS likes,
       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS comments,
       EXISTS(SELECT 1 FROM post_likes l WHERE l.post_id = p.id AND l.user_id = ?) AS liked
FROM posts p JOIN users u ON u.id = p.user_id
"""


def load_posts(conn, viewer_id: int, where: str, params: tuple, limit: int = 20) -> list:
    rows = conn.execute(
        f"{POST_SELECT} WHERE {where} ORDER BY p.id DESC LIMIT ?",
        (viewer_id, *params, limit),
    ).fetchall()
    if not rows:
        return []
    ids = [r["id"] for r in rows]
    marks = ",".join("?" * len(ids))
    media = {}
    for m in conn.execute(
        f"SELECT * FROM media WHERE post_id IN ({marks}) ORDER BY post_id, position", ids
    ):
        media.setdefault(m["post_id"], []).append({
            "type": m["kind"],
            "url": media_url(m["file"]),
            "thumb_url": media_url(m["thumb"]),
            "width": m["width"],
            "height": m["height"],
        })
    return [{
        "id": r["id"],
        "author": {
            "id": r["u_id"], "username": r["username"], "name": r["name"],
            "bio": r["bio"], "avatar_url": media_url(r["avatar"]),
        },
        "created_at": r["created_at"],
        "text": r["text"],
        "spans": json.loads(r["spans"]),
        "media": media.get(r["id"], []),
        "likes": r["likes"],
        "comments": r["comments"],
        "liked": bool(r["liked"]),
        "is_mine": r["u_id"] == viewer_id,
    } for r in rows]


def load_post(conn, viewer_id: int, post_id: int) -> dict:
    posts = load_posts(conn, viewer_id, "p.id = ?", (post_id,), 1)
    if not posts:
        fail(404, "Пост не найден")
    return posts[0]


# ---------- маршруты ----------

class Credentials(BaseModel):
    username: str
    password: str
    name: Optional[str] = None


@app.get("/v1/health")
def health():
    return {"ok": True}


@app.post("/v1/auth/register")
def register(body: Credentials, conn=Depends(get_db)):
    username = body.username.strip().lstrip("@")
    if not USERNAME_RE.fullmatch(username):
        fail(400, "Имя пользователя: 3–20 символов, латиница, цифры и _")
    if len(body.password) < 6:
        fail(400, "Пароль должен быть не короче 6 символов")
    if conn.execute("SELECT 1 FROM users WHERE username = ?", (username,)).fetchone():
        fail(409, "Это имя уже занято")
    salt = secrets.token_bytes(16)
    name = (body.name or username).strip()[:50] or username
    cur = conn.execute(
        "INSERT INTO users(username, name, pw_salt, pw_hash, created_at) VALUES (?,?,?,?,?)",
        (username, name, salt, hash_password(body.password, salt), time.time()),
    )
    token = secrets.token_urlsafe(32)
    conn.execute("INSERT INTO sessions VALUES (?,?,?)", (token, cur.lastrowid, time.time()))
    user = conn.execute("SELECT * FROM users WHERE id = ?", (cur.lastrowid,)).fetchone()
    return {"token": token, "user": user_json(user)}


@app.post("/v1/auth/login")
def login(body: Credentials, conn=Depends(get_db)):
    user = conn.execute(
        "SELECT * FROM users WHERE username = ?", (body.username.strip().lstrip("@"),)
    ).fetchone()
    if user is None or not hmac.compare_digest(
        hash_password(body.password, user["pw_salt"]), user["pw_hash"]
    ):
        fail(401, "Неверное имя пользователя или пароль")
    token = secrets.token_urlsafe(32)
    conn.execute("INSERT INTO sessions VALUES (?,?,?)", (token, user["id"], time.time()))
    return {"token": token, "user": user_json(user)}


@app.post("/v1/auth/logout")
def logout(authorization: Optional[str] = Header(None), conn=Depends(get_db)):
    if authorization and authorization.startswith("Bearer "):
        conn.execute("DELETE FROM sessions WHERE token = ?", (authorization[7:].strip(),))
    return {"ok": True}


@app.get("/v1/me")
def me(user=Depends(current_user)):
    return user_json(user)


@app.patch("/v1/me")
def update_me(
    name: Optional[str] = Form(None),
    bio: Optional[str] = Form(None),
    remove_avatar: bool = Form(False),
    avatar: Optional[UploadFile] = File(None),
    user=Depends(current_user),
    conn=Depends(get_db),
):
    fields, params = [], []
    if name is not None:
        name = name.strip()[:50]
        if not name:
            fail(400, "Имя не может быть пустым")
        fields.append("name = ?"); params.append(name)
    if bio is not None:
        fields.append("bio = ?"); params.append(bio.strip()[:300])
    old_avatar = user["avatar"]
    if avatar is not None and avatar.filename:
        fields.append("avatar = ?"); params.append(save_upload(avatar, ("image/",)))
    elif remove_avatar:
        fields.append("avatar = NULL")
    if fields:
        conn.execute(f"UPDATE users SET {', '.join(fields)} WHERE id = ?", (*params, user["id"]))
        if any(f.startswith("avatar") for f in fields):
            remove_files([old_avatar])
    return user_json(conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone())


@app.get("/v1/users/{username}")
def profile(username: str, user=Depends(current_user), conn=Depends(get_db)):
    target = conn.execute("SELECT * FROM users WHERE username = ?", (username,)).fetchone()
    if target is None:
        fail(404, "Пользователь не найден")
    tid = target["id"]
    count = lambda sql: conn.execute(sql, (tid,)).fetchone()[0]
    return {
        "user": user_json(target),
        "posts": count("SELECT COUNT(*) FROM posts WHERE user_id = ?"),
        "followers": count("SELECT COUNT(*) FROM follows WHERE followee_id = ?"),
        "following": count("SELECT COUNT(*) FROM follows WHERE follower_id = ?"),
        "is_following": conn.execute(
            "SELECT 1 FROM follows WHERE follower_id = ? AND followee_id = ?", (user["id"], tid)
        ).fetchone() is not None,
        "is_me": tid == user["id"],
    }


@app.get("/v1/users/{username}/posts")
def user_posts(username: str, before: Optional[int] = None,
               user=Depends(current_user), conn=Depends(get_db)):
    target = conn.execute("SELECT id FROM users WHERE username = ?", (username,)).fetchone()
    if target is None:
        fail(404, "Пользователь не найден")
    return load_posts(conn, user["id"], "p.user_id = ? AND p.id < ?",
                      (target["id"], before or 2 ** 62))


@app.post("/v1/users/{username}/follow")
def follow(username: str, user=Depends(current_user), conn=Depends(get_db)):
    target = conn.execute("SELECT id FROM users WHERE username = ?", (username,)).fetchone()
    if target is None:
        fail(404, "Пользователь не найден")
    if target["id"] == user["id"]:
        fail(400, "Нельзя подписаться на себя")
    conn.execute("INSERT OR IGNORE INTO follows VALUES (?,?,?)", (user["id"], target["id"], time.time()))
    return {"ok": True}


@app.delete("/v1/users/{username}/follow")
def unfollow(username: str, user=Depends(current_user), conn=Depends(get_db)):
    conn.execute(
        "DELETE FROM follows WHERE follower_id = ? AND followee_id = (SELECT id FROM users WHERE username = ?)",
        (user["id"], username),
    )
    return {"ok": True}


@app.get("/v1/feed")
def feed(before: Optional[int] = None, user=Depends(current_user), conn=Depends(get_db)):
    return load_posts(conn, user["id"], "p.id < ?", (before or 2 ** 62,))


@app.post("/v1/posts")
def create_post(
    text: str = Form(""),
    spans: str = Form("[]"),
    sizes: str = Form("[]"),
    media: List[UploadFile] = File(default=[]),
    thumbs: List[UploadFile] = File(default=[]),
    user=Depends(current_user),
    conn=Depends(get_db),
):
    text = text[:5000]
    if not text.strip() and not media:
        fail(400, "Пост пустой")
    if len(media) > MAX_FILES:
        fail(400, f"Можно прикрепить не больше {MAX_FILES} файлов")
    try:
        sizes_list = json.loads(sizes or "[]")
    except json.JSONDecodeError:
        sizes_list = []
    clean = clean_spans(spans, utf16_length(text))

    saved = []
    try:
        files = []
        for i, upload in enumerate(media):
            name = save_upload(upload)
            saved.append(name)
            thumb = None
            if i < len(thumbs) and thumbs[i].filename:
                thumb = save_upload(thumbs[i], ("image/",))
                saved.append(thumb)
            kind = "video" if (upload.content_type or "").startswith("video/") else "photo"
            w = h = None
            if i < len(sizes_list) and isinstance(sizes_list[i], list) and len(sizes_list[i]) == 2:
                w, h = (int(v) if isinstance(v, (int, float)) else None for v in sizes_list[i])
            files.append((kind, name, thumb, w, h))
    except Exception:
        remove_files(saved)
        raise

    cur = conn.execute(
        "INSERT INTO posts(user_id, text, spans, created_at) VALUES (?,?,?,?)",
        (user["id"], text, json.dumps(clean, ensure_ascii=False), time.time()),
    )
    for pos, (kind, name, thumb, w, h) in enumerate(files):
        conn.execute(
            "INSERT INTO media(post_id, position, kind, file, thumb, width, height) VALUES (?,?,?,?,?,?,?)",
            (cur.lastrowid, pos, kind, name, thumb, w, h),
        )
    return load_post(conn, user["id"], cur.lastrowid)


@app.get("/v1/posts/{post_id}")
def get_post(post_id: int, user=Depends(current_user), conn=Depends(get_db)):
    return load_post(conn, user["id"], post_id)


@app.delete("/v1/posts/{post_id}")
def delete_post(post_id: int, user=Depends(current_user), conn=Depends(get_db)):
    post = conn.execute("SELECT user_id FROM posts WHERE id = ?", (post_id,)).fetchone()
    if post is None:
        fail(404, "Пост не найден")
    if post["user_id"] != user["id"]:
        fail(403, "Можно удалять только свои посты")
    files = [n for m in conn.execute("SELECT file, thumb FROM media WHERE post_id = ?", (post_id,))
             for n in (m["file"], m["thumb"])]
    conn.execute("DELETE FROM posts WHERE id = ?", (post_id,))
    remove_files(files)
    return {"ok": True}


@app.post("/v1/posts/{post_id}/like")
def like_post(post_id: int, user=Depends(current_user), conn=Depends(get_db)):
    load_post(conn, user["id"], post_id)
    conn.execute("INSERT OR IGNORE INTO post_likes VALUES (?,?,?)", (post_id, user["id"], time.time()))
    return load_post(conn, user["id"], post_id)


@app.delete("/v1/posts/{post_id}/like")
def unlike_post(post_id: int, user=Depends(current_user), conn=Depends(get_db)):
    conn.execute("DELETE FROM post_likes WHERE post_id = ? AND user_id = ?", (post_id, user["id"]))
    return load_post(conn, user["id"], post_id)


# ---------- комментарии ----------

def load_comments(conn, viewer_id: int, where: str, params: tuple) -> list:
    rows = conn.execute(f"""
        SELECT c.id, c.post_id, c.text, c.created_at, p.user_id AS post_owner,
               u.id AS u_id, u.username, u.name, u.bio, u.avatar,
               (SELECT COUNT(*) FROM comment_likes l WHERE l.comment_id = c.id) AS likes,
               EXISTS(SELECT 1 FROM comment_likes l WHERE l.comment_id = c.id AND l.user_id = ?) AS liked
        FROM comments c JOIN users u ON u.id = c.user_id JOIN posts p ON p.id = c.post_id
        WHERE {where} ORDER BY c.id ASC LIMIT 500
    """, (viewer_id, *params)).fetchall()
    return [{
        "id": r["id"],
        "post_id": r["post_id"],
        "author": {"id": r["u_id"], "username": r["username"], "name": r["name"],
                   "bio": r["bio"], "avatar_url": media_url(r["avatar"])},
        "text": r["text"],
        "created_at": r["created_at"],
        "likes": r["likes"],
        "liked": bool(r["liked"]),
        "can_delete": viewer_id in (r["u_id"], r["post_owner"]),
    } for r in rows]


class CommentBody(BaseModel):
    text: str


@app.get("/v1/posts/{post_id}/comments")
def list_comments(post_id: int, user=Depends(current_user), conn=Depends(get_db)):
    return load_comments(conn, user["id"], "c.post_id = ?", (post_id,))


@app.post("/v1/posts/{post_id}/comments")
def add_comment(post_id: int, body: CommentBody, user=Depends(current_user), conn=Depends(get_db)):
    text = body.text.strip()[:1000]
    if not text:
        fail(400, "Комментарий пустой")
    load_post(conn, user["id"], post_id)
    cur = conn.execute(
        "INSERT INTO comments(post_id, user_id, text, created_at) VALUES (?,?,?,?)",
        (post_id, user["id"], text, time.time()),
    )
    return load_comments(conn, user["id"], "c.id = ?", (cur.lastrowid,))[0]


@app.delete("/v1/comments/{comment_id}")
def delete_comment(comment_id: int, user=Depends(current_user), conn=Depends(get_db)):
    found = load_comments(conn, user["id"], "c.id = ?", (comment_id,))
    if not found:
        fail(404, "Комментарий не найден")
    if not found[0]["can_delete"]:
        fail(403, "Нельзя удалить чужой комментарий")
    conn.execute("DELETE FROM comments WHERE id = ?", (comment_id,))
    return {"ok": True}


@app.post("/v1/comments/{comment_id}/like")
def like_comment(comment_id: int, user=Depends(current_user), conn=Depends(get_db)):
    if not conn.execute("SELECT 1 FROM comments WHERE id = ?", (comment_id,)).fetchone():
        fail(404, "Комментарий не найден")
    conn.execute("INSERT OR IGNORE INTO comment_likes VALUES (?,?)", (comment_id, user["id"]))
    return load_comments(conn, user["id"], "c.id = ?", (comment_id,))[0]


@app.delete("/v1/comments/{comment_id}/like")
def unlike_comment(comment_id: int, user=Depends(current_user), conn=Depends(get_db)):
    conn.execute("DELETE FROM comment_likes WHERE comment_id = ? AND user_id = ?", (comment_id, user["id"]))
    found = load_comments(conn, user["id"], "c.id = ?", (comment_id,))
    if not found:
        fail(404, "Комментарий не найден")
    return found[0]


# ---------- поиск и активность ----------

@app.get("/v1/users")
def search_users(q: str = "", user=Depends(current_user), conn=Depends(get_db)):
    q = q.strip().lstrip("@")
    if not q:
        return []
    escaped = q.replace("!", "!!").replace("%", "!%").replace("_", "!_")
    pattern = f"%{escaped}%"
    rows = conn.execute(
        "SELECT * FROM users WHERE username LIKE ? ESCAPE '!' OR name LIKE ? ESCAPE '!' "
        "ORDER BY username = ? DESC, id DESC LIMIT 30",
        (pattern, pattern, q),
    ).fetchall()
    return [user_json(r) for r in rows]


@app.get("/v1/activity")
def activity(user=Depends(current_user), conn=Depends(get_db)):
    uid = user["id"]
    rows = conn.execute("""
        SELECT 'like' AS type, l.user_id AS actor, l.post_id AS post_id, NULL AS text, l.created_at
          FROM post_likes l JOIN posts p ON p.id = l.post_id
         WHERE p.user_id = :me AND l.user_id != :me
        UNION ALL
        SELECT 'comment', c.user_id, c.post_id, c.text, c.created_at
          FROM comments c JOIN posts p ON p.id = c.post_id
         WHERE p.user_id = :me AND c.user_id != :me
        UNION ALL
        SELECT 'follow', f.follower_id, NULL, NULL, f.created_at
          FROM follows f WHERE f.followee_id = :me
        ORDER BY created_at DESC LIMIT 100
    """, {"me": uid}).fetchall()
    actors = {}
    ids = {r["actor"] for r in rows}
    if ids:
        marks = ",".join("?" * len(ids))
        actors = {u["id"]: user_json(u) for u in conn.execute(f"SELECT * FROM users WHERE id IN ({marks})", list(ids))}
    return [{
        "id": f'{r["type"]}-{r["actor"]}-{r["post_id"]}-{r["created_at"]}',
        "type": r["type"],
        "user": actors[r["actor"]],
        "post_id": r["post_id"],
        "text": r["text"],
        "created_at": r["created_at"],
    } for r in rows if r["actor"] in actors]
