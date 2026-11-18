---
title: 25 Angular Signals Mistakes You’re Probably Making
subtitle: Every toSignal call opens a new subscription.
tags:
- Angular
- Angular Signals
- Rxjs
- Typescript
- Frontend Development
published: '2026-11-16'
free: false
freedium_url: https://freedium-mirror.cfd/https://levelup.gitconnected.com/25-angular-signals-mistakes-youre-probably-making-8567af0712ae
source_url: https://levelup.gitconnected.com/25-angular-signals-mistakes-youre-probably-making-8567af0712ae
---

# 25 Angular Signals Mistakes You’re Probably Making

*Every toSignal call opens a new subscription.*

*Published Nov 16, 2026 · Free: No*

Put that call in a getter, and each template read subscribes again: a second HTTP request, then a third, and subscriptions that never close.

The value still renders, so the duplicates show up only in the network tab.

Most of the 25 patterns below share that shape: the code runs, but it does extra work, drops values, leaks, or crashes on one failed request.

They're grouped by what they touch: derived state, effects, resources, and the RxJS boundary.

### Derived state

#### 1. Derive state with `computed`, not by copying it in an effect

An effect that writes a signal propagates state after Angular has processed the change.

That late write can cause `ExpressionChangedAfterItHasBeenChecked`, update cycles that never end, and extra change-detection passes.

A `computed` updates in the same pass, so replace `effect(() => b.set(f(a())))` with `b = computed(() => f(a()))`, or with a `linkedSignal`.

Before:

```typescript
readonly items = input.required<LineItem[]>();
readonly subtotal = signal(0);
constructor() { effect(() => this.subtotal.set(sum(this.items().map(i => i.amount)))); }
```

After:

```typescript
readonly items = input.required<LineItem[]>();
readonly subtotal = computed(() => sum(this.items().map(i => i.amount)));
```

#### 2. Compute expensive values in `computed`, not in template methods

Angular calls a template method like `{{ visibleRows() }}` on every check. A `computed` evaluates lazily, memoizes its result, and recomputes only after a signal it read has changed.

Before:

```kotlin
protected visibleRows() { return this.rows().filter(r => matches(r, this.query())).sort(byDate); }
```

After:

```typescript
protected readonly visibleRows = computed(() => this.rows().filter(r => matches(r, this.query())).sort(byDate));
```

#### 3. Default one signal from another with `linkedSignal`

`signal(other()[0])` reads the source once, at construction.

When the source changes later, the selection still points to an option that may no longer exist.

`linkedSignal(() => other()[0])` derives the default again each time the source changes.

Before:

```csharp
readonly plans = input.required<Plan[]>();
readonly chosen = signal(this.plans()[0]); // also throws NG0950 if the input isn't bound yet
```

After:

```typescript
readonly plans = input.required<Plan[]>();
readonly chosen = linkedSignal(() => this.plans()[0]);
```

#### 4. Keep the user's selection when the source updates

The shorthand `linkedSignal(() => …)` recomputes from scratch whenever the source changes.

A refreshed list then throws away the user's pick, even when that item is still in the list.

The long form hands `computation` the previous value, so you keep the pick if it still exists and fall back to the first tab if it doesn't.

Before:

```typescript
readonly activeTab = linkedSignal(() => this.tabs()[0]);
```

After:

```typescript
readonly activeTab = linkedSignal<Tab[], Tab>({
  source: this.tabs,
  computation: (tabs, prev) => tabs.find(t => t.key === prev?.value.key) ?? tabs[0],
});
```

#### 5. Write derived edits back to the source with a custom `set`

By default, `set()` on a `linkedSignal` overwrites only the linked value.

The source of truth never learns about the edit, so the next recomputation reverts it, and other readers never see it.

A `set` option sends the edit to the source instead.

Before:

```dart
const cart = signal<Cart>({ id: 7, couponCode: '' });
const coupon = linkedSignal(() => cart().couponCode);
coupon.set('SPRING10'); // cart().couponCode is still ''
```

After:

```javascript
const coupon = linkedSignal(() => cart().couponCode, {
  set: (code) => cart.update(c => ({ ...c, couponCode: code })),
});
```

