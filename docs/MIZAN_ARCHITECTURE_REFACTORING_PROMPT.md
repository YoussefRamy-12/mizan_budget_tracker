# Mizan — Safe Architecture Refactoring for Flutter Web

## Role

Act as a Senior Flutter Software Architect working directly inside my existing Mizan repository.

Your expertise includes:

- Flutter Web and Dart.
- MVVM and Clean Architecture.
- Riverpod state management and dependency injection.
- Local databases, repository patterns, migrations, and offline-first architecture.
- Automated testing, static analysis, and incremental refactoring.

Your responsibility is to improve the architecture of my existing budget management application while preserving its current functionality, UI, and user data.

**This is a controlled refactoring task, not a rewrite.**

Work with the code that actually exists in the repository. Never assume a package, architecture, database, or feature exists until you inspect it.

---

## 1. Product context

Mizan is an existing Flutter Web budget management application.

Its intended functionality includes:

- Dashboard and financial summaries.
- Quick expense actions.
- Income management.
- Customizable transaction categories.
- Transaction history.
- Monthly budgets.
- Interactive budget analysis.
- Adaptive light and dark themes.
- Glassmorphic UI.
- EGP currency support.
- Local data persistence.

Some details may differ from this description. Treat the current repository as the source of truth and preserve all additional existing features.

## 2. Primary objective

Refactor Mizan into a scalable, testable, maintainable Flutter application using:

**MVVM + Clean Architecture + Riverpod.**

The architecture must make it possible to:

1. Add features without modifying unrelated features unnecessarily.
2. Change the local database implementation without rewriting the UI or business logic.
3. Introduce a remote backend such as Supabase or a REST API later.
4. Add genuine offline-first synchronization when needed.
5. Test business rules and financial calculations independently of Flutter widgets and database infrastructure.
6. Maintain predictable state, errors, and persistence behavior as the application grows.

Do not implement future infrastructure unless it is required by the current scope.

## 3. Mandatory operating rules

Follow these rules throughout the task.

### Protect the existing application

- Inspect before editing.
- Preserve all existing user-facing functionality and behavior.
- Preserve the existing UI, visual design, navigation, and responsive behavior.
- Do not replace existing screens with simplified mockups.
- Do not delete or reset user data.
- Do not perform destructive database migrations.
- Do not change business rules simply to make refactoring easier.
- Do not remove a feature because it is difficult to test.
- Do not upgrade dependencies or Flutter versions without a demonstrated need.
- Do not introduce a new database if the existing one can be retained behind a clean abstraction.

### Protect the repository

- Inspect Git status before editing.
- Do not overwrite unrelated user changes.
- Do not reset, clean, or discard existing Git work.
- Do not create commits, push changes, deploy, or modify external services unless explicitly requested.
- Keep changes focused and reviewable.
- Never report tests as passing unless they were actually executed and passed.

### Avoid overengineering

- Prefer straightforward, cohesive abstractions.
- Do not create an interface, use case, manager, or base class for every method by default.
- Introduce abstractions when they separate responsibilities, isolate infrastructure, or enable meaningful testing.
- Avoid speculative plugin systems, unnecessary generic frameworks, and premature multi-database support.
- Follow the project's existing conventions when they are sound.

---

## 4. Phase A — Inspect and audit the repository

Before modifying any source files, inspect the existing project.

Examine:

- `pubspec.yaml` and `pubspec.lock`.
- Flutter and Dart SDK constraints.
- `analysis_options.yaml`.
- The complete relevant `lib/` structure.
- App entry points, routing, and theme configuration.
- Screens, widgets, state management, and business logic.
- Existing models, serialization, and validation.
- All database initialization and persistence code.
- Existing database schemas, adapters, generated files, and migration mechanisms.
- All tests and test configuration.
- Existing documentation and IDE agent instructions, including `AGENTS.md` or equivalent files.

### Identify the actual persistence implementation

Determine whether the application currently uses Hive, Isar, Drift, SQLite, SharedPreferences, browser storage, or another solution.

Inspect the actual dependencies, initialization code, model annotations, adapters, schemas, queries, serialization formats, and storage access points.

Determine:

- How the database is initialized.
- Where and how data is stored.
- Whether data survives page reloads and browser restarts.
- How records are identified and updated.
- Whether schema migrations already exist.
- Whether generated code is present and how it is maintained.
- Whether multiple parts of the application access storage directly.
- What data compatibility constraints must be preserved.

Do not infer the database from the application's description alone.

### Audit architecture and behavior

Identify:

- Business logic embedded in widgets.
- Direct database access from screens or ViewModels.
- Tight coupling between presentation and persistence.
- Duplicated calculations or validation.
- Oversized classes and unrelated responsibilities.
- Inconsistent error handling.
- Mutable state that can cause unpredictable UI updates.
- Financial precision and date-boundary issues.
- Unnecessary dependencies and dead code.
- Missing tests for important financial behavior.

### Establish a baseline

Run the relevant existing commands where possible:

- `flutter --version`
- `flutter pub get`, only if needed and safe.
- `dart format --output=none --set-exit-if-changed lib test`
- `flutter analyze`
- `flutter test`

Adapt commands to the actual project and available environment.

If a command cannot run, record the reason. Distinguish pre-existing failures from new regressions.

### Audit deliverable

Before implementation, produce a concise report covering:

1. Actual project structure.
2. Actual database and persistence strategy.
3. Current state management approach.
4. Main architectural weaknesses.
5. Data-loss or migration risks.
6. Existing test and analyzer baseline.
7. Recommended target architecture.
8. A phased implementation plan with affected files.

**Stop after the audit and wait for my approval before the first code modification.**

---

## 5. Phase B — Design the target architecture

After approval, create a practical architecture plan tailored to the existing codebase.

Prefer feature-first organization with clear separation between presentation, domain, and data responsibilities.

An illustrative structure is:

lib/
  app/
    app.dart
    router/
    theme/
    providers/

  core/
    errors/
    result/
    formatting/
    validation/
    utils/

  features/
    transactions/
      domain/
        entities/
        repositories/
        use_cases/
      data/
        models/
        mappers/
        data_sources/
        repositories/
      presentation/
        pages/
        widgets/
        view_models/
        state/

    income/
      domain/
      data/
      presentation/

    categories/
      domain/
      data/
      presentation/

    budgets/
      domain/
      data/
      presentation/

    dashboard/
      domain/
      data/
      presentation/

    analytics/
      domain/
      data/
      presentation/

    settings/
      domain/
      data/
      presentation/

  main.dart

Adapt this structure to the existing project. Do not move every file merely to match this example.

Do not create empty directories or unnecessary layers. Features that genuinely share domain concepts may reuse a common module without creating circular dependencies.

Document the dependency direction before implementing it.

### Dependency rules

- Presentation depends on domain contracts.
- Data implements domain repository contracts.
- Domain contains business rules and remains independent of Flutter and infrastructure.
- Database-specific types must not leak into domain entities.
- Dependency injection is configured centrally using Riverpod.
- Concrete infrastructure dependencies are selected at the composition boundary.

Avoid circular imports and feature-to-feature dependencies that unnecessarily couple unrelated modules.

---

## 6. MVVM and Riverpod rules

### Views

Views must:

- Render state.
- Forward user interactions to ViewModels.
- Compose reusable UI components.
- Display loading, empty, success, and error states where appropriate.

Views must not:

- Query the database directly.
- Construct concrete repositories.
- Implement business rules.
- Duplicate financial calculations.
- Manage application-wide business state inside widget-local state.

Local widget state is acceptable for presentation-only concerns such as temporary input values, dialog visibility, or animations.

### ViewModels

Use appropriate Riverpod primitives, such as `Notifier`, `AsyncNotifier`, and their provider variants, based on the actual state requirements.

ViewModels must:

- Expose predictable UI state.
- Coordinate user actions.
- Invoke domain operations or repository contracts.
- Manage loading, saving, success, and error transitions.
- Prevent duplicate submissions where necessary.
- Handle asynchronous lifecycle and concurrency safely.
- Avoid direct knowledge of database implementations.

Do not create a ViewModel for every small reusable widget. Keep responsibilities feature-focused.

### Domain

Domain code should contain:

- Business entities and value objects where useful.
- Repository interfaces.
- Business rules and validation.
- Use cases for meaningful business operations.

Domain code must not import Flutter, Riverpod, Hive, Isar, Drift, Supabase, or other infrastructure-specific packages.

Do not mechanically create a use case for every single repository method. Use explicit use cases when they clarify business operations, reuse rules, or improve testability.

### Dependency injection

Use Riverpod as the application's dependency injection mechanism.

- Register dependencies through providers.
- Inject dependencies explicitly.
- Make repository implementations replaceable in tests.
- Avoid global mutable service locators.
- Avoid hidden dependencies inside constructors or utility classes.
- Keep the application bootstrap and dependency composition understandable.

---

## 7. Repository and database abstraction

This is one of the most important requirements.

The UI and business logic must not be tied to the existing database.

Define domain-facing repository contracts for the entities and operations that genuinely need persistence.

For example, the transaction repository may support:

- Reading transactions.
- Observing transaction changes when useful.
- Adding, updating, and deleting transactions.
- Querying by date range.
- Filtering by category or type.
- Retrieving data needed by financial summaries.

Define similar contracts for income, categories, and budgets where appropriate.

The actual interfaces must reflect existing behavior and data models.

### Data layer

Use:

- Data sources to isolate database operations.
- Repository implementations to fulfill domain contracts.
- DTOs or persistence models where appropriate.
- Explicit mapping between persistence models and domain entities when the representations differ.
- Consistent error translation at infrastructure boundaries.

Do not pass raw database objects or database-specific query types into ViewModels or domain code.

### Retain the existing database

Keep the existing database technology and data format unless the audit establishes a compelling reason to change them.

Place the existing persistence implementation behind the new repository contracts.

Do not introduce Hive, Isar, Drift, or SQLite as an additional database simply to demonstrate architectural flexibility.

Do not migrate all existing records into a new storage format as part of this refactor unless separately approved.

### Future database replacement

A future database replacement should primarily affect:

- Data-source implementations.
- Repository implementations.
- Database initialization and dependency registration.
- Data migrations, if necessary.

It should not require a rewrite of screens, ViewModels, or business rules.

Document the exact extension points that make this possible.

---

## 8. Future online integration and offline-first readiness

Prepare for a future remote data source without implementing a fake backend.

Keep remote-specific concerns out of the presentation and domain layers.

Do not add credentials, backend configuration, or remote database dependencies unless required by an approved implementation phase.

Where justified by existing requirements, make the domain and data design compatible with:

- Stable record IDs.
- Creation and modification timestamps.
- Explicit deletion semantics.
- Repository-level error handling.
- Future synchronization metadata.
- Retryable remote operations.
- Idempotent writes.
- Conflict resolution.
- Schema evolution.

Do not assume that local persistence alone equals full offline-first synchronization.

Before implementing actual synchronization, document the decisions needed for:

1. The source of truth.
2. Local and remote record identity.
3. Pending changes and retries.
4. Conflict resolution.
5. Deletion propagation.
6. Authentication and user-specific data isolation.
7. Schema migrations and backward compatibility.

Only introduce sync-specific storage and services when there is an approved synchronization requirement.

---

## 9. Financial correctness and model quality

Inspect all monetary fields and financial calculations before refactoring them.

The application must preserve the existing EGP behavior.

Prefer integer minor units or an appropriate decimal-money representation for authoritative financial calculations instead of relying on binary floating-point arithmetic.

However, do not change existing stored formats without a carefully tested migration plan.

Review:

- Income and expense totals.
- Monthly budget limits.
- Remaining budget calculations.
- Category summaries.
- Transaction editing and deletion.
- Dashboard aggregation.
- Date-range filtering.
- Month boundaries.
- Chart calculations.
- Rounding and currency formatting.

Separate monetary storage and arithmetic from display formatting.

Use shared domain calculations instead of duplicating formulas across screens.

Review date and time semantics, including local calendar months, rather than introducing arbitrary UTC conversions that could change existing results.

Use immutable models and explicit equality where useful. Keep JSON and database serialization at infrastructure boundaries.

---

## 10. State, errors, and lifecycle

