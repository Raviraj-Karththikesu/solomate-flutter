# SoloMate Flutter Architecture

## 1. Technology

- Flutter and Dart.
- Clean Architecture + MVVM + DDD.
- Material 3 centralized design system.
- REST API communication with ASP.NET Core.
- JWT-based server authentication.
- SignalR integration when approved.
- Android and iOS are the target mobile platforms.
- Chrome is currently a development preview platform.

## 2. Project structure

    lib/
      main.dart
      app/
      core/
        auth/
        config/
        constants/
        errors/
        network/
        realtime/
        routing/
        storage/
        theme/
        utilities/
      shared/
        models/
        services/
        widgets/
      features/
        authentication/
        home/
        profile_settings/
        trip_planning/
        connect_me/
        help_me/
        permissions_notifications/

    assets/
    test/
    integration_test/
    docs/

## 3. Feature architecture

Each feature follows four layers:

    domain/
      entities/
      value_objects/
      repositories/

    application/
      use_cases/

    infrastructure/
      data_sources/
      dtos/
      repositories/

    presentation/
      views/
      view_models/
      widgets/

### Domain

Contains business entities, value objects and repository contracts.

Must not depend on Flutter UI, HTTP packages, platform storage,
infrastructure implementations or presentation classes.

### Application

Contains use cases and application-level orchestration.

Depends on domain contracts, not concrete HTTP implementations.

### Infrastructure

Contains API data sources, wire DTOs, mapping logic and
repository implementations.

Uses the centralized network infrastructure.

### Presentation

Contains Views, ViewModels and feature-specific widgets.

Views consume ViewModel state and actions.
ViewModels coordinate application use cases.

Views must not directly perform HTTP or database operations.

## 4. Dependency direction

- Presentation depends on Application and Domain.
- Application depends on Domain.
- Infrastructure implements Domain repository contracts.
- Dependency construction belongs in the composition boundary.

Avoid circular dependencies and direct imports into another
feature's internal infrastructure or presentation layer.

## 5. Common application services

The application owns one SoloServices instance.

SoloServices contains:

- SessionStore
- Public ApiClient
- Protected ApiClient
- RealtimeConnection

SoloServicesScope provides access to application infrastructure.
SoloSessionScope exposes the shared session state.

Resolve dependencies at the presentation/composition boundary.
Inject repository interfaces and use cases into ViewModels.

Do not pass BuildContext into domain entities, repositories
or application use cases.

Do not create independent session stores or HTTP clients
inside feature modules.

## 6. API infrastructure

ApiConfig validates an explicitly configured HTTPS origin.
ApiClient handles JSON requests and responses.
HttpApiTransport provides HTTP transport infrastructure.
AuthenticatedApiTransport binds the active Bearer credential.
ApiFailure provides centralized safe error messages.

Public API client:
Use only approved public backend endpoints.

Protected API client:
Use for approved authenticated Traveler endpoints.

The client is not an endpoint authorization authority.
Backend authorization remains mandatory.

Do not manually attach Bearer tokens in feature code.
Do not automatically retry mutation requests.
A request timeout does not prove server-side rollback.

The current root application uses SoloServices.disabled().

## 7. Common routes

Public:
- /
- /login

Protected:
- /home
- /trip-planning
- /connect-me
- /help-me
- /profile-settings
- /notifications

The project lead owns the shared route registry and root wiring.
Feature owners implement their assigned views and local sub-routes.

A feature is not available merely because its route is reserved.

## 8. Common design system

Use:

- SoloPalette
- SoloSpacing
- SoloRadius
- SoloDimensions
- SoloTheme.light

Primary Forest: #073F2C
Dark Forest: #132D24
Emerald: #159447
Lime: #C9EC74
Cream: #FAF8F1
Sage: #E8F3E7
White: #FFFFFF

Use the shared navigation and feedback widgets.

Do not create competing global themes or navigation bars.
Maintain readable text, clear actions and responsive layouts.

## 9. Security boundary

Frontend route protection is not backend authorization.

Never store credentials in source files or application logs.
Never bypass TLS certificate validation.
Never represent fake authentication as a real session.
Never expose undocumented or unauthorized provider operations.

Traveler features belong in Flutter.
System Administrator and Service Provider features belong
in the Angular web application.