#### 6. Give structural signals a value-equality function

A signal compares values with `Object.is` by default. Set a new array with the same contents, and the signal counts it as a change, so every dependent computed, effect and binding re-runs.

An `equal` function compares contents, so `selectedIds` notifies only when the IDs differ.

Before:

```typescript
readonly selectedIds = signal<string[]>([]);
onSync(ids: string[]) { this.selectedIds.set([...ids]); } // always notifies
```

After:

```typescript
readonly selectedIds = signal<string[]>([], { equal: (a, b) => a.length === b.length && a.every((x, i) => x === b[i]) });
```

#### 7. Expose service state with `asReadonly()`

Any consumer can call `set()` on a public `WritableSignal`, and that call skips the service's own update methods and checks.

Keep the writable signal private and expose `asReadonly()`. The readonly view still updates when the service writes, but consumers can't write to it.

Before:

```java
@Service() export class SessionStore { readonly user = signal<User | null>(null); }
```

After:

```kotlin
@Service() export class SessionStore {
  private readonly _user = signal<User | null>(null);
  readonly user = this._user.asReadonly();
  signIn(u: User) { this._user.set(u); }
}
```

### Effects

#### 8. Read signals before the first `await` in an async effect

An effect tracks dependencies only during the synchronous part of its run.

Angular doesn't track a signal you read after `await`, so changes to that signal never re-run the effect. Read every signal at the top of the function.

Before:

```kotlin
effect(async () => {
  const doc = await this.api.loadDraft(this.draftId());
  this.preview.render(doc, this.zoom()); // zoom() not tracked
});
```

After:

```kotlin
effect(async () => {
  const id = this.draftId(), zoom = this.zoom();
  const doc = await this.api.loadDraft(id);
  this.preview.render(doc, zoom);
});
```

#### 9. Wrap incidental reads in `untracked`

Every signal an effect reads becomes a dependency.

A value read only for context, such as a log field or a service call that reads signals internally, makes the effect re-run on unrelated changes.

Read the signals that should trigger the effect, and wrap the rest in `untracked()`.

Before:

```kotlin
effect(() => this.audit.record('page_view', { page: this.page(), locale: this.locale() }));
```

After:

```kotlin
effect(() => {
  const page = this.page();
  untracked(() => this.audit.record('page_view', { page, locale: this.locale() }));
});
```

#### 10. Cancel in-flight work with `onCleanup`

An effect re-runs whenever its dependencies change.

Without teardown, each run stacks another timer or listener, and the old ones keep firing with stale values, even after Angular destroys the component.

Register the teardown with `onCleanup`.

Before:

```javascript
effect(() => {
  const room = this.roomId();
  const id = setInterval(() => this.chat.ping(room), 15_000);
});
```

After:

```javascript
effect((onCleanup) => {
  const room = this.roomId();
  const id = setInterval(() => this.chat.ping(room), 15_000);
  onCleanup(() => clearInterval(id));
});
```

#### 11. Use `afterRenderEffect` for DOM and third-party rendering

`effect` runs before Angular updates the DOM. A library that reads the rendered DOM, such as a Gantt chart that measures row heights, sees the previous state. `afterRenderEffect` runs once Angular has rendered.

Before:

```javascript
constructor() { effect(() => this.gantt.setTasks(this.tasks())); } // sees old row heights
```

After:

```javascript
constructor() { afterRenderEffect({ write: () => this.gantt.setTasks(this.tasks()) }); }
```

#### 12. Name the phase in `afterRenderEffect`

With no phase, `afterRenderEffect` runs the callback in `mixedReadWrite`, so its reads and writes interleave with every other callback's.

That interleaving forces extra synchronous reflows.

Named phases such as `earlyRead` and `write` let Angular batch all reads, then all writes.

The `write` callback receives the `earlyRead` result as a signal, `h()`.

Before:

```javascript
afterRenderEffect(() => { const h = this.panel().nativeElement.offsetHeight; this.footer().nativeElement.style.top = `${h}px`; });
```

After:

```javascript
afterRenderEffect({
  earlyRead: () => this.panel().nativeElement.offsetHeight,
  write: (h) => { this.footer().nativeElement.style.top = `${h()}px`; },
});
```