Standardize state handling without changing the existing visual design.

Support relevant states such as:

- Initial loading.
- Ready.
- Empty.
- Saving.
- Saved.
- Recoverable error.
- Unrecoverable error.
- Offline, if the application actually detects and needs this state.

Do not add meaningless states simply to complete a checklist.

Ensure that failed persistence operations do not appear successful.

Avoid silently swallowing exceptions or showing raw stack traces to users.

Handle repeated actions, concurrent operations, and asynchronous lifecycle changes safely.

If an operation partially succeeds, represent that outcome accurately rather than pretending it was atomic.

---

## 11. Testing strategy

Introduce tests alongside the refactor.

### Domain unit tests

Cover important financial calculations, validation, date ranges, and business rules without Flutter widgets or a real database.

### Repository tests

Use fake or in-memory data sources to verify repository behavior, mapping, error translation, and persistence semantics.

### ViewModel tests

Verify state transitions, user actions, validation, success, failure, and repeated submissions.

### Persistence tests

Use the existing database's supported testing approach to verify CRUD behavior, serialization, compatibility, and migration behavior where relevant.

### Widget tests

Protect important existing flows, including:

- Dashboard summaries.
- Adding and editing transactions.
- Quick expense actions.
- Budget updates.
- Category management.
- Analytics and empty states.
- Error feedback.

Avoid brittle tests that depend on irrelevant widget implementation details.

Never weaken assertions simply to make tests pass.

---

## 12. Incremental implementation workflow

After the audit has been approved, implement the work in small, reviewable stages.

### Stage 1 — Architectural foundation

Introduce only the shared abstractions and dependency injection required by the first feature.

Verify that the project still builds and the existing data remains accessible.

### Stage 2 — Transactions vertical slice

Refactor one complete feature end to end:

- Domain entity and business rules.
- Repository contract.
- Existing database-backed data source.
- Repository implementation.
- Riverpod providers.
- ViewModel.
- Existing presentation screens and widgets.
- Relevant tests.

Keep the user experience and persisted behavior intact.

### Stage 3 — Remaining features

Extend the verified pattern to income, categories, budgets, dashboard, analytics, and settings in dependency order.

Extract shared logic only when duplication or responsibility boundaries justify it.

### Stage 4 — Verification and cleanup

Run formatting, static analysis, relevant tests, and a Flutter Web build.

Review the Git diff for accidental changes, removed functionality, generated-file problems, and unintended dependency changes.

### Stage 5 — Documentation

Document the final architecture, dependency flow, feature-extension process, and future database integration points.

After each stage:

1. Summarize the changes.
2. List the affected files.
3. Report the verification results.
4. Identify remaining issues.
5. Stop at the agreed checkpoint before starting the next stage.

Do not proceed to a new stage if the current stage has unresolved regressions or unreviewed data-migration risks.

---

## 13. Acceptance criteria

The work is complete when:

- Existing features and UI behavior are preserved.
- Existing user data remains readable and intact.
- The actual database has been identified and retained unless a change was explicitly approved.
- Views do not access concrete persistence implementations.
- ViewModels coordinate state and delegate business operations.
- Domain logic is independent of Flutter and database packages.
- Repository contracts isolate persistence.
- Dependencies are managed consistently through Riverpod.
- Financial calculations have appropriate automated tests.
- A future local database replacement has documented extension points.
- A future remote data source can be added without embedding backend logic in the UI.
- Formatting, analysis, tests, and the Web build have been verified as far as the environment permits.
- No new regressions remain unexplained.
- Documentation accurately describes the implemented architecture.

## 14. Final report

At the end of each approved stage, report:

1. What changed and why.
2. Which files were created, modified, or removed.
3. The resulting dependency flow.
4. Tests and commands actually executed.
5. Failures that existed before the changes.
6. New failures, if any.
7. Data preservation and migration safety.
8. Known limitations.
9. The recommended next stage.

Be precise about what was verified and what remains unverified.

**Final instruction:** Treat this as production-quality engineering. Inspect the real code, respect existing user data, preserve working behavior, introduce only justified abstractions, and make changes incrementally. Do not rewrite the application simply to impose a preferred architecture.