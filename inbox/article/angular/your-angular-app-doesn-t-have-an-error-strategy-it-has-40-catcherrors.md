---
title: Your Angular App Doesn’t Have an Error Strategy. It Has 40 catchErrors.
subtitle: Open any Angular codebase that has been in production for a year and search for catchError. Count the results.
tags:
- Angular
- Typescript
- Software Development
- Software Architecture
- JavaScript
published: '2026-10-20'
free: false
freedium_url: https://freedium-mirror.cfd/https://medium.com/modern-angular-insights/your-angular-app-doesnt-have-an-error-strategy-it-has-40-catcherrors-f22d3083e431
source_url: https://medium.com/modern-angular-insights/your-angular-app-doesnt-have-an-error-strategy-it-has-40-catcherrors-f22d3083e431
---

# Your Angular App Doesn’t Have an Error Strategy. It Has 40 catchErrors.

*Open any Angular codebase that has been in production for a year and search for catchError. Count the results.*

*Published Oct 20, 2026 · Free: No*

Whatever the number is, it isn't the problem. The problem is what each of those handlers had to decide on its own. Here are three of them, from three files, written by three people on three different afternoons:

```javascript
// live-matches.service.ts
getLiveMatches() {
  return this.http.get<Match[]>(`${this.baseUrl}/matches/live`).pipe(
    catchError(() => of([])),
  );
}

// betslip.ts
placeBet() {
  this.betsService.place(this.selections()).pipe(
    catchError(() => {
      this.toast.error('Something went wrong');
      return EMPTY;
    }),
  ).subscribe();
}

// profile.service.ts
getProfile() {
  return this.http.get<Profile>(`${this.baseUrl}/profile`).pipe(
    catchError((error) => {
      console.error(error);
      return of(null);
    }),
  );
}
```

None of these would fail a code review. Each one is small, local and reasonable. Read them together, though, and they are three different answers to the same question — and every one of them quietly lies.

`of([])` tells the live-matches page that there are no live matches. During an outage the page renders its empty state, "No live events right now", with complete confidence. The user doesn't see an error. They see a sportsbook with nothing on.

The toast says "Something went wrong" for a 409 that means _the odds changed, confirm the new price_ — something the user could fix in one tap — and for a 500 that nobody can act on. Both get the same sentence.

`console.error` in production is a log nobody reads. And `of(null)` means `null` now stands for both "not loaded yet" and "failed to load", so every consumer has to guess which one it got.

The bug isn't in any single handler. It's that each one answers four separate questions — what the error means, where it lives, who sees it, who finds out — in whatever file it happens to sit in. That isn't an error strategy. It's forty of them.

In my article on refactoring the AuthService, the rule was to give every decision exactly one home. This article applies the same rule to failure. Everything below runs on Angular 22.2. All of it is stable API except one layer, which is in developer preview; I'll flag it when we get there.

### Four questions, four owners

Every error that reaches your app needs four answers:

1. **What does it mean?** A component can't do anything with an `HttpErrorResponse` whose status is 409. It can do something with "the odds changed".
2. **Where does it live?** Somewhere a template can render it from, for exactly as long as it's true.
3. **Who sees it?** An inline message, a toast, a fallback card — or nobody.
4. **Who finds out?** The person who has to fix it, if it's the kind of error somebody has to fix.

That last question hides the most important distinction in this article. Some errors are part of the product: the user is offline, the session expired, the market is suspended, the stake is over the limit. These are **expected errors**. They deserve designed UI, and they are not bugs — sending them to your error tracker only buries the real ones.

Everything else is a **defect**: a 500, a `TypeError` in a mapping function, a template reading a property of `undefined`. Nobody designs UI for defects one by one. They get a generic fallback and a report.

Most `catchError` soup comes from treating the two the same way. Either every error gets a toast, so defects hide behind "Something went wrong", or every error goes to the tracker, so the 404s drown the `TypeError`s.

Here is the shape that keeps them apart:

