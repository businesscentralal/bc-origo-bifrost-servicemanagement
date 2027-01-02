# Changelog

## Unreleased

### Help: the "Ask first" example of the undo types (#98)

- The help of `Service.Shipment.Undo` and `Service.Consumption.Undo` showed a `count` field in the "Ask first" answer. The example now has the fields of the real refusal: `status`, `code`, `error`, `parameter`, `expected`, `nextStep` and `hint`. Behaviour does not change. No new object IDs.

### Maintenance (#96)

- The build runs CodeCop and UICop on the app and the test app, and their warnings are fixed. Behaviour does not change.

### Setup mode: Data.Records.Set writes allocation and loaner fields (#94)

- While Foundation setup mode is active for the calling, approved session source, `Data.Records.Set` can write Status, Resource No. and Resource Group No. on `Service Order Allocation` and Loaner No. on `Service Item Line`. Outside setup mode nothing changes. Explicit Field Access rows still close the field or table.
- Loaner No. lends the loaner as Business Central does, with a loaner entry. Date Lent is the work date, and a loaner is still returned with `Service.Loaner.Receive`.
- A new allocation cannot be inserted with `Data.Records.Set`: Business Central creates it with the service item line, and that row is updated.
- Another resource or resource group on an Active or Reallocation Needed allocation is refused with a text that names `Service.Allocation.Allocate`.
- A Nonactive allocation with a date and a resource or resource group becomes Active when it is modified, also when the caller sent Nonactive; the answer carries a `FieldChangedByBC` warning.
- Without a screen, a resource outside the order's service zone is accepted, because Business Central's question defaults to yes.
- A Canceled or Reallocation Needed status written this way does not change the repair status of the service item line, as the cancel action on the page does.
- Change Status on the contract, Release Status on the service header, the posted quantities on the service line and the posting marker stay closed.
- The setup mode text names the app's scope. New test codeunit 97724 `Svc Setup Mode Tests ori`. No new app object IDs.

### Users without the app's permission sets can use the generic data types again (#83)

- With Service Management installed, a user without `BIFROST Svc ori`, for example a dashboard viewer, got "the current permissions prevented the action" naming `Svc Post Restrict ori` on `Data.Records.Get` and on dashboard data sources. The five codeunits that subscribe to `Message Argument ori` (10076045, 10076064, 10076084, 10076109, 10076158) now have `InherentPermissions = X` and `InherentEntitlements = X`.
- The guarded tables and fields are still refused for every user, and no data right or permission set is added to the app.
- New test codeunit 97730 `Svc Guard Rights Tests ori` and test permission set 97731 `Svc DashRead Tst ori`. No new app object IDs.
### Posting previews say what to do about a Business Central refusal (#84)

- `Service.Order.PreviewPost` and `Service.Document.PreviewPost` now answer a `BusinessCentralError` with `parameter` `no`, the document number in `received`, and a `nextStep` (1033 and 1039). For a posting date that is not allowed on a line, the next step names Posting Date on the order or document, User Setup and General Ledger Setup. The error text and `NothingToPreview` are unchanged, as is posting. The help error list of both types says so. No new app object IDs.

### "Nothing to post" refusal is Icelandic in 1039 (#86)

- `Service.Order.Post` and `Service.Order.PreviewPost` now refuse an order with nothing to post with the app's own text, in English and Icelandic: "There is nothing to post: no line on the order has a quantity for the chosen options." Before, the text was Business Central's own and stayed English when Microsoft's Icelandic language app was not installed. Error code, `parameter` and next step are unchanged; texts from the posting itself are unchanged. No new object IDs.
### Unknown parameters are refused in Service.Order.PreviewPost and Service.Resource.Suggest (#85)

- `Service.Order.PreviewPost` and `Service.Resource.Suggest` now answer `UnknownParameter` for a key that is not in their help, name it in `parameter` and list the accepted parameters in the next step (1033 and 1039). Before, a misspelled key was ignored: `shp` previewed ship and invoice, `dateform` ranked for the work date. The preview answers the first unknown key before it looks for the order; `expectedCount` belongs to `Service.Order.Post` and is refused in the preview. `Service.Resource.Suggest` adds unknown keys to its collected errors.
- The other 21 message types of the app already refused an unknown key and keep doing so. The help cause of `UnknownParameter` for the order, quote and post types no longer says that Foundation did the refusal.
- New test codeunit 97722 `Svc Unknown Param Tests ori` sends one unknown key to every message type of the app. No new app object IDs.

