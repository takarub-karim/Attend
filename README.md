# Takarub - Affinity Attendance Management System (Offline LAN + VPN)

## What’s inside this zip?
- `frontend/` Static HTML/CSS/JS (RTL, primary color #6B4EFF).
- `backend/` Node.js (Express) backend with **working**:
  - `POST /api/auth/login`
  - `POST /api/auth/change-password`
  - Protected ping: `GET /api/ping`
  - Other endpoints exist as stubs returning 501 until implemented.
- `database/schema.sql` PostgreSQL schema (constraints + triggers for 2 devices + break limit).
- `nginx/takarub.conf` example reverse-proxy + static hosting config.
- `.env.example` environment template.

## IMPORTANT: Files you must add manually
Because this environment can’t generate your real brand assets/fonts:
1) `frontend/img/Logo.png`  (replace placeholder)
2) `frontend/img/Background.jpg` (replace placeholder)
3) `frontend/fonts/PNU.ttf` (replace placeholder)
4) Employee photos (optional) in `frontend/img/` with naming rule:
   FirstName + first letter of second name + first letter of third name (e.g. AhmedSA.png)

## Setup (Ubuntu Server recommended)

### 1) PostgreSQL
Create DB + user, then run schema:
```bash
createdb takarub_db
psql -d takarub_db -f database/schema.sql
```
Set a user and put it in `.env` (copy from `.env.example`).

### 2) Backend
```bash
cd backend
cp ../.env.example .env
npm install
npm start
```
Backend runs on http://localhost:4000

### 3) Frontend
Option A (simple): backend serves frontend automatically from `/frontend`.
Open:
- http://SERVER_IP:4000/pages/01-login.html

Option B (recommended): NGINX serves frontend and proxies `/api` to backend.
- Copy `nginx/takarub.conf` to `/etc/nginx/sites-available/`
- Enable it and reload nginx.

### 4) Create the first users (Super Admin / Manager / Employee)
This package includes working auth endpoints, but you still need to insert users with **bcrypt hashes**.
Fast way (run once):
1) Start backend.
2) Use a small Node script to create users (example below).

Create `backend/scripts/create-user.js` (example):
```js
require("dotenv").config();
const bcrypt = require("bcryptjs");
const { Pool } = require("pg");
const pool = new Pool({ connectionString: process.env.DATABASE_URL });

(async ()=>{
  const role = process.argv[2];
  const username = process.argv[3];
  const password = process.argv[4];
  const full_name = process.argv[5] || username;

  const hash = await bcrypt.hash(password, 10);
  const q = await pool.query(
    "INSERT INTO users(role, username, password_hash, full_name, must_change_password) VALUES($1,$2,$3,$4,true) RETURNING id",
    [role, username, hash, full_name]
  );
  if(role === "employee"){
    await pool.query("INSERT INTO employees(user_id, country_code) VALUES($1,'EG')", [q.rows[0].id]);
  }
  console.log("Created user:", q.rows[0].id);
  process.exit(0);
})();
```
Then:
```bash
node backend/scripts/create-user.js super_admin karim 000 "Karim Sayed"
node backend/scripts/create-user.js manager ahmedfaress 20262 "Ahmed Faress"
node backend/scripts/create-user.js employee ahmedshalaby 2026 "Ahmed Shalaby"
```

### 5) VPN access from outside
Recommended: WireGuard.
- When connected, access the site via LAN IP (or internal DNS name like `takarub.local`).
- Avoid exposing HTTP/HTTPS to the public internet if you’re using VPN.

## What is incomplete in this package?
- Business logic endpoints are still **stubs** (return 501) except:
  - Login, change-password, ping.
- Device serial capture from browser is not possible without an agent.
  - You can provide `device_serial` from a desktop agent, or treat it as a device code.

If you want, tell me your preferred backend stack (Node/Express already scaffolded, or Laravel), and I can expand the stubs into full implementations.