```kotlin
HttpErrorResponse
       │
       ▼
  edge interceptor ─── translates ──►  AppError: expected, or a defect
       │
       ▼
  store / resource ─── holds ───────►  the error as state
       │
       ▼
  component ────────── shows ───────►  inline state, or a message for commands
  @boundary ────────── isolates ────►  a fallback for what nobody expected
       │
       ▼
  ErrorHandler ─────── reports ─────►  defects, from one place
```

Arrows only point down. The interceptor never decides whether a toast appears. The store never talks to the error tracker. Components never see an `HttpErrorResponse`. It's the same constraint as the auth refactor: every decision gets one home, and dependencies flow in one direction.

### Layer 1: translate at the edge

The first question — what does this error mean? — has one good home: the place where HTTP stops and your app begins. Before that point an error is a status code. After it, it should be a sentence your domain understands.

That sentence is a type:

```typescript
export type AppErrorReason =
  | { readonly kind: 'offline' }
  | { readonly kind: 'unauthorized' }
  | { readonly kind: 'forbidden' }
  | { readonly kind: 'not-found' }
  | { readonly kind: 'validation'; readonly code: string }
  | { readonly kind: 'conflict'; readonly code: string }
  | { readonly kind: 'unavailable' }
  | { readonly kind: 'defect' };

export type AppErrorKind = AppErrorReason['kind'];

export class AppError extends Error {
  override readonly name = 'AppError';

  constructor(readonly reason: AppErrorReason, options?: ErrorOptions) {
    super(reason.kind, options);
  }

  get isDefect(): boolean {
    return this.reason.kind === 'defect';
  }
}
```

Seven expected kinds, and one bucket for everything nobody planned. The union is the interesting part; the class is there for practical reasons. Errors travel through RxJS and through `resource.error()`, which hands you an `Error`, so extending `Error` keeps the type honest and gives defects a stack trace. The original error rides along as `cause`.

The translation itself is a config map, not a switch:

```typescript
// An error body is the least-tested JSON your backend sends. Treat it as untrusted input.
const readCode = (body: unknown): string =>
  typeof body === 'object' && body !== null && 'code' in body && typeof body.code === 'string'
    ? body.code
    : 'UNKNOWN';

const REASON_BY_STATUS: Readonly<Partial<Record<number, (body: unknown) => AppErrorReason>>> = {
  0: () => ({ kind: 'offline' }),
  401: () => ({ kind: 'unauthorized' }),
  403: () => ({ kind: 'forbidden' }),
  404: () => ({ kind: 'not-found' }),
  409: (body) => ({ kind: 'conflict', code: readCode(body) }),
  422: (body) => ({ kind: 'validation', code: readCode(body) }),
  503: () => ({ kind: 'unavailable' }),
};

export function toAppError(error: unknown): AppError {
  if (error instanceof AppError) {
    return error;
  }

  const reason =
    error instanceof HttpErrorResponse ? REASON_BY_STATUS[error.status]?.(error.error) : undefined;

  return new AppError(reason ?? { kind: 'defect' }, { cause: error });
}
```

Three details matter. Status 0 means no HTTP answer at all — offline, DNS, CORS, a dropped connection — and from the user's chair those are the same thing. A 500 is missing from the map on purpose: it's a defect, not a product state. And `toAppError` is idempotent, so later layers can call it without asking where an error has been.

Classifying an error is also the moment you learn it's a defect, so that is where it gets reported:

```kotlin
@Service()
export class ErrorClassifier {
  private readonly errorHandler = inject(ErrorHandler);

  public classify(error: unknown): AppError {
    if (error instanceof AppError) {
      return error;
    }

    const appError = toAppError(error);
    if (appError.isDefect) {
      this.errorHandler.handleError(error);
    }
    return appError;
  }
}
```