### Icelandic setup step names the page and tab (#80)

- `Help.Apps.Get` in Icelandic (1039): the `SERVICESETUP` step, and the next step when Service Mgt. Setup is missing, now name the page and FastTab as the Icelandic client shows them: "Opnaðu Uppsetning þjónustukerfis og fylltu út flipann Númeraröð." English texts, step codes, order and links are unchanged.
- Translation and tests only: `Svc App Status ori` (10076176) and its tests (97796); no new object IDs.

### Rights tests for Service.Order.PreviewPost (#78)

- New test codeunit 97721 `Svc Order Preview Perm Tst ori`. A read role and a caller without any service rights are refused with a permission error that shows no preview, totals, entry counts or ledger amounts, and nothing is posted. The forbidden fields are searched in structured answers and in raised errors, and a separate test proves that an error with such a field is rejected. `BIFROST Full ori` with the native posting sets, but without `BIFROST SvcPost ori`, still gets the preview: a preview is a read type and has no posting gate.
- Tests only: no change in behaviour, texts or translations. The test permission set 97710 `Svc NoGrant Tst ori` includes the new codeunit. No docs impact.

### Service.Contract.Sign help explains a repeated Sign (#79)

- The help of `Service.Contract.Sign` now says that a repeated call on a signed, locked contract is accepted, answers `Success` and changes nothing, also with `createInvoice: true`. `contractStatus` is the status after the call, not proof that this call signed the contract. On a signed contract that is open for changes, the call locks the contract and signs nothing; `Service.Contract.Lock` is the normal way to finish an edit. `PreconditionFailed` for Sign names only its real cases: a refused date choice, or a signed contract with new lines.
- Help text and tests only: no change in answers, texts, objects or translations; no new object IDs. The help of `Service.ContractQuote.MakeContract`, `Service.Contract.Lock` and `Service.Contract.Unlock` is unchanged.

### PreviewPost help lists NothingToPreview (#81)

- The errors chapter of `Service.Order.PreviewPost` and `Service.Document.PreviewPost` now lists `NothingToPreview`, which both could already answer. For orders it names the reported case: `ship` with `consume` while `Qty. to Consume` is zero on every line. `Service.Order.Post` refuses the same request and posts nothing, so preview and posting agree. `PreconditionFailed` stays the answer when the lines hold no quantity for the chosen options.
- Help text and tests only: no change in answers, texts, objects or translations; no new object IDs.

### Register Http Required as false (#76)

- `Svc Registration ori` calls the five-parameter `AddApp` with `HttpRequired` = false. A search of `app/` found no own `HttpClient` use, so the app does not need Allow HttpClient Requests. Foundation licensing calls do not count. There is no `InitializeEvaluationSandboxHttpForApp` call to remove.
- Requires Bifrost Foundation 28.0.26.0 (was 28.0.22.0) in the app and the test app. The CI probe in `.AL-Go/settings.json` moves from release 28.0.22 to the latest build of core `main` (`release_status` `latestBuild`; it goes back to the published 28.0.26 before this app's own release, core#1880). App version stays 28.0.2.0. No new objects. No docs impact: help does not name the HTTP step.

### Message-type naming guard in Source Guards (#8)

- CI tooling only: Source Guards now runs `tools/Test-MessageTypeNames.ps1 -SelfTest`, then scans `app/` for message-type names with exactly three parts. A scratch-PR probe (#75, closed unmerged) confirmed that the scan exits 1 and names a two-part and a four-part name with file and line. No AL, object, page or translation changes; no new object IDs.

### Runtime Package skips unsupported BC majors (#71, core#1832)

- CI tooling only: `.github/workflows/RuntimePackage.yaml` is synced byte-for-byte from core `main` at `19d3bfc1c7e25133bdf12ae57bc8cb47ff76cf4b`. A matrix major below `app.json` `application` is a skip with a step-summary line instead of a failed job. The workflow file itself is applied by the gated host push (CI-config flow). No AL, object, page or translation changes.

### Bound the Alpaca readiness wait (#69, port of iceland#394)

- CI tooling only: the Alpaca v2.11 container wait no longer hangs when Test reconnects to the container Default already started. A live app-info answer skips the replayed log, which does not contain `Ready for connections!`. Otherwise the wait fails with a clear message after 10 minutes on Test (5 with no new log line) and 20 minutes on Default (10 with no new log line). Adds the fixture `tools/fixtures/alpaca-v2.11/Wait-AlpacaContainerReady.psm1`, registered in `.AL-Go/settings.json`, with tests in `tools/Test-SharedAlpacaContainer.ps1` and `tools/Test-BifrostPipeline.ps1`. No AL, message type, page or docs change; no new object IDs.

### Foundation 28.0.22 floor and Help.Apps.Get setup status (#59)

- Requires Bifrost Foundation 28.0.22.0 (was 28.0.16.1) in the app and the test app. BC application, platform and runtime unchanged. The CI probe already uses release 28.0.22 (#62).
- Bifrost Service Management now reports its own setup state to `Help.Apps.Get` through Foundation's `OnGetAppStatus` event (`statusSource` = `app`). It reads Service Mgt. Setup only (no writes, no external calls, no licence state). Steps: `SERVICESETUP`, `DOCUMENTNOS`, `POSTINGNOS`, `CONTRACTNOS`, each linking page 5919 Service Mgt. Setup; ready points to `Service.Resource.Suggest`. The detail adds a permission note, and a Fault Reporting Level note when it is None. English and Icelandic texts.
- New objects: codeunits 10076175 `Svc App Status Subs ori` and 10076176 `Svc App Status ori` (granted in `BIFROST Svc ori` and `BIFROST SvcRead ori`); test codeunit 97796 `Svc App Status Tests ori`. No UI changes.

### PreviewPost message types are read types (#58)

- Service.Order.PreviewPost direction Both → Outbound (read, Gunnar 07.12.2026, core#1753); callers using the inbound path must use the read path. Service.Document.PreviewPost is already Outbound. Both stay effect read and chargeable; the notes chapter names the change. Tests assert direction and effect in 1033 and 1039. No new objects; no UI changes.

## 28.0.0.0 - 2026-11-30 (first AppSource release)

### application requirement 28.0 (#49)

- Requires Business Central 28.0 or later (was 28.5): `application` lowered to 28.0.0.0 in the app and test app, and the Application Test Library dependency minimum to 28.0.0.0. Platform and version unchanged.

### BC 29 full-role native gaps (#51)

- On BC 29, `D365PREM SMG, EDIT` lacks `Warehouse Request` read (service release) and `Interaction Log Entry` insert (quote conversion). Users of `Service.Order.Release` and `Service.Quote.MakeOrder` also need a native set such as `D365 SALES` or `D365 BUS FULL ACCESS`; the help notes name the refusal text. The Bifröst permission sets are unchanged (AppSourceCop AS0110/AS0112).
- Role tests 97709 and 97718 add test-only permission set `Svc BC29 Gap Tst ori` (97794) with exactly 5065 `i` and 5765 `R`; no Bifröst assertion is removed or weakened. No UI changes.

### contract periodic processing (#25)

- Add `Service.Contract.CreateInvoices`, `Service.Contract.CreateServiceOrders` and `Service.Contract.CreateCreditMemo` with bounded scopes, explicit contract-count confirmation, atomic rollback and native service write permissions. Documents remain unposted and contract lines are retained.
- Include English help and Icelandic discovery/refusals, raw owned fixtures, boundary tests and late native-error rollback tests. No UI changes.
- App objects 10076160–10076170; tests/helpers 97784–97789 and test permission set 97793.
- Test fixture 97784 seeds owned `Contract Invoice Nos.` and `Contract Credit Memo Nos.` series and restores them; 97785 proves crediting when both start blank.

### service contract lifecycle (#24)

- Add contract quote conversion, signing, locking and unlocking through the native service contract lifecycle, with explicit caller choices, atomic refusals, write-role checks and English/Icelandic discovery and recovery text.
- Protect Change Status from generic writes. Conversion files and removes the quote under Gunnar's approved conversion exception. Initial invoices remain unposted.
- Use a test-only native contract permission set (97779) so permission checks also run on CI tenants without the legacy `SM-CONTRACT,EDIT` role. The posting-token and read/no-grant refusal assertions remain enforced.
- New app objects 10076150–10076159; test objects 97774–97779. No UI changes.

### Changes
### Changed

- `Service.Quote.MakeOrder` effect is now `write` instead of `irreversible` (#43, Gunnar 21.11.2026: only posting is irreversible). It no longer asks for `expectedCount`; the parameter is still accepted and ignored. Help says "Writes."/"Skrifar." in 1033/1039. Removed codeunit 10076052 (`Svc Confirm ori`). `Service.Document.Post`, `Service.Order.Post`, `Service.Shipment.Undo` and `Service.Consumption.Undo` stay `irreversible`. Test 97716 now covers the ignored count.

### Added

- Add `Service.Order.AdjustPrice` (write; 10076140-10076142): applies the Fixed, Maximum or Minimum price of a service price group setup to the service lines of one service item line on a service order or quote, with `preview` (nothing written) and `reset` (standard reset of adjusted prices). Working rows are temporary, so no `Service Line Price Adjmt.` rows are created or deleted; the last line takes the rounding difference. Refusals for missing group/setup, invoiced lines, no covered lines and nothing to reset; read role refused (#29). Tests 97770-97772 with helper 97773 cover the spread, cap, preview, reset, quotes, refusals, permissions and help in 1033/1039.
- Add `Service.Loaner.Lend` and `Service.Loaner.Receive` for open order lines, posted shipment item lines and loaner numbers, with native BC receipt, matching-identifier checks, write-role enforcement and bilingual discovery/refusals (#26). Dedicated lending is required because the generic field-write probe changed the field without creating loan history. Restrict generic loaner-number writes with a dedicated-path hint. Objects 10076104–10076109; tests/helpers 97762–97766. Loan history is retained; no UI changes.

- Add `Service.Invoice.GetShipmentLines`, `Service.Document.Post` and `Service.Document.PreviewPost` for standalone service billing (#22). Collect compatible shipments on one invoice, preview without changes, and post invoices or credit memos with confirmation and the service posting role. Standard posting cleanup is approved by Gunnar. App objects 10076094–10076103; test objects 97757–97761. English help chapters and Icelandic discovery/refusals are included.

- Add `Service.Shipment.Undo` and `Service.Consumption.Undo` (irreversible, commits on a normal call; under Omit Commit the undo stays in the caller's transaction and rolls back with it, `expectedCount` 1 = the posted shipment) through Business Central's standard undo of service shipment and consumption lines (10076087–10076093) (#20). `documentNo`/`systemId`/subject plus optional `lineNos`; all lines validated before posting; lines whose shipment created service items are refused so no service item is deleted; gated by `BIFROST SvcPost ori`. Tests 97751–97753 with helpers 97754–97755.
- Add `Service.FaultResolution.Suggest` (10076120, enum extension 10076121): a read that ranks the resolution codes from `Fault/Resol. Cod. Relationship` for a service item line or for codes sent directly, filtered by the service setup's fault reporting level and service item group, with bilingual help and refusals (#28). Calculate is dropped by Gunnar's 20.11.2026 ruling. Tests 97790–97792 cover ranking, levels, group filter, refusals, read-role and no-permission users, and help in 1033/1039.
- Add `Service.Resource.Suggest` (read; 10076130-10076132): ranks the resources for a service item line of a service order by Business Central skill qualification, service zone and available hours (capacity minus active allocations) in a period of up to 31 days, honouring the Resource Skills and Service Zones options; in `BIFROST SvcRead ori` and `BIFROST Svc ori`, `PermissionDenied` without native read access. The dispatch board stays a documented `Data.Records.Get` recipe (#27). Add ranking, setup-option, refusal, read-role and bilingual help coverage (97780-97782, fixture helper 97783).

### Fixed
- Read retained service billing errors through Foundation's public `Data.Records.Get`, without requiring Foundation Tests in CI. Return the actual first and last customer ledger entries from `Service.Document.Post`, with invoice and credit memo range regressions (#22, PR #40).
- Service.Order.Post and PreviewPost can invoice already-shipped quantities with default or explicit Ship and Invoice, including Mandatory posting policy (10076083; regression tests 97740).


### Fixed
- Declare read isolation for service posting quantity validation and posted-document response reads (10076083); validation keeps the posting transaction’s native locking, and response reads exclude uncommitted rows (#7).
- Hide the service posting token from all generic readers/writers, including force (10076084/97744); prove preview entry counts and untouched numbering (97741), and retained BC commits under Omit Commit/caller rollback (97740/97750).
- Service.Order.Post retains customer identity when standard posting deletes the order (10076079); regression in 97740 and ordinary-company consent coverage in 97747/97748.
- Service posting keeps confirmation and native posting under order/line locks (10076080), reads the native service invoice policy including Mandatory, and serializes line types by invariant enum names (10076083). Tests 97740/97742/97746 cover policy, confirmation preferences and bilingual end-to-end processing.

### Added
- Add `Service.Order.Post` (irreversible, commits, `expectedCount` 1) and `Service.Order.PreviewPost` (read) through standard Business Central service posting (`Service-Post`, `Gen. Jnl.-Post Preview`): ship, invoice, ship and invoice (default), ship and consume, the user's service invoice posting policy, a posting token table `Svc Posting ori` (10076075) with the assignable set `BIFROST SvcPost ori` (10076076, not in Full or Read), a write guard for the six posted-quantity fields of `Service Line`, and bilingual contracts (10076075–10076086) (#7). Add posting, preview, confirmation, gate, write-guard and contract coverage (97740–97745, helper 97749). Builds on the `Svc Confirm ori` pattern of #5.
- Add quote-specific bilingual lookup refusals (10076041) and a 1039 regression (97719), keeping machine-readable expected `Quote` invariant.
- Add `Service.Quote.MakeOrder` with native quote conversion, shared confirmation, irreversible commit semantics, allocation reallocation counts, the existing service write-role guard and bilingual contracts (10076050–10076052); require published Foundation 28.0.11.669 (#5). Add quote conversion, confirmation, contract/licence and permission coverage (97716–97720), including an actual caller-rollback/Omit Commit regression; extend the owned-company licence probe (97714) and add actual Change Log configuration for self-seeded MCP fixtures (97704), retaining the write guard. Test 97719 preserves the already allocated 97715.
- Add `Service.Allocation.Allocate` (10076060–10076064) to allocate or reallocate a resource or resource group on a service order item line through standard Business Central allocation, without a modal page or its own `Commit`. Orders only. An outside service zone is refused unless `acceptOutsideServiceZone` is true when Service Zones Option is Warning Displayed. Generic writes of Status, Resource No. and Resource Group No. stay on this message type.
- Add allocation, reallocation, write-guard, contract, permission and unlicensed-company coverage (97725–97729). The licence probe (97714) also calls allocate. UI acceptance stays with Tester UAT because Service Management needs a Premium licence.
- Add `Service.Order.Release` and `Service.Order.Reopen` (10076039, 10076042–10076045) with standard BC execution, order-only lookup, rollback, bilingual catalogues/refusals and a field-level generic-write guard.
- Add public-dispatcher lifecycle, write-guard, contract, permission and unlicensed-company regression coverage (97705–97710, 97713–97714), with isolated self-created fixtures and no consent writes.

### Fixed
- Obtain quote precondition parameter names from BC field metadata (10076051), keeping the technical field identifiers invariant while the refusal and recovery text remain localized; assert those identifiers in the existing conversion regressions (97719) (#5).
- Refuse `Service.Order.Release`, `Service.Order.Reopen` and `Service.Allocation.Allocate` for a caller without `BIFROST Svc ori` or `BIFROST Full ori`, through the new write gate table `Svc Write Gate ori` (10076065) and check `Svc Write Check ori` (10076066) (#14). Standard D365 permission sets grant codeunit Execute broadly. A read-only Bifrost user with D365 BASIC and service edit rights could therefore run these types once the Premium licence allowed the Service tables. `BIFROST SvcRead ori` grants only read on the gate. Add gate coverage to 97709; the read-role denial assertions in 97709 and 97729 are unchanged.
- Name the actual service document type in a wrong-type refusal by the base application caption in the caller's language (10076041). `Service.Order.Release` and `Service.Order.Reopen` keep `code`, `parameter` and the English `expected` name unchanged (97715).

### Changed
- Run the Service Management CI suite with standard runner 130451 so the new-company consent refusal test (97708) can start its real background session; retain every test and propagate Alpaca test failures.
- Record runner 130451 on the SERVICEMGT suite (97700) so a command-line run uses that same runner.
- Prepare issue #4 shared service document lookup and contract primitives (10076040–10076041), isolated lifecycle fixtures (97704), and fixture and lookup component regressions (97711–97712). The lifecycle implementations reuse these shared components.
- Correct the SERVICEMGT test selection range to 97700..97799 and service permission documentation.
- Add the core message-name guard for local verification; workflow wiring remains Architect-owned.


- Scaffold: registration with Bifrost Foundation's application registry (`Svc Registration ori`), permission set `BIFROST Svc ori` with the Foundation role extensions `BIFROST SvcFull ori` and `BIFROST SvcRead ori`, Icelandic translation file, and a test app smoke (`Svc Registration Tst ori`, own test suite SERVICEMGT). No message types yet.

## [28.0.0.0]

- Repository scaffolded from Bifrost Subscription Billing setup.