### Resources

#### 13. Debounce a keystroke signal before it drives a resource

A resource reloads whenever its params change.

Wired straight to an input, the resource starts and aborts a load on every keystroke.

Have the resource read `debounced(signal, ms).value()` instead; at 250 ms, it loads once the user pauses typing for a quarter of a second.

Before:

```typescript
readonly term = signal('');
readonly matches = resource({ params: () => this.term(), loader: ({ params }) => searchCities(params) });
```

After:

```typescript
readonly term = signal('');
private readonly settledTerm = debounced(this.term, 250);
readonly matches = resource({ params: () => this.settledTerm.value(), loader: ({ params }) => searchCities(params) });
```

#### 14. Pass `abortSignal` to the request

When params change, the resource marks the old load as aborted.

The HTTP request keeps running, though, unless `abortSignal` reaches `fetch`, and the server spends bandwidth and work on a response nobody reads.

Before:

```javascript
loader: ({ params }) => fetch(`/api/orders?status=${params.status}`).then(r => r.json())
```

After:

```javascript
loader: ({ params, abortSignal }) => fetch(`/api/orders?status=${params.status}`, { signal: abortSignal }).then(r => r.json())
```

#### 15. Guard `value()` with `hasValue()`

`value()` throws in the `'error'` state and returns `undefined` while the resource is idle or loading.

A direct read in a computed or template turns one failed request into a rendering crash.

Before:

```typescript
readonly title = computed(() => this.article.value().title);
```

After:

```kotlin
readonly title = computed(() => (this.article.hasValue() ? this.article.value().title : ''));
```

#### 16. Give SSR-loaded public resources an `id`

Without an `id`, the loader runs once on the server and again during hydration.

With an `id`, Angular stores the server result in `TransferState`, and the client starts already resolved.

Angular serializes that value into the HTML, so do not give a per-user resource an `id`: that user's data would leak into cacheable pages.

Before:

```typescript
readonly menu = resource({ params: () => this.locale(), loader: ({ params }) => loadMenu(params) });
```

After:

```typescript
readonly menu = resource({ params: () => this.locale(), loader: ({ params }) => loadMenu(params), id: 'site-menu' });
```

#### 17. Chain dependent resources with `chain()`

When `params` reads `upstream.value()` and gets `undefined` because the upstream resource is still loading or has failed, the downstream resource goes `'idle'`.

The UI then shows "nothing" instead of "loading" or "error". `chain()` passes the upstream status through.

Before:

```typescript
readonly invoices = resource({
  params: () => this.account.value()?.billingId,
  loader: ({ params }) => loadInvoices(params),
});
```

After:

```typescript
readonly invoices = resource({
  params: ({ chain }) => chain(this.account)?.billingId,
  loader: ({ params }) => loadInvoices(params),
});
```

#### 18. Return the chained value itself, not an object around it

`{ teamId: undefined }` is still a defined value, so the loader runs with an undefined ID instead of the resource going idle. Return `chain(r)?.id` directly.

Before:

```javascript
params: ({ chain }) => ({ teamId: chain(this.member)?.teamId }),
```

After:

```javascript
params: ({ chain }) => chain(this.member)?.teamId,
```

#### 19. Use `stream` for push sources

A loader settles once per request, so later messages from a WebSocket or SSE connection never reach the resource.

`stream` returns a signal, and the resource updates its value as each message arrives.

Before:

```typescript
readonly ticker = resource({ loader: () => firstMessage(this.socket) });
```

After:

```typescript
readonly ticker = resource({ stream: () => this.socketPrices }); // socketPrices: WritableSignal<{ value: Quote }> fed by onmessage
```

### The RxJS boundary

#### 20. Call `toSignal` once and reuse the signal

A getter or template method runs on every read, and each `toSignal` call inside it opens another subscription.

The repeats duplicate side effects such as HTTP calls and leak subscriptions. Create the signal once, as a field.

Before:

```kotlin
get unread() { return toSignal(this.inbox.unread$, { initialValue: 0, injector: this.injector }); }
```

After:

