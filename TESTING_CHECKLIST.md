# Pocket Operator — Manual Device-Testing Checklist

Run these checks on a physical Android device or Android emulator (note Android version and device model in your submission report).

## 1. Voice Permissions & Speech Recognition
- [ ] Launch app on fresh install; verify microphone permission is **not** requested at startup.
- [ ] Tap or hold the push-to-talk microphone button; verify Android runtime microphone permission dialog appears.
- [ ] **Allow permission**: verify active recording banner (`Recording English speech • 00:xx`) appears, recognized English words populate the editable text field, and the message is **not** auto-submitted. Edit a word in the text box before tapping Send.
- [ ] **Empty recording**: start recording and stop without speaking; verify warning banner appears cleanly without crashing.
- [ ] **Deny permission**: deny microphone permission on prompt; verify non-blocking banner appears and typed text input still works normally.
- [ ] **Permanently denied**: deny twice ("Don't ask again"); verify `"Settings"` shortcut appears and opens App Settings.
- [ ] **Background transition while recording**: start recording, press Home / switch apps, then return; verify recording stops cleanly without crashing.

## 2. Conversational Follow-up & Pending Proposal Lifecycle
- [ ] Send `"Find me a vegetarian meal."` -> verify clarification prompt (`What is your maximum budget in rupees?`).
- [ ] Reply `"200 rupees"` -> verify backend session memory resolves `Veg Lunch Box` (`₹160`).
- [ ] Send `"Order this on Swiggy"` -> verify explanation of sandbox limit without creating an order.
- [ ] Open `Review & Confirm` for a pending proposal, force-close the app (without confirming or cancelling), relaunch the app -> verify the pending proposal banner restores automatically from the backend (`GET /api/proposals/:id`).
- [ ] Tap `Cancel Proposal` -> verify navigation returns and Order History has **zero** new records.

## 3. Approval, Duplicate Protection & Stale Proposal
- [ ] Tap `Confirm Sandbox Order` -> verify buttons disable while request is in flight.
- [ ] Simulate changed availability (via Mock Mode `"Demo controls"` sheet or backend admin API) after proposal preparation, then tap Confirm -> verify HTTP `409 STALE_PROPOSAL` warning appears with the updated alternative (`Veg Rice Bowl`, ₹180) and requires a **new** explicit tap on `Confirm Updated Proposal`.
- [ ] Simulate network failure during confirmation (e.g., toggle Airplane Mode / stop backend temporarily after response drop) -> verify `"Retry Confirmation"` appears and retrying returns the single saved order with no duplicate.

## 4. Android Maps Handoff & Browser Fallback
- [ ] Confirm `"Find the cheapest vegetarian lunch for no more than 200 rupees. Prepare an order and then show me how to get there."` -> verify `"Sandbox order saved"` appears first, then Maps launches at `(11.02, 76.96)` and status clearly reads `"Maps opened"` (or `"Browser fallback opened"` if Google Maps is disabled/absent).
- [ ] Disable/uninstall Maps (or test on an AOSP emulator without Maps) and tap `Open directions` -> verify safe HTTPS Google Maps fallback opens in browser (`"Browser fallback opened"`), and no duplicate order is created.
- [ ] Test `"Open directions for my last order."` from Assistant -> verify directions launch for the last confirmed order.

## 5. Persistent History & Agent Activity
- [ ] Force-close and reopen the app (and restart the backend when testing live mode) -> open `Order History`, pull to refresh, verify confirmed sandbox orders persist from backend storage.
- [ ] Open `Agent Activity` -> verify Run ID, tool names (`search_menu`, `prepare_order`, `confirm_order`, `open_directions`), validated inputs, outcomes, and timestamps are displayed cleanly without secrets or private chain-of-thought.
