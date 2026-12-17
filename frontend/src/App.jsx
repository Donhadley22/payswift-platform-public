import React, { useState } from "react";

const API_BASE_URL = import.meta.env.VITE_API_URL || "http://localhost:8080";

export default function App() {
  const [token, setToken] = useState(null);
  const [balance, setBalance] = useState(null);
  const [statusMsg, setStatusMsg] = useState("");

  const handleLogin = async () => {
    try {
      const res = await fetch(`${API_BASE_URL}/api/auth/login`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: "engineer@payswift.io" })
      });
      const data = await res.json();
      setToken(data.token);
      setStatusMsg("Authenticated via Auth Microservice");
    } catch (err) {
      setStatusMsg(`Connection Error: ${err.message}`);
    }
  };

  const fetchBalance = async () => {
    try {
      const res = await fetch(`${API_BASE_URL}/api/payments/balance`, {
        headers: { Authorization: `Bearer ${token}` }
      });
      const data = await res.json();
      setBalance(data);
    } catch (err) {
      setStatusMsg(`Payment Service Error: ${err.message}`);
    }
  };

  return (
    <div style={{ fontFamily: "sans-serif", maxWidth: 600, margin: "40px auto" }}>
      <h1>PaySwift Fintech Portal</h1>
      <p><strong>Connected Backend:</strong> {API_BASE_URL}</p>
      <button onClick={handleLogin}>1. Login (Auth Service)</button>{" "}
      <button onClick={fetchBalance} disabled={!token}>2. Check Balance (Payment Service)</button>
      {statusMsg && <p>{statusMsg}</p>}
      {balance && (
        <pre style={{ background: "#f4f4f4", padding: 12 }}>
          {JSON.stringify(balance, null, 2)}
        </pre>
      )}
    </div>
  );
}