Why here and not later? Because the next layer is about to catch this error and turn it into state, and after that nothing else will ever see it. [Angular's own guide](https://angular.dev/best-practices/error-handling) says it plainly: `resource` presents errors in its `status` and `error` signals instead of forwarding them to the `ErrorHandler`. If you only report what reaches the `ErrorHandler`, every 500 that lands in an `httpResource` is invisible. The early return makes sure each defect is reported once, however many layers classify it.

`classify` runs in an interceptor, because that is the one place every request to your API passes through — including the ones `httpResource` makes, which often never touch a gateway method:

```typescript
const SAFE_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);
const TRANSIENT_STATUSES = new Set([0, 502, 503, 504]);
const MAX_RETRIES = 2;

const isTransient = (error: unknown): boolean =>
  error instanceof HttpErrorResponse && TRANSIENT_STATUSES.has(error.status);

const backoff = (attempt: number): number => 300 * 2 ** (attempt - 1) + Math.random() * 300;

export const edgeInterceptor: HttpInterceptorFn = (req, next) => {
  const baseUrl = inject(API_BASE_URL);

  if (!isOurApi(req, baseUrl)) {
    return next(req);
  }

  const classifier = inject(ErrorClassifier);

  return next(req).pipe(
    retry({
      count: SAFE_METHODS.has(req.method) ? MAX_RETRIES : 0,
      delay: (error, attempt) => (isTransient(error) ? timer(backoff(attempt)) : throwError(() => error)),
    }),
    catchError((error: unknown) => throwError(() => classifier.classify(error))),
  );
};
```

Retrying lives here too, because it's a rule about transport — and only for requests that are safe to repeat. A retried GET is resilience. A retried `POST /bets` is a second bet. Status 0 on a POST doesn't mean the server didn't get it; it means you didn't get the answer. The jitter in `backoff` is the thundering herd from the AuthService refresh, at the scale of every client reconnecting after an outage at once.

Third-party requests pass through untouched — `isOurApi` is the same check the auth interceptor uses. You don't own their contracts, so you don't translate them.

### The onion bites

Interceptors are an onion. Requests go through the array in order; responses and errors come back out in reverse. Register the edge interceptor after the auth interceptor from the AuthService article — — and the auth interceptor stops receiving `HttpErrorResponse`s. It receives `AppError`s. Its branch was `catchError((error: HttpErrorResponse) => …)` followed by `if (error.status !== 401)`. `AppError` has no `status`, `undefined !== 401` is true, the 401 is rethrown, and the refresh never runs. Every session now dies the moment its access token expires, and nothing in the console says why.

A type annotation on a `catchError` parameter is a cast, not a check. The fix is one line: the edge goes first, so it sees errors last.

```scss
provideHttpClient(withInterceptors([edgeInterceptor, authInterceptor]));
```

One more thing never to do at the edge: `catchError(() => EMPTY)`. The classic global error interceptor that shows a toast and swallows the error was always a bad idea. With resources it is a broken one. An `httpResource` whose request completes with no value and no error throws [NG0991](https://angular.dev/errors/NG0991) — not where the request failed, but wherever a template next reads `.value()`. The edge translates and rethrows. It never decides that an error didn't happen.

### Layer 2: errors are state, not events

A page that failed to load isn't experiencing an event. It's in a state, and it stays there until something changes. So the error belongs where state lives: in the store, as a signal a template can render.

That is exactly what `of([])` got wrong in the opening example. It didn't lose the error; it converted it into the wrong state. "Failed" and "empty" are different states, and a template can only tell them apart if the store keeps them apart.

`httpResource` already models this with `error()`, `hasValue()` and `status()`. The store only adds the translation:

```typescript
@Service()
export class LiveMatchesStore {
  private readonly baseUrl = inject(API_BASE_URL);

  readonly matches = httpResource<Match[]>(() => `${this.baseUrl}/matches/live`);

  readonly error = computed(() => {
    const error = this.matches.error();
    return error ? toAppError(error) : null;
  });
}
```

It uses the pure `toAppError`, not the classifier. Anything from our API arrives already classified, so this is a pass-through — and a `computed` is no place for a side effect like reporting.

```lua
@if (store.error(); as error) {
  <app-load-error [error]="error" (retry)="store.matches.reload()" />
} @else if (store.matches.hasValue()) {
  @for (match of store.matches.value(); track match.id) {
    <app-match-row [match]="match" />
  } @empty {
    <p>No live events right now.</p>
  }
} @else {
  <app-match-list-skeleton />
}
```

Three states, three branches, and `@empty` finally means empty. The `hasValue()` guard isn't decoration: reading `value()` on a resource in its error state throws.

### The stream that dies

Not everything is a resource. The moment you own a stream — a search box, or an `rxMethod` that loads markets when the selected event changes — the position of one `catchError` decides whether the feature survives its first failure:

```typescript
load: rxMethod<string>(
  pipe(
    switchMap((eventId) => api.markets(eventId)),
    tap((markets) => patchState(store, { markets })),
    catchError(() => EMPTY),
  ),
),
```

`rxMethod` subscribes to this pipeline once. The first failed request escapes `switchMap`, reaches the outer `catchError`, and the whole pipeline is replaced by `EMPTY`, which completes. Every later call to `load()` pushes an event id into a pipeline that no longer exists. No error, no log, no request. The markets panel simply stops changing when the user picks another match.

Deleting the `catchError` doesn't help. The error still ends the subscription, and RxJS rethrows it asynchronously — where, without Zone.js, it may never reach your `ErrorHandler`. More on that in Layer 5.

The fix is to catch inside the inner stream, so a failure ends one request instead of the method:

```typescript
type MarketsState = {
  markets: Market[];
  error: AppError | null;
};

export const MarketsStore = signalStore(
  withState<MarketsState>({ markets: [], error: null }),
  withMethods((store, api = inject(MarketsApi), classifier = inject(ErrorClassifier)) => ({
    load: rxMethod<string>(
      pipe(
        switchMap((eventId) =>
          api.markets(eventId).pipe(
            tapResponse({
              next: (markets) => patchState(store, { markets, error: null }),
              error: (error: unknown) => patchState(store, { error: classifier.classify(error) }),
            }),
          ),
        ),
      ),
    ),
  })),
);
```

`tapResponse` from `@ngrx/operators` is that inner `catchError` with better manners. Here the classifier is the right tool, not the pure function: an error raised inside this pipeline — a mapping bug, say — never went through the edge, and this is the last place anyone will see it.

### The error that never enters the stream

The AuthService article had a third variant. `refresh()` started with `if (!refreshToken) throw new Error(…)`. A synchronous throw blows up while `auth.refresh()` is being evaluated, before `.pipe()` is reached, so the interceptor's `catchError` never saw it and the logout branch never ran.

A function that returns an `Observable` has two exits: the stream and the call stack. Use only the stream — `throwError(() => …)`, or wrap the body in `defer` — and every layer above can rely on the contract.

### Layer 3: the caller decides who sees it

In the AuthService article, the facade didn't navigate, because navigation is a decision only the caller can make. A toast is the same decision wearing a different hat. A service doesn't know whether it was called by a click, by a page load, or by a poll that fires every five seconds — and a toast on a five-second poll is a toast every five seconds. So services don't toast.

Reads already have a home for their errors: the state from Layer 2. What the user sees is one small component, and the wording is a config map:

```typescript
const LOAD_MESSAGES: Readonly<Record<AppErrorKind, string>> = {
  offline: 'You’re offline. Check your connection and try again.',
  unauthorized: 'Your session has ended. Log in to continue.',
  forbidden: 'This section isn’t available on your account.',
  'not-found': 'This event is no longer available.',
  validation: 'This request wasn’t accepted.',
  conflict: 'This changed while you were looking. Refresh to see the latest.',
  unavailable: 'We’re updating this section. Back in a moment.',
  defect: 'This section didn’t load.',
};

const RETRYABLE = new Set<AppErrorKind>(['offline', 'unavailable', 'defect']);

@Component({
  selector: 'app-load-error',
  template: `
    <p>{{ message() }}</p>
    @if (canRetry()) {
      <button type="button" (click)="retry.emit()">Try again</button>
    }
  `,
})
export class LoadError {
  readonly error = input.required<AppError>();
  readonly retry = output();

  protected readonly message = computed(() => LOAD_MESSAGES[this.error().reason.kind]);
  protected readonly canRetry = computed(() => RETRYABLE.has(this.error().reason.kind));
}
```

`Record<AppErrorKind, string>` is the quiet hero here. Add a kind to the union, and every message map that hasn't decided what to say about it stops compiling. The compiler finds every screen that hasn't made the decision — something forty scattered `catchError`s could never do.

Commands are different. A failed bet isn't a state the page sits in; it's the outcome of one click, and only the component that handled the click knows what the user was trying to do:

```typescript
const PLACEMENT_MESSAGES: Readonly<Record<AppErrorKind, string>> = {
  offline: 'We couldn’t confirm your bet. Check your open bets before trying again.',
  unauthorized: 'Your session has ended. Log in to place this bet.',
  forbidden: 'Betting isn’t available on this account.',
  'not-found': 'This market is no longer available.',
  validation: 'This bet wasn’t accepted. Check your stake and selections.',
  conflict: 'Something changed on this market. Review your selections.',
  unavailable: 'Betting is paused for a moment. Try again shortly.',
  defect: 'We couldn’t confirm your bet. Check your open bets before trying again.',
};

// betslip.ts
export class Betslip {
  private readonly store = inject(BetslipStore);
  private readonly classifier = inject(ErrorClassifier);
  private readonly toast = inject(Toast);

  protected placeBet(): void {
    this.store.place().subscribe({
      error: (error: unknown) => this.onPlacementFailed(this.classifier.classify(error)),
    });
  }

  private onPlacementFailed(error: AppError): void {
    if (error.reason.kind === 'conflict' && error.reason.code === 'ODDS_CHANGED') {
      this.store.requireOddsConfirmation();
      return;
    }

    this.toast.show(PLACEMENT_MESSAGES[error.reason.kind]);
  }
}
```

Two messages deserve a second look. For a read, offline means "try again". For a POST it means "we don't know": the request may have reached the server, and only the answer was lost. "Your bet was not placed" would be a guess presented as a fact, and with money that's a support ticket waiting to happen. The real fix is an idempotency key on the request; the honest message is the least you owe the user until then.

The 409 that the opening example flattened into "Something went wrong" now does what it should. It puts the betslip into its confirm-the-new-odds state, with no toast at all. The component is the only place that knows that was the right response, which is exactly why it gets to decide.

Notice what the component never touches: `HttpErrorResponse`, status codes, or the error tracker. It decides what the user sees. Reporting already happened when the error was classified.

### Layer 4: isolate what you didn't expect

> **Developer preview.** `@boundary` shipped in Angular 22.2 as developer preview, so its syntax can still change before it's stable. This is the one layer in the article that isn't stable API yet.

Layers 1 to 3 handle the errors you expected. This layer is for the ones you didn't: a component that throws in its constructor, a binding that reads a property of `undefined`, a third-party chart that chokes on an empty series. One failing component shouldn't be able to break the page around it, and [@boundary](https://angular.dev/guide/templates/error-boundaries) puts a wall around it:

```xml
<!-- event-page.html -->
@boundary {
  <app-featured-carousel />
} @error {
  <!-- Optional section: the page is complete without it. -->
}

@boundary {
  <app-live-matches />
} @error {
  <app-section-fallback (retry)="$reset()" />
}

@boundary {
  <app-betslip />
} @error {
  <app-betslip-fallback />
}
```

Three boundaries, three policies. The carousel is optional, so its fallback is nothing at all. The live list gets a generic fallback with a retry; `$reset()` re-renders the original content. The betslip is critical, so its fallback says plainly that the betslip couldn't load, instead of letting the page pretend everything is fine.

The fallbacks are generic on purpose. By the time an error reaches a boundary, it's a defect: if you had expected it, Layers 2 and 3 would already have turned it into state and a designed message. Boundaries don't replace that work; they're the net under it. You can branch with `when` clauses — a dedicated fallback for a charting library's errors, say — but if you catch yourself writing one per `AppError` kind, the error is being handled too late.

What a boundary catches: errors thrown while Angular creates or updates the views inside it. That covers constructors, template bindings, lifecycle hooks, effects declared inside, and the unguarded `value()` read on a failed resource from Layer 2.

What it doesn't catch is just as important:

- **Event handlers.** A click handler that throws isn't rendering, so its error goes straight to the `ErrorHandler`.
- **Projected content.** Wrapping `<ng-content>` in a boundary doesn't catch errors from what's projected into it, because that content belongs to the view that declared it. Put the boundary in the parent template, around the wrapper and its content.
- **The fallback itself.** An error inside `@error` goes to the next boundary up.
- **Async work.** A request or an `rxMethod` that fails later isn't a rendering error. That's Layers 2 and 5.

A caught error is still a defect, and Angular agrees. When a boundary catches something, it still notifies your `ErrorHandler` — through the new `onViewError` hook if you implement it, `handleError` otherwise. The user saw a fallback; you still need to know.

### Layer 5: report once, from one place

The last question — who finds out? — gets one owner: the `ErrorHandler`. [Angular's own guidance](https://angular.dev/best-practices/error-handling) treats it the same way: errors that reach it are unexpected, and its job is to report them to your tracking infrastructure, not to handle them.

So it gets one job, and the vendor gets one adapter:

```php
export abstract class ErrorTracker {
  abstract capture(error: unknown, context: { contained: boolean }): void;
}

@Injectable()
export class ReportingErrorHandler implements ErrorHandler {
  private readonly tracker = inject(ErrorTracker);

  public handleError(error: unknown): void {
    this.report(error, { contained: false });
  }

  // Errors a @boundary caught. The user saw a fallback, but it’s still a defect.
  public onViewError(error: Error): void {
    this.report(error, { contained: true });
  }

  private report(error: unknown, context: { contained: boolean }): void {
    // Classified defects were already reported once, when they were classified.
    if (error instanceof AppError && error.isDefect) {
      return;
    }
    this.tracker.capture(error, context);
  }
}
```

`ErrorTracker` is a port, exactly like `AuthStorage` in the auth refactor. The Sentry adapter is the only file in the app that knows Sentry exists, and switching vendors is one class.

Two lines in `report` carry the policy. Classified defects are skipped, because the classifier reported them the moment they were understood; without that check, a defect that later goes uncaught would be reported twice. An expected `AppError` that reaches this point is reported on purpose: an expected error that nobody handled is a defect too — in your error handling.

Then the wiring, where one line matters more than it looks:

```css
export const appConfig: ApplicationConfig = {
  providers: [
    provideBrowserGlobalErrorListeners(),
    { provide: ErrorHandler, useClass: ReportingErrorHandler },
    { provide: ErrorTracker, useClass: SentryErrorTracker },
    provideHttpClient(withInterceptors([edgeInterceptor, authInterceptor])),
    // ...
  ],
};
```

`provideBrowserGlobalErrorListeners()` adds the window's `error` and `unhandledrejection` listeners and forwards both to the `ErrorHandler`. New CLI projects get it by default, but apps that predate it often don't have it — check yours. With Zone.js, errors thrown inside Angular's zone reached the `ErrorHandler` anyway. Without Zone.js, nothing else carries an error thrown in a `setTimeout`, a promise nobody awaited, or a subscription with no error callback — like the dead `rxMethod` from Layer 2, whose error RxJS rethrows asynchronously. Without this line, those errors land in the user's console and nowhere else.

One caveat: most tracker SDKs install their own global handlers as well. Pick one owner for window errors, or every global error arrives twice.

Expected errors never come through here, and that's the point. A 404 is not an exception. A suspended market is not a bug. Keeping them out of the tracker is what lets you trust it when it says something broke.

### What the layers buy you at test time

Each layer makes one promise, so each promise gets one small test. No component fixtures and no hand-mocked `HttpClient` — the setup is the edge interceptor, the testing backend and a fake `ErrorHandler`:

```javascript
const BASE_URL = 'https://api.test';
const MARKET: Market = { id: 'm-1', name: 'Match result' };

describe('error layers', () => {
  const errorHandler = { handleError: vi.fn() };
  let http: HttpClient;
  let httpTesting: HttpTestingController;
  let store: InstanceType<typeof MarketsStore>;

  beforeEach(() => {
    errorHandler.handleError.mockClear();
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(withInterceptors([edgeInterceptor])),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: BASE_URL },
        { provide: ErrorHandler, useValue: errorHandler },
        MarketsStore,
      ],
    });
    http = TestBed.inject(HttpClient);
    httpTesting = TestBed.inject(HttpTestingController);
    store = TestBed.inject(MarketsStore);
  });

  it('turns a 409 into an AppError the betslip can act on', () => {
    const onError = vi.fn();
    http.post(`${BASE_URL}/bets`, {}).subscribe({ error: onError });

    httpTesting
      .expectOne(`${BASE_URL}/bets`)
      .flush({ code: 'ODDS_CHANGED' }, { status: 409, statusText: 'Conflict' });

    const [error] = onError.mock.calls[0];
    expect(error).toBeInstanceOf(AppError);
    expect(error.reason).toEqual({ kind: 'conflict', code: 'ODDS_CHANGED' });
  });

  it('keeps loading after a failed request', () => {
    store.load('event-1');
    httpTesting
      .expectOne(`${BASE_URL}/events/event-1/markets`)
      .flush(null, { status: 500, statusText: 'Server Error' });

    store.load('event-2');
    httpTesting.expectOne(`${BASE_URL}/events/event-2/markets`).flush([MARKET]);

    expect(store.markets()).toEqual([MARKET]);
    expect(store.error()).toBeNull();
  });

  it('reports a defect once, however many layers classify it', () => {
    store.load('event-1');
    httpTesting
      .expectOne(`${BASE_URL}/events/event-1/markets`)
      .flush(null, { status: 500, statusText: 'Server Error' });

    expect(store.error()?.isDefect).toBe(true);
    expect(errorHandler.handleError).toHaveBeenCalledOnce();
  });
});
```

Three tests, three promises. The first proves the edge speaks the domain's language. The second is the dead `rxMethod`, asserted: move the `catchError` back to the outer pipe and it fails. The third guards the report-once rule. If somebody helpfully adds a reporting call to the store next year, every 500 reaches the tracker twice, and this test is what tells them.

None of the three renders a component. That's what the separation was for.

### What this is not

Naming the boundaries is as useful as naming the pattern.

**It is not a Result type.** Errors still travel through RxJS's error channel and through `resource.error()`, and neither is typed. `AppError` makes them typed at the two places that matter: where they're classified and where they're shown. If you want failures in your function signatures, that's neverthrow or Effect territory, and a much bigger commitment.

It is not "never write `catchError`". You write fewer, in known places: the edge, the auth interceptor, and inside the inner streams that own state. A `catchError` in a component is now a review comment.

**It is not a replacement for backend monitoring.** The frontend report carries what the backend can't see: which screen, which action, which device. The backend still owns alerting on its own 5xx.

**It is not all stable yet.** `@boundary` is in developer preview. Everything else — interceptors, resources, signal stores, the `ErrorHandler` and the global listeners — is stable API, and the architecture doesn't lean on the preview. Without boundaries, Layer 4 is missing, not broken.

**It is not free.** `AppError` is a contract with your backend, and `readCode` is only as good as what the backend sends. A predictable error body — RFC 9457 problem details is a good default — makes the mapping boring, which is what you want. And every new kind costs a line in every message map. That cost is the feature: it's the compiler asking each screen to decide.

### The one rule to keep

If you take a single thing from this: every question an error raises gets exactly one home.

```bash
what does it mean?   →  the edge interceptor   (classify once)
where does it live?  →  the store or resource  (the error as state)
who sees it?         →  the caller, or a @boundary for what nobody expected
who finds out?       →  the ErrorHandler       (defects only, once)
```

Go back to the search from the beginning. The count doesn't drop to zero, and it shouldn't. What's left is one `catchError` at the edge, one in the auth interceptor's refresh branch, and one inside each inner stream that owns state. None in components. Every one of them has a job you can describe in a sentence — the same test the AuthService files had to pass.

The `of([])` that showed a sportsbook with nothing on now shows an outage as an outage. The "Something went wrong" toast that hid a one-tap fix is now the betslip asking the user to confirm the new odds. And the 500 that used to vanish into `console.error` reaches someone who can fix it — exactly once.

None of these ideas is new. What's new is that Angular 22 gives each of them a first-class home: interceptors for the edge, resources for state, `@boundary` for isolation, the `ErrorHandler` for reporting. It's the rule from the AuthService refactor, applied to the part of the app most codebases never gave a home at all: failure. Give each decision one home, and make the direction of dependency obvious. Everything else is a consequence.