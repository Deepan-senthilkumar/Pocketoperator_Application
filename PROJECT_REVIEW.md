# Pocket Operator — Full Application & Codebase Review

This document is a complete technical review of the **Pocket Operator** full-stack project (Flutter Mobile App + Node.js/MongoDB Backend), covering architecture, file-by-file codebase breakdown, data flows, safety guarantees, and verification results.

---

## 1. High-Level Overview

**Pocket Operator** is a voice-and-text AI-powered meal ordering assistant built with:
- **Frontend**: Flutter + GetX (Feature-first MVVM) + Material 3 + `GetStorage` + `Dio` + `speech_to_text` + `url_launcher`
- **Backend**: Node.js + Express 5 + Mongoose + MongoDB (`mongodb://localhost:27017/pocket_operator`) + Zod + `@google/genai` (Gemini function calling) + deterministic `MockLlmProvider`

### Core Capabilities
1. **Multilingual Conversational Assistant**: Understands **English**, **Tamil (`தமிழ்`)**, and **Tanglish** (via Gemini system prompt + mock NLU fallback), replying naturally in the user's language.
2. **Voice + Editable Text Input**: Push-to-talk speech recognition (`en-IN`) populates an editable transcript field without auto-submitting.
3. **Human-in-the-Loop Order Approval**: AI only prepares a `pending` proposal; orders are never auto-confirmed. Users explicitly review and tap **Confirm Order** or **Cancel Proposal**.
4. **Idempotent Confirmation & Stale Protection**: Prevents duplicate orders on network retries (`idempotencyKey`) and handles `409 STALE_PROPOSAL` price/availability changes cleanly.
5. **Local Chat History Persistence**: Saves user and assistant messages locally in `GetStorage` with timestamps and order preserved, while verifying any pending proposal against the backend on restart.
6. **Persistent Order History & Maps Handoff**: Lists confirmed orders from MongoDB and opens pickup directions via native Android `geo:` intent with an HTTPS Google Maps browser fallback.
7. **Observable Agent Activity**: Displays the backend execution timeline (`Observable Execution Steps`) for each order/run.

---

## 2. Flutter Codebase Structure (`PocketOperatorApp/lib/`)

```text
lib/
├── main.dart                                  # Initializes StorageService & launches GetMaterialApp
├── app/
│   ├── bindings/initial_binding.dart          # Global DI: Storage, ApiService (Mock vs Real), Services, Repos
│   ├── routes/
│   │   ├── app_routes.dart                    # Named route constants (/assistant, /order-review, /order-history, /agent-activity)
│   │   └── app_pages.dart                     # GetPage definitions with feature Bindings
│   └── theme/app_theme.dart                   # Cyan-Teal + Ice-Blue + Warm Kraft Material 3 light theme
├── core/
│   ├── config/app_config.dart                 # --dart-define flags: USE_MOCK_API, API_BASE_URL, REQUEST_TIMEOUT_SECONDS
│   ├── constants/
│   │   ├── api_constants.dart                 # REST endpoint paths (/api/health, /api/agent/chat, /api/proposals/*, /api/orders, /api/runs/*)
│   │   └── storage_keys.dart                  # GetStorage keys (session_id, active_proposal_id, chat_history_v1, pending_idempotency_key, etc.)
│   ├── errors/app_exception.dart              # Typed AppException (code, statusCode, retryable, replacementProposal)
│   ├── network/dio_client.dart                # Dio HTTP client, timeouts, X-Session-Id header, structured error mapping
│   ├── services/
│   │   ├── maps_service.dart                  # Coordinate validation, Android geo: intent + HTTPS browser fallback
│   │   ├── speech_service.dart                # Push-to-talk en-IN STT with permission & lifecycle handling
│   │   └── storage_service.dart               # GetStorage + in-memory test store (session, keys, chatHistory)
│   └── widgets/
│       ├── mock_mode_banner.dart              # Hidden placeholder widget keeping top bar clean
│       └── state_views.dart                   # Reusable LoadingStateView, EmptyStateView, ErrorStateView
├── data/
│   ├── models/
│   │   ├── agent_run_model.dart               # AgentRunModel & AgentStepModel (run trace & steps)
│   │   ├── api_error_model.dart               # Structured backend error envelope parser
│   │   ├── api_response.dart                  # Generic { success, data } envelope helper
│   │   ├── chat_message_model.dart            # UI message model with toJson/fromJson for local persistence
│   │   ├── chat_request_model.dart            # POST /api/agent/chat payload
│   │   ├── chat_response_model.dart           # ChatResponseType enum + parsed response payload
│   │   ├── confirm_proposal_request_model.dart# POST /api/proposals/:id/confirm payload
│   │   ├── confirm_proposal_response_model.dart
│   │   ├── device_action_model.dart           # DirectionsActionModel, MapsLaunchResult, DeviceActionReportRequest
│   │   ├── health_response_model.dart         # GET /api/health model
│   │   ├── json_helpers.dart                  # Defensive JSON type/bound parsing helpers
│   │   ├── order_model.dart                   # Confirmed order model
│   │   └── proposal_model.dart                # Pending/confirmed/cancelled/stale proposal model
│   ├── repositories/
│   │   ├── assistant_repository.dart          # Chat, local chat history, proposal recovery, run trace, device action reporting
│   │   └── order_repository.dart              # Idempotent proposal confirmation, cancellation, order history
│   └── services/
│       ├── api_service.dart                   # Abstract API contract
│       ├── mock_api_service.dart              # Local dev/test implementation backed by assets/catalog.json
│       └── real_api_service.dart              # Live Dio REST client for Node.js backend
└── features/
    ├── assistant/
    │   ├── bindings/assistant_binding.dart
    │   ├── controllers/assistant_controller.dart
    │   ├── views/assistant_view.dart
    │   └── widgets/
    │       ├── chat_bubble.dart               # Compact WhatsApp-style left/right bubbles
    │       ├── pocket_operator_header.dart    # Custom curved-wave header + HeaderWavePainter + _ChefHatPainter
    │       ├── proposal_preview_card.dart     # Compact meal card with Veg/Non-Veg + Sandbox Pickup pills
    │       ├── suggested_prompts_bar.dart     # Contextual quick prompt chips
    │       └── voice_composer.dart            # Single-pill composer with clear button, Mic, and Send
    ├── order_review/
    │   ├── bindings/order_review_binding.dart
    │   ├── controllers/order_review_controller.dart
    │   ├── views/order_review_view.dart
    │   └── widgets/
    │       ├── order_proposal_card.dart       # Meal summary + Order Information card (Sandbox Pickup, Total (Sandbox))
    │       ├── order_success_card.dart        # Meal card + Order Summary + Order Information + Sandbox Order Saved + Open directions
    │       └── stale_proposal_banner.dart     # 409 STALE_PROPOSAL warning banner
    ├── order_history/
    │   ├── bindings/order_history_binding.dart
    │   ├── controllers/order_history_controller.dart
    │   ├── views/order_history_view.dart      # Wave header + My Orders artwork banner + order list
    │   └── widgets/order_history_card.dart    # Order card with Confirmed pill, Open directions, and View agent activity
    └── agent_activity/
        ├── bindings/agent_activity_binding.dart
        ├── controllers/agent_activity_controller.dart
        ├── views/agent_activity_view.dart     # Wave header + Request/Status summary + Observable Execution Steps card
        └── widgets/agent_step_tile.dart       # Timeline step nodes + tool/outcome/inline inputs pill
```

---

## 3. Backend Codebase Structure (`PocketoperatorBackend/src/`)

- **`src/app.js` & `src/server.js`**: Express 5 app with Helmet, CORS, JSON body limit (`100kb`), request logging, and centralized error handler.
- **`src/config/env.js`**: Zod-validated environment configuration (`PORT`, `MONGODB_URI`, `LLM_PROVIDER`, `GEMINI_API_KEY`, `GEMINI_MODEL`, `AGENT_TIMEOUT_MS`, `MAX_AGENT_STEPS`).
- **`src/config/database.js`**: Connects Mongoose to MongoDB (`mongodb://localhost:27017/pocket_operator`). Uses multi-document ACID transactions when connected to a replica set/Atlas, and runs cleanly without replica-set errors on standalone local MongoDB.
- **`src/agent/system-prompt.js`**: Multilingual prompt (English, Tamil, Tanglish), parameter normalization rules, concise 1–2 sentence reply style, prompt-injection defense against untrusted catalogue text, and strict human-approval boundary.
- **`src/agent/providers/`**:
  - `gemini.provider.js`: Official `@google/genai` native function calling.
  - `mock.provider.js`: Deterministic NLU supporting English, Tamil, and Tanglish patterns for local dev/tests.
- **`src/agent/tools/`**: `search-menu.js`, `prepare-order.js`, `get-last-order.js`, `open-directions.js`, and `confirm-order.js` (privileged—never exposed to the LLM).
- **`src/models/` & `src/services/`**: Mongoose schemas (`Restaurant`, `MenuItem`, `Session`, `Proposal`, `Order`, `AgentRun`, `ToolLog`) and transactional/idempotent business services.

---

## 4. Key Engineering Flows

### A. Idempotent Order Confirmation
1. User taps **Confirm Order** in `OrderReviewView`.
2. `OrderRepository.confirmProposal(proposalId)` checks `StorageService.getPendingConfirmation()`.
3. If none exists for that `proposalId`, it generates `idem_<uuid>` and persists it to `GetStorage` **before** calling `POST /api/proposals/:id/confirm`.
4. If the network drops after the server saves the order, tapping **Retry Confirmation** sends the exact same `idempotencyKey`, so the backend returns the existing order without creating a duplicate.

### B. Local Chat Persistence & Verified Proposal Recovery
1. Every non-error user and assistant `ChatMessageModel` is serialized to JSON (`chat_history_v1` in `GetStorage`, capped at 100 messages).
2. On app launch, `AssistantController.onInit()` restores the saved messages in chronological order with original timestamps.
3. `restorePendingProposalIfNeeded()` queries `GET /api/proposals/:id` for any persisted `activeProposalId`.
4. `ChatBubble` only renders `ProposalPreviewCard` when `message.proposal!.id == activeProposalId`, ensuring confirmed, cancelled, or invalidated proposals never show an active **Review & Confirm** button after restart.

### C. Safe Voice & Lifecycle Handling
- `AssistantController` mixes in `WidgetsBindingObserver`.
- If the app moves to `paused` / `inactive` / `hidden` / `detached` while recording, `stopVoiceRecording(notifyIfEmpty: false)` stops the microphone cleanly.
- Raw audio is never persisted; only the editable transcript populates the `TextField`.

### D. Maps Handoff & Device Action Telemetry
- `MapsService.openDirections()` validates latitude/longitude bounds (`-90..90`, `-180..180`).
- Attempts native Android `geo:` intent first, then falls back to HTTPS Google Maps in the browser.
- Reports the observed outcome (`maps_opened`, `browser_fallback_opened`, `failed`) to `POST /api/runs/:id/device-actions` non-fatally.

---

## 5. How to Run the Full Stack

### 1. Start Local MongoDB & Backend
From `PocketoperatorBackend\PocketoperatorBackend`:
```powershell
npm run seed   # Seeds 2 restaurants and 6 menu items into mongodb://localhost:27017/pocket_operator
npm start      # Starts Express API on http://127.0.0.1:3000
```
*(In `.env`, set `LLM_PROVIDER=gemini` with your `GEMINI_API_KEY` and `GEMINI_MODEL` for live Gemini AI, or `LLM_PROVIDER=mock` for deterministic local mode.)*

### 2. Run Flutter App Connected to Backend
From `PocketOperatorApp\PocketOperatorApp`:
```powershell
# Android Emulator
flutter run --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://10.0.2.2:3000

# Physical Android Device (LAN)
flutter run --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:3000
```

---

## 6. Verification Summary

| Check | Scope | Result |
| --- | --- | --- |
| `flutter analyze` | Full Flutter codebase | **No issues found** |
| `flutter test` | Models, Mock/Real API, Maps, Repositories, Widgets, Chat Persistence | **22 / 22 passed** |
| `npm run test:unit` | Backend config, state machine, schemas, security, Gemini/Mock providers | **8 / 8 passed** |
| Live API + MongoDB | `GET /api/health`, `POST /api/agent/chat`, `POST /api/proposals/:id/confirm`, `GET /api/orders` against `mongodb://localhost:27017/pocket_operator` | **Verified end-to-end** |
