
# EventHub — Business Rules

**Author:** Ichraq Elbouhyaoui
**Project:** Cloud Application Development
**Version:** 1.0
**Status:** Initial design

---

## 1. Introduction

This document defines the business rules governing EventHub.

Business rules ensure the consistency, security and correctness
of the application independently of the technical implementation.

They will guide the domain models, application use cases,
distributed workflows and automated tests.

## 2. Account and Access Rules

| ID | Business Rule |
|----|---------------|
| BR01 | A user must be authenticated to perform protected operations. |
| BR02 | Every user has an authorized role: ATTENDEE, ORGANIZER or ADMIN. |
| BR03 | Users cannot assign themselves privileged roles. |
| BR04 | Blocked users cannot perform protected operations. |
| BR05 | Users can only access their own private information unless explicitly authorized. |

## 3. Event Management Rules

| ID | Business Rule |
|----|---------------|
| BR06 | Only an organizer can create an event. |
| BR07 | An organizer can only modify their own events. |
| BR08 | An event must contain a title, description, venue, city, category and start date. |
| BR09 | An event must be approved by an administrator before publication. |
| BR10 | Only published events can receive new reservations. |
| BR11 | Cancelled or suspended events cannot receive new reservations. |
| BR12 | Ticket capacity must be strictly positive. |
| BR13 | Ticket prices cannot be negative. |
| BR14 | Event capacity cannot be reduced below the number of confirmed and reserved tickets. |

### Event Lifecycle

- DRAFT: The event has been created.
- PENDING_APPROVAL: The event is awaiting moderation.
- APPROVED: The administrator has approved the event.
- PUBLISHED: The event is available for booking.
- SUSPENDED: New reservations are temporarily disabled.
- CANCELLED: The event has been cancelled.
- COMPLETED: The event has ended.

## 4. Reservation Rules

| ID | Business Rule |
|----|---------------|
| BR15 | Only an authorized attendee can reserve tickets. |
| BR16 | The requested ticket quantity must be strictly positive. |
| BR17 | A reservation cannot exceed the available ticket quantity. |
| BR18 | Available ticket quantity must never become negative. |
| BR19 | Checking availability and reserving capacity must be atomic. |
| BR20 | A reservation is initially valid for 10 minutes. |
| BR21 | An unpaid reservation expires if payment processing has not started before its expiration time. |
| BR22 | Expired reservations release their reserved capacity. |
| BR23 | Reservation confirmation and expiration must not produce conflicting outcomes. |
| BR24 | Repeated release requests must not restore capacity more than once. |
| BR25 | An expired reservation cannot be paid without a new valid reservation. |

### Inventory Invariant

For each ticket type:

Total Capacity =
Available Quantity + Reserved Quantity + Sold Quantity

All quantities must remain greater than or equal to zero.

The Event Service is the authoritative owner of ticket inventory.

## 5. Order Rules

| ID | Business Rule |
|----|---------------|
| BR26 | Every order belongs to one attendee. |
| BR27 | An order contains at least one ticket item. |
| BR28 | An order concerns a single event. |
| BR29 | Order prices are calculated and validated by the backend. |
| BR30 | Ticket prices are captured when the reservation is accepted. |
| BR31 | An order can only follow authorized state transitions. |
| BR32 | An order cannot be confirmed without a successful payment and a confirmed reservation. |
| BR33 | Order state is reconstructed from its stored domain events. |
| BR34 | Concurrent updates must respect the aggregate version. |

### Order Lifecycle

- PENDING
- RESERVED
- PAYMENT_PENDING
- PAYMENT_UNKNOWN
- CONFIRMED
- FAILED
- EXPIRED
- CANCELLATION_PENDING
- CANCELLED
- REFUND_PENDING
- REFUNDED

## 6. Payment Rules

| ID | Business Rule |
|----|---------------|
| BR35 | Payment can only be initiated for an eligible reserved order. |
| BR36 | The payment amount must match the order amount. |
| BR37 | Monetary calculations must use decimal precision. |
| BR38 | A payment operation must have a unique idempotency key. |
| BR39 | Retried payment requests must not cause duplicate charges. |
| BR40 | A definitive payment failure triggers reservation compensation. |
| BR41 | A payment timeout does not automatically mean payment failure. |
| BR42 | An uncertain payment must be reconciled with the payment provider. |
| BR43 | A successful payment must eventually result in ticket issuance or a compensating refund. |
| BR44 | A payment provider response must be validated before changing the order state. |

### Payment Outcomes

- SUCCESS: Payment has been confirmed.
- FAILURE: Payment has been definitively rejected.
- TIMEOUT: Payment result is uncertain.
- UNAVAILABLE: The provider is temporarily unavailable.

