const express = require("express");
const cors = require("cors");
const helmet = require("helmet");

const app = express();
app.use(helmet());
app.use(express.json());
app.use(cors({ origin: process.env.FRONTEND_URL || "*" }));

app.get("/api/auth/health", (req, res) => {
  res.status(200).json({ status: "healthy", service: "auth-service" });
});

app.post("/api/auth/login", (req, res) => {
  const { email } = req.body;
  if (!email) return res.status(400).json({ error: "Email required" });
  res.json({
    token: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.sample-fintech-token",
    user: { email, kycVerified: true }
  });
});

const PORT = process.env.PORT || 8081;
app.listen(PORT, () => console.log(`Auth Service listening on port ${PORT}`));
