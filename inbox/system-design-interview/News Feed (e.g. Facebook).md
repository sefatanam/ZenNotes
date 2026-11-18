

## Links
* [Rebuilding our tech stack for the new Facebook.com](https://engineering.fb.com/2020/05/08/web/facebook-redesign/)
* [Making Instagram.com faster: Part 3 — cache first](https://medium.com/instagram-engineering/making-instagram-com-faster-part-3-cache-first-6f3f130b9669)
* [Evolving API Pagination at Slack](https://slack.engineering/evolving-api-pagination-at-slack/)
Designing a news feed is a classic front-end system design question because it forces tradeoffs around rendering, pagination, caching, and interaction performance.
Design a web news feed application that lets users browse a feed of posts, react to posts, and create new posts.

![[news-feed.png]]
## **Tips**

> [!Tip] Tip 1
> **Cover the core architecture first**
> This question can go deep, but in interviews you should focus first on requirements, rendering and navigation defaults, state shape, and API shape. Cover pagination edge cases, virtualization, stale

> [!Tip] Tip 2
> You have 30 minutes to outline a Facebook-style news feed. The product supports browsing posts, reactions, post creation, comments, live updates, ranking, and ads. Which choices create a focused first pass? Select all that apply.
> 1. Clarify supported content types, infinite-scroll behavior, device priority, and how a long-lived session should show newer posts.(These answers determine important front-end constraints while keeping the discussion at the right level for a first-pass.)
> 2. Focus on the signed-in web home feed, including browsing text and image posts, reacting to a post, and creating a post.(These journeys exercise the feed's main rendering, state, pagination, and mutation decisions without expanding beyond what can be designed well in the available time)
> 3. Treat comments, real-time updates, ranking, ads, and back-end fan-out as follow-up topics unless one is made central to the brief.(Explicitly deferring adjacent systems protects time for the chosen scope while leaving clear paths for deeper discussion)


> [!Tip] Tip 3
> Default to CSR for the signed-in home feed
> If you need to pick a rendering strategy quickly in an interview, that's the safe answer. Mention SSR or hybrid rendering for public post pages, logged-out surfaces, or routes where SEO and cold-start content matter more.


Architecture Layers
![[news-feed-architecture.png]]



## Data Entity



```typescript

// POST


// For textual content that contains mentions, hashtag and links
// it is usefull to model the body explicitly instead of treating it as a plain text
type PostBody = {
	text:string
	entities : Array<{
		type : 'mention' | 'hashtag' | 'link',
		start:number,
		end: number,
		userId?: string,
		url?: string
	}>
}

type ReactionType = 'like' | 'love' | 'haha' | 'wow' | 'sad' | 'angry'

type EngagementSummary = {
	reactions : Record<ReactionType, number>,
	totalReactions: number,
	commentCount: number,
	shareCount: number
}


// This model keep the post itself focused on canonical post state while using preferences for related entities, that makes it easier to reuse the same post record across the home feed, a post details page or any other surface where the same post appears.

type Post = {
	id:string,
	authorId:string,
	body: PostBody,
	mediaIds: string[],
	engagementSummary: EngagementSummary,
	viewerReaction: ReactionType | null,
	viewerHasShared: boolean,
	createdAt: string // ISO 8601
}


// USER

type RelationshipToViewer = {
	isFriend?: boolean,
	isFollowing?:boolean,
	isMuted?:boolean,
	isBlocked?:boolean,
}

//user data is shared across many posts and UI surfaces, it should be treated as a globally cached entity rather than duplicated inside each post. If a user's display name, avatar, or relationship state changes, every post that references that user can reflect the change immediately without duplicating and updating nested user blobs everywhere. This also avoids repeated network requests for the same user data across the feed, post detail surfaces, and related UI

type User = {
	id:string,
	name:string,
	handle:string,
	profilePhotoUrl:string,
	isVerified:string,
	relationshipToViewer: RelationshipToViewer
}


// FEED

//This structure fits how feed products actually behave. As the user scrolls down, older posts are fetched and appended. When the feed becomes stale, newer posts can be fetched separately and merged at the top later without rebuilding the entire feed from scratch. In other words, the feed is dynamic: older posts are loaded at the bottom while newer posts may be added to the top later

type Feed = {
	id:string,
	generation:string,
	postIds:string[],
	olderCursor: string | null,
	newerCursor: string | null,
	hasOlder:boolean,
	hasNewer:boolean,
	lastFetchAt: number | null
}

// Normalize Store Structure

type Media = {
	id:string,
	src:string,
	previewSrc:string,
	alt:string,
	width:number,
	height:number,
}

type ComposerDraft = {
	body: PostBody;
	mediaIds: string[],
	uploadState: 'idle' | 'uploading' | 'failed',
	submitState: 'idle' | 'submitting' | 'submitted' | 'failed'
}

type Store = {
	feedsById : Record<string, Feed>,
	postsById : Record<string, Post>,
	usersById : Record<string, User>,
	mediaById : Records<string, Media>,
	composerDraft : ComposerDraft,
}

```

![[Normalized store structure.png]]


> [!Tip] Tip 4
> Do not model the feed as a nested array of full post objects
> A better default is an ordered list of post IDs plus canonical post, user, and media entities that can be reused across the home feed, post detail pages, and comments.

> [!Tip] Tip 5
> Feed identity should come from the authenticated session
> A caller-supplied `userId` is not a safe source of truth. Trusting the session instead avoids security mistakes and unnecessary API differences based on who the caller claims to be.

> [!tip] Tip 6
> For dynamic feeds, reach for cursor-based pagination by default
> Offset pagination is mainly a better fit for relatively static, page-numbered lists such as classic search results or admin tables.

> [!tip] Tip 7
> Attach an idempotency key at submit time for every mutating requestGenerate the key when the user submits, not when the request fires, so any retry, by the client, the service worker, or a network layer, carries the same key and the server can safely deduplicate.

> [!Tip] Tip 8
> Upload media binaries first, then create the post by `mediaId`
> For posts with attachments, upload the binary first, get a `mediaId` back, then include that ID when creating the post. In production, the upload step often involves getting a presigned URL so the client uploads directly to blob storage, keeping large uploads off the application server and letting post creation stay a small JSON request.


> [!example]- Social Media Feed API Response (JSON)
> ```json
> {
>   "post": {
>     "id": "124",
>     "authorId": "456",
>     "body": {
>       "text": "Hello world",
>       "entities": []
>     },
>     "mediaIds": ["m_1"],
>     "engagementSummary": {
>       "reactions": {
>         "like": 20,
>         "love": 0,
>         "haha": 15,
>         "wow": 0,
>         "sad": 0,
>         "angry": 0
>       },
>       "totalReactions": 35,
>       "commentCount": 0,
>       "shareCount": 0
>     },
>     "viewerReaction": null,
>     "viewerHasShared": false,
>     "createdAt": "2021-05-10T09:39:43Z"
>   },
>   "users": [
>     {
>       "id": "456",
>       "name": "John Doe",
>       "handle": "johndoe",
>       "profilePhotoUrl": "https://www.example.com/john.jpg",
>       "isVerified": false,
>       "relationshipToViewer": {
>         "isFriend": true
>       }
>     }
>   ],
>   "media": [
>     {
>       "id": "m_1",
>       "src": "https://www.example.com/feed-images.jpg",
>       "alt": "An image alt",
>       "width": 1200,
>       "height": 800
>     }
>   ]
> }
> ```

 ![[post-creation-facebook.png]]