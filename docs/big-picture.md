# Bifrost Service Management: big picture for story writers

> Draft 05.12.2026. Read with the portfolio page kept in the private support repository. Lines marked
> `UNVERIFIED (from architect memory, <date>)` were not found in this repo's `.claude/CLAUDE.md`, `AGENTS.md` or
> `README.md` on 05.12.2026.

## Purpose
Makes the Service Management area callable from outside Business Central: service orders, items, quotes, resource
allocation and service posting, so an agent can run it end to end (README).

## In scope
- The service order lifecycle: release/reopen, quote to order, allocation, posting and preview, undo of shipment and
  consumption, price adjustment and suggestions ([CLAUDE.md](../.claude/CLAUDE.md) issue sections).
- Standalone service billing (#22), loaner lending and receipt (#26), service contract lifecycle (#24) and contract
  periodic processing (#25), as documented in [CLAUDE.md](../.claude/CLAUDE.md).
- Scope was set by Gunnar's decision of 31.10.2026 (service order lifecycle). UNVERIFIED (from architect memory, 02.11.2026).

## Out of scope
- Areas Gunnar has not picked. New message types need his confirmation on the Decisions page before a first release.
  UNVERIFIED (from architect memory, 24.11.2026).

## Neighbours and ownership
- Depends on Foundation 28.0.16.1 ([app/app.json](../app/app.json), verified). Posting confirmation uses Foundation's
  public `Confirm Gate ori`/`Msg Confirm ori`, first in Foundation 28.0.11
  ([CLAUDE.md, Service.Quote.MakeOrder](../.claude/CLAUDE.md#servicequotemakeorder-5), verified).
- Own posting gate `Svc Posting Gate ori` (CLAUDE.md, verified).

## Standing design rules
| Rule | Date | Source |
|---|---|---|
| Own posting gate and permission sets. `Service.Order.PreviewPost` is discoverable only with `BIFROST SvcPost ori`, but runs no posting gate itself. | Verified 05.12.2026 | [SvcOrderPreviewImpl.Codeunit.al](../app/src/Post/SvcOrderPreviewImpl.Codeunit.al), `IsEnabled` and `GetNotes` |
| `Service.Document.PreviewPost` enforces the posting gate at runtime for standalone invoices and credit memos. | Verified 05.12.2026 | [SvcDocPreviewImpl.Codeunit.al](../app/src/Document/SvcDocPreviewImpl.Codeunit.al), `ExecuteBifrostTask` / `Gate.AssertCanPost` |
| `Service.Order.AdjustPrice` requires the write gate even with `preview: true`; the read role is refused. | Verified 05.12.2026 | [SvcPriceAdjustImpl.Codeunit.al](../app/src/Price/SvcPriceAdjustImpl.Codeunit.al), `ExecuteBifrostTask` / `WriteCheck.AssertCanWrite` and `GetEffect` |
| `Service.Order.Post` and `Service.Quote.MakeOrder` commit even with Omit Commit. `Service.Shipment.Undo` and `Service.Consumption.Undo` commit only without Omit Commit; otherwise they stay in the caller's transaction. | Verified 05.12.2026 | [CLAUDE.md](../.claude/CLAUDE.md), #7, #5 and #20 contracts |
| `application` 28.0.0.0 | 26.11.2026 | app.json (verified) |
| Three-part names | 16.10.2026 | AGENTS/CLAUDE (verified) |

## Current direction and sequencing
- Not yet released ("coming soon" on the public docs data). Prepare the first release only with the message types
  Gunnar confirmed. UNVERIFIED (from architect memory, 24.11.2026).

## A story here must always state
1. Affected message types with effect and commit behaviour; whether any is new (Gunnar decision link).
2. Posting gate and confirmation (expected count) behaviour.
3. Permission sets touched and Microsoft Service objects read or written.
4. Upgrade impact (none expected before first release; say so).
