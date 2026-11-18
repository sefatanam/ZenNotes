---
title: 4 Ways to Cancel HTTP Requests in Angular, Ranked From Worst to Best
subtitle: The 3 lines of code that stop your Angular app from showing the wrong data.
tags:
- Angular
- JavaScript
- Front End Development
- Software Development
- Software Engineering
published: '2026-10-06'
free: false
freedium_url: https://freedium-mirror.cfd/https://medium.com/@saneekadam1326/4-ways-to-cancel-http-requests-in-angular-ranked-from-worst-to-best-e4c13df56a87
source_url: https://medium.com/@saneekadam1326/4-ways-to-cancel-http-requests-in-angular-ranked-from-worst-to-best-e4c13df56a87
---

# 4 Ways to Cancel HTTP Requests in Angular, Ranked From Worst to Best

*The 3 lines of code that stop your Angular app from showing the wrong data.*

*Published Oct 06, 2026 · Free: No*

**A customer typed "angular" into our search box and got results for "an".**

Not once. Every few days. Always on slow connections. Always impossible to reproduce on my machine.

I blamed the backend. The backend team blamed caching. We both blamed the customer's Wi-Fi.

We were all wrong.

The bug was in seven innocent lines of Angular code I had written myself. Every keystroke fired a request. None of them were ever cancelled. And on a slow network, the answers came back in whatever order they pleased.

The last response to arrive won. Not the last one I asked for.

Here is the uncomfortable part: **your app probably has the same bug right now.** It hides in search boxes, filters, tabs, dropdowns and route changes. It does not throw an error. It just quietly shows the wrong data to the wrong person.

Let me show you the four ways Angular developers cancel HTTP requests, ranked from the one you should stop using today to the one that makes the whole problem disappear.

### First, See the Bug With Your Own Eyes

This is what happens when a user types fast and nothing gets cancelled:

```sql
user types:   a      an      ang
              |      |       |
requests:     #1     #2      #3
              |      |       |
server time:  80ms   900ms   120ms

responses arrive in this order:

   #1 'a'    ---> screen shows results for 'a'
   #3 'ang'  ---> screen shows results for 'ang'   (correct)
   #2 'an'   ---> screen shows results for 'an'    (WRONG, and it stays)
```

Request #2 was slow. It arrived last. It overwrote the correct answer.

The fix is not "make the server faster". The fix is **when a new request starts, the old one must die.** That is what cancellation means.

> Quick thing to know before we start: in Angular, unsubscribing from an `HttpClient` observable really aborts the request in the browser. In Angular 22, HttpClient uses the Fetch API by default, and unsubscribing triggers its abort signal. Open the Network tab and you will see the request marked as **(canceled)**.

### 4. Manual Unsubscribe (Worst)

This is where most of us start. I wrote this exact code for years.

```typescript
export class Search {
  private http = inject(HttpClient);
  private sub?: Subscription;
  items: Item[] = [];

  search(q: string) {
    this.sub?.unsubscribe();
    this.sub = this.http
      .get<Item[]>(`/api/search?q=${q}`)
      .subscribe(r => this.items = r);
  }

  ngOnDestroy() {
    this.sub?.unsubscribe();
  }
}
```

#### Why it ranks last

- It works, but only if you remember both unsubscribe calls. Every single time.
- Two requests in one component means two subscription fields. Five means five.
- The day someone removes `ngOnDestroy` during a refactor, nothing fails. The bug just comes back.

If your codebase is full of `private sub: Subscription`, do not panic. It is not wrong. It is just fragile. Keep reading.

### 3. takeUntilDestroyed() (Better, but Half the Job)

Angular gave us `takeUntilDestroyed()` to stop writing `ngOnDestroy` by hand.

```kotlin
export class Profile {
  private http = inject(HttpClient);
  user?: User;

  constructor() {
    this.http.get<User>('/api/me')
      .pipe(takeUntilDestroyed())
      .subscribe(u => this.user = u);
  }
}
```

#### What it fixes

When the user leaves the page before the response arrives, the request is cancelled. No leaks. No callback running on a destroyed component.

#### What it does not fix

**It does nothing for our search bug.** It cancels on destroy, not when a new request starts. If the user types three letters on the same page, all three requests still race.

Use it for one-time loads. Do not trust it for anything the user can trigger twice.

### 2. switchMap (The Classic Fix)

This is the answer you will find in every RxJS tutorial, and for good reason.

```typescript
export class Search {
  private http = inject(HttpClient);
  query = new Subject<string>();

  items = toSignal(
    this.query.pipe(
      debounceTime(300),
      distinctUntilChanged(),
      switchMap(q => this.http.get<Item[]>(`/api/search?q=${q}`))
    ),
    { initialValue: [] }
  );
}
```

#### What changed

- `switchMap` unsubscribes from the previous request the moment a new value arrives. The old request is aborted.
- `debounceTime(300)` waits until the user stops typing.
- `distinctUntilChanged()` skips a request if the text did not really change.
- `toSignal()` handles the subscription and cleans up on destroy.

