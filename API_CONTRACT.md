# Pocket Operator — Shared REST API Contract

This document defines the HTTP+JSON contract expected by the Flutter client (`RealApiService`) and simulated during frontend development by `MockApiService`.

All responses share a standard envelope:

```json
{
  "success": true,
  "data": {},
  "error": null
}
```

Errors use:

```json
{
  "success": false,
  "error": {
    "code": "ERROR_CODE",
    "message": "Human-readable error message",
    "retryable": false,
    "details": {}
  }
}
```

## Session Scoping

Every session-scoped `GET` request passes `sessionId` as a query parameter (`?sessionId=<id>`), and every `POST` request passes `sessionId` in the JSON request body.

---

## 1. Health Check
`GET /api/health`

Response `200`:
```json
{
  "success": true,
  "data": {
    "status": "ok",
    "database": "connected",
    "llmConfigured": true,
    "timestamp": "2026-11-30T17:00:00.000Z",
    "mode": "production"
  }
}
```

---

## 2. Agent Chat
`POST /api/agent/chat`

Request:
```json
{
  "sessionId": "sess_abc123",
  "message": "Find vegetarian food within 200 rupees",
  "requestId": "req_uuid"
}
```

Response `200`:
```json
{
  "success": true,
  "data": {
    "sessionId": "sess_abc123",
    "runId": "run_001",
    "type": "proposal",
    "message": "I found an available vegetarian meal.",
    "proposal": {
      "id": "prop_001",
      "itemId": "m4",
      "itemName": "Veg Lunch Box",
      "restaurantId": "r2",
      "restaurantName": "Lunch Box (fictional)",
      "vegetarian": true,
      "quantity": 1,
      "unitPrice": 160,
      "total": 160,
      "currency": "INR",
      "status": "pending",
      "sandbox": true,
      "directionsRequested": false,
      "latitude": 11.02,
      "longitude": 76.96,
      "runId": "run_001",
      "sessionId": "sess_abc123",
      "description": "Vegetarian lunch.",
      "createdAt": "2026-11-30T17:01:00.000Z"
    },
    "order": null,
    "directionsAction": null
  }
}
```

Supported `type` values:
- `clarification`: missing budget or dietary preference; `proposal` is `null`.
- `proposal`: pending meal proposal ready for explicit user review.
- `no_match`: no available catalog item satisfies constraints.
- `directions`: response to directions lookup (e.g. last order), optionally including `order` and `directionsAction`:
  ```json
  "directionsAction": {
    "allowed": true,
    "type": "open_directions",
    "orderId": "ord_001",
    "restaurantId": "r2",
    "restaurantName": "Lunch Box (fictional)",
    "latitude": 11.02,
    "longitude": 76.96
  }
  ```
- `unsupported`: unsupported external action (e.g., Swiggy/payment request) explaining sandbox boundaries.
- `message`: general conversational assistant response.

---

## 3. Get Proposal (Startup / Resume Recovery)
`GET /api/proposals/:id?sessionId=<sessionId>`

Response `200`:
```json
{
  "success": true,
  "data": {
    "proposal": {
      "id": "prop_001",
      "itemId": "m4",
      "itemName": "Veg Lunch Box",
      "restaurantId": "r2",
      "restaurantName": "Lunch Box (fictional)",
      "vegetarian": true,
      "quantity": 1,
      "unitPrice": 160,
      "total": 160,
      "currency": "INR",
      "status": "pending",
      "sandbox": true,
      "directionsRequested": false,
      "latitude": 11.02,
      "longitude": 76.96
    }
  }
}
```
*(Client also accepts `data` directly as the proposal object.)*

---

## 4. Confirm Proposal
`POST /api/proposals/:id/confirm`

Request:
```json
{
  "sessionId": "sess_abc123",
  "idempotencyKey": "idem_stable_uuid"
}
```

Response `200` / `201`:
```json
{
  "success": true,
  "data": {
    "runId": "run_001",
    "proposalId": "prop_001",
    "alreadyConfirmed": false,
    "order": {
      "id": "ord_001",
      "proposalId": "prop_001",
      "sessionId": "sess_abc123",
      "runId": "run_001",
      "itemId": "m4",
      "itemName": "Veg Lunch Box",
      "restaurantId": "r2",
      "restaurantName": "Lunch Box (fictional)",
      "vegetarian": true,
      "quantity": 1,
      "unitPrice": 160,
      "total": 160,
      "currency": "INR",
      "status": "sandbox_confirmed",
      "sandbox": true,
      "latitude": 11.02,
      "longitude": 76.96,
      "createdAt": "2026-11-30T17:02:00.000Z"
    },
    "directionsAction": {
      "allowed": true,
      "type": "open_directions",
      "orderId": "ord_001",
      "restaurantId": "r2",
      "restaurantName": "Lunch Box (fictional)",
      "latitude": 11.02,
      "longitude": 76.96
    }
  }
}
```