## 7. Ticket Rules

| ID | Business Rule |
|----|---------------|
| BR45 | Tickets can only be issued after successful payment and reservation confirmation. |
| BR46 | The number of issued tickets must match the purchased quantity. |
| BR47 | Every ticket must have a unique verification code. |
| BR48 | Ticket codes must be difficult to guess. |
| BR49 | Only authorized users can download private ticket documents. |
| BR50 | A ticket can be successfully checked in only once. |
| BR51 | Cancelled or refunded tickets cannot be used. |
| BR52 | An organizer can only validate tickets for their own events. |
| BR53 | Concurrent check-in requests must not validate the same ticket twice. |
| BR54 | Ticket state is reconstructed from its stored domain events. |
| BR55 | Duplicate messages must not create duplicate tickets. |

### Ticket Lifecycle

- ISSUED
- CHECKED_IN
- CANCELLED

PDF generation status is tracked separately from
the ticket's business lifecycle.

## 8. Cancellation and Refund Rules

| ID | Business Rule |
|----|---------------|
| BR56 | An attendee can only cancel their own eligible orders. |
| BR57 | Refund amounts are calculated according to the applicable refund policy. |
| BR58 | A refund cannot exceed the amount originally paid. |
| BR59 | Duplicate refund requests must not cause duplicate refunds. |
| BR60 | Cancelled tickets must be invalidated. |
| BR61 | Capacity is restored once when an eligible unused ticket is cancelled and the event remains open for booking. |
| BR62 | Event cancellation prevents new reservations and triggers refunds for paid orders. |
| BR63 | Event cancellation invalidates all remaining valid tickets. |
| BR64 | Refund failures must remain traceable and recoverable. |
| BR65 | An attendee cannot voluntarily cancel a ticket that has already been checked in. |

### Proposed Refund Policy

| Condition | Refund Percentage |
|-----------|-------------------|
| At least 48 hours before the event | 100% |
| At least 24 hours but less than 48 hours before the event | 50% |
| Less than 24 hours before the event starts | 0% |
| Event cancelled by the organizer | 100% |

Voluntary cancellation is allowed only before the event starts
and for eligible unused tickets.

The refund policy will be implemented using the Strategy Pattern.

## 9. Notification Rules

| ID | Business Rule |
|----|---------------|
| BR66 | A confirmation notification is generated after a successful purchase. |
| BR67 | A reminder is generated before the event starts. |
| BR68 | A cancellation notification is generated when an order or event is cancelled. |
| BR69 | Notification failure must not invalidate a successful booking. |
| BR70 | Duplicate notification events must be handled idempotently. |

## 10. Dashboard Rules

| ID | Business Rule |
|----|---------------|
| BR71 | Organizers can only consult statistics for their own events. |
| BR72 | Sales statistics must be derived from confirmed business events. |
| BR73 | Refunds must be reflected in financial statistics. |
| BR74 | Duplicate events must not increase sales or revenue twice. |
| BR75 | Read models must be rebuildable from durable event history. |
| BR76 | Dashboard information may be temporarily delayed due to eventual consistency. |

## 11. Distributed Consistency Rules

| ID | Business Rule |
|----|---------------|
| BR77 | Each microservice is the owner of its own business data. |
| BR78 | A service cannot directly modify another service's database. |
| BR79 | Distributed booking and payment operations are coordinated through a Saga. |
| BR80 | Business events must have unique identifiers. |
| BR81 | Consumers must handle duplicate messages safely. |
| BR82 | Failed distributed operations must trigger appropriate compensating actions. |
| BR83 | Event replay must not trigger external payments, refunds or notifications. |
| BR84 | Domain events must preserve aggregate ordering and schema version information. |

## 12. Business Rules Traceability

| Domain | Related Requirements | Responsible Component |
|--------|----------------------|-----------------------|
| Accounts and Access | FR01, FR10 | Supabase and Spring Security |
| Event Management | FR02, FR03, FR10 | Event Service |
| Reservation | FR04 | Event and Booking Services |
| Order Management | FR04, FR05, FR07 | Booking Service |
| Payment | FR05 | Payment Service |
| Ticket Management | FR06, FR11 | Booking Service and FaaS |
| Cancellation and Refund | FR07 | Booking, Event and Payment Services |
| Notifications | FR08 | Notification Adapter |
| Dashboard | FR09 | Query Service |
| Distributed Consistency | FR04, FR05, FR06, FR07, FR09 | All Business Services |

## 13. Conclusion

These business rules define the expected behavior of EventHub.

They will be implemented through domain entities, value objects,
application use cases, authorization policies, database constraints,
distributed workflows and automated tests.

The proposed rules may be refined during implementation,
provided that the mandatory project requirements remain satisfied.
