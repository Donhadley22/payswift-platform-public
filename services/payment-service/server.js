const express = require("express");
const cors = require("cors");
const helmet = require("helmet");

const app = express();
app.use(helmet());
app.use(express.json());
app.use(cors({ origin: process.env.FRONTEND_URL || "*" }));

app.get("/api/payments/health", (req, res) => {
  res.status(200).json({ status: "healthy", service: "payment-service" });
});

app.get("/api/payments/balance", (req, res) => {
  res.json({
    accountId: "NGN-98432100",
    currency: "NGN",
    availableBalance: 450250.00,
    ledgerStatus: "SYNCED"
  });
});

app.post("/api/payments/transfer", (req, res) => {
  const { amount, recipient } = req.body;
  res.status(201).json({
    transactionId: `TXN-${Date.now()}`,
    status: "SUCCESS",
    amount,
    recipient
  });
});

const PORT = process.env.PORT || 8082;
app.listen(PORT, () => console.log(`Payment Service listening on port ${PORT}`));