Stale Proposal Response `409`:
```json
{
  "success": false,
  "error": {
    "code": "STALE_PROPOSAL",
    "message": "Veg Lunch Box is no longer available. A replacement proposal requires your fresh approval.",
    "retryable": false,
    "details": {
      "reason": "availability_changed",
      "previousProposalId": "prop_001",
      "replacementProposal": {
        "id": "prop_002",
        "itemId": "m1",
        "itemName": "Veg Rice Bowl",
        "restaurantId": "r1",
        "restaurantName": "Green Bowl (fictional)",
        "vegetarian": true,
        "quantity": 1,
        "unitPrice": 180,
        "total": 180,
        "currency": "INR",
        "status": "pending",
        "sandbox": true,
        "directionsRequested": false,
        "latitude": 11.01,
        "longitude": 76.95
      }
    }
  }
}
```

---

## 5. Cancel Proposal
`POST /api/proposals/:id/cancel`

Request:
```json
{
  "sessionId": "sess_abc123"
}
```

Response `200`:
```json
{
  "success": true,
  "data": {
    "proposalId": "prop_001",
    "status": "cancelled",
    "runId": "run_001",
    "message": "Proposal cancelled. No sandbox order was created."
  }
}
```

---

## 6. List Confirmed Sandbox Orders
`GET /api/orders?sessionId=<sessionId>`

Response `200`:
```json
{
  "success": true,
  "data": {
    "orders": [
      {
        "id": "ord_001",
        "proposalId": "prop_001",
        "sessionId": "sess_abc123",
        "runId": "run_001",
        "itemId": "m4",
        "itemName": "Veg Lunch Box",
        "restaurantId": "r2",
        "restaurantName": "Lunch Box (fictional)",
        "vegetarian": true,
        "quantity": 1,
        "unitPrice": 160,
        "total": 160,
        "currency": "INR",
        "status": "sandbox_confirmed",
        "sandbox": true,
        "latitude": 11.02,
        "longitude": 76.96,
        "createdAt": "2026-11-30T17:02:00.000Z"
      }
    ]
  }
}
```

---

## 7. Get Last Confirmed Order
`GET /api/orders/last?sessionId=<sessionId>`

Response `200`:
```json
{
  "success": true,
  "data": {
    "order": { "...same Order schema..." }
  }
}
```
(`order` may be `null` or HTTP `404` when no confirmed order exists yet.)

---

## 8. Get Observable Agent Run Trace
`GET /api/runs/:id?sessionId=<sessionId>`

Response `200`:
```json
{
  "success": true,
  "data": {
    "run": {
      "id": "run_001",
      "sessionId": "sess_abc123",
      "status": "completed",
      "userMessage": "Find vegetarian lunch within 200 rupees",
      "summary": "Sandbox order ord_001 saved.",
      "createdAt": "2026-11-30T17:01:00.000Z",
      "updatedAt": "2026-11-30T17:02:05.000Z",
      "steps": [
        {
          "stepNumber": 1,
          "title": "User request received",
          "toolName": null,
          "validatedInputs": null,
          "outcome": "completed",
          "summary": "Accepted user prompt.",
          "timestamp": "2026-11-30T17:01:00.000Z",
          "error": null
        },
        {
          "stepNumber": 2,
          "title": "search_menu executed",
          "toolName": "search_menu",
          "validatedInputs": { "vegetarian": true, "maxBudget": 200 },
          "outcome": "match_found",
          "summary": "Found Veg Lunch Box (m4) at ₹160.",
          "timestamp": "2026-11-30T17:01:01.000Z",
          "error": null
        }
      ]
    }
  }
}
```

---

## 9. Report Device Action Outcome
`POST /api/runs/:id/device-actions`

Request:
```json
{
  "sessionId": "sess_abc123",
  "action": "open_directions",
  "outcome": "maps_opened",
  "orderId": "ord_001",
  "restaurantId": "r2",
  "latitude": 11.02,
  "longitude": 76.96,
  "message": "Maps opened for Lunch Box (fictional) (11.02, 76.96).",
  "timestamp": "2026-11-30T17:02:10.000Z"
}
```
Supported `outcome` values: `maps_opened`, `browser_fallback_opened`, `failed`.

Response `200`:
```json
{
  "success": true,
  "data": {}
}
```
