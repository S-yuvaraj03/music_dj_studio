# Feature Module Convention

Every feature (auth, library, player, equalizer, dj_studio, mix_creator,
downloads, settings, sharing) gets its own folder here, structured as:

```
features/<feature_name>/
  data/
    datasources/      # Isar, native Method Channel, Dio remote calls
    models/            # json_serializable DTOs, isar collections
    repositories/       # Repository implementations (impl of domain contracts)
  domain/
    entities/          # Pure Dart business objects, no framework deps
    repositories/       # Abstract Repository contracts (interfaces)
    usecases/          # One class per business operation, implements UseCase
  presentation/
    bloc/              # BLoC/Cubit - the ONLY place UI state logic lives
    screens/           # Route-level widgets - zero business logic
    widgets/           # Feature-specific reusable widgets - zero business logic
```

## Rules (non-negotiable, from the locked project spec)

1. `presentation/screens` and `presentation/widgets` never call a
   Repository, DataSource, or Method Channel directly. They only read
   BLoC state and emit BLoC events.
2. `domain` has zero imports from `data` or `presentation` - it only
   defines contracts and pure business entities.
3. Branching logic uses guard clauses, sealed-class `switch` expressions,
   or enum-based `switch` - never nested `if/else if/else` chains beyond
   one level.
4. Every UseCase returns `Result<T>` (see `core/error/result.dart`) -
   never throws for expected failure states.
5. No magic numbers or strings - use `core/constants/app_constants.dart`
   or a feature-local constants file.

This structure is what SonarQube's cognitive-complexity gate and our
"no clumsy if-else" rule are checked against in CI.
