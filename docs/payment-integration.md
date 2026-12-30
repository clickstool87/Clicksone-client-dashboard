# Client Dashboard payment integration

## Current boundary

Faysal Bank Pakistan is the selected provider. The bank contract, merchant capabilities and production approval are pending. No bank adapter is connected. The Flutter production entry point supplies no gateway, contains no mock provider and takes no card details. Existing requests for payment details remain available on eligible historical records. There is no new manual transfer or receipt flow.

The signed-in repository reads `orders/{offerId}`. Keep the existing acceptance batch and its 18 creation keys. Backend enrollment must be separate. Reserve `paymentTransactionId` for a verified provider reference. Never store merchant attempt IDs, credentials or event payloads on the customer document. The order's work status and payment status are independent.

## Client and backend responsibilities

| Stage | Flutter | Trusted backend to implement after approval |
|---|---|---|
| Checkout session | Inject an `OrderPayments` adapter only after approval. Require `takesCards`, matching `supportsCurrency` and a fresh, eligible order. | Authenticate the customer. Reload the accepted offer and order. Check ownership, work and payment states, hold, price, currency, deadline and enrollment. Reuse any open attempt. Start the approved checkout experience only with validated terms. |
| Merchant reference | Pass the order identity to the trusted service. Keep bank credentials out of the app and build flags. | Persist the mapping from offer/order ID to attempts, merchant reference and verified bank transaction. Apply the bank's reference format, uniqueness and reuse requirements. No reference format has been chosen. |
| Enquiry | An adapter may implement `PaymentStatusEnquiry.requestStatusCheck`. The action requests a refresh, has no financial result and cannot start another checkout. | Resolve the attempt for this caller, rate-limit enquiries and query the bank under its documented policy. Commit the reconciled result. Return no sensitive bank data to the browser. |
| Success, failure or cancellation return | Route the authenticated customer back to their current summary. Treat every redirect and URL parameter as untrusted. Wait for the order stream. | Bind the return to the original session. Confirm final state from a verified bank signal. A return or closed tab does not establish success or failure. |
| Callback or webhook | No inbound financial callback in the app. | Use the bank's documented authenticity, freshness and replay checks. Compare merchant, attempt, transaction, amount and currency. Reconcile ambiguous or conflicting results before any transition. |
| Success or failure | Refresh from the latest order. Only an eligible failure may retry. | On timely verified success atomically set `paid`, `in_progress`, `paidAt`, `paymentTransactionId`, `updatedAt` and one stable notice. A verified failure leaves work awaiting payment. Ignore stale failures and duplicate events. |
| Refund | Show a full refund independently from the work state. | Authorize separately, confirm final settlement, record `refundedAt` and one notice. Define treatment of partial refunds, reversals and disputes before supporting them. |
| Reconciliation | Keep uncertain attempts pending. A review hold blocks payment. | Maintain private durable attempt and event records. Compare outstanding attempts with bank status and settlement reports. Escalate late funds, missing or duplicated transactions, currency differences and out-of-order results. Never reopen cancelled work automatically. |

`PaymentOutcome` deliberately has no paid result. A definitive cancellation or failure before handoff can release the local attempt. After handoff, an adapter must return processing or report uncertainty until the backend reconciles. A 30-second UI wait limit covers connection and response loss. It does not expire the order. A dialog guard survives a close and reopen in the same repository. The backend must enforce exclusivity across page reloads, devices and dashboards.

## Required information from Faysal Bank

Obtain these through merchant onboarding and approved documentation. This list identifies questions for the bank. No bank endpoint or wire format is assumed.

1. Merchant approval, sandbox and production access, merchant identifiers, credential or certificate provisioning and rotation, allowed domains or network restrictions, supported checkout experience and certification steps.
2. Session creation requirements, validity, timeout and retry behavior, idempotency, merchant reference limits and the bank's transaction identifier. Confirm redirect registration and documented treatment of each return path.
3. Card acceptance by geography, presentment currencies enabled for this merchant, amount units, precision and limits. Confirm whether USD can be presented directly and whether settlement is in PKR. Obtain applicable exchange-rate source, timing, fees, rounding, reconciliation and refund currency terms. Never convert or relabel an accepted amount without an approved policy.
4. Status enquiry lifecycle, terminal and nonterminal outcomes, enquiry limits and retry intervals. Request callback delivery, authentication and verification instructions, test examples, retries, acknowledgements and event ordering guarantees.
5. Refund permissions, limits, windows, reconciliation reports, settlement cutoff and timezone, handling of disputes and reversals, support escalation and production sign-off.

## Firebase and rollout

For a Firebase-hosted backend, [deploying Cloud Functions requires Blaze](https://firebase.google.com/docs/functions/get-started). This covers the proposed session, enquiry, webhook, enrollment and refund services if implemented as functions. [Scheduled functions use Cloud Scheduler](https://firebase.google.com/docs/functions/schedule-functions) and require its API and a billing-enabled deployment. Include reminders, expiry checks and reconciliation jobs in the cost review. Plan for deployment artifact storage, secrets, logs and usage charges. Set spending alerts and assign operational owners before enabling anything.

Local tests, the emulator suite, Flutter compilation and Hostinger publication do not in themselves require Blaze. Firebase Authentication and Firestore reads within their [available quotas](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans) are separate. Server-only financial rules, backend implementation, bank credentials and launch approval remain separate prerequisites. Blaze by itself grants none of them.

Derive the schedule from `offers.respondedAt` in UTC. Only test fixtures use +24/+72/+96 hours or +24/+48/+72 hours. Keep planned and actual reminder times separate. Skip missed stages, deduplicate by order and milestone and extend the deadline to leave at least 24 hours after the actual final warning. Recheck with the bank before expiry and skip processing, review-held or uncertain orders. Update `updatedAt` on changes. Preserve `paymentStatus` when cancelling and flag late settlement for staff review. The client reads timestamps and displays local time. It does not schedule writes.

Agree how to distinguish legacy orders and new orders waiting for enrollment before activation. Review the historical acceptance fallback separately. Verify financial writes are backend-only in isolated rules tests, and preserve staff access boundaries and independent authentication sessions.

## Shared acceptance cases

Use `test/support/payment_simulation.dart` with the local fake clock and synthetic records. Start `orders/offer123` at USD 500 and `orders/offerPKR123` at PKR 75000. Both begin `awaiting_payment` and `unpaid`. Zainab should compare both dashboards through processing, success, failure and eligible retry, expiry, holds, refund, unknown states and historical requests. Compare reference, local deadline, reminder history, cancellation fields and delivery/revision compatibility. Check client switching, staff permissions and shared mobile behavior in their own test environments. Never insert these fixtures in production.
