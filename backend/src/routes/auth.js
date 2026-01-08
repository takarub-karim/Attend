const express = require("express");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const { pool } = require("../utils/db");
const { authRequired } = require("../middleware/auth");

const router = express.Router();

// POST /api/auth/login
router.post("/login", async (req,res)=>{
  const { username, password } = req.body || {};
  if(!username || !password) return res.status(400).json({ message:"Invalid request" });

  const q = await pool.query("SELECT id, role::text as role, username, password_hash, full_name, must_change_password, is_active FROM users WHERE username=$1", [username]);
  const u = q.rows[0];
  // Generic error (don't leak)
  if(!u || !u.is_active) return res.status(401).json({ message:"Invalid credentials" });

  const ok = await bcrypt.compare(password, u.password_hash);
  if(!ok) return res.status(401).json({ message:"Invalid credentials" });

  const token = jwt.sign({ sub: u.id, role: u.role }, process.env.JWT_SECRET, { expiresIn: process.env.JWT_EXPIRES_IN || "15m" });

  // country_code for employees
  let country_code = "EG";
  if(u.role === "employee"){
    const e = await pool.query("SELECT country_code FROM employees WHERE user_id=$1", [u.id]);
    if(e.rows[0]?.country_code) country_code = e.rows[0].country_code;
  }

  return res.json({
    token,
    user:{
      id: u.id,
      role: u.role,
      username: u.username,
      full_name: u.full_name,
      must_change_password: u.must_change_password,
      country_code
    }
  });
});

// POST /api/auth/change-password
router.post("/change-password", authRequired(["employee","manager","super_admin"]), async (req,res)=>{
  const { current_password, new_password } = req.body || {};
  if(!current_password || !new_password) return res.status(400).json({ message:"Invalid request" });

  const userId = req.user.sub;
  const q = await pool.query("SELECT password_hash FROM users WHERE id=$1", [userId]);
  const u = q.rows[0];
  if(!u) return res.status(404).json({ message:"Not found" });

  const ok = await bcrypt.compare(current_password, u.password_hash);
  if(!ok) return res.status(400).json({ message:"Invalid request" }); // keep generic

  const hash = await bcrypt.hash(new_password, 10);
  await pool.query("UPDATE users SET password_hash=$1, must_change_password=false WHERE id=$2", [hash, userId]);
  res.json({ ok:true });
});

module.exports = router;