# 📰 News Feed (Facebook) — Front-End System Design
## সম্পূর্ণ বাংলা Interview Study Guide (Bangla + English)

> **উৎস:** GreatFrontEnd — "News Feed (e.g. Facebook)" (Yangshun Tay, Ex-Meta Staff Engineer, 2026 update) — নিজের ভাষায় ব্যাখ্যা, বাড়তি উদাহরণ ও interview প্রস্তুতি সহ।
> **পড়ার সময়:** ~২–৩ ঘণ্টা
> **Difficulty:** Medium
> **যেসব কোম্পানিতে এসেছে:** Airbnb, Amazon, ByteDance, Discord, Google, LinkedIn, Meta, OpenAI, TikTok, Twitter

---

## 📚 সূচিপত্র (Table of Contents)

0. [এই গাইড কীভাবে পড়বেন](#0-এই-গাইড-কীভাবে-পড়বেন)
1. [Interview Strategy — RADIO Framework ও সময় ভাগ](#1-interview-strategy--radio-framework)
2. [Question ও Requirements Exploration](#2-question-ও-requirements-exploration)
3. [Architecture / High-Level Design](#3-architecture--high-level-design)
4. [Data Model / Entities](#4-data-model--entities)
5. [Interface Definition (API)](#5-interface-definition-api)
6. [Deep Dive: Feed List](#6-deep-dive-feed-list)
7. [Deep Dive: Feed Post Optimizations](#7-deep-dive-feed-post-optimizations)
8. [Deep Dive: Feed Composer](#8-deep-dive-feed-composer)
9. [Networking, Resilience, Offline, Retries](#9-networking-resilience-offline-retries)
10. [Comments ও Live Updates](#10-comments-ও-live-updates)
11. [Performance ও Metrics](#11-performance-ও-metrics)
12. [Accessibility (a11y)](#12-accessibility-a11y)
13. [Internationalization (i18n)](#13-internationalization-i18n)
14. [Telemetry ও Observability](#14-telemetry-ও-observability)
15. [Summary — পুরো design এক নজরে](#15-summary)
16. [সব Exercise — প্রশ্ন, উত্তর, কেন](#16-সব-exercise)
17. [Discussion থেকে শেখা: TanStack Query vs Redux/Zustand](#17-discussion-থেকে-শেখা)
18. [Mock Interview Q&A (৩০+ প্রশ্ন)](#18-mock-interview-qa)
19. [Glossary — শব্দকোষ](#19-glossary)
20. [One-Page Cheat Sheet](#20-one-page-cheat-sheet)
21. [References](#21-references)

---

## 0. এই গাইড কীভাবে পড়বেন

| সময় | কী পড়বেন |
|---|---|
| ০–৩০ মিনিট | Section 1–3 (Strategy, Requirements, Architecture) — **সবচেয়ে গুরুত্বপূর্ণ** |
| ৩০–৬০ মিনিট | Section 4–5 (Data model, API, Pagination) — **interview-এর মেরুদণ্ড** |
| ৬০–১২০ মিনিট | Section 6–11 (Deep dives, performance) |
| ১২০–১৫০ মিনিট | Section 12–14 (a11y, i18n, telemetry) + Section 16 (exercises) |
| ১৫০–১৮০ মিনিট | Section 18 (Mock Q&A) জোরে জোরে বলে practice + Section 20 cheat sheet |

**চিহ্নগুলোর মানে:**
- 🎯 = Interview-এ এই লাইনটা বলবেন
- 🤔 = কেন (Why) — concept বোঝা
- ⚠️ = Common mistake / anti-pattern
- 💡 = মনে রাখার trick
- 🔥 = Senior-level point (এটা বললে impress হবে)

---

## 1. Interview Strategy — RADIO Framework

Front-end system design interview সাধারণত ৪৫–৬০ মিনিটের। GreatFrontEnd যে framework শেখায় সেটা হলো **RADIO**:

| অক্ষর | মানে | কী করবেন | সময় (~৪৫ মিনিটে) |
|---|---|---|---|
| **R** | Requirements exploration | Scope ঠিক করা, প্রশ্ন করা | ~৫ মিনিট |
| **A** | Architecture / High-level design | Rendering, navigation, layers, diagram | ~৮ মিনিট |
| **D** | Data model | Entities, store shape | ~৭ মিনিট |
| **I** | Interface definition (API) | Endpoints, pagination, request/response | ~৭ মিনিট |
| **O** | Optimizations & deep dive | Performance, a11y, offline, etc. | ~১৫–১৮ মিনিট |

### 🎯 সবচেয়ে বড় নিয়ম
> **"Core architecture আগে cover করো।"** — Requirements, rendering/navigation default, state shape, API shape। Pagination edge case, virtualization, stale session, live updates — এগুলো **interviewer জিজ্ঞেস করলে** তবেই গভীরে যাবেন।

🤔 **কেন?** কারণ অনেক candidate প্রথম ১৫ মিনিট virtualization নিয়ে কথা বলে, তারপর দেখা যায় data model বা API-ই বলা হয়নি। Interviewer একটা **complete, structured** picture চায়, তারপর depth।

🔥 **Breadth-first approach:** Optimization section-এ গিয়ে প্রথমে ৫–৬টা main optimization-এর নাম তালিকা করে বলুন ("আমি virtualization, infinite scroll prefetch, optimistic updates, image optimization, code splitting আর accessibility নিয়ে কথা বলতে পারি — আপনি কোনটা আগে শুনতে চান?")। তারপর interviewer যেটা চায় সেটায় deep যান। (এটা GreatFrontEnd team নিজে discussion-এ recommend করেছে।)

### Data model কি আঁকতে হবে?
না, দরকার নেই। **Entity-গুলোর নাম আর core field-গুলো list করলেই যথেষ্ট।** Diagram আঁকা optional।

---

## 2. Question ও Requirements Exploration

### 📝 মূল প্রশ্ন
> একটা web news feed application design করুন যেখানে user posts-এর feed browse করতে পারবে, post-এ react দিতে পারবে, এবং নতুন post তৈরি করতে পারবে।

- Feed-এ মূলত **text আর image post**।
- Focus: **front-end architecture** এবং **client/server contract** (কীভাবে feed load, render, update হবে)।

**Real-life উদাহরণ:** Facebook, Twitter/X, Quora, Reddit।

### ✅ Requirements
1. Initial feed **দ্রুত render** করতে হবে, scroll করলে আরো post load হবে।
2. Reaction আর post creation-এর মতো common interaction support করতে হবে।
3. **Long-lived session**, **stale data**, আর feed performance concern সামলাতে হবে।
4. ❌ Feed **ranking**, **ads delivery**, বা back-end **fan-out/pull architecture**-এ গভীরে যাওয়ার দরকার নেই।

> 🤔 **Fan-out কী?** কেউ post দিলে সেটা তার সব friend-এর feed-এ "ছড়িয়ে" দেওয়া (fan-out on write), অথবা কেউ feed খুললে তখন friend-দের post টেনে আনা (pull / fan-out on read)। এটা **backend system design**-এর বিষয়, front-end interview-এ scope-এর বাইরে।

### ❓ Interviewer-কে যে প্রশ্নগুলো করবেন (এবং expected উত্তর)

| প্রশ্ন | উত্তর / Assumption |
|---|---|
| **Core features কী কী?** | (১) নিজের আর friend-দের post-সহ feed browse, (২) post-এ like/react, (৩) নতুন post তৈরি ও publish। Comment, share, single post page — পরে আলোচনা হতে পারে, core scope-এ নেই। |
| **কী ধরনের post?** | মূলত **text আর image**। এতেই rendering, media loading, rich text, pagination, mutation — সব cover হয়ে যায়। সময় থাকলে video/poll। |
| **Pagination UX কী হবে?** | **Infinite scrolling** — feed-এর শেষে গেলে আরো post যোগ হবে। Long session-এ **নতুন post উপরে কীভাবে দেখাব** যাতে user যা পড়ছে সেটা disrupt না হয় — এটাও আলোচনা করার মতো। |
| **Mobile-এ ব্যবহার হবে?** | Priority না, তবে ভালো mobile experience হলে ভালো। আলোচনা **web-first** থাকবে, interviewer mobile চাইলে আলাদা কথা। |

### 🎯 Interview-এ যেভাবে বলবেন
> "আমি scope ঠিক করে নিই — signed-in user-এর **web home feed**, text আর image post browse করা, react দেওয়া, আর post তৈরি করা। Comments, real-time updates, ranking, ads, backend fan-out — এগুলো **follow-up topic** হিসেবে রাখছি, যদি না আপনি এগুলোর কোনোটা central করতে চান। Pagination হবে infinite scroll, আর long session-এ নতুন post কীভাবে surface করব সেটাও দেখব।"

⚠️ **ভুল যেগুলো করবেন না:**
- প্রথম pass-এ comments আর live updates ঢুকিয়ে ফেলা, কিন্তু post format আর mobile behavior clarify না করা।
- Ranking-এ বেশি সময় দেওয়ার জন্য composer/post creation বাদ দেওয়া — post creation core requirement!

---

## 3. Architecture / High-Level Design

Architecture-এর মূল কাজ: **rendering, client state, আর server access আলাদা করা।** প্রথমে ঠিক করতে হবে — page কোথায় render হবে (server না client) আর initial load-এর পর navigation কীভাবে হবে।

### 3.1 Rendering Approach

তিনটা মূল model:

#### 🖥️ Server-Side Rendering (SSR)
- Server পুরো HTML তৈরি করে browser-এ পাঠায়।
- ✅ **First paint দ্রুত**, **SEO strong** — user আর crawler সাথে সাথে meaningful content পায়।
- HTML load হওয়ার পর client **hydrate** করে (event listener লাগায়, interactive বানায়)।

> 🤔 **Hydration কী?** Server যে static HTML পাঠিয়েছে, তার উপরে JavaScript এসে "প্রাণ দেয়" — click handler, state ইত্যাদি জুড়ে দেয়। শুকনো স্পঞ্জে পানি দেওয়ার মতো — দেখতে একই, কিন্তু এখন কাজ করে।

#### 💻 Client-Side Rendering (CSR)
- Server প্রথমে একটা **minimal HTML shell** আর JS bundle পাঠায়।
- Browser তারপর data fetch করে UI render করে।
- ✅ Load হওয়ার পর **দারুণ interactive** — full page reload ছাড়াই update।
- ❌ First load সাধারণত SSR-এর চেয়ে ধীর, SEO দুর্বল।

#### 🔀 Hybrid Rendering
- SSR + CSR — initial page server-এ render (speed-এর জন্য), hydration-এর পর dynamic update client-এ।

### ✅ সিদ্ধান্ত: Signed-in home feed-এর জন্য **CSR**

🤔 **কেন?**
1. Personalized signed-in feed-এ server rendering-এর মূল লাভ হতো **performance**, **SEO না** — কারণ content প্রত্যেকের জন্য আলাদা, Google index করবে না।
2. Feed **highly interactive** এবং **heavily personalized**।
3. **Long-lived session**-এ browser-এ state বাঁচিয়ে রাখা দরকার।

🔥 **Nuance (এটা বললে senior মনে হবে):**
> "এটা একটা **long-session state-management tradeoff** — আমি দাবি করছি না যে CSR-এর cold start সবচেয়ে fast। LCP competitive রাখতে CSR shell-এর জন্য **app-shell bytes, initial feed data, আর critical JavaScript**-এর tight budget রাখব।"

**SSR/Hybrid কোথায় ভালো?** Public post page (permalink), marketing page, logged-out experience।

💡 **Next.js** বা **TanStack Start**-এর মতো framework দিয়ে route অনুযায়ী rendering mix করা যায় — home feed CSR, public post permalink SSR।

| | SSR | CSR | Hybrid |
|---|---|---|---|
| First paint | ⚡ দ্রুত | 🐢 ধীর | ⚡ দ্রুত |
| SEO | ✅ Strong | ❌ Weak | ✅ Strong |
| Interactivity (load-এর পর) | Hydration-নির্ভর | ✅ দারুণ | ✅ দারুণ |
| Complexity | মাঝারি | কম | বেশি |
| Feed-এ ব্যবহার | Public post | **Signed-in home feed** | Route-based mix |

---

### 3.2 Navigation Approach

| | SPA (Single-Page App) | MPA (Multi-Page App) |
|---|---|---|
| কীভাবে কাজ করে | একবার load, তারপর JS দিয়ে URL, data, DOM update — full reload নেই | প্রতিটা route আলাদা HTML page, navigation = full reload |
| State | Session জুড়ে থাকে | প্রতি navigation-এ মুছে যায় |

### ✅ সিদ্ধান্ত: **SPA**

🤔 **সবচেয়ে বড় কারণ: shared client state।**
- বেশিরভাগ user feed থেকেই একটা post খোলে।
- SPA-তে post-এর মূল details (text, media, author) **ইতিমধ্যে store-এ আছে** → post detail page প্রায় **instant** লাগে; শুধু replies/comments fetch করতে হয়।
- MPA-তে navigation পুরো page state ভেঙে আবার শুরু থেকে বানায় → transition ধীর লাগে, আর হারিয়ে যায়:
  - Cached entities
  - Optimistic updates
  - Composer draft
  - Scroll position

🎯 **এক লাইনে:** "CSR + SPA, কারণ feed থেকে post detail-এ যাওয়া আর ফেরা instant হয়, আর draft, scroll, cache সব টিকে থাকে।"

---

### 3.3 Architecture Layers (৪টা layer)

```
┌──────────────────────── Browser ────────────────────────┐
│                                                          │
│  ┌─────────────── VIEW ───────────────┐                 │
│  │  Feed list │ Post detail │ Composer │                 │
│  └──────┬──────────────────▲──────────┘                 │
│         │ actions          │ state                       │
│  ┌──────▼──────── STORE ───┴──────────┐                 │
│  │ Feed state │ Post state │ Draft     │                 │
│  └──────┬──────────────────▲──────────┘                 │
│         │ queries/mutations│ normalized results          │
│  ┌──────▼───── DATA ACCESS ┴──────────┐                 │
│  │ fetch, parse, cache, retry, paginate│                 │
│  └──────┬──────────────────▲──────────┘                 │
└─────────┼──────────────────┼────────────────────────────┘
          │ HTTP request     │ HTTP response
   ┌──────▼──────── SERVER ──┴──────────┐
   │       Server APIs (canonical data)  │
   └─────────────────────────────────────┘
```

| Layer | দায়িত্ব | Tech উদাহরণ |
|---|---|---|
| **View** | User যেটা দেখে ও ব্যবহার করে — feed page, post detail, feed post, composer। Store থেকে data render করে, user action (react, compose) trigger করে। | React, Vue, Svelte |
| **Store** | Client-side state-এর **source of truth**। Feed data, posts, users, composer state, optimistic updates, freshness state রাখে। UI-কে consistent রাখে, network ধীর হলেও responsive রাখে। | Redux, Zustand, Jotai |
| **Data access** | Backend-এর সাথে যোগাযোগ abstract করে — network request, response parse, caching policy, pagination, retry, raw API response কে store-friendly structure-এ রূপান্তর। | RTK Query, TanStack Query, Relay, Apollo Client |
| **Server** | HTTP endpoint দেয় — feed fetch, single post fetch, post create, media upload, reaction/share। **Canonical (authoritative) data**। | — |

🤔 **কেন এভাবে আলাদা করা?** **Separation of concerns:**
- View → শুধু presentation
- Store → state manage
- Data access → sync আর networking
- Server → সত্যিকারের data

SPA-তে Store আর Data access **একবার initialize** হয় first load-এ, তারপর পুরো session জুড়ে বাঁচে ও update হয়।

### ⚠️ Layer-এর দায়িত্ব নিয়ে common ভুল (Exercise থেকে)
| দাবি | সঠিক? | কেন |
|---|---|---|
| Store নিজেই HTTP request করে, retry আর cache-control implement করে | ❌ | Network sync **Data access**-এর কাজ। Store-এ মেশালে state ownership transport details-এর উপর নির্ভরশীল হয়ে যায়। |
| View store data render করে, user action report করে | ✅ | View networking বা canonical state own করে না। |
| Data access API fetch/parse করে, caching/retry/cancellation policy প্রয়োগ করে | ✅ | Transport policy এক জায়গায় থাকে। |
| Server request authenticate করে, canonical result দেয় | ✅ | Persisted data-র জন্য server authoritative; client তার আগে optimistic state দেখাতে পারে। |
| Store canonical entities, feed refs, drafts, optimistic state, freshness metadata own করে | ✅ | একটা source of truth → একাধিক view একই state দেখে, duplicate নেই। |
| প্রতিটা post component সরাসরি cache edit করে যাতে reaction তাড়াতাড়ি দেখায় | ❌ | View থেকে সরাসরি cache লেখা shared state আর sync rule bypass করে। Action Store → Data access দিয়ে যাওয়া উচিত। |

📖 আরো পড়ুন: "Rendering on the Web" (web.dev) এবং "Rebuilding our tech stack for the new Facebook.com" (Meta engineering blog)।

---

## 4. Data Model / Entities

### 🎯 মূল দর্শন
> News feed-কে model করতে হবে **efficient rendering আর ঘন ঘন update**-এর জন্য — শুধু raw API response কপি করার জন্য না।
>
> **Feed = post object-এর nested array না।** Feed হলো **post ID-গুলোর একটা ordered list + pagination ও freshness metadata**। আসল Post, User, Media record পাশাপাশি client store-এ থাকে।

### 4.1 Post Entity

Post হলো canonical feed item — render করার content আর related entity-র (author, media) **reference** রাখে।

Mention, hashtag, link থাকলে body-কে plain text না রেখে **explicit structure** দেওয়া ভালো:

```ts
type PostBody = {
  text: string;
  // UTF-16 code-unit offsets into NFC-normalized text.
  entities: Array<{
    type: 'mention' | 'hashtag' | 'link';
    start: number;   // inclusive
    end: number;     // exclusive
    userId?: string; // mention হলে
    url?: string;    // link হলে
  }>;
};

type ReactionType = 'like' | 'love' | 'haha' | 'wow' | 'sad' | 'angry';

type EngagementSummary = {
  reactions: Record<ReactionType, number>;
  totalReactions: number;
  commentCount: number;
  shareCount: number;
};

type Post = {
  id: string;
  authorId: string;          // 👈 User object না, শুধু ID
  body: PostBody;
  mediaIds: string[];        // 👈 Media object না, শুধু ID
  engagementSummary: EngagementSummary;
  viewerReaction: ReactionType | null; // আমি কী react দিয়েছি
  viewerHasShared: boolean;
  createdAt: string;         // ISO 8601
};
```

🤔 **কয়েকটা জিনিস ব্যাখ্যা:**
- **`authorId` / `mediaIds`** — reference। একই post home feed, post detail page, বা অন্য যেকোনো জায়গায় reuse করা যায়।
- **`viewerReaction`** — "viewer" মানে বর্তমান logged-in user। Server session থেকে জানে কে দেখছে।
- **NFC-normalized** — Unicode-এ একই অক্ষর একাধিকভাবে লেখা যায় (যেমন "é" = এক character, অথবা "e" + accent mark)। NFC সবগুলোকে এক standard রূপে আনে যাতে offset (start/end) সব জায়গায় একই থাকে।
- **UTF-16 code units** — JavaScript string-এর `.length` আর `.slice()` UTF-16 code unit গোনে। Emoji 😀 = ২ code unit! Offset convention স্পষ্ট না থাকলে emoji-ওয়ালা post-এ mention-এর boundary ভুল হবে।

### 4.2 User Entity

```ts
type RelationshipToViewer = {
  isFriend?: boolean;
  isFollowing?: boolean;
  isMuted?: boolean;
  isBlocked?: boolean;
};

type User = {
  id: string;
  name: string;
  handle: string;
  profilePhotoUrl: string;
  isVerified: boolean;
  relationshipToViewer: RelationshipToViewer;
};
```

🤔 **কেন globally cached entity?**
- একই user অনেক post-এ, অনেক UI-তে আসে।
- User-এর নাম, avatar বা relationship বদলালে **এক জায়গায় update → সব post-এ সাথে সাথে প্রতিফলিত**।
- একই user data বারবার network থেকে আনতে হয় না।

### 4.3 Feed Entity

```ts
type Feed = {
  id: string;
  generation: string;        // ranking-এর "version"
  postIds: string[];         // 👈 শুধু ID-র ordered list
  olderCursor: string | null; // নিচে scroll → পুরোনো post
  newerCursor: string | null; // উপরে → নতুন post
  hasOlder: boolean;
  hasNewer: boolean;
  lastFetchedAt: number | null; // stale কিনা বোঝার জন্য
};
```

🤔 **কেন এই structure feed-এর সাথে মেলে?**
- নিচে scroll → পুরোনো post fetch হয়ে **append** হয় (`olderCursor`)।
- Feed stale হলে → নতুন post আলাদাভাবে fetch হয়ে পরে **উপরে merge** (`newerCursor`) — পুরো feed আবার বানাতে হয় না।
- অর্থাৎ feed **dynamic** — নিচে পুরোনো, উপরে নতুন।
- **`generation`** — server feed re-rank করলে generation বদলায়; পুরোনো cursor তখন আর valid না (Section 5-এ বিস্তারিত)।

### 4.4 Normalized Store Structure

```ts
type Media = {
  id: string;
  src: string;
  previewSrc?: string;  // blur/low-res placeholder
  alt: string;
  width: number;        // layout shift এড়াতে
  height: number;
};

type ComposerDraft = {
  body: PostBody;
  mediaIds: string[];
  uploadState: 'idle' | 'uploading' | 'failed';
  submitState: 'idle' | 'submitting' | 'submitted' | 'failed';
};

type Store = {
  feedsById: Record<string, Feed>;
  postsById: Record<string, Post>;
  usersById: Record<string, User>;
  mediaById: Record<string, Media>;
  composerDraft: ComposerDraft;
};
```

**Relationship diagram:**
```
FEED ──postIds[]──▶ POST ──authorId──▶ USER
                     │
                     └──mediaIds[]──▶ MEDIA ◀──mediaIds[]── COMPOSER_DRAFT
```

🤔 **Normalization কী?** প্রতিটা unique entity **ঠিক একবার** store হয়, relationship **ID দিয়ে** — nested copy না। এটা **relational database design**-এর মতো, কিন্তু browser-এর ভেতরে।

### ⚔️ Normalized vs Denormalized (Nested)

Denormalized-এ post-এর ভেতরে পুরো user আর media embed থাকে:

```ts
type NestedPost = {
  id: string;
  author: User;      // পুরো object কপি
  sharedBy?: User;   // আবার কপি
  media: Media[];
};
```

**সমস্যা:** একই user কোথাও author, কোথাও resharer, কোথাও reply-এর author। User profile update হলে **প্রতিটা embedded copy খুঁজে খুঁজে** rewrite করতে হবে।

| | Normalized ✅ | Nested ❌ |
|---|---|---|
| User update | `usersById[id]` একবার বদলান → সব জায়গায় প্রতিফলিত | প্রতিটা কপি খুঁজে update |
| Reaction/share | একটা canonical Post record update | একাধিক কপি sync |
| আরো post load | ID আর entity **merge** | Nested blob **append** (duplicate ঝুঁকি) |
| Memory | কম (duplicate নেই) | বেশি |
| শুরুতে সহজ? | একটু setup লাগে | হ্যাঁ, কিন্তু পরে ঝামেলা |

⚠️ **Feed-কে full post object-এর nested array হিসেবে model করবেন না।** ভালো default: post ID-র ordered list + canonical post, user, media entity — home feed, post detail, comments সব জায়গায় reuse।

### 🔥 Normalization কোথায় হবে — Server না Client?
Server থেকে data normalized আকারে আসতেই হবে এমন না। দুই উপায়:
1. **Server compact normalized payload দেয়** (`{ posts: [...], users: [...], media: [...] }`)
2. **Data access layer nested response normalize করে** store-এ লেখে।

| | Nested → Client normalize | Server normalize |
|---|---|---|
| API সরলতা | ✅ বেশি সহজ | |
| দুর্বল device | | ✅ client-এর CPU বাঁচে |
| বড় production feed | | ✅ সাধারণত এটা |

📖 Further reading: "Making Instagram.com faster: Part 3 — cache first"

### 🧪 Merge উদাহরণ (Exercise থেকে — খুব গুরুত্বপূর্ণ!)

**অবস্থা:** feed-এ `postIds: ['p3', 'p2']`। পরের পুরোনো page-এ এলো post `p2`, `p1` আর user `u7`-এর updated record।

| অপারেশন | সঠিক? | কেন |
|---|---|---|
| `postIds`-এ শুধু `p1` append, order রেখে, repeated `p2` skip | ✅ | Feed order ঠিক থাকে, duplicate নেই → `['p3','p2','p1']` |
| পুরোনো post-এ পুরোনো `u7` data রাখা, নতুনটা শুধু এই page-এর জন্য | ❌ | একই user-এর দুই version = inconsistency |
| ফেরত আসা post-গুলো `postsById`-এ insert/update (key = post ID) | ✅ | Upsert — canonical record এক জায়গায় |
| দুটো nested post object সরাসরি feed array-তে append | ❌ | Denormalized + `p2` duplicate |
| নতুন `u7` field `usersById.u7`-তে merge | ✅ | যত post `u7` reference করে, সবাই update পাবে |

💡 **মনে রাখার trick:** "**IDs append (dedupe), entities upsert**"

---

## 5. Interface Definition (API)

### 5.1 কোন boundary-তে কোন API

| Source → Destination | API type | কাজ |
|---|---|---|
| Server → Data access | HTTP | Feed posts, single post, mutation response ফেরত |
| Data access → Server | HTTP | Feed ও single-post data request |
| Data access → Server | HTTP | Post creation, media upload, reaction, share mutation পাঠানো |
| Data access → Store | JavaScript | Server response normalize করে entities ও pagination state লেখা |
| Store → View | JavaScript | Render-ready state — feed posts, reactions, drafts, freshness |

### 🔐 Identity: `userId` parameter পাঠাবেন না!

> ⚠️ Client-এর পাঠানো `userId` কখনো identity-র source of truth হতে পারে না। Identity আসবে **session cookie** বা **auth token** থেকে।

🤔 **কেন?** কেউ `GET /feed?userId=অন্যকারো_id` পাঠিয়ে অন্যের personalized feed দেখে ফেলতে পারে (এটাকে **IDOR — Insecure Direct Object Reference** বলে)। Session-এ ভরসা করলে security ভুল হয় না, আর "caller কে বলে দাবি করছে" তার ভিত্তিতে API আলাদা আচরণ করে না।

### 5.2 Feed fetch API

| Field | Value |
|---|---|
| HTTP Method | `GET` |
| Path | `/feed` |
| Description | User-এর feed result fetch করে |
| Parameters (সাধারণত) | `count`, `cursor`, `direction` (`older` / `newer`) |

🤔 **একই API তিন কাজে:**
1. Initial page load
2. নিচে infinite scroll (`direction=older`)
3. Stale session-এ background-এ নতুন post check (`direction=newer`)

**উদাহরণ request/response (illustrative):**
```http
GET /feed?count=10&cursor=eyJnIjoiZzQyIi...&direction=older
Cookie: session=...
```
```json
{
  "postIds": ["p9", "p8", "p7"],
  "posts": [ { "id": "p9", "authorId": "u1", "...": "..." } ],
  "users": [ { "id": "u1", "name": "Rahim", "...": "..." } ],
  "media": [],
  "pagination": {
    "olderCursor": "eyJ...",
    "newerCursor": "eyJ...",
    "hasOlder": true,
    "hasNewer": false,
    "generation": "g42"
  }
}
```

### 5.3 Pagination Approaches — Offset vs Cursor

#### 📄 Offset-based
- `?offset=20&limit=10` → প্রথম ২০টার পরের ১০টা।
- ✅ সহজ, implement করা সহজ, নির্দিষ্ট page-এ jump করা যায়।
- ❌ Dataset বড় বা ঘন ঘন বদলালে **অবিশ্বস্ত** — নতুন post ঢুকলে offset সরে যায় → **duplicate বা missing**।
- ❌ বড় offset-এ database-কে অনেক record **skip** করতে হয় → ধীর।

#### 🧭 Cursor-based
- কোনো unique identifier (post ID / timestamp) **cursor** হিসেবে দুই page-এর boundary চিহ্নিত করে।
- "offset 20-এর পরের 10টা" না, বরং "**post X-এর পরের 10টা**"।
- ✅ Stable ও efficient — query-র সময় dataset-এর size বা ordering-এর উপর নির্ভর করে না।

### 🎬 উদাহরণ (খুব গুরুত্বপূর্ণ — interview-এ বোর্ডে আঁকবেন!)

Page size = 3। প্রথম page fetch হয়েছে: **F, E, D**। এর মধ্যে নতুন post **H, G** এসেছে।

```
সময় t1 (প্রথম fetch):      [F, E, D] | C, B, A
সময় t2 (H, G যোগ হলো):   H, G, F, E, D, C, B, A
```

**Offset-based** (`offset=3, limit=3`):
```
index:  0  1  2  3  4  5  6  7
        H  G  F [E  D  C] B  A
                 ↑ offset 3
ফলাফল: E, D, C   ❌ E আর D duplicate!
```

**Cursor-based** (`after=D, limit=3`):
```
H  G  F  E  D | [C  B  A]
              ↑ cursor = D
ফলাফল: C, B, A   ✅ সঠিক!
```

| | Offset | Cursor |
|---|---|---|
| Insert হলে | Duplicate/missing ❌ | Stable ✅ |
| বড় dataset performance | ধীর (skip) ❌ | দ্রুত (index seek) ✅ |
| Page নম্বরে jump | ✅ | ❌ |
| Bidirectional (উপরে/নিচে) | কঠিন | ✅ সহজ |
| কোথায় মানায় | Search result, admin table (static, page-number) | **News feed, chat, timeline** |

### 🔥 Cursor-এর senior-level detail
> "Cursor হবে **opaque** এবং **feed generation + পুরো stable ordering tuple + unique tie-breaker**-এর সাথে bound।"

ভেঙে বলি:
- **Opaque** — client cursor-এর ভেতরে কী আছে জানে না বা parse করে না (সাধারণত base64 encoded)। Server ভেতরের format বদলাতে পারে, client ভাঙবে না।
- **Stable ordering tuple** — যেমন `(score, createdAt)`। শুধু timestamp দিয়ে sort করলে...
- **Unique tie-breaker** — দুটো post-এর একই timestamp হলে কোনটা আগে? তাই শেষে `postId` যোগ করি: `(score, createdAt, postId)`। এতে boundary কখনো অস্পষ্ট হয় না।
- **Generation** — Cursor উপরে নতুন insert সামলাতে পারে যদি order না বদলায়। কিন্তু server **re-rank** করলে (generation বদলালে) পুরোনো cursor অর্থহীন → client-কে **explicit refresh/restart** path দিতে হবে।

**আরো আলোচনা হলে:** cursor কীভাবে **expire** হয়, আর failed page-কে client কীভাবে retry করে **already-loaded page না হারিয়ে**।

✅ **Bidirectional navigation:** নিচে scroll করে পুরোনো post, আর আলাদাভাবে উপরে stale হলে নতুন post check — কিছু re-fetch বা skip ছাড়াই।

Cursor pagination + infinite scroll + background prefetch → feed সবসময় continuous ও responsive।

📖 Reference: "Evolving API Pagination at Slack"

### 5.4 Dynamic Loading Count

API-তে configurable `count`/`limit` থাকে — viewport-এর উচ্চতা অনুযায়ী কতটা post আনব ঠিক করা যায়।

| পরিস্থিতি | কী করব |
|---|---|
| **CSR** flow-এ প্রথম request client থেকে | Request-এর আগে `window.innerHeight` পড়ে সঠিক size-এ initial page চাই |
| **SSR**-এ initial response | Server viewport height জানে না → একটু **overfetch** করে |
| পরের fetch | মাপা viewport height অনুযায়ী adapt |

💡 যেমন: viewport 900px, গড় post height 300px → ৩টা দেখা যায় → overscan সহ ~৫–৬টা আনি।

### 5.5 HTTP Caching, Deduplication, Idempotency

Data access layer-ই caching, coalescing আর write semantics enforce করে।

#### 🔒 Caching ও privacy
- Personalized feed response-এ **`Cache-Control: private`** — যাতে CDN/shared proxy অন্য user-কে দিয়ে না দেয়।
- যেকোনো persisted data (HTTP cache, Service Worker cache, query cache, outbox) **authenticated account দিয়ে namespace** করতে হবে, আর **logout বা account switch-এ clear/quarantine**।

🤔 **কেন?** Shared computer-এ এক user logout করার পর অন্য user login করলে আগের জনের feed cache থেকে দেখানো চলবে না!

#### 🔁 Reads: coalescing আর cancel
- **In-flight coalescing** — একই request একসাথে দুবার গেলে একটাই network call, দুজনেই একই result পায়।
- **`AbortController`** — পুরোনো/বাতিল (superseded) request cancel করা, যাতে পুরোনো response পরে এসে নতুন state overwrite না করে।

#### ✍️ Writes (reactions): আলাদা নিয়ম
Reaction হলো আলাদা আলাদা **mutation** — coalesce করা যাবে না।
- **Per post serialize** করুন, অথবা **client sequence/version** যোগ করুন।
- **Stale response ignore** করুন।
- সর্বশেষ **authoritative server version** থেকে reconcile করুন।

> 🎬 **উদাহরণ:** User দ্রুত Like → Love → Like করল। তিনটা request গেল। Network-এ Love-এর response সবার শেষে এলো। Sequence না থাকলে UI ভুল করে "Love" দেখাবে! Sequence number থাকলে বুঝব seq 2 < seq 3, তাই ignore।

#### 🔑 Idempotency Keys
> 🎯 **"প্রতিটা mutating request-এ submit-এর মুহূর্তে idempotency key লাগাব।"**

🤔 **Idempotent মানে?** একই অপারেশন একবার করলে বা দশবার করলে ফলাফল একই। যেমন লিফটের বোতাম — বারবার চাপলেও লিফট একবারই আসে।

**সমস্যা:** Post creation, reaction, share retry হতে পারে — client নিজে, Service Worker reconnect-এর পর, বা flaky network-এ কোনো proxy। Server যদি প্রতিবার নতুন post বানায় → **duplicate post!**

**সমাধান:**
- Client একটা key (যেমন UUID) বানায়, request body-তে বা `Idempotency-Key` header-এ পাঠায়।
- Server একই key দুবার দেখলে **একই write** হিসেবে ধরে, **মূল result ফেরত দেয়**, নতুন post বানায় না।

🔥 **Critical detail:** Key তৈরি করুন **user submit করার মুহূর্তে**, **request পাঠানোর মুহূর্তে না**। তাহলে যেকোনো retry (client, Service Worker, network layer) **একই key** বহন করবে।

```ts
// ✅ সঠিক
function onSubmit(draft) {
  const idempotencyKey = crypto.randomUUID(); // submit-এর সময়
  outbox.add({ draft, idempotencyKey });
  send(draft, idempotencyKey);
}

// ❌ ভুল — প্রতি retry-তে নতুন key = duplicate post
async function send(draft) {
  const key = crypto.randomUUID();
  await fetch('/posts', { headers: { 'Idempotency-Key': key }, ... });
}
```

### 5.6 অন্যান্য Endpoints

সবই **session দিয়ে viewer-scoped** — কোনোটাই caller-এর `userId` নেবে না।

| Endpoint | কাজ |
|---|---|
| `GET /posts/{postId}` | Single post surface বা permalink page |
| `PUT /posts/{postId}/reaction` | Viewer-এর reaction set/change (body: `{ type: 'love' }`) |
| `DELETE /posts/{postId}/reaction` | Viewer-এর reaction remove |

🤔 **Reaction-এ কেন `PUT`, `POST` না?** `PUT` স্বভাবতই idempotent — "আমার reaction = love" দুবার set করলেও একই অবস্থা। `POST /like` দুবার হলে দুটো like হয়ে যেতে পারত।

### 5.7 Post Creation

| Field | Value |
|---|---|
| HTTP Method | `POST` |
| Path | `/posts` |
| Description | নতুন post তৈরি |
| Parameters | `{ body: { text, entities }, mediaIds: [...] }` |

নতুন post নিজের feed-এ আর friend-দের feed-এ দেখাবে। Parameter-এর detail সাধারণত interview-এর মূল আলোচ্য না।

#### 📸 Media থাকলে — দুই ধাপ
1. আগে আলাদা endpoint-এ upload শুরু: `POST /media/uploads` → response-এ **media ID** বা **presigned upload URL**।
2. তারপর post creation payload-এ সেই **media ID** দিন।

> 🤔 **Presigned URL কী?** Server একটা সাময়িক, signed URL দেয় যেটা দিয়ে client **সরাসরি blob storage-এ** (যেমন S3) file upload করতে পারে — app server-এর মধ্য দিয়ে না গিয়ে। ফলে বড় upload app server-কে ব্যস্ত রাখে না, আর post creation ছোট JSON request থাকে।

- Interview-level flow-এ ধরে নিন: upload service binary **verify ও process** করার পরেই `mediaId` post creation-এ ব্যবহারযোগ্য হয়।
- সরলতার জন্য ধরে নিন attachment সরাসরি app server-এ upload হয়ে `mediaId` ফেরত আসে।

🎯 "Media binary আগে upload, তারপর `mediaId` দিয়ে post create।"

#### Response format
Response-এ শুধু post আর তার referenced entities — client সরাসরি normalized store-এ লিখতে পারে:

```json
{
  "post": {
    "id": "124",
    "authorId": "456",
    "body": { "text": "Hello world", "entities": [] },
    "mediaIds": ["m_1"],
    "engagementSummary": {
      "reactions": { "like": 20, "love": 0, "haha": 15, "wow": 0, "sad": 0, "angry": 0 },
      "totalReactions": 35,
      "commentCount": 0,
      "shareCount": 0
    },
    "viewerReaction": null,
    "viewerHasShared": false,
    "createdAt": "2021-05-10T09:39:43Z"
  },
  "users": [
    { "id": "456", "name": "John Doe", "handle": "johndoe",
      "profilePhotoUrl": "https://www.example.com/john.jpg",
      "isVerified": false, "relationshipToViewer": { "isFriend": true } }
  ],
  "media": [
    { "id": "m_1", "src": "https://www.example.com/feed-images.jpg",
      "alt": "An image alt", "width": 1200, "height": 800 }
  ]
}
```

**Client যা করবে:**
1. `users` → `usersById`-এ merge
2. `media` → `mediaById`-এ merge
3. নতুন post ID feed-এর `postIds`-এর **শুরুতে prepend**

### 🚀 Post Creation Flow (Optimistic UI সহ)

```
User (Composer)   Client (store+data access)   Media upload    Post creation
     │                     │                        │                │
     │─ Submit draft ─────▶│                        │                │
     │  (text + image)     │                        │                │
     │                     │─ feed-এর উপরে          │                │
     │                     │  optimistic post বসাও  │                │
     │                     │─ Upload binary ───────▶│                │
     │                     │◀── verified mediaId ───│                │
     │                     │─ Create post with mediaId ─────────────▶│
     │                     │◀── normalized { post, users, media } ───│
     │                     │─ entities merge,                        │
     │                     │  temp id → real id replace              │
```

### 🧪 Reconciliation (Exercise — খুব গুরুত্বপূর্ণ)
নতুন post temp ID নিয়ে সাথে সাথে দেখালো। পরে server accepted post + canonical user/media দিল। কোন ধাপগুলো duplicate/inconsistency এড়ায়?

| ধাপ | সঠিক? | কেন |
|---|---|---|
| Server-এর count আলাদা হলেও local predicted reaction/share count রাখা | ❌ | Server summary-তে concurrent activity বা validation থাকতে পারে; optimistic count authoritative না |
| Temp post রেখে returned post-কে দ্বিতীয় item হিসেবে prepend | ❌ | একই logical write-এর দুটো entry = দৃশ্যমান duplicate |
| Returned post, user, media → নিজ নিজ canonical collection-এ upsert | ✅ | Accepted post পুরোনো optimistic data ধরে রাখে না |
| Feed order-এ temp ID-কে **একই position-এ** canonical ID দিয়ে replace | ✅ | Position ঠিক থাকে, feed-এ একটাই representation |
| Stable client identity আর দৃশ্যমান **pending status** সহ একটা temp post insert | ✅ | Response কোন placeholder replace করবে স্পষ্ট, user বোঝে এখনো save হয়নি |

---

## 6. Deep Dive: Feed List

> 🎯 **মনে রাখবেন:** Optimization section সাধারণত interviewer জিজ্ঞেস করলে তবেই গভীরে যাবেন। প্রথমে core architecture শেষ করুন।

### Optimization এলাকাগুলোর overview
| এলাকা | কী নিয়ে |
|---|---|
| **Feed list** | Virtualization, infinite scroll, loading indicator, scroll restoration, stale feed, cross-tab invalidation |
| **Feed post** | Data-driven renderer loading, mentions/hashtags, rich text, images, optimistic updates, timestamps, icons, truncation |
| **Composer** | Rich text, safe paste, entity serialization, lazy tools |
| **Networking** | Error, offline read, outbox write, retry, idempotency |
| **Comments & live** | Comment pagination, optimistic comment, real-time delivery |
| **Performance** | Core Web Vitals, budgets, JS loading, main-thread, measurement |
| **Accessibility** | Feed semantics, keyboard, focus, live regions, reduced motion |
| **i18n** | RTL, bidi text, pluralization, localized count |
| **Telemetry** | Impression, dwell time, RUM, error reporting, feature flags |

Feed list = যে container-এর ভেতরে সব feed post থাকে। API-তে pagination ঠিক হওয়ার পর এখানে মূল চিন্তা: **লম্বা list efficient-ভাবে render করা আর scroll smooth রাখা।**

---

### 6.1 Virtualized Lists (Virtualization / Windowing)

#### 😰 সমস্যা
- Infinite scroll-এ feed একটা লম্বা, দীর্ঘস্থায়ী scroll container।
- যত নিচে যাবেন, তত post DOM-এ যোগ হয়। প্রতিটা post-এর DOM structure জটিল (avatar, text, image, buttons...)।
- Social media app দীর্ঘক্ষণ খোলা থাকে (বিশেষ করে SPA) → DOM size দ্রুত বাড়ে → **DOM size, rendering, browser memory** — সবখানে performance সমস্যা।

> 💡 ধরুন user ৩০ মিনিটে ৫০০ post scroll করল, প্রতিটায় ~২০০ DOM node → **১,০০,০০০ node!** Browser হাঁপিয়ে যাবে।

#### ✅ সমাধান
Virtualized list শুধু **viewport-এর ভেতরের post + অল্প overscan window** render করে।

**Facebook যা করে:** Off-screen post-এর content সরিয়ে ফেলে একটা **spacer `<div>`** বসায়, যার inline height (যেমন `style="height: 300px"`) আসল content-এর **মাপা height**-এর সমান। ফলে scroll position ঠিক থাকে, কিন্তু ভারী subtree DOM থেকে চলে যায়।

```
   ┌──────────────────┐
   │ <div h=300px/>   │  ← spacer (আগে এখানে post ছিল)
   │ <div h=450px/>   │  ← spacer
   ├──────────────────┤ ─┐
   │  overscan post   │  │
   ├──────────────────┤  │
   │ ▓ VISIBLE POST ▓ │  │ viewport + overscan
   │ ▓ VISIBLE POST ▓ │  │ (এখানে আসল DOM)
   ├──────────────────┤  │
   │  overscan post   │  │
   ├──────────────────┤ ─┘
   │ <div h=280px/>   │  ← spacer
   └──────────────────┘
```

**লাভ:**
- **Browser painting** — কম DOM node, কম layout computation।
- **Virtual DOM reconciliation** — React-এর মতো framework-এ (Facebook React দিয়েই feed render করে) খালি subtree-র সাথে diff সস্তা, real DOM mutation কম।

Facebook আর Twitter দুটোই virtualized list ব্যবহার করে।

#### 🔥 Virtualization-এর চ্যালেঞ্জ
- প্রতিটা item-এর **stable key** দরকার।
- **Measured height** সাবধানে track করতে হয় — কারণ:
  - Text বিভিন্ন layout-এ বিভিন্নভাবে wrap হয়
  - Media asynchronously load হয়
- তাই লাগে: spacer element, **measurement cache**, আর image dimension জানা গেলে **recomputation**।
- লাভ শুধু কম DOM node না — **কম layout thrashing**, আর লম্বা session-এ predictable scroll performance।

> 🤔 **Layout thrashing কী?** JS বারবার DOM পড়ে (যেমন `offsetHeight`) আর লেখে (style বদলায়) পর্যায়ক্রমে — প্রতিবার browser-কে layout আবার হিসাব করতে হয়। এতে frame drop হয়, scroll জ্যাংকি লাগে।

#### ⚠️ Virtualization-এর দুটো side effect
1. **Keyboard focus হারানো:** Focused element scroll করে window-এর বাইরে গেলে unmount হয় → focus হারায়। যেমন user reaction menu খুলে scroll করল। সমাধান: সম্প্রতি focused item **mounted রাখা**, অথবা remount হলে **programmatically focus restore**।
2. **Find-in-page (Ctrl/Cmd+F) কাজ করে না:** Browser শুধু DOM-এ থাকা content খোঁজে। Window-এর বাইরের content অদৃশ্য। সমাধান: **in-app search**, অথবা Ctrl+F keydown বুঝে **overscan window বাড়ানো**।

---

### 6.2 Infinite Scrolling

**Basic:** User লোড হওয়া feed-এর শেষে পৌঁছালে পরের set fetch। সমস্যা: user loading indicator দেখে, একটু অপেক্ষা করতে হয়।

**ভালো:** User **নিচে পৌঁছানোর আগেই** পরের set load শুরু → user কখনো loading দেখেই না।

- **Trigger distance ≈ ১ viewport height** — বেশিরভাগ ক্ষেত্রে যথেষ্ট।
  - খুব কম → user নিচে পৌঁছে অপেক্ষা করবে
  - খুব বেশি → অপ্রয়োজনীয় fetch (false positive), bandwidth নষ্ট
- 🔥 **Dynamic distance:** network speed আর user কত দ্রুত scroll করছে তার ভিত্তিতে হিসাব।

#### দুই উপায় (দুটোতেই feed-এর নিচে একটা **marker element**):

**১. Scroll event listen করা**
```js
// ❌ পুরোনো উপায়
window.addEventListener('scroll', throttle(() => {
  const rect = marker.getBoundingClientRect(); // forced layout!
  if (rect.top < window.innerHeight * 2) loadMore();
}, 200));
```
(বা `setInterval` timer দিয়ে check)

**২. Intersection Observer API ✅**
```js
// ✅ Preferred
const observer = new IntersectionObserver(
  ([entry]) => { if (entry.isIntersecting) loadMore(); },
  { rootMargin: '0px 0px 100% 0px' } // ~১ viewport আগে trigger
);
observer.observe(marker);
```

🤔 **কেন Intersection Observer ভালো?**
- Scroll handler **synchronously** চলে, প্রতিটা scroll-এ।
- `getBoundingClientRect()` **forced layout** ঘটাতে পারে (browser-কে তখনই layout হিসাব করতে বাধ্য করে)।
- Intersection Observer-এ **browser নিজে visibility check batch করে** আর callback দেয় — আপনার code প্রতি scroll-এ layout poll করে না।
- এটা native browser API।

💡 একই infrastructure দিয়ে **prefetch** — boundary-তে পৌঁছানোর একটু আগে পরের page আনা।

---

### 6.3 Loading Indicators

খুব দ্রুত scroll করা user-দের জন্য, prefetch শুরু হলেও request হয়তো এখনো ফেরেনি → loading indicator দেখাতে হবে।

| Spinner ❌ | Skeleton placeholder ✅ |
|---|---|
| একটা ঘূর্ণায়মান চাকা | Post-এর structure-এর মতো ধূসর box (avatar circle, text lines, image box) |
| Layout জানে না | **Expected layout reserve করে** |
| Content এলে বড় jump (CLS) | Content কম jump করে swap হয় |
| User কিছু scan করতে পারে না | User তখনই structure scan করতে পারে |

- উপরে হালকা **shimmer effect** দেওয়া যায় (Facebook-এর মতো), কিন্তু **আসল গুরুত্বপূর্ণ** হলো layout reserve করা।
- `prefers-reduced-motion` থাকলে shimmer বন্ধ (Section 12)।

---

### 6.4 Scroll Position Preserve (Remount-এ)

**Scenario:** User feed → post detail page → back। Feed-এ ঠিক আগের জায়গায় ফিরতে হবে।

**SPA-তে কীভাবে:** Feed list data **আর scroll position** client store-এ cache থাকে। Feed-এ ফিরলে store থেকে পড়ে সাথে সাথে আগের position-এ দেখাই — **server round-trip লাগে না**। Back যাওয়াটা instant লাগে।

#### 🔥 Dynamic feed-এর জন্য senior approach
শুধু raw **pixel position** (যেমন `scrollY = 4520`) রাখা যথেষ্ট না — কারণ উপরের post-এর height বদলাতে পারে (image load হলো, নতুন post ঢুকল)।

বরং রাখুন:
1. **Stable anchor post ID** — কোন post viewport-এর উপরে ছিল
2. **Within-post offset** — সেই post-এর কতটা scroll হয়েছিল
3. **Feed generation**

**Restore:** item measurement stable হওয়ার **পরে** restore করুন। Pixel offset শুধু **fallback**।

(Restoration আর remeasurement-এর race condition — interviewer জিজ্ঞেস করলে তবেই।)

---

### 6.5 Stale Feeds

**Scenario:** User feed tab খুলে রেখে ঘণ্টার পর ঘণ্টা refresh করে না। ততক্ষণে অনেক নতুন post এসেছে — loaded feed **stale**।

| Approach | কীভাবে | সমস্যা/সুবিধা |
|---|---|---|
| **১. Refresh prompt / force refresh** | Last fetched timestamp কয়েক ঘণ্টার বেশি পুরোনো হলে refresh করতে বলা বা refetch। নতুন feed এলে পুরোনোটা memory থেকে সরিয়ে memory মুক্ত। | Facebook (লেখার সময়) একটা নির্দিষ্ট সময় পর **force refresh করে top-এ scroll** করে দেয় |
| **২. Auto-prepend** | নতুন post নিজে নিজে উপরে যোগ | ⚠️ User পড়ার মাঝে content সরে যায়, scroll position রক্ষায় অনেক সতর্কতা |
| **৩. "New posts available" banner** ✅ | Background-এ নতুন post fetch, উপরে banner দেখানো; click করলে merge | Reading position ঠিক থাকে, **user নিয়ন্ত্রণ পায়** — বেশিরভাগ feed product এটা করে |

> ⚠️ **User পড়ার সময় চুপচাপ নতুন post prepend করবেন না।** Banner বেশি নিরাপদ।

#### 🔥 Server-driven invalidation
Time-based staleness অর্ধেক গল্প। Backend live-update channel দিয়ে client-কে বলতে পারে "তোমার feed পুরোনো":
- একটা **version / high-water-mark** push করে, client নিজেরটার সাথে মেলায়, অথবা
- নির্দিষ্ট **entity update** সরাসরি পাঠায়।

ফলে viral post-এ প্রতি সেকেন্ডে হাজার reaction, বা কোনো post **removed** হলে — পরের refresh check-এর জন্য অপেক্ষা করতে হয় না।

> 🤔 **High-water-mark কী?** বন্যার সময় দেয়ালে পানির সর্বোচ্চ দাগ। এখানে: "server-এ সবচেয়ে নতুন version নম্বর 1052"; client-এর কাছে 1040 থাকলে বোঝে সে পিছিয়ে।

#### 🔥 Cross-tab problem
User দুটো tab খোলা রেখেছে। এক tab-এ react দিল → অন্য tab stale।

- **`BroadcastChannel`** দিয়ে পাঠানো যায় একটা **versioned entity patch**, অথবা শুধু **ID/version** যেটা দেখে অন্য tab refetch করে।
- ⚠️ এটা per-tab memory **shared** করে না। Locally আবার পড়তে চাইলে লাগবে **IndexedDB**-এর মতো shared backing store।
- ⚠️ Shared storage একা অন্য tab-কে **notify করে না**। BroadcastChannel (বা equivalent) ছাড়া এক tab-এর reaction অন্য tab-এ stale থাকবে যতক্ষণ না user সেখানে interact করে।

```js
const ch = new BroadcastChannel('feed-sync');
// Tab A: react দেওয়ার পর
ch.postMessage({ type: 'post:patch', id: 'p9', version: 17, viewerReaction: 'love' });
// Tab B
ch.onmessage = ({ data }) => {
  if (data.version > store.postsById[data.id]?.version) applyPatch(data);
};
```

🎯 "Optimistic update-এর সাথে একটা **cross-tab invalidation signal** জুড়ে দেব।"

---

## 7. Deep Dive: Feed Post Optimizations

Feed post = একটা post element — author, timestamp, content, like/comment buttons।

### 7.1 Data-Driven Dependencies (শুধু দরকারি code load)

#### 😰 সমস্যা
- Post অনেক format-এর: text, image, video, poll... বাস্তবে **Facebook feed ৫০+ post format** support করে!
- প্রতিটার আলাদা rendering code।
- সব format-এর code upfront load → বেশিরভাগ user-এর feed-এ সব format থাকে না → অনেক **unused JavaScript** → performance খারাপ।
- Data আসার পর lazy load? সম্ভব, কিন্তু **extra network round-trip** লাগে (আগে data, তারপর বুঝলাম কোন component লাগবে, তারপর component আনলাম)।

#### ✅ Facebook-এর সমাধান: Relay-এর `@match` আর `@module`

- **Relay** = JavaScript-based **GraphQL client**। React component-গুলো GraphQL দিয়ে নিজেই declare করে কোন data field লাগবে।
- **Data-driven dependencies:** GraphQL payload-এর সাথে metadata আসে — **কোন renderer module এই data-র জন্য মানানসই**। Client তারপর সেই module dynamically load করে।

```graphql
# Sample GraphQL query — data-driven dependencies
... on Post {
  content @match {
    ...TextPostFragment  @module(name: "TextComponent.react")
    ...ImagePostFragment @module(name: "ImageComponent.react")
  }
}
```

🤔 **কীভাবে কাজ করে:**
- `@match` → Relay-কে বলে selection-টা **type-conditional**।
- প্রতিটা fragment-এর সাথে `@module(name: ...)` → কোন component সেই type render করবে।
- Query-র সময় **server** মিলে যাওয়া data branch বেছে নেয়, আর payload-এর সাথে **module metadata** ফেরত দেয়।
- Client শুধু **যে renderer সত্যিই লাগবে** সেটা dynamically load করে।

```
Client (Relay)        GraphQL server          JS modules CDN
     │── Query with @match/@module ──▶│                │
     │◀── Data + chosen module name ──│                │
     │── Lazy-load TextComponent.react (শুধু matched) ─▶│
     │◀──────────────── Module ────────────────────────│
     │ Render post with matched component
```

💡 এই ধারণা post format-এর বাইরেও — **hover card, richer composer tools**, interaction-heavy widget initial bundle-এর বাইরে রেখে user intent দেখালে load।

#### ⚠️ Caveat: Data-then-code waterfall
Dynamic renderer chunk একটা waterfall বানাতে পারে (data → তারপর code)। সমাধান: **common above-the-fold renderer** (text, image) **Tier 2 loading**-এর অংশ রাখা বা initial feed payload দেখে **prefetch** — যাতে প্রথম দৃশ্যমান post দ্বিতীয় round-trip-এর জন্য অপেক্ষা না করে।

#### 🧪 Exercise
Feed response প্রতিটা post-এর format বলে দেয়; বিরল format প্রথম স্ক্রিনে কম আসে। কী করবেন?
| Option | সঠিক? |
|---|---|
| Response-এ থাকা format-এর renderer module load, likely above-the-fold module prefetch | ✅ |
| বিরল format-এর জন্য client renderer ছাড়া server HTML fragment ফেরত | ❌ (XSS ঝুঁকি, interactivity নেই, অসামঞ্জস্য) |
| সব renderer initial bundle-এ, যাতে কখনো অপেক্ষা না হয় | ❌ (unused JS, LCP খারাপ) |
| প্রতিটা post card mount হওয়ার পর তার renderer request, অন্য card already load করলেও | ❌ (waterfall + duplicate request) |

📖 Source: "Rebuilding our tech stack for the new Facebook.com"

---

### 7.2 Mentions/Hashtags Rendering

Post-এর text শুধু plain text না — mention (`@HBO Max`) আর hashtag (`#AboutLastNight`) থাকে। (Article-এ Stephen Curry-র একটা post উদাহরণ — তিনি একটা hashtag আর HBO Max page mention করেছিলেন।) Message এমন format-এ store করতে হবে যাতে এই metadata থাকে।

#### Format-গুলোর তুলনা

**১. Entity ranges ✅ (Recommended)**
Plaintext একবার store, সাথে metadata — কোন character range mention/hashtag/link।

```json
{
  "text": "Check out @greatfrontend at https://www.greatfrontend.com #webdev",
  "entities": [
    { "type": "mention", "start": 10, "end": 24, "userId": "u_99" },
    { "type": "link",    "start": 28, "end": 57, "url": "https://www.greatfrontend.com" },
    { "type": "hashtag", "start": 58, "end": 65 }
  ]
}
```
- ✅ Compact (text একবার), যেকোনো client-এ render সহজ
- ❌ Edit কঠিন (character যোগ/বাদে index update) — কিন্তু এটা **composer-এর সমস্যা, storage-এর না**। Editor ভেতরে tree model রেখে API boundary-তে entity range-এ serialize করতে পারে।
- Server/client contract-এর জন্য ভালো default।

> 🔥 **`start` inclusive, `end` exclusive** — half-open range, `String.prototype.slice` semantics-এর মতো। `"Check out @greatfrontend".slice(10, 24)` = `"@greatfrontend"`। Convention স্পষ্ট না বললে off-by-one ভুল চুপচাপ mention/link boundary ভেঙে দেয়।

**২. Custom syntax**
Entity range standard হওয়ার আগে: `[[#1234: HBO Max]]` — entity ID + display text (Facebook-এ user display text customize করতে পারে)। Hashtag-এর জন্য syntax-ই লাগে না, render-এর সময় `#word` regex যথেষ্ট। Rich entity type বাড়ানোর পরিকল্পনা না থাকলে হালকা সমাধান।

**৩. Rich text editor format (reference)**
Lexical, TipTap, Slate নিজস্ব serialization ব্যবহার করে — সাধারণত **block of text + ID-keyed entity side table**। Meta-র পুরোনো **Draft.js** (এখন deprecated) shape-এর ভালো উদাহরণ: `RawDraftContentState` = block-এর array (raw text + character offset-এ entity range) + আলাদা `entityMap`। নতুন entity type-এ সহজে বাড়ে, কিন্তু wire-এ entity range-এর চেয়ে **verbose** — তাই editor tree-based হলেও contract-এ compact entity range ভালো।

**৪. HTML format ❌ (Anti-pattern)**
Server-এ already-rendered HTML store করা:
- **সরাসরি XSS vector**
- API web-specific markup-এ বাঁধা → iOS, Android, non-web client-এ reuse কঠিন
- পরে mention/hashtag re-decorate কঠিন

| Format | Compact | Multi-platform | Extensible | Safe |
|---|---|---|---|---|
| Entity ranges ✅ | ✅ | ✅ | ✅ | ✅ |
| Custom syntax | ✅ | ✅ | ❌ | ✅ (parse সাবধানে) |
| Editor format | ❌ verbose | ✅ | ✅ | ✅ |
| HTML ❌ | মাঝারি | ❌ | ❌ | ❌ XSS |

---

### 7.3 Rich Text নিরাপদে Render (XSS প্রতিরোধ)

Entity-range payload **storage-level** XSS-এর দরজা বন্ধ করে, কিন্তু **render-time**-এর সব দরজা না। Feed render করে user-এর text, user-এর link URL, কখনো user-এর media caption — প্রতিটাই সম্ভাব্য attack vector।

> 🤔 **XSS (Cross-Site Scripting) কী?** Attacker নিজের লেখা script অন্য user-এর browser-এ চালিয়ে দেয় — যেমন post-এ `<img src=x onerror="steal(document.cookie)">` লিখল, আর আপনার app সেটা HTML হিসেবে render করল।

| প্রতিরক্ষা | কী করবেন |
|---|---|
| **১. Plaintext output-encode** | React/Vue/Svelte text interpolation-এ default-ভাবে escape করে। Danger আবার ঢোকে শুধু `dangerouslySetInnerHTML` (বা `v-html`, `innerHTML`)-এর মতো raw HTML API দিয়ে। এড়িয়ে চলুন; একান্ত লাগলে **DOMPurify** দিয়ে sanitize। |
| **২. URL scheme validate** | `mention` বা `link` entity-তে `javascript:`, `data:`, `vbscript:` URL থাকতে পারে যেটা click করলে script চলে। `<a href>`-এ বসানোর আগে **allowlist: শুধু `http`, `https`, `mailto`**। |
| **৩. Outbound link harden** | নতুন tab-এ খোলা প্রতিটা link-এ `rel="noopener noreferrer"` — যাতে `window.opener` দিয়ে **tab-nabbing** না হয়। `target="_blank"` শুধু UX সত্যিই চাইলে। |
| **৪. Content Security Policy (CSP)** | `default-src 'self'`, কড়া `script-src`, আর `img-src`-এ শুধু product-এর media CDN — **defence-in-depth** (শেষ প্রতিরক্ষা স্তর)। |

```js
const SAFE = new Set(['http:', 'https:', 'mailto:']);
function safeHref(raw) {
  try {
    const u = new URL(raw, location.origin);
    return SAFE.has(u.protocol) ? u.href : null;
  } catch { return null; }
}
```

> 🤔 **Tab-nabbing কী?** নতুন tab-এ খোলা malicious page `window.opener.location = 'fake-login.com'` করে আপনার মূল tab-কে চুপচাপ fake login page-এ বদলে দেয়।

---

### 7.4 Images Rendering

| Technique | ব্যাখ্যা |
|---|---|
| **CDN** | Image CDN থেকে serve — ব্যবহারকারীর কাছের server, দ্রুত |
| **Modern formats** | **AVIF**, **WebP** — JPEG/PNG-এর চেয়ে অনেক ভালো compression। পুরোনো browser-এর জন্য `<picture>` দিয়ে fallback |
| **Alt text** | `<img>`-এ সঠিক `alt`। Facebook ML/Computer Vision দিয়ে user image-এর alt তৈরি করে; এখন Generative AI-ও ভালো পারে। 🔥 কিন্তু **author-এর দেওয়া context আগে**; generated description হবে **editable fallback** |
| **Lazy loading** | প্রথম viewport-এর সম্ভাব্য **LCP image eagerly** load; offscreen image-এ `loading="lazy"`। বেশি নিয়ন্ত্রণ চাইলে (viewport-এ ঢোকার একটু আগে load) `IntersectionObserver` |
| **Screen-based loading** | Media CDN stored source আর intrinsic dimension থেকে stable candidate বানাবে; `srcset` বা `<picture>` দিয়ে device-এর জন্য সবচেয়ে উপযুক্ত file |
| **Space reserve** | Payload-এ image dimension (`width`, `height`) → `<img>`-এ attribute অথবা CSS `aspect-ratio` → browser আগেই layout box হিসাব করে → **CLS কমে** |
| **Network-adaptive** | ভালো connection/WiFi: আসন্ন offscreen image **prefetch**। খারাপ connection: low-res placeholder, user click করলে high-res |
| **Progressive placeholder** | Blurred preview, **LQIP / BlurHash** — media আসছে এটা user তখনই বোঝে |

```html
<img
  src="https://cdn.example.com/m_1/800.webp"
  srcset="https://cdn.example.com/m_1/400.webp 400w,
          https://cdn.example.com/m_1/800.webp 800w,
          https://cdn.example.com/m_1/1200.webp 1200w"
  sizes="(max-width: 600px) 100vw, 600px"
  width="1200" height="800"
  loading="lazy" decoding="async"
  alt="সমুদ্রসৈকতে সূর্যাস্ত" />
```

#### 📤 Upload side (Composer)
Bytes device ছাড়ার আগে:
1. **Metadata strip** — Camera **EXIF**-এ GPS location আর device identifier থাকে! `<canvas>`-এ re-encode করলে EXIF মুছে যায়।
2. **Resize/compress** — বড় photo ছোট করে bandwidth বাঁচানো।

> 🔥 এগুলো **privacy আর bandwidth optimization, trust boundary না।** Server-কে নিজেই আবার metadata strip, file type/size validate, malware/content safety check করতে হবে — কারণ attacker client বাইপাস করে সরাসরি API call করতে পারে।

Video support এলেও একই নীতি: poster frame, deferred playback, adaptive streaming।

---

### 7.5 Initial Render-এ যা লাগে না, তা Lazy Load

Post-এর অনেক interaction initial render-এ দরকার নেই:
- **Reactions popover** (Like-এ hover করলে যে emoji bar আসে)
- উপরে-ডানে **ellipsis (…) menu** — save, hide, report-এর মতো অতিরিক্ত action
- **Hover cards** / profile preview

**কখন download করব:**
- Browser **idle** থাকলে (lower-priority task) — `requestIdleCallback`
- **On demand** — user hover বা click করলে
- **একটু আগে** — pointer down বা route hover-এ prefetch

এগুলো Facebook loading-tier model-এ **Tier 3** dependency (Section 11)।

---

### 7.6 Optimistic Updates

> **সংজ্ঞা:** Server response-এর অপেক্ষা না করে client **সাথে সাথে** updated state দেখায়, ধরে নেয় request সফল হবে। ব্যর্থ হলে **rollback**।

Feed-এ: reaction দিলে সাথে সাথে নতুন reaction আর count দেখানো।

```
User          Client (store + view)               Server
 │── Click reaction ─▶│                               │
 │                    │ optimistic update apply        │
 │◀── UI-তে নতুন reaction + count ──│                 │
 │                    │── Send reaction mutation ─────▶│
 │        ┌─ [Success] ────────────────────────────────┐
 │        │           │◀── { viewerReaction,           │
 │        │           │      engagementSummary } ──────│
 │        │           │ Reconcile, confirmed           │
 │        ├─ [Failure] ────────────────────────────────┤
 │        │           │◀────────── Error ──────────────│
 │◀───────│ Revert UI, error toast দেখাও               │
```

Share আর post creation-এও একই technique। Normalized store-এ optimistic update শুধু **একটা canonical record** বদলায় → সব view একসাথে update।

Built-in support: **Relay, SWR, TanStack Query** (আগে React Query)।

```ts
// TanStack Query উদাহরণ (সংক্ষেপে)
useMutation({
  mutationFn: ({ postId, type }) => api.setReaction(postId, type, idemKey),
  onMutate: async ({ postId, type }) => {
    const prev = store.postsById[postId];
    store.patchPost(postId, applyReaction(prev, type)); // optimistic
    return { prev };
  },
  onError: (_e, { postId }, ctx) => {
    store.postsById[postId] = ctx.prev;                // rollback
    toast('Reaction দেওয়া যায়নি, আবার চেষ্টা করুন');
  },
  onSuccess: (res, { postId }) => store.patchPost(postId, res), // server authoritative
});
```

#### 🔥 Optimistic update-এর নিয়মগুলো
| নিয়ম | ব্যাখ্যা |
|---|---|
| **Server response সবসময় authoritative** | Server-এর `engagementSummary` local predicted count-কে replace করবে (অন্যরাও একই সময়ে react দিতে পারে) |
| **Racing mutations** | একই post-এ দ্রুত পরপর mutation → per-post serialize বা sequence number; stale response ignore |
| **Offline writes** | Outbox-এ রাখুন (Section 9), pending দেখান |
| **Retry** | **Idempotency keys** দিয়ে duplicate এড়ান |

---

### 7.7 Timestamp Rendering

দুই সমস্যা: **localization** আর **stale relative timestamp**।

#### 🌍 Multilingual timestamps
| Approach | সুবিধা | অসুবিধা |
|---|---|---|
| **Server raw timestamp দেয়, client format করে** | Server সরল, flexible | Client-এ formatting rule/library লাগে |
| **Server translated string দেয়** | Client-এ formatting rule ship করতে হয় না | Server processing, relative time পুরোনো হয়ে যায় |
| **Browser `Intl` API** ✅ | Built-in, কোনো library লাগে না | — |

```js
const date = new Date(Date.UTC(2021, 11, 20, 3, 23, 16, 738));

new Intl.DateTimeFormat('zh-CN', { dateStyle: 'full', timeStyle: 'long' }).format(date);
// "2021年12月20日星期一 GMT+8 11:23:16"

new Intl.RelativeTimeFormat('zh-CN', { numeric: 'always', style: 'long' }).format(-1, 'day');
// "1天前"

// বাংলায়!
new Intl.RelativeTimeFormat('bn', { numeric: 'auto' }).format(-3, 'minute');
// "৩ মিনিট আগে"
```

#### ⏰ Relative timestamp stale হয়ে যায়
"3 minutes ago" দেখানো post — tab খোলা থাকলে এক ঘণ্টা পরেও "3 minutes ago"! 

✅ **সমাধান:** কম-frequency timer (যেমন প্রতি মিনিটে) দিয়ে **সাম্প্রতিক** relative timestamp refresh। পুরোনো post ("2 weeks ago") অত ঘন ঘন বদলায় না, ওগুলো skip করা যায়।

🔥 Bonus: `<time datetime="2021-05-10T09:39:43Z" title="...">3 minutes ago</time>` — machine-readable + hover-এ পূর্ণ তারিখ।

---

### 7.8 Icon Rendering

Like, comment, share button-এ icon লাগে।

| Approach | ✅ Pros | ❌ Cons |
|---|---|---|
| **Separate image** | Implement করা সহজ | প্রতি image-এ আলাদা download request |
| **Spritesheet** | এক HTTP request-এ সব icon | Setup জটিল |
| **Icon fonts** | Scalable, crisp | Glyph text character হিসেবে render হয় (প্রায়ই Unicode Private Use Area) → screen reader বিভ্রান্ত; font load fail হলে খালি box; FOIT |
| **SVG (file)** | Scalable, crisp, cacheable | Download-এর সময় flicker; প্রতি image-এ এক request |
| **Inlined SVG** ✅ | Scalable, crisp, flicker নেই, CSS দিয়ে রং বদলানো যায় | আলাদাভাবে cacheable না; বারবার থাকলে HTML/JS payload বাড়ে |

Facebook আর Twitter **inlined SVG** ব্যবহার করে — এখনকার trend।

---

### 7.9 Post Truncation

- খুব লম্বা post truncate করে **"See more"** button-এর পেছনে বাকিটা।
- অনেক activity থাকলে count **abbreviate**:
  - ✅ Good: "John, Mary and **103K** others"
  - ❌ Bad: "John, Mary and **103,312** others"
- এই summary line **server বা client** যেকোনো জায়গায় বানানো যায়। Client-এ বানালে locale-aware (`Intl.NumberFormat` compact notation, `Intl.ListFormat`); server-এ বানালে client সরল কিন্তু localization server-এ।

```js
new Intl.NumberFormat('en', { notation: 'compact' }).format(103312); // "103K"
new Intl.NumberFormat('bn', { notation: 'compact' }).format(103312); // "১.০৩ লা" (locale অনুযায়ী)
new Intl.ListFormat('en', { type: 'conjunction' }).format(['John', 'Mary', '103K others']);
// "John, Mary, and 103K others"
```

🔥 CSS দিয়ে truncate: `-webkit-line-clamp: 5` — কিন্তু তাহলে পুরো text DOM-এ থাকে (accessibility-র জন্য ভালো, screen reader পুরোটা পড়তে পারে)।

---

## 8. Deep Dive: Feed Composer

Composer = যেখানে user নতুন post লেখে ও submit করে। মূল চিন্তা: rich text editing, নিরাপদ paste, entity serialization, আর optional tools lazy load।

### 8.1 Hashtag/Mention-এর জন্য Rich Text

Composer-এ WYSIWYG (What You See Is What You Get) অভিজ্ঞতা চাই — mention আর hashtag লেখার সময়ই highlighted দেখাবে। সাধারণ `<input>` বা `<textarea>`-এ শুধু plain text, এটা সম্ভব না।

**`contenteditable`** attribute দিলে যেকোনো element editable হয় (Ctrl/Cmd+B দিয়ে bold পর্যন্ত!)।

⚠️ **কিন্তু production-এ `contenteditable="true"` সরাসরি ব্যবহার ভালো না** — এর অনেক সমস্যা:
- Browser ভেদে আলাদা আচরণ (Enter চাপলে `<div>`, `<p>` নাকি `<br>`?)
- Undo/redo stack নিয়ন্ত্রণ নেই
- Selection/cursor management কঠিন
- IME (বাংলা/জাপানি/চাইনিজ input method) এর সাথে bug
- Paste-এ অজানা HTML ঢুকে পড়ে

> 🎯 **`contenteditable` একটা browser primitive, পূর্ণ editor না।** এর উপরে battle-tested editor framework বসান।

#### 🛡️ Composer-ও একটা XSS entry point!
`paste` আর `drop` event অন্য page বা document থেকে HTML বয়ে আনতে পারে (`text/html` clipboard data-তে `<script>`, `onerror`, tracking pixel...)।

**নিয়ম:** `text/plain` গ্রহণ করুন, অথবা `text/html` **স্পষ্টভাবে sanitize** করে editor model-এ ঢোকান — **live editor-এ ঢোকার আগেই**।

```js
editor.addEventListener('paste', (e) => {
  e.preventDefault();
  const text = e.clipboardData.getData('text/plain');
  editor.insertText(text); // editor model-এর API দিয়ে
});
```

#### Editor library
| Library | মন্তব্য |
|---|---|
| **Draft.js** | Meta-র, এখন deprecated |
| **Lexical** ✅ | Meta-র নতুন, Facebook এখন এটা ব্যবহার করে |
| **TipTap** | ProseMirror-এর উপর, জনপ্রিয় |
| **Slate** | Customizable, React-friendly |

#### 🔥 Editor internal model ≠ Wire format
Composer ভেতরে **rich tree model** রাখতে পারে (selection, undo-র জন্য সুবিধাজনক), কিন্তু API আর storage-এ **compact entity range** ভালো। Submit-এর সময় tree → `{ text, entities }` serialize।

```
Editor tree (ভেতরে)          →  serialize  →   Wire format (API)
Paragraph                                     { text: "Hi @Rahim #dhaka",
 ├ Text "Hi "                                   entities: [
 ├ Mention(u_7) "@Rahim"                          {type:"mention",start:3,end:9,userId:"u_7"},
 ├ Text " "                                       {type:"hashtag",start:10,end:16} ] }
 └ Hashtag "#dhaka"
```

📖 Source: "Facebook open sources rich text editor framework Draft.js"

### 8.2 Lazy Load Dependencies

Post-এর মতো composer-এও অনেক format, যেগুলোর আলাদা code লাগে। অ-জরুরি feature on demand load:
- Image uploader
- GIF picker
- Emoji picker
- Sticker picker
- Background images

🤔 **কেন?** অনেক user এগুলো কখনো খোলেই না → **interaction-based loading**-এর আদর্শ candidate। Button-এ hover/focus-এ prefetch করলে click-এ দেরি লাগে না।

```js
const loadEmojiPicker = () => import('./EmojiPicker');
emojiBtn.addEventListener('pointerenter', loadEmojiPicker, { once: true }); // prefetch
emojiBtn.addEventListener('click', async () => (await loadEmojiPicker()).open());
```

### 🧪 Exercise
Composer mention/hashtag support করে; user অবিশ্বস্ত page থেকে paste করে।
| Option | সঠিক? | কেন |
|---|---|---|
| শুধু দৃশ্যমান text store, submit-এ regex দিয়ে mention/hashtag অনুমান | ❌ | Mention-এর `userId` হারায় (একই নামে অনেকে) |
| Pasted HTML live editor-এ ঢুকতে দেওয়া, শুধু submit-এর আগে sanitize | ❌ | Live editor-এই XSS চলে যেতে পারে |
| Entity-র জন্য editor model, paste-এ plain text বা স্পষ্ট sanitized markup | ✅ | নিরাপদ ও structured |
| Bare `contenteditable` আর তার `innerHTML`-কে authoritative draft ধরা | ❌ | অনিরাপদ, অসামঞ্জস্যপূর্ণ |

---

## 9. Networking, Resilience, Offline, Retries

User connectivity হারাতে পারে, network বদলাতে পারে (WiFi → mobile data), request pending থাকা অবস্থায় tab বন্ধ করতে পারে। Client-কে error, offline read, outbox-backed write, retry, idempotency সামলাতে হবে যাতে **action হারিয়ে না যায়**।

### 9.1 Error States
- Network request fail হলে বা connection না থাকলে **স্পষ্টভাবে error state** দেখান।
- **Initial load fail** (কিছুই দেখানোর নেই) → ছোট ব্যাখ্যা + **Retry button** সহ fallback।
- **Transient failure** (pagination page fail, reaction drop) → **already-loaded post রেখে দিন**, failed page/mutation-এর পাশে retry বা rollback।

### 🧪 Exercise
| Option | সঠিক? |
|---|---|
| Existing post রেখে failed page/mutation-এ retry বা rollback | ✅ |
| Rejected optimistic reaction রেখে চুপচাপ চিরকাল retry | ❌ (ভুল state দেখায়, infinite loop) |
| Initial-load fallback, সংক্ষিপ্ত ব্যাখ্যা ও retry action | ✅ |
| পরের page fail হলে সব loaded post মুছে ফেলা | ❌ (ভয়ংকর UX) |

### 9.2 Offline Reading

**Service Worker** হলো ভিত্তি:
- First load-এ **app shell cache** → পরের visit-এ instant boot।
- সাম্প্রতিক feed page আর সম্প্রতি দেখা post cache (যেমন IndexedDB-তে) → offline-এও দেখানো যায়।
- **Stale-while-revalidate:** cached content সাথে সাথে দেখাও, background-এ server-এ নতুন আছে কিনা check।

> 🤔 **Service Worker কী?** Browser আর network-এর মাঝে বসা একটা background script — একটা proxy-র মতো। Request ধরে cache থেকে উত্তর দিতে পারে, tab বন্ধ থাকলেও কাজ করতে পারে।

⚠️ **Persisted feed data authenticated account দিয়ে namespace করুন, logout/account switch-এ clear বা quarantine।**

**খরচ:** একটু বাড়তি UI complexity — যেমন "আপনি offline, পুরোনো content দেখছেন" banner, আর কোন জিনিস stale তা বোঝানো।

### 9.3 Offline Writing — Outbox

Text-only write-এর জন্য **account-scoped outbox** (IndexedDB-তে) pending mutation আর **idempotency key** রাখে, যাতে connection drop বা tab close-এর পরেও টিকে থাকে।

```
User      Client (store+view)      Outbox (IndexedDB)      Server
 │── Submit post ─▶│                       │                  │
 │                 │── Persist pending ───▶│                  │
 │                 │   (idempotency key)   │                  │
 │                 │ feed top-এ optimistic post                │
 │                 │── Send create-post (idempotency key) ───▶│
 │   ┌─ [Online & success] ─────────────────────────────────┐ │
 │   │             │◀────── { post, users, media } ────────── │
 │   │             │── Remove from outbox ▶│                  │
 │   │             │ optimistic id → server id                │
 │   ├─ [Offline / transient failure] ──────────────────────┤ │
 │   │             │ pending indicator সহ optimistic post রাখো │
 │   │             │       Retry-এর জন্য entry রেখে দাও        │
```

- **Background Sync API** দিয়ে tab বন্ধ হওয়ার পরেও Service Worker outbox flush করতে পারে — তবে **browser support সীমিত** (মূলত Chromium)। বাকিদের জন্য: পরের বার app খুললে বা `online` event-এ flush।
- **Media upload** বড় ও জটিল — সাধারণত "best-effort" outbox শুধু text-only write-এর জন্য।

🎯 "Optimistic write + outbox + idempotency key — best-effort outbox text write-কে অনেক connection drop আর tab close থেকে বাঁচায়, আর idempotency key নিশ্চিত করে replay-তে duplicate হবে না।"

### 9.4 Retry Strategy

Retry policy নির্ভর করে: **HTTP method, idempotency, failure-এর অর্থ, আর server hint**-এর উপর।

| Situation | কী করবেন |
|---|---|
| Network error / timeout / `5xx` | **Bounded exponential backoff + jitter** দিয়ে retry |
| `429 Too Many Requests` / `503 Service Unavailable` | **`Retry-After` header** মানুন |
| `401 Unauthorized` | Retry না! Re-authenticate (token refresh / login) |
| `404 Not Found`, `400`, অন্যান্য `4xx` | Retry না — আবার পাঠালেও একই ফল। User-কে জানান / rollback |
| Non-idempotent write (key ছাড়া) | Blind retry করবেন না — duplicate ঝুঁকি |

> 🤔 **Exponential backoff + jitter কী?** প্রতিবার ব্যর্থ হলে অপেক্ষা দ্বিগুণ: 1s → 2s → 4s → 8s (একটা max-এ cap, আর max attempt সীমিত = "bounded")। **Jitter** = একটু random যোগ করা, যাতে লাখো client একসাথে একই মুহূর্তে retry করে server-কে আবার ডুবিয়ে না দেয় (**thundering herd** সমস্যা)।

```js
async function withRetry(fn, { max = 4, base = 500, cap = 8000 } = {}) {
  for (let attempt = 0; ; attempt++) {
    try { return await fn(); }
    catch (err) {
      const retriable = !err.status || err.status >= 500 || err.status === 429;
      if (!retriable || attempt >= max) throw err;
      const retryAfter = Number(err.headers?.get('Retry-After')) * 1000;
      const delay = retryAfter || Math.random() * Math.min(cap, base * 2 ** attempt); // full jitter
      await new Promise(r => setTimeout(r, delay));
    }
  }
}
```

API section-এর **request deduplication** আর **idempotency key**-এর সাথে মিলিয়ে → write path টেকসই হয়।

---

## 10. Comments ও Live Updates

### 10.1 Feed Comments
Post-এর মতোই নিয়ম:
- Comment list-এ **cursor-based pagination**।
- Comment draft/edit post draft/edit-এর মতো।
- Comment input-এ emoji/sticker picker **lazy load**।
- **Optimistic updates:**
  - নতুন comment সাথে সাথে list-এ append।
  - নতুন reaction আর count সাথে সাথে দেখানো।

🔥 এখানেই **আলাদা single-post surface** কাজে আসে — home feed হালকা থাকে (শুধু comment count + ১-২টা preview), আর পুরো comment thread single-post page-এ।

### 10.2 Live Comment Updates

> ⚠️ **Advanced topic.** Initial design-এ paginated comment load যথেষ্ট। Real-time শুধু interviewer চাইলে।

Live update মানে refresh ছাড়াই নতুন comment আর reaction count দেখা।

#### চার উপায়

| Technique | কীভাবে | ✅ | ❌ |
|---|---|---|---|
| **Short polling** | Client নির্দিষ্ট interval-এ (যেমন প্রতি ৫s) request পাঠায় | সবচেয়ে সহজ, সব জায়গায় চলে | অনেক খালি response, latency = interval, server load |
| **Long polling** | Request খোলা থাকে যতক্ষণ না নতুন data আসে (বা timeout), তারপর client আবার request | কম খালি response, প্রায় real-time | প্রতিবার নতুন HTTP request, server-এ অনেক open connection |
| **Server-Sent Events (SSE)** | একটা HTTP connection-এ server → client **একমুখী** push (`EventSource`) | Standard, auto-reconnect, **`Last-Event-ID`** দিয়ে missed event resume | শুধু server→client; client→server-এর জন্য আলাদা HTTP |
| **WebSockets** | একটা দীর্ঘস্থায়ী connection-এ **full-duplex** (দুই দিকে) | দুই দিকে কম latency, multiplexing | জটিল (reconnect, heartbeat, scaling, load balancer নিজে handle) |

💡 **উপমা:**
- Short polling = প্রতি ৫ মিনিটে পোস্ট অফিসে গিয়ে "চিঠি এসেছে?" জিজ্ঞেস করা
- Long polling = পোস্ট অফিসে বসে থাকা যতক্ষণ না চিঠি আসে
- SSE = বাড়িতে পত্রিকার subscription — শুধু তারা পাঠায়
- WebSocket = ফোন কল — দুজনেই যখন খুশি কথা বলতে পারে

### ✅ সিদ্ধান্ত: Facebook-scale feed-এ **WebSockets** default

🤔 **কেন?** Feed-এ **দুই দিকের traffic** লাগে — subscription management ("এখন post p9 আর p12 দেখছি, subscribe করো", "p3 থেকে unsubscribe") আর acknowledgment। একই socket **multiplex** করে comment update, reaction count, typing indicator — সব post জুড়ে।

**SSE কোথায়?** যেখানে **শুধু push** লাগে (যেমন notification count) — সহজ, HTTP-friendly, `Last-Event-ID` দিয়ে resume।

🔥 Production-এ WebSocket-এর উপরে **application-specific protocol** থাকে — subscription, sequence number, ack, heartbeat, reconnect-এ resume।

### 🔥 Live update-এর দুটো গুরুত্বপূর্ণ optimization

**১. শুধু visible post-এ subscribe**
Viewport-এর বাইরে চলে যাওয়া post-এর update fetch করা অপচয়। Intersection Observer দিয়ে post দৃশ্যমান হলে **subscribe**, বাইরে গেলে **unsubscribe**।

**২. Hot post throttle**
সব post সমান না। Celebrity, politician, breaking news-এর post-এ প্রতি সেকেন্ডে হাজার comment/reaction। প্রতিটা live push করলে client আর server দুজনেই ডুববে।
- **Count-only update**-এ নামিয়ে আনুন ("1.2K new comments") — প্রতিটা comment না।
- Update **batch/throttle** করুন (যেমন প্রতি ২–৫ সেকেন্ডে একবার)।

🎯 "Live updates visible post-এ scope করব, আর hot post-এ throttle করে count-only update দেব।"

---

## 11. Performance ও Metrics

দীর্ঘস্থায়ী, interaction-heavy feed মাপতে হবে **Core Web Vitals** দিয়ে — যেটা user আসলে অনুভব করে।

### 11.1 Core Web Vitals

| Metric | পূর্ণ নাম | মাপে | "Good" (p75) |
|---|---|---|---|
| **LCP** | Largest Contentful Paint | সবচেয়ে বড় content (প্রথম post-এর image/text) কত দ্রুত দেখা গেল | ≤ **2.5s** |
| **INP** | Interaction to Next Paint | Click/tap/key-এর পর পরের frame paint হতে কত সময় (পুরো session-এর worst-ish interaction) | ≤ **200ms** |
| **CLS** | Cumulative Layout Shift | Content কতটা অপ্রত্যাশিতভাবে সরে গেল | ≤ **0.1** |

🔥 **INP হলো initial load-এর পর সবচেয়ে গুরুত্বপূর্ণ metric।** Feed session দশ মিনিট পর্যন্ত চলে — শত শত reaction, menu click, composer typing। দ্রুত load হলো কিন্তু react দিলে ৫০০ms আটকে থাকে → user experience fail।

> 🤔 **p75 কী?** ১০০ জন user-এর মধ্যে ৭৫তম জনের অভিজ্ঞতা। মানে ৭৫% user-এর জন্য এই সংখ্যা বা তার চেয়ে ভালো হতে হবে।

### 11.2 Performance Budgets

Concrete target থাকলে tradeoff মূল্যায়ন সহজ। Interview-level reasonable budget:

| ধরন | Budget (উদাহরণ) |
|---|---|
| **User-facing (p75, mid-range mobile)** | LCP ≤ 2.5s, INP ≤ 200ms, CLS ≤ 0.1 |
| **Critical JS (initial route)** | ছোট রাখুন — যেমন ~১৫০–২০০KB compressed-এর মধ্যে |
| **Initial feed payload** | শুধু প্রথম screen-এর post (দেখুন dynamic count) |
| **Long tasks** | Main thread-এ ৫০ms-এর বেশি task এড়ানো |

🔥 **Resource budget আর user-facing metric আলাদাভাবে track করুন।** JS bundle size CI-তে check (বাড়লে build fail), আর real user-এর LCP/INP আলাদা dashboard-এ।

### 11.3 এ পর্যন্ত আলোচিত Performance Techniques (Recap)

| Technique | কী উন্নত করে |
|---|---|
| **Virtualization** | Off-screen post DOM-এর বাইরে, spacer scroll position রাখে |
| **Intersection Observer** | Infinite-scroll trigger, prefetch boundary, lazy media, impression visibility |
| **Skeleton + reserved media dimension** | Perceived wait কম, layout shift নেই |
| **Scroll restoration + cached entities** | Feed↔detail navigation instant |
| **Adaptive request sizing** | Viewport height দেখে initial `count` — overfetch ছাড়াই screen ভরা |
| **Short-lived caching + revalidation** | সাম্প্রতিক feed data সাথে সাথে paint, background-এ নতুন check |
| **Request dedup + cancellation** | Duplicate fetch নেই, superseded response store-এ লেখা হয় না |
| **Data-driven post renderers** | শুধু feed-এ থাকা format-এর JS |
| **Image optimization** | CDN, modern format, responsive source, lazy load, progressive placeholder |
| **Lazy interaction code** | Reaction picker, hover card, menu, composer tools initial path-এর বাইরে |
| **Service Worker cached reads** | Repeat visit ও offline-এ app shell, সাম্প্রতিক feed |
| **Optimistic updates + offline outbox** | Write instant লাগে, retry/flaky network-এও সঠিক |

এগুলো ভিন্ন ভিন্ন অংশ উন্নত করে: first content (LCP), scroll smoothness, visual stability (CLS), interaction latency (INP), resilience।

### 11.4 JavaScript Loading Strategy

বড় feed app অনেক JS ship করে। প্রশ্ন শুধু **কতটা code** না, বরং **কোন code কখন** load হবে।

#### 🔥 Facebook-এর ৩-Tier Model

| Tier | কী থাকে | উদ্দেশ্য |
|---|---|---|
| **Tier 1** | App shell, feed skeleton, critical layout CSS | প্রথম visual response — **pixels on screen** |
| **Tier 2** | Above-the-fold feed rendering, common text/image post renderer, Like-এর মতো basic action | দৃশ্যমান feed **সম্পূর্ণ ও interactive** |
| **Tier 3** | যা এখনকার pixel-এ প্রভাব ফেলে না — reaction picker, hover card, comment composer, analytics, menus | পরে, idle-এ বা intent দেখালে |

💡 **মনে রাখুন:** *"Tier 1 = দেখাও, Tier 2 = কাজ করাও, Tier 3 = বাকি সব পরে"*

📖 Source: "Rebuilding our tech stack for the new Facebook.com"

#### Code splitting-এর ধরন
| ধরন | কী |
|---|---|
| **Route-level chunks** | Post detail, profile, notifications, settings — user যেতে পারে এমন হলে তবেই load |
| **Data-driven renderer chunks** | Feed payload-এ যে post format এসেছে শুধু তার renderer |
| **Interaction-triggered chunks** | Reaction picker, hover card, media editor, composer tools — intent দেখালে |
| **Idle/intent prefetch** | Hover, pointer intent, idle time-এ prefetch — কিন্তু **device capability আর network দেখে gate** (Save-Data, slow 2G-তে prefetch নয়) |

⚠️ **Tradeoff:** Code splitting initial JS কমিয়ে **LCP-তে সাহায্য করে**, কিন্তু lazy feature-এর প্রথম tap-এ chunk download করতে হলে **INP খারাপ** হতে পারে। তাই **intent-এ prefetch** জরুরি।

### 11.5 Main-Thread ও Rendering Performance

Critical bytes নিয়ন্ত্রণে আসার পর **INP রক্ষা** করুন:
- উপযুক্ত computation **main thread-এর বাইরে** (Web Worker) — যেমন বড় feed payload normalize/parse।
- লম্বা কাজ ভেঙে **yield** করুন — `scheduler.postTask()` (বা `scheduler.yield()`, `setTimeout(0)`), যাতে user input-এর মাঝে browser সাড়া দিতে পারে।
- Virtualization আর Intersection Observer একই কারণে জরুরি — `onScroll` handler আর `getBoundingClientRect()` main thread আটকায়।

```js
// লম্বা কাজ chunk করে yield
for (const chunk of chunks(posts, 20)) {
  normalizeAndStore(chunk);
  await scheduler.yield?.() ?? new Promise(r => setTimeout(r, 0));
}
```

**`content-visibility: auto`** — যেসব off-screen container পুরো virtualize করা যায় না, তাদের জন্য একটা secondary primitive। Browser off-screen element-এর rendering (layout/paint) skip করে। সাথে **`contain-intrinsic-size`** দিন যাতে placeholder size থাকে আর scrollbar লাফায় না।

```css
.feed-post {
  content-visibility: auto;
  contain-intrinsic-size: auto 400px;
}
```

### 11.6 Measurement Loop

- **`web-vitals`** library (Google) real browser থেকে LCP, INP, CLS দেয় → analytics-এ পাঠান।
- Lab tool (Lighthouse, DevTools Performance panel) + **Field data (RUM)** দুটোই।
- 🎯 **"INP track করব, শুধু LCP না।"** দ্রুত land করা feed যদি reaction বা menu-তে ধীর সাড়া দেয়, তাহলেও UX fail।

```js
import { onLCP, onINP, onCLS } from 'web-vitals';
const send = (m) => navigator.sendBeacon('/rum', JSON.stringify(m));
onLCP(send); onINP(send); onCLS(send);
```

### 🧪 Exercise
Feed LCP target পূরণ করে, কিন্তু লম্বা session-এ reaction আর composer INP miss করে। Profiling-এ দেখা গেল বড় DOM আর main-thread-এ payload processing।
| Option | সঠিক? |
|---|---|
| Off-screen post virtualize, serializable processing main thread-এর বাইরে, কাজের মাঝে yield, field INP মাপা | ✅ |
| Initial page size কমিয়ে lab LCP validate, long-session window আর payload processing যেমন আছে | ❌ (ভুল সমস্যা সমাধান) |
| পরের page আর media আরো aggressive prefetch, processing synchronous রাখা | ❌ (main thread আরো ব্যস্ত) |
| Reaction/composer code initial bundle-এ, payload processing যেমন আছে | ❌ (LCP খারাপ, মূল কারণ ঠিক হয় না) |

---

## 12. Accessibility (a11y)

> 🎯 Accessibility **core feed design-এর অংশ**, পরে যোগ করার জিনিস না — কারণ infinite scroll, live update, virtualization, আর dense interactive post সবই keyboard আর screen-reader user-দের জন্য নতুন সমস্যা তৈরি করে।

### 12.1 Feed List
| কী করবেন | কেন |
|---|---|
| Feed container-এ **`role="feed"`** | Assistive technology বোঝে এটা scrollable article-এর list, নতুন item যোগ হয় |
| **`aria-label="News Feed"`** (বা অনুরূপ স্পষ্ট label) | Surface চিহ্নিত করা যায় |
| Document-এর শুরুর দিকে **skip link** | Keyboard/screen-reader user সরাসরি feed-এ বা feed পার হয়ে যেতে পারে (অসীম feed-এ আটকে না থাকে) |
| প্রতিটা `article`-এ absolute **`aria-posinset`**, জানা থাকলে সঠিক **`aria-setsize`** (না জানলে `-1`), আর article যোগ/সরানোর সময় feed-এ **`aria-busy="true"`** | Virtualization-এ DOM-এ মাত্র ১০টা থাকলেও screen reader বলে "post 47 of 200"; busy-তে মাঝপথের পরিবর্তন announce হয় না |

### 12.2 Feed Posts
| কী করবেন | কেন |
|---|---|
| প্রতিটা post-এ **`role="article"`** | Post-এর boundary বোঝা যায় |
| **`aria-labelledby="<author-name-id>"`** | Screen reader post-এ গেলে author-এর নাম বলে |
| Interactive control keyboard-reachable, সঠিক `role`; শুধু দরকারি element-এ `tabindex="0"` | Tab order পরিষ্কার |
| Post-detail-এ গেলে heading বা main content-এ `tabindex="-1"` দিয়ে focus সরানো | SPA navigation-এ focus পুরোনো জায়গায় হারিয়ে যায় না |
| **Native element** — `<button>`, `<a>` — clickable `<div>`-এর বদলে | Keyboard, focus, role সব built-in |

```html
<main>
  <a href="#after-feed" class="skip-link">Skip feed</a>
  <div role="feed" aria-label="News Feed" aria-busy="false">
    <article aria-labelledby="author-p9" aria-posinset="47" aria-setsize="-1" tabindex="0">
      <h3 id="author-p9">Rahim Uddin</h3>
      <p>আজকের ঢাকা...</p>
      <button aria-label="Like" aria-pressed="false">👍</button>
    </article>
  </div>
  <div id="after-feed"></div>
</main>
```

### 12.3 Feed Interactions
- Reaction, menu আর অন্যান্য control **pointer ছাড়া** ব্যবহারযোগ্য হতে হবে।
- Facebook-এ feed-specific **keyboard shortcut** আছে (যেমন `J`/`K` দিয়ে post-এর মধ্যে যাওয়া, `L` দিয়ে like; Shift+? দিয়ে list দেখা যায়)। কিন্তু এগুলো power-user enhancement — **standard keyboard navigation-এর পরিপূরক, বদলি না**।
- Facebook-এ "Like" button-এ hover করলে বেশি reaction option আসে। ⚠️ **Hover-only affordance keyboard user-এর জন্য অচল** — focus বা নির্দিষ্ট key (Enter/Space long-press বা arrow) দিয়েও reaction menu খোলা যেতে হবে।
- **Icon-only button**-এ `aria-label` (যেমন Twitter-এর শুধু icon button)।
- **Visible focus indicator** কখনো সরাবেন না (`outline: none` ❌) — user বোঝে কোথায় আছে। `:focus-visible` ব্যবহার করুন।
- **Touch target:** 44×44 CSS pixel একটা শক্তিশালী **AAA** design target; WCAG 2.2-এর **AA minimum 24×24** (নির্দিষ্ট spacing exception সহ)।

📖 Source: "Making Facebook.com accessible to as many people as possible"

### 12.4 Dynamic Updates ও Motion
| পরিস্থিতি | কী করবেন |
|---|---|
| Stale-feed banner ("New posts available") | **`aria-live="polite"`** region-এ — screen reader "3 new posts available" বলবে, কিন্তু user-এর পড়া শেষ হওয়ার পরে |
| আগে render হওয়া post-এ reaction count বদলানো | Control-এর **accessible name update** করুন ("Like, 1,204 reactions") — কিন্তু **প্রতিটা count change live region দিয়ে announce করবেন না** (শব্দদূষণ!) |
| Failed submission, connection error | Polite রাখুন অথবা affected control-এর সাথে যুক্ত করুন (`aria-describedby`)। **`aria-live="assertive"`** শুধু সত্যিই urgent হলে |
| **`prefers-reduced-motion`** | Shimmer animation, reaction-popover tween, scroll-restoration transition বন্ধ |
| Virtualization-এ focused element unmount | **Focus preserve বা restore** — reaction menu খোলা অবস্থায় scroll হলে, item mounted রাখুন বা remount-এ focus ফেরান |

```css
@media (prefers-reduced-motion: reduce) {
  .skeleton { animation: none; }
  * { scroll-behavior: auto !important; transition: none !important; }
}
```

🎯 "Feed update **politely** announce করব; motion হবে opt-in।"

### 🧪 Exercise
Screen-reader user feed-এর মাঝের একটা post পড়ছে, এমন সময় ৩টা নতুন post আর অনেক reaction count update এলো।
| Option | সঠিক? |
|---|---|
| প্রতিটা reaction-count update **assertive** live region-এ | ❌ (অবিরাম বাধা) |
| তিনটা post সাথে সাথে prepend করে programmatically top-এ scroll | ❌ (পড়ার জায়গা হারায়) |
| Background-এ fetch, "3 new posts available" control `aria-live="polite"`-এ, user চাইলে merge | ✅ |
| Reduced motion চাইলে insertion আর scroll animation এড়ানো | ✅ |
| Reaction control-এর accessible name update, প্রতিটা count live region দিয়ে না | ✅ |

---

## 13. Internationalization (i18n)

Global product-কে সব ভাষা, script, আর layout direction-এ সঠিক render করতে হবে — আর **`Intl`** API এর বেশিরভাগ কাজ বিনা খরচে করে দেয়।

| বিষয় | কী করবেন |
|---|---|
| **RTL layout mirroring** | Arabic, Hebrew, Farsi-র মতো right-to-left script-এ feed chrome (avatar, button) উল্টাতে হবে। Style লিখুন **CSS logical properties** দিয়ে — `margin-inline-start`, `padding-inline`, `inset-inline` — `left`/`right`-এর বদলে। Root-এ `<html dir="rtl">` |
| **Post-এর ভেতরে bidirectional text** | একটা post প্রায়ই script মেশায় (English post-এ Arabic উদ্ধৃতি)। User-authored post body-তে **`dir="auto"`** — browser প্রথম strong character দেখে direction ঠিক করে। (`<bdi>` দিয়ে inline নাম isolate) |
| **Pluralization** | Reaction/comment count আর "X others" string-এ `count === 1 ? 'like' : 'likes'` ❌ — অনেক ভাষায় ২-এর বেশি plural form (Arabic-এ ৬টা, Russian-এ ৩টা)! **`Intl.PluralRules`** / ICU message format ✅ |
| **Number ও list formatting** | **`Intl.NumberFormat`** — "1.2K" / "১২ হাজার" / "1,2 тыс."; **`Intl.ListFormat`** — "John, Mary and 3 others" ভাষা অনুযায়ী |
| **Date/time** | `Intl.DateTimeFormat`, `Intl.RelativeTimeFormat` (Section 7.7) |

```js
const pr = new Intl.PluralRules('ru');
pr.select(1);  // "one"
pr.select(3);  // "few"
pr.select(5);  // "many"   ← English-এ এমন হয় না!

// ICU message (FormatJS / i18next)
// "{count, plural, one {# like} other {# likes}}"
```

```css
/* ❌ */ .avatar { margin-left: 8px; }
/* ✅ */ .avatar { margin-inline-start: 8px; } /* RTL-এ নিজেই ডানে যায় */
```

> ⚠️ **শুরু থেকেই logical properties দিয়ে লিখুন — পরে RTL retrofit করা কষ্টকর।** বড় codebase-এ পরে `margin-left`/`padding-right` বদলাতে গেলে UI regression আসে। শুরুতেই `margin-inline-start`/`padding-inline-end` → অনেক সহজ।

### 🧪 Exercise
Feed English, Arabic, Russian, Japanese support করবে, mixed-direction post সহ।
| Option | সঠিক? |
|---|---|
| Page direction set + spacing/position CSS logical properties দিয়ে | ✅ |
| Translated singular/plural template, যেকোনো locale-এ `count === 1` দিয়ে বাছাই | ❌ (Russian/Arabic ভাঙে) |
| Date, compact number, name list — active locale-এর `Intl` formatter দিয়ে | ✅ |
| ICU message, locale-aware plural category, প্রয়োজনে `Intl.PluralRules` | ✅ |
| Mixed LTR/RTL user post body-তে `dir="auto"` | ✅ |

---

## 14. Telemetry ও Observability

Feed product মাপা হয় — user কী দেখে, কতক্ষণ থাকে, কী ভাঙে, কতটা দ্রুত লাগে।

| বিষয় | কী ও কীভাবে |
|---|---|
| **Impression tracking** | যে **`IntersectionObserver`** infinite scroll আর lazy image চালায়, সেটাই viewability মাপে। সাধারণ নিয়ম: post-এর **≥ 50% অন্তত 1 second** দৃশ্যমান = একটা impression। Batch করে পাঠান; `visibilitychange` / `pagehide`-এ `navigator.sendBeacon` দিয়ে flush (tab বন্ধ হলেও data হারায় না) |
| **Dwell ও engagement** | প্রতিটা visible post-এর entry/exit timestamp → **dwell time**; click-through, reaction, "See more" instrument |
| **Real-user monitoring (RUM)** | Core Web Vitals ভাগ করে দেখুন — device class, network type, route, release, feature flag অনুযায়ী। Regression-কে deploy-এর সাথে মেলান |
| **Error reporting** | **Sentry** বা in-house crash reporter; build-এর সময় **source map upload** যাতে minified stack trace পড়া যায় |
| **Feature-flagged rollout** | কোটি user-এর product একদিনে সবার জন্য নতুন virtualization বা live-update protocol deploy করতে পারে না। Flag-এর পেছনে 1% → 5% → 50% → 100% ramp, metric দেখে, খারাপ হলে instantly kill switch |

```js
const seen = new Map();
const io = new IntersectionObserver((entries) => {
  for (const e of entries) {
    const id = e.target.dataset.postId;
    if (e.intersectionRatio >= 0.5) {
      seen.set(id, setTimeout(() => queueImpression(id), 1000));
    } else {
      clearTimeout(seen.get(id));
    }
  }
}, { threshold: [0, 0.5] });

document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'hidden') navigator.sendBeacon('/log', flushQueue());
});
```

🎯 **"Impression tracking সেই একই IntersectionObserver।"** একটা feed product-এর সাধারণত **একটাই viewport-visibility primitive** থাকে; impression তার একটা consumer মাত্র — আলাদা scroll listener না।

---

## 15. Summary

Facebook-style news feed হলো একটা **long-lived, personalized, interaction-heavy** surface। পুরো design এক নজরে:

| # | সিদ্ধান্ত | কেন |
|---|---|---|
| 1 | **Personalized + signed-in → CSR default**; SSR public post page আর logged-out surface-এর জন্য | Home feed viewer-এর graph থেকে, SEO নির্ধারক না; CSR shell + SPA দীর্ঘ session-এ state বাঁচায় |
| 2 | **৪ layer: View, Store, Data access, Server** | View = feed page, detail, post, composer; Store = source of truth; Data access = fetch/cache/retry; Server = canonical |
| 3 | **Normalized store; feed = post ID-র ordered list + cursor metadata** | `Post`, `User`, `Media`, `Feed` ID-keyed collection-এ; post `authorId`, `mediaIds` দিয়ে reference; Feed-এ `olderCursor`, `newerCursor`, `hasOlder`, `hasNewer`, `lastFetchedAt`; tab-এর মধ্যে `BroadcastChannel` |
| 4 | **Cursor pagination** (opaque, generation-bound, unique tie-breaker) | Insert-এ stable, bidirectional |
| 5 | **প্রতিটা post-এর যা লাগে তা-ই load, সঠিক জিনিস মাপো** | Data-driven dependency matching renderer আনে; tiered JS loading; virtualization; Intersection Observer |
| 6 | **Write instant, নিরাপদ, টেকসই** | Reaction, share, post creation optimistically normalized store-এ, server response-এ reconcile; submit-এ idempotency key; outbox |
| 7 | **User content defensively render** | NFC-normalized plaintext + versioned UTF-16 entity range, কখনো HTML না; output-encode; `href` scheme allowlist; `rel="noopener noreferrer"`; CSP |
| 8 | **Global, accessible, low-bandwidth-এর জন্য design** | `Intl` formatter, CSS logical properties, multilingual ও `dir="auto"` bidi content; responsive image; `role="feed"`, polite live region, reduced motion |
| 9 | **যা ship করো তা instrument করো, flag-এর পেছনে ramp** | Impression = Intersection Observer 50% / 1s; dwell; `web-vitals` RUM; Sentry; feature flags |

### 🎯 Concise interview answer-এর ক্রম
> "**CSR, SPA navigation, normalized store, আর cursor pagination** দিয়ে শুরু করব। তারপর interviewer যেদিকে চান — virtualization, optimistic updates, stale feed, rich text safety, offline, live updates, performance, accessibility, i18n — সেদিকে গভীরে যাব।"

---

## 16. সব Exercise

> উপরের section-গুলোতে প্রতিটা exercise প্রাসঙ্গিক জায়গায় দেওয়া আছে। এখানে quick revision-এর জন্য এক জায়গায় সংক্ষেপে। ✅ = সঠিক, ❌ = ভুল।
>
> 💡 **Practice টিপ:** উত্তর ঢেকে রেখে আগে নিজে বাছুন, তারপর মিলিয়ে দেখুন।

### Ex 1 — ৩০ মিনিটে focused first pass (Requirements)
- ✅ Content type, infinite-scroll behavior, device priority, long session-এ নতুন post কীভাবে দেখাবে — clarify করা
- ✅ Comments, real-time, ranking, ads, backend fan-out → follow-up (যদি না central করা হয়)
- ❌ Comments আর live updates first pass-এ, কিন্তু post format আর mobile clarify পরে
- ✅ Signed-in web home feed-এ focus — text/image browse, react, post create
- ❌ Reading আর reaction-এ focus, composer বাদ দিয়ে ranking-এ সময়

### Ex 2 — Layer-এর দায়িত্ব
- ❌ Store নিজে HTTP, retry, cache-control করে
- ✅ View store data render করে, action report করে
- ✅ Data access fetch/parse, caching/retry/cancellation
- ✅ Server authenticate করে, canonical result দেয়
- ✅ Store canonical entity, feed refs, draft, optimistic state, freshness own করে
- ❌ Post component সরাসরি cache edit করে

### Ex 3 — Normalized merge (`['p3','p2']` + `p2, p1, u7`)
- ✅ শুধু `p1` append, `p2` skip
- ❌ পুরোনো `u7` পুরোনো post-এ রাখা
- ✅ Returned post `postsById`-এ upsert
- ❌ Nested post object সরাসরি feed array-তে
- ✅ `u7` → `usersById.u7`-তে merge

### Ex 4 — Optimistic post reconciliation
- ❌ Server আলাদা হলেও local count রাখা
- ❌ Temp post রেখে দ্বিতীয় item prepend
- ✅ Post/user/media canonical collection-এ upsert
- ✅ Temp ID → canonical ID একই position-এ
- ✅ Stable client identity + pending status সহ একটা temp post

### Ex 5 — Data-driven renderer
- ✅ Response-এ থাকা format-এর module load, above-the-fold prefetch
- ❌ বিরল format-এ server HTML fragment
- ❌ সব renderer initial bundle-এ
- ❌ প্রতিটা card mount-এর পর আলাদা request

### Ex 6 — Composer paste ও entity
- ❌ শুধু visible text, regex দিয়ে mention অনুমান
- ❌ Pasted HTML live editor-এ, submit-এ sanitize
- ✅ Editor model, plain text বা স্পষ্ট sanitized markup
- ❌ Bare `contenteditable` + `innerHTML` authoritative

### Ex 7 — Error handling
- ✅ Existing post রেখে failed page/mutation-এ retry/rollback
- ❌ Rejected optimistic reaction রেখে চিরকাল silent retry
- ✅ Initial-load fallback + ব্যাখ্যা + retry
- ❌ পরের page fail হলে সব post মুছে ফেলা

### Ex 8 — INP সমস্যা
- ✅ Virtualize, off-main-thread processing, yield, field INP মাপা
- ❌ Initial page ছোট করে শুধু lab LCP
- ❌ Aggressive prefetch, synchronous processing
- ❌ Reaction/composer code initial bundle-এ

### Ex 9 — Accessibility (নতুন post + count update)
- ❌ প্রতিটা count assertive live region-এ
- ❌ Prepend করে top-এ scroll
- ✅ Background fetch + polite "3 new posts available"
- ✅ Reduced motion-এ animation বন্ধ
- ✅ Accessible name update, live region না

### Ex 10 — i18n
- ✅ Page direction + CSS logical properties
- ❌ `count === 1` দিয়ে plural
- ✅ `Intl` formatter (date, compact number, list)
- ✅ ICU message + `Intl.PluralRules`
- ✅ User post body-তে `dir="auto"`

> Article-এ মোট ২৪টা exercise আছে (Exercises section-এ)। উপরের ১০টা প্রতিটা মূল topic cover করে; বাকিগুলো একই নীতির ভিন্ন রূপ — **normalize, cursor, idempotency submit-এ, optimistic + server authoritative, polite a11y, Intl, defensive render**।

---

## 17. Discussion থেকে শেখা

### TanStack Query vs Redux/Zustand — Store-এর boundary কোথায়?

Article-এর discussion-এ এক user জিজ্ঞেস করেছিলেন: architecture diagram কি একটু পুরোনো না? TanStack Query তো নিজেই store-এর কাজ করে। GreatFrontEnd team-এর উত্তরের সারমর্ম:

#### ১. TanStack Query নিজেই একটা store
হ্যাঁ, এর **query cache** একটা store। অনেক app-এ বেশিরভাগ data server থেকে আসে, তাই শুধু TanStack Query-ই যথেষ্ট।

#### ২. কিন্তু এটা normalize করে না
TanStack Query **query key অনুযায়ী** data cache করে — `['feed']`, `['post', 'p9']` আলাদা entry। একই post বা user যদি একাধিক cached response-এ থাকে, তাদের consistent রাখতে **manual কাজ** লাগে (প্রতিটা query-র cache খুঁজে update)। অর্থাৎ default cache article-এর **`postsById` / `usersById`** shared structure স্বয়ংক্রিয়ভাবে দেয় না।

**Relay / Apollo** এর বিপরীতে **normalized cache** দেয় (ID দিয়ে)।

#### ৩. দুই ধরনের store
| ধরন | উদাহরণ | ভালো কিসে |
|---|---|---|
| **Client-centric** | Redux, Zustand, Jotai | UI state, draft, local-only data |
| **Server-centric** | TanStack Query, Relay, Apollo, SWR | Server data fetch, cache, sync |

App-এ দুই ধরনের data থাকলে দুটোই লাগতে পারে, আর তখন প্রশ্ন — **কোনটা primary?**

#### ৪. তিনটা standard approach
| Approach | কীভাবে |
|---|---|
| **দুই store সহযোগিতা** | Redux store একটা "editing session" হিসেবে, server-এ পড়া/লেখা TanStack Query দিয়ে |
| **Client store primary + server fetching যোগ** | **Redux Toolkit + RTK Query** — Redux store-এ data access layer যোগ হয় |
| **Server store primary + client mutation** | TanStack Query/Relay-তে server data-কে client-side mutate: `setQueryData` দিয়ে লিখুন, `getQueryData` দিয়ে পড়ুন, `useQuery` দিয়ে subscribe। **Cache update network request পাঠায় না।** Save-এর সময় cached object পড়ে mutation দিয়ে submit |

🎯 **শেষ কথা:** সিদ্ধান্ত নির্ভর করে app-এর ধরন আর client-side vs server-side data-র অনুপাতের উপর। Feed-এর মতো server-heavy app-এ Relay/Apollo-র normalized cache, বা TanStack Query + Zustand-এ normalized entity — দুটোই বৈধ।

🔥 **Interview-এ বললে:** "Article-এর Store আর Data access layer বাস্তবে একটা library-তেও মিশে যেতে পারে — Relay দুটোই করে। কিন্তু conceptually দায়িত্ব আলাদা রাখি। Normalization চাইলে Relay/Apollo, অথবা TanStack Query-র উপরে আমার নিজের `postsById`/`usersById` normalized store।"

### অন্যান্য discussion point
- **Optimization কোনটা আগে?** Article-এ optimization **গুরুত্বের ক্রমে** সাজানো। **Breadth-first** — আগে ৫-৬টার নাম বলুন, interviewer যেটা চায় তাতে deep যান।
- **Data model আঁকতে হবে?** না — entity আর core field list করাই যথেষ্ট।

---

## 18. Mock Interview Q&A

> 💡 **কীভাবে practice করবেন:** প্রশ্ন পড়ে উত্তর ঢেকে রাখুন, **জোরে জোরে** English-এ ১–২ মিনিট বলুন, তারপর মিলিয়ে দেখুন। Senior engineer-এর সাথে কথা বলার আগে এটাই সবচেয়ে কার্যকর।

### 🟢 Architecture

**Q1. কোন rendering strategy বাছবেন আর কেন?**
> "Signed-in home feed-এর জন্য CSR। এটা personalized, তাই SEO নির্ধারক না। আসল চাওয়া long-lived session-এ state বাঁচিয়ে রাখা আর highly interactive থাকা। CSR-এর cold start সবচেয়ে fast না, তাই app shell, initial data আর critical JS-এর budget tight রাখব। Public post permalink আর logged-out page SSR — Next.js-এ route ধরে mix করা যায়।"

**Q2. SPA কেন, MPA কেন না?**
> "Shared client state। User feed থেকে post খুললে post-এর data আগেই store-এ আছে — detail page instant, শুধু comments fetch। ফিরে এলে scroll position, draft, optimistic update সব থাকে। MPA প্রতি navigation-এ এগুলো ফেলে দেয়।"

**Q3. Architecture-এর layer-গুলো বলুন।**
> "চারটা: View (feed, post detail, composer — শুধু render ও action dispatch), Store (normalized entity, feed refs, draft, optimistic ও freshness state — client-এর source of truth), Data access (fetch, parse, normalize, cache, retry, dedup, pagination), আর Server (canonical data, auth)।"

**Q4. Store আর Data access কেন আলাদা?**
> "Separation of concerns। Store যদি HTTP আর retry জানে, তাহলে state ownership transport detail-এর সাথে জড়িয়ে যায়। আলাদা রাখলে transport বদলানো (REST → GraphQL) store-কে ছোঁয় না, আর test করা সহজ।"

### 🟢 Data Model

**Q5. Store-এর shape কেমন হবে?**
> "Normalized: `feedsById`, `postsById`, `usersById`, `mediaById`, আর `composerDraft`। Feed শুধু post ID-র ordered list + `olderCursor`, `newerCursor`, `hasOlder`, `hasNewer`, `lastFetchedAt`, `generation`। Post-এ `authorId` আর `mediaIds` reference।"

**Q6. Nested post object-এ সমস্যা কী?**
> "একই user অনেক জায়গায় — author, resharer, commenter। নাম বা avatar বদলালে প্রতিটা copy খুঁজে update করতে হয়। Normalized-এ `usersById[id]` একবার বদলাই, সব জায়গায় প্রতিফলিত। আর pagination merge-এ duplicate সমস্যা থাকে না।"

**Q7. Normalization server-এ না client-এ?**
> "দুটোই চলে। Client normalize করলে API সরল; server করলে দুর্বল device-এর CPU বাঁচে। বড় production feed সাধারণত server-এ normalized payload পাঠায়।"

**Q8. Post body কীভাবে store করবেন?**
> "NFC-normalized plaintext + entity ranges — mention, hashtag, link-এর start (inclusive) আর end (exclusive), UTF-16 code unit offset-এ। কখনো HTML না — XSS আর platform coupling।"

### 🟢 API ও Pagination

**Q9. Offset না cursor pagination?**
> "Cursor। Feed-এ নতুন post প্রতিনিয়ত আসে। ধরুন প্রথম page F, E, D; তারপর H, G এলো। Offset 3 দিলে আসবে E, D, C — duplicate। Cursor 'D-এর পরে' দিলে আসবে C, B, A — সঠিক। Cursor বড় dataset-এ দ্রুতও, কারণ DB skip করে না।"

**Q10. Cursor-এর ভেতরে কী থাকবে?**
> "Opaque — client parse করে না। ভেতরে feed generation আর পুরো stable ordering tuple, শেষে unique tie-breaker (post ID), যাতে একই timestamp-এ boundary অস্পষ্ট না হয়। Server re-rank করলে generation বদলায় — তখন client-কে explicit refresh path দিতে হবে।"

**Q11. Feed API-তে `userId` পাঠাবেন?**
> "না। Identity session cookie বা auth token থেকে আসবে। Client-এর পাঠানো `userId` বিশ্বাস করলে IDOR — অন্যের feed পড়া যায়।"

**Q12. Idempotency key কী আর কখন তৈরি করবেন?**
> "একটা client-generated UUID যেটা দেখে server বোঝে একই write আবার এসেছে, তখন মূল result ফেরত দেয়, duplicate বানায় না। তৈরি করব **user submit করার মুহূর্তে**, পাঠানোর মুহূর্তে না — যাতে client, Service Worker বা proxy যে-ই retry করুক, একই key থাকে।"

**Q13. Image সহ post কীভাবে create হবে?**
> "দুই ধাপ। আগে media upload — production-এ presigned URL দিয়ে সরাসরি blob storage-এ, verify/process হলে `mediaId`। তারপর `POST /posts` ছোট JSON-এ `{ body, mediaIds }`। এতে বড় upload app server আটকায় না।"

**Q14. Reaction-এর API কেমন?**
> "`PUT /posts/{id}/reaction` body-তে type, আর `DELETE` remove-এর জন্য। PUT স্বভাবতই idempotent। Racing mutation সামলাতে per-post serialize বা sequence number, stale response ignore।"

**Q15. Personalized response cache করার সময় কী মাথায় রাখবেন?**
> "`Cache-Control: private` যাতে shared cache-এ না যায়। আর যেকোনো persisted cache — HTTP, Service Worker, outbox — account দিয়ে namespace, logout বা account switch-এ clear।"

### 🟡 Feed List Deep Dive

**Q16. হাজার post scroll হলে performance কীভাবে রাখবেন?**
> "Virtualization — শুধু viewport + overscan render; off-screen post-এর জায়গায় মাপা height-এর spacer div, যাতে scroll position থাকে। Facebook আর Twitter দুটোই এটা করে। চ্যালেঞ্জ: stable key, measurement cache, image load হলে recompute, focus হারানো আর find-in-page।"

**Q17. Infinite scroll কীভাবে implement করবেন?**
> "Feed-এর নিচে একটা sentinel element, Intersection Observer দিয়ে observe, rootMargin প্রায় এক viewport — যাতে নিচে পৌঁছানোর আগেই পরের page আসে। Scroll listener + getBoundingClientRect-এর চেয়ে ভালো, কারণ ওটা synchronous আর forced layout ঘটায়। Network আর scroll speed দেখে distance dynamic করা যায়।"

**Q18. Loading-এ spinner না skeleton?**
> "Skeleton — post-এর আকারের placeholder, layout reserve করে, CLS কমায়, user structure scan করতে পারে। Reduced motion-এ shimmer বন্ধ।"

**Q19. User ঘণ্টার পর ঘণ্টা tab খোলা রাখলে?**
> "Background-এ নতুন post fetch করে 'New posts available' banner, user click করলে merge — চুপচাপ prepend না, কারণ পড়ার জায়গা সরে যায়। অনেক পুরোনো হলে refresh। Server-driven invalidation — live channel-এ version বা entity patch, যাতে removed post বা viral count দেরিতে না দেখায়।"

**Q20. দুটো tab-এ consistency?**
> "BroadcastChannel দিয়ে versioned patch বা ID/version পাঠাব, অন্য tab apply বা refetch করবে। শুধু IndexedDB shared storage notify করে না, তাই signal আলাদা লাগবে।"

**Q21. Back-এ scroll position কীভাবে restore?**
> "Store-এ feed data cache আছে, তাই instant render। Position রাখব anchor post ID + within-post offset + generation হিসেবে, raw pixel শুধু fallback — কারণ উপরের post-এর height বদলাতে পারে। Measurement stable হলে restore।"

### 🟡 Post Deep Dive

**Q22. ৫০+ post format-এর code কীভাবে ship করবেন?**
> "Data-driven dependencies — Relay-র `@match` / `@module`। Server data-র সাথে বলে দেয় কোন renderer module লাগবে, client শুধু সেটাই lazy load করে। Data-then-code waterfall এড়াতে common text/image renderer Tier 2-তে রাখি বা prefetch করি।"

**Q23. Optimistic update কীভাবে কাজ করে, আর fail হলে?**
> "Click-এ সাথে সাথে store-এর canonical post-এ reaction আর count বদলাই, পুরোনোটা মনে রাখি। Success-এ server-এর `engagementSummary` দিয়ে replace — server সবসময় authoritative। Fail-এ rollback আর toast। দ্রুত পরপর click-এ sequence number দিয়ে stale response ignore।"

**Q24. User-এর post render-এ XSS কীভাবে আটকাবেন?**
> "চার স্তর: framework-এর default text escaping, `dangerouslySetInnerHTML` এড়ানো বা DOMPurify; link-এ scheme allowlist — শুধু http, https, mailto, `javascript:` বা `data:` না; নতুন tab-এর link-এ `rel="noopener noreferrer"`; আর কড়া CSP defence-in-depth হিসেবে।"

**Q25. Feed image optimize করবেন কীভাবে?**
> "CDN, AVIF/WebP `<picture>` fallback সহ, `srcset`/`sizes`; প্রথম LCP image eager, বাকি `loading="lazy"`; payload-এ width/height দিয়ে aspect ratio reserve; BlurHash placeholder; খারাপ network-এ low-res আর click-to-load। Upload-এ client EXIF strip করে — কিন্তু server-ও আবার validate করে, client trust boundary না।"

**Q26. Relative timestamp নিয়ে সমস্যা কী?**
> "দুটো: localization — `Intl.RelativeTimeFormat`, `Intl.DateTimeFormat` দিয়ে; আর stale — '3 minutes ago' এক ঘণ্টা পরেও একই থাকে। একটা low-frequency timer সাম্প্রতিক timestamp-গুলো refresh করবে।"

**Q27. Icon কীভাবে render করবেন?**
> "Inlined SVG — scalable, crisp, flicker নেই, CSS দিয়ে রং। Tradeoff: আলাদা cache হয় না। Icon font screen reader-কে বিভ্রান্ত করে; sprite setup জটিল।"

### 🟠 Composer, Offline, Live

**Q28. Composer-এ কোন editor?**
> "Bare `contenteditable` না — browser inconsistency, undo, IME, paste সমস্যা। Lexical বা TipTap-এর মতো framework। ভেতরে tree model, submit-এ entity range-এ serialize। Paste-এ plain text বা sanitized HTML, live editor-এ ঢোকার আগেই। Emoji/GIF picker lazy load।"

**Q29. Offline-এ post করলে কী হবে?**
> "Submit-এ idempotency key সহ IndexedDB-র account-scoped outbox-এ রাখি, feed-এ pending অবস্থায় optimistic post দেখাই। Online হলে বা Background Sync দিয়ে flush; server একই key দেখলে duplicate বানায় না। সফল হলে outbox থেকে সরাই আর temp ID replace করি।"

**Q30. Retry policy?**
> "Bounded exponential backoff + jitter শুধু retriable error-এ — network, 5xx, 429। 429/503-এ Retry-After মানব। 401-এ re-auth, 404/400-এ retry না। Write শুধু idempotency key থাকলে retry।"

**Q31. Live comment/reaction update — কোন technology?**
> "Facebook scale-এ WebSockets — subscribe/unsubscribe আর ack-এর জন্য দুই দিকের traffic, আর একটা socket-এ সব post-এর update multiplex। শুধু push লাগলে SSE, Last-Event-ID দিয়ে resume। আর শুধু visible post-এ subscribe, celebrity post-এ throttle করে count-only update।"

### 🔴 Performance, a11y, i18n, Telemetry

**Q32. কোন metric সবচেয়ে গুরুত্বপূর্ণ?**
> "Load-এর জন্য LCP, কিন্তু feed-এর জন্য **INP** — session দশ মিনিটের, শত শত interaction। CLS-ও, কারণ image আর নতুন post layout সরায়। p75-এ LCP ≤ 2.5s, INP ≤ 200ms, CLS ≤ 0.1। `web-vitals` দিয়ে field data, device/network/release অনুযায়ী ভাগ করে।"

**Q33. JS loading strategy?**
> "Facebook-এর তিন tier: Tier 1 — shell, skeleton, critical CSS; Tier 2 — above-the-fold renderer আর basic action; Tier 3 — reaction picker, hover card, analytics। Route, data-driven, আর interaction-triggered split; intent-এ prefetch যাতে প্রথম tap-এ INP খারাপ না হয়।"

**Q34. Main thread কীভাবে free রাখবেন?**
> "Payload normalize Web Worker-এ; লম্বা কাজ chunk করে `scheduler.postTask`/yield; virtualization; scroll listener না, Intersection Observer; virtualize না করা যায় এমন জায়গায় `content-visibility: auto` + `contain-intrinsic-size`।"

**Q35. Feed accessible কীভাবে করবেন?**
> "`role="feed"` + label, প্রতিটা post `role="article"` + `aria-labelledby` author-এ, `aria-posinset`/`aria-setsize` (virtualization-এ জরুরি), load-এর সময় `aria-busy`; skip link; native button; hover-only menu-র keyboard বিকল্প; নতুন post banner polite live region-এ, count change শুধু accessible name-এ; reduced motion; virtualization-এ focus restore।"

**Q36. RTL ও plural কীভাবে?**
> "শুরু থেকেই CSS logical properties, post body-তে `dir="auto"`; plural-এ `Intl.PluralRules`/ICU, `count === 1` না — Russian, Arabic-এ একাধিক form; `Intl.NumberFormat` compact, `Intl.ListFormat`।"

**Q37. Impression কীভাবে মাপবেন?**
> "একই IntersectionObserver — post-এর ৫০% অন্তত এক সেকেন্ড দেখা গেলে impression। Batch করে sendBeacon, `visibilitychange`/`pagehide`-এ flush। নতুন জিনিস feature flag-এর পেছনে ধাপে ধাপে ramp।"

### 🔥 Curveball প্রশ্ন

**Q38. "আপনার design-এর সবচেয়ে বড় tradeoff কী?"**
> "CSR বেছে নেওয়া — cold-start LCP-তে কিছুটা ছাড় দিয়ে দীর্ঘ session-এ interactivity আর state persistence পাচ্ছি। এটা budget দিয়ে আর পরে দরকার হলে hybrid দিয়ে সামলাব। দ্বিতীয়টা virtualization — performance পাই, কিন্তু find-in-page আর focus management জটিল হয়।"

**Q39. "১০x user হলে কী বদলাবেন?"**
> "Front-end-এ মূলত telemetry-চালিত tuning: device class অনুযায়ী adaptive loading, low-end device-এ server-normalized payload, aggressive image adaptation, hot post throttle, edge-এ app shell। Live update-এ subscription শুধু visible post-এ — server fan-out কমে।"

**Q40. "একটা post delete হলে অন্য user-এর খোলা feed-এ কী হবে?"**
> "Server-driven invalidation — live channel দিয়ে entity removal patch, client `postsById` থেকে tombstone/মুছে দেয় আর feed-এর `postIds` থেকে সরায়। Channel না থাকলে পরের revalidation বা detail fetch-এ 404 পেলে সরাই।"

---

## 19. Glossary

| Term | বাংলা ব্যাখ্যা |
|---|---|
| **CSR / SSR** | Client / Server-এ HTML তৈরি |
| **Hydration** | Server-এর static HTML-এ JS দিয়ে interactivity জোড়া |
| **SPA / MPA** | একবার load-এ সব / প্রতি page-এ reload |
| **Normalized store** | প্রতিটা entity একবার, ID দিয়ে reference |
| **Canonical** | আসল, authoritative কপি |
| **Upsert** | না থাকলে insert, থাকলে update |
| **Cursor** | Page-এর boundary চিহ্নিত করা opaque marker |
| **Opaque** | Client ভেতরের format জানে না/parse করে না |
| **Tie-breaker** | সমান হলে order ঠিক করার unique field |
| **Generation** | Feed ranking-এর version |
| **Idempotent** | একাধিকবার করলেও ফল একই |
| **Optimistic update** | Server-এর আগেই UI-তে ফল দেখানো |
| **Reconcile** | Optimistic state-কে server-এর সত্যের সাথে মেলানো |
| **Outbox** | Pending write রাখার persistent queue |
| **Virtualization** | শুধু দৃশ্যমান item DOM-এ রাখা |
| **Overscan** | Viewport-এর বাইরে অল্প অতিরিক্ত item, smooth scroll-এর জন্য |
| **Layout thrashing** | বারবার DOM read/write-এ layout recompute |
| **CLS / LCP / INP** | Layout shift / বড় content paint / interaction latency |
| **p75** | ৭৫% user-এর অভিজ্ঞতা এর সমান বা ভালো |
| **Presigned URL** | সরাসরি storage-এ upload করার সাময়িক signed link |
| **EXIF** | Photo-র metadata (GPS, camera) |
| **LQIP / BlurHash** | ঝাপসা ছোট placeholder image |
| **XSS** | অন্যের browser-এ attacker-এর script চালানো |
| **Tab-nabbing** | নতুন tab থেকে `window.opener` দিয়ে মূল tab বদলানো |
| **CSP** | Browser-কে বলা কোন উৎসের script/image চলবে |
| **Service Worker** | Network আর app-এর মাঝে background proxy script |
| **BroadcastChannel** | Same-origin tab-এর মধ্যে message পাঠানো |
| **SSE / WebSocket** | একমুখী server push / দুইমুখী persistent connection |
| **Backoff + jitter** | ক্রমবর্ধমান অপেক্ষা + random, retry ঝড় এড়াতে |
| **Fan-out** | Post-কে follower-দের feed-এ ছড়ানো (backend) |
| **RUM** | Real User Monitoring — আসল user-এর browser থেকে metric |
| **Feature flag** | Code-কে runtime-এ on/off বা % user-এর জন্য চালু |
| **RTL / Bidi** | Right-to-left / একই text-এ দুই direction |
| **Logical properties** | `inline-start/end` — direction-নিরপেক্ষ CSS |
| **ICU message** | Plural/gender-aware translation format |

---

## 20. One-Page Cheat Sheet

```
┌──────────────────────────────────────────────────────────────────┐
│  NEWS FEED — FRONT-END SYSTEM DESIGN CHEAT SHEET                 │
├──────────────────────────────────────────────────────────────────┤
│ R  Scope: signed-in web home feed · text+image · react · create  │
│    Infinite scroll · long session new posts · web-first          │
│    Out: comments, live, ranking, ads, backend fan-out            │
├──────────────────────────────────────────────────────────────────┤
│ A  CSR + SPA (personalized, long session; SSR for public posts)  │
│    View → Store → Data access → Server                           │
├──────────────────────────────────────────────────────────────────┤
│ D  Normalized: feedsById, postsById, usersById, mediaById, draft │
│    Feed = postIds[] + older/newerCursor + hasOlder/Newer +       │
│           lastFetchedAt + generation                             │
│    Post body = NFC text + UTF-16 entity ranges [start, end)      │
│    Merge: IDs append (dedupe), entities upsert                   │
├──────────────────────────────────────────────────────────────────┤
│ I  GET /feed?count&cursor&direction   (identity = session!)      │
│    GET /posts/:id · PUT|DELETE /posts/:id/reaction               │
│    POST /media/uploads → mediaId → POST /posts {body, mediaIds}  │
│    Cursor > offset (F,E,D + H,G → C,B,A ✅ vs E,D,C ❌)           │
│    Cursor: opaque + generation + ordering tuple + tie-breaker    │
│    Idempotency key generated AT SUBMIT · Cache-Control: private  │
│    Coalesce reads + AbortController · serialize reactions        │
├──────────────────────────────────────────────────────────────────┤
│ O  LIST: virtualize (spacers) · IntersectionObserver ~1 viewport │
│          skeleton · anchor-based scroll restore                  │
│          "New posts" banner · server invalidation · BroadcastCh. │
│    POST: @match/@module renderers · entity ranges, never HTML    │
│          escape · scheme allowlist · noopener · CSP              │
│          CDN·AVIF/WebP·srcset·lazy·w/h·BlurHash · EXIF strip     │
│          optimistic + rollback, server authoritative             │
│          Intl timestamps + refresh timer · inline SVG · 103K     │
│    COMPOSER: Lexical/TipTap, not raw contenteditable             │
│          paste → plain/sanitized · lazy pickers                  │
│    NET: error states · SW offline · IndexedDB outbox             │
│          backoff+jitter · Retry-After · no retry 4xx             │
│    LIVE: WebSocket (SSE if push-only) · visible-only · throttle  │
│    PERF: LCP≤2.5s INP≤200ms CLS≤0.1 (p75) · INP matters most     │
│          Tier1 shell / Tier2 above-fold / Tier3 rest             │
│          workers · yield · content-visibility · web-vitals       │
│    A11Y: role=feed · article+labelledby · posinset/setsize       │
│          aria-busy · skip link · polite live · reduced motion    │
│    I18N: logical CSS · dir=auto · Intl.PluralRules/Number/List   │
│    OBS:  impression 50%/1s via IO · dwell · RUM · Sentry · flags │
└──────────────────────────────────────────────────────────────────┘
```

### ⚡ Meeting-এর আগে শেষ ৫ মিনিট — এই ৭টা মুখস্থ বলুন
1. **"Personalized → CSR + SPA; public → SSR."**
2. **"Feed is an ordered list of IDs, entities are normalized."**
3. **"Cursor, not offset — opaque, generation-bound, with a tie-breaker."**
4. **"Idempotency key at submit time; server response is authoritative."**
5. **"Virtualize, Intersection Observer, skeletons — and track INP, not just LCP."**
6. **"Never store HTML; entity ranges, escape, allowlist URL schemes."**
7. **"New posts behind a polite banner — never silently prepend."**

---

## 21. References

**Feed architecture ও rendering**
- Rebuilding our tech stack for the new Facebook.com — Meta Engineering (rendering tiers, data-driven dependencies)
- Rendering on the Web — web.dev (SSR/CSR/hybrid)
- How we built Twitter Lite
- Building the new Twitter.com
- Twitter Lite and High Performance React Progressive Web Apps at Scale

**Client state, caching, pagination**
- Dissecting Twitter's Redux Store
- Making Instagram.com faster: Part 1, Part 2, Part 3 — cache first
- Evolving API Pagination at Slack

**Accessibility ও browser APIs**
- Making Facebook.com accessible to as many people as possible
- Intersection Observer API — MDN
- Lazy loading images and iframe elements — web.dev
- Facebook open sources rich text editor framework Draft.js

**মূল প্রশ্ন:** GreatFrontEnd — GFE 75 → System Design → "News Feed (e.g. Facebook)"

---

*শুভকামনা! 🚀 মনে রাখবেন — interviewer সব উত্তর চান না, চান **structured চিন্তা আর tradeoff বোঝা।** প্রতিটা সিদ্ধান্তের সাথে "কেন" আর "বিকল্প কী ছিল" বলুন।*