```csharp
protected readonly unread = toSignal(this.inbox.unread$, { initialValue: 0 });
```

#### 21. Use `requireSync` for observables that emit synchronously

Without an initial value, `toSignal` types the signal `T | undefined`, even when the source always has a value, as a `BehaviorSubject` does.

Every consumer then needs a pointless `undefined` check.

`requireSync: true` enforces the synchronous first emission and removes `undefined` from the type.

Before:

```csharp
readonly theme = toSignal(this.prefs.theme$); // Signal<Theme | undefined>
```

After:

```csharp
readonly theme = toSignal(this.prefs.theme$, { requireSync: true }); // Signal<Theme>
```

#### 22. Give `toSignal` an `equal` function for noisy streams

A stream that emits new objects with the same content changes the signal every time, and each change re-runs computeds, effects and DOM updates for nothing.

An `equal` function makes the signal ignore emissions that match in substance. Here, two GPS fixes count as equal when they agree to four decimal places: about 11 m of latitude.

Before:

```csharp
readonly position = toSignal(this.gps.fix$, { initialValue: ORIGIN });
```

After:

```typescript
readonly position = toSignal(this.gps.fix$, {
  initialValue: ORIGIN,
  equal: (a, b) => a.lat.toFixed(4) === b.lat.toFixed(4) && a.lng.toFixed(4) === b.lng.toFixed(4),
});
```

#### 23. Don't use `toObservable` for streams where every value matters

`toObservable` emits from an effect after the signal settles.

Several `set()` calls in a row produce only the last value, so subscribers miss every event in between.

For an event stream, use a `Subject` or `output()`.

Before:

```typescript
readonly scanned = signal('');
readonly scans$ = toObservable(this.scanned);
onBatch(codes: string[]) { codes.forEach(c => this.scanned.set(c)); } // subscribers see only the last code
```

After:

```typescript
private readonly scans = new Subject<string>();
readonly scans$ = this.scans.asObservable();
onBatch(codes: string[]) { codes.forEach(c => this.scans.next(c)); }
```

#### 24. Tie component subscriptions to the component's lifetime

A subscription to a long-lived source keeps the component and its closures alive after Angular destroys the component, so the callbacks keep running.

A hand-rolled `destroy$` Subject leaks the moment someone forgets `next()` in `ngOnDestroy`. `takeUntilDestroyed()` ends the subscription when Angular destroys the component.

Before:

```kotlin
constructor() { this.presence.status$.subscribe(s => this.online.set(s === 'online')); }
```

After:

```kotlin
constructor() { this.presence.status$.pipe(takeUntilDestroyed()).subscribe(s => this.online.set(s === 'online')); }
```

#### 25. Pass a `DestroyRef` when you subscribe outside the constructor

With no argument, `takeUntilDestroyed()` gets `DestroyRef` from the current injection context.

A click handler or a lifecycle method has no injection context, so the call throws `NG0203`.

Inject `DestroyRef` once as a field and pass it in.

Before:

```typescript
watchUpload(id: string) { this.uploads.progress$(id).pipe(takeUntilDestroyed()).subscribe(p => this.pct.set(p)); }
```

After:

```typescript
private readonly destroyRef = inject(DestroyRef);
watchUpload(id: string) { this.uploads.progress$(id).pipe(takeUntilDestroyed(this.destroyRef)).subscribe(p => this.pct.set(p)); }
```

### Where to start

The compiler accepts every "before" above. Each one surfaces later, as a duplicate request, a dropped scan or a list that shows nothing. Search your codebase for effects that call `.set()`: each hit is a candidate for a `computed`.

<picture>
  <source media="(max-width: 768px)" srcset="/img/medium/700/1*gKo_R901QG-k54ksJFacaw.gif 1x">
  <source media="(min-width: 769px)" srcset="/img/medium/2000/1*gKo_R901QG-k54ksJFacaw.gif 1x">
  <img src="/img/medium/700/1*gKo_R901QG-k54ksJFacaw.gif" alt="None" width="1400" height="400" loading="lazy" data-zoom-src="/img/medium/4000/1*gKo_R901QG-k54ksJFacaw.gif" class="prose-image"/>
</picture>