```csharp
keystroke:   a        an       ang
request:     #1       #2       #3
on 'an':     abort #1
on 'ang':             abort #2
result:                        only 'ang' reaches the screen
```

#### The result

Here is what happens when a user types the word "angular" quickly, seven keystrokes:

```sql
Typing 'angular' (7 keys)  sent   completed
no cancellation            7      7 (any order)
switchMap only             7      1 (6 aborted)
debounce + switchMap       1      1
```

Seven requests became one. Your server team will thank you, and the wrong-data bug is gone.

> A warning I wish someone had given me: **never use switchMap for saves.** If the user clicks Save twice, switchMap cancels the first request in the browser, but the server may have already written it. Cancelling a request does not undo it. For saves, use `exhaustMap` to ignore clicks while one is in flight, or `concatMap` to run them in order.

### 1. httpResource() (Best)

Now the one that made me delete most of the code above.

In Angular 22, `httpResource()` is stable. It treats an HTTP request as a signal. When its inputs change, it cancels the previous request and starts a new one. When the component is destroyed, it cancels whatever is still running. You do not write any of that.

```javascript
export class Search {
  query = signal('');
  q = debounced(() => this.query(), 300);

  items = httpResource<Item[]>(() =>
    this.q.value() ? `/api/search?q=${this.q.value()}` : undefined
  );
}
<input (input)="query.set($any($event.target).value)" />

@if (items.isLoading()) {
  <app-spinner />
}

@for (item of items.value() ?? []; track item.id) {
  <app-row [item]="item" />
}
```

#### What changed

- `debounced()`, new in Angular 22, gives you a debounced version of a signal.
- Returning `undefined` from the request function means "do not send anything". No request for an empty box.
- `isLoading()`, `error()` and `value()` come for free. No extra fields.

```sql
query()  --->  debounced (300ms)  --->  httpResource
                                          |
                       +------------------+------------------+
                       |                  |                  |
                 new value?          destroyed?        empty query?
                 abort old,          abort all         send nothing
                 send new
                       |
                       v
           value()  isLoading()  error()  --->  template
```

#### The result

```bash
Feature                switchMap          httpResource
RxJS operators         4                  0
Lines in component     12                 6
Cancels on new input   yes                yes
Cancels on destroy     yes (toSignal)     yes
Loading state          write it yourself  built in
```

Same safety. Half the code. And a new teammate can read it on their first day.

### Bonus: Using fetch Directly? resource() Gives You the AbortSignal

If you call a third-party SDK or plain `fetch`, use `resource()`. Angular hands you an `abortSignal` and fires it for you at the right moment.

```javascript
items = resource({
  params: () => ({ q: this.query() }),
  loader: ({ params, abortSignal }) =>
    fetch(`/api/search?q=${params.q}`, { signal: abortSignal })
      .then(r => r.json())
});
```

Pass the signal along and you get the same cancellation behavior as `httpResource()`.

### Bonus: Cancel Everything When the User Navigates Away

Dashboards love to fire ten requests at once. If the user clicks to another page after one second, those ten requests keep running for nothing. One small interceptor fixes it:

```javascript
export const cancelOnNav: HttpInterceptorFn = (req, next) => {
  if (req.method !== 'GET') return next(req);

  const router = inject(Router);
  const nav = router.events.pipe(
    filter(e => e instanceof NavigationStart)
  );

  return next(req).pipe(takeUntil(nav));
};
```

Notice the first line. Only reads get cancelled. You never want a navigation to silently cancel a payment or a save.

### The Ranking, on One Napkin

```vbnet
BEST   1. httpResource()        cancels on change + destroy, zero code
  ^    2. switchMap             cancels on change, needs RxJS skills
  |    3. takeUntilDestroyed()  cancels on destroy only
WORST  4. manual unsubscribe    works until someone forgets
```

### Check Your App Before Lunch

Open your project and spend ten minutes on this list:

- Search for `.subscribe(` inside any method triggered by typing, clicking or selecting. Each one is a race waiting to happen.
- Look for `mergeMap` next to an HTTP call in a search or filter. It almost always should be `switchMap`.
- Look for `switchMap` next to a POST or PUT. It almost always should be `exhaustMap` or `concatMap`.
- Open DevTools, throttle the network to "Slow 4G", and type fast in your search box. If you do not see **(canceled)** in the Network tab, you have found your bug.
- Pick one screen and move it to `httpResource()`. Just one. See how it feels.

### The Request You Forget Is the One That Bites

Cancellation is one of those things nobody notices when you get it right.

No user ever writes in to say "thank you for aborting my stale request". But when you get it wrong, someone sees the wrong price, the wrong account, the wrong search result. And they stop trusting your app without ever telling you why.

You do not need to rewrite everything. Start with the search box. It is almost always the search box.

**Which of these four is your codebase using today?** Be honest in the comments. Mine was number four for longer than I would like to admit.

If this helped you find a hidden bug, follow me. I write practical Angular articles from real production problems, the kind you will not find in the official docs.