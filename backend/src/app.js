require("dotenv").config();
const express = require("express");
const cors = require("cors");
const path = require("path");

const authRoutes = require("./routes/auth");
const apiRoutes = require("./routes/api");

const app = express();
app.use(cors());
app.use(express.json({ limit: "1mb" }));

// API
app.use("/api/auth", authRoutes);
app.use("/api", apiRoutes);

// Serve frontend (optional; nginx can do this too)
app.use("/", express.static(path.join(__dirname, "../../frontend")));
app.get("/", (req,res)=> res.redirect("/pages/01-login.html"));

const port = process.env.PORT || 4000;
app.listen(port, ()=> console.log("Takarub backend running on port", port));
