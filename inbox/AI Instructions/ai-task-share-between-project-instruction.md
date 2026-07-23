# AI Agent Task Share - Cross-Project Implementation Instructions

## Overview

This guide enables efficient extraction and adaptation of implementation details from reference projects into your target codebase using graphify knowledge graphs and direct code reference.

---

## Quick Start: Three-Tier Strategy

### Tier 1: FAST PATH (Recommended for most features)

**When to use:** Small to medium features (1-3 components), well-isolated functionality

**What you provide:**
```
Feature: [Feature name/description]
Source path: [GitHub URL or folder path]
```

**Example:**
```
Feature: Data table with filtering + pagination
Source: https://github.com/owner/project/src/app/components/data-table
```

**Time estimate:** 2-3 minutes

---

### Tier 2: MEDIUM PATH (Better for complex or interconnected features)

**When to use:** Multi-component features, state management flows, cross-component integrations

**What you provide:**
```
Feature: [Feature name]
Reference project: [path/URL]

Queries to run:
graphify query "What are all the steps in [feature workflow]?"
graphify path "[Component A]" "[Component B]"
graphify explain "[Key concept]"
```

**Example:**
```
Feature: Document archival workflow
Reference project: /path/to/source/graphify-out/

Queries:
graphify query "What are all the steps in document archival?"
graphify path "ArchiveService" "DocumentDatabase"
graphify explain "ArchiveState"
```

**Time estimate:** 5-10 minutes

---

### Tier 3: FULL REFERENCE (Only for enterprise/complex features)

**When to use:** Distributed systems, real-time collaboration, complex state management, unclear dependencies

**What you provide:**
```
Feature: [Feature name]
Source project graphify-out: [path to graphify-out/]
```

**Example:**
```
Feature: Real-time collaboration system
Source graphify-out: /path/to/source/graphify-out/
```

**Time estimate:** 15-20 minutes

---

## Optimal Information Feeding

### Step 1: Identify Feature Clearly
State the **user-facing behavior**, not the implementation:

```
✅ Good:    "Add filter + sort UI to document list, persist filter preferences"
❌ Wrong:   "Create a FilterComponent with RxJS subjects"
```

### Step 2: Scope to Your Project
Tell me what in YOUR codebase will be affected:

```
Files/components that will touch this:
- outlook-dashboard.component.ts
- data.service.ts
- (new) filter-state.service.ts
```

### Step 3: Point to Reference
Choose Tier 1 or 2:

**Tier 1 (direct path):**
```
Reference code: https://github.com/owner/project/src/app/components/filters
```

**Tier 2 (graphify query):**
```
Run on reference project:
graphify query "How is filtering implemented?"
```

### Step 4: Specify Constraints
Any tech stack or pattern requirements:

```
Must use:
- RxJS (no NgRx)
- Angular Material (no custom UI)
- Service-based state (no component state)

Must avoid:
- ViewChild directives
- Heavy use of *ngIf
```

---

## Workflow: End-to-End

### 1. Preparation (You)
- Identify the feature
- Find/provide reference project link
- Run graphify query if Tier 2
- List constraints

### 2. Extraction (AI Agent)
- Query/read reference code
- Extract architecture, dependencies, data flows
- Map to your project's patterns

### 3. Adaptation (AI Agent)
- Translate to your tech stack
- Adapt to your file structure
- Wire into existing services

### 4. Implementation (AI Agent)
- Write code
- Wire dependencies
- Update types/interfaces

### 5. Verification (You)
- Review changes
- Run tests
- Test in app (browser/Outlook)

---

## Template for Task Submission

Use this template when submitting cross-project implementation tasks:

```markdown
## Feature: [Name]

### Description
[User-facing behavior in 2-3 sentences]

### Reference Project
- Source: [GitHub URL or path]
- Specific path: [component/module path if known]

### Scope (Files in THIS project that will change)
- [ ] Component A
- [ ] Service B
- [ ] (new) Module C

### Constraints
**Must use:**
- 
**Must avoid:**
- 
**Stack:** [Angular version, RxJS, etc.]

### Tier Choice
- [ ] Tier 1 (Fast - just give link)
- [ ] Tier 2 (Medium - run graphify queries)
- [ ] Tier 3 (Full - use graphify-out reference)

### Graphify Queries (if Tier 2)
```
graphify query "..."
graphify path "..." "..."
graphify explain "..."
```
```

---

## Best Practices

### DO:
- ✅ Be specific about what feature you want ("filtering with multi-select + date range")
- ✅ Provide exact paths (GitHub URLs preferred)
- ✅ State tech constraints upfront (Angular version, no viewChild, etc.)
- ✅ Use Tier 1 first; escalate to Tier 2 only if needed
- ✅ Review code before testing; understand what changed

### DON'T:
- ❌ Vague requests ("make it like the other project")
- ❌ Assume the agent knows your project's conventions
- ❌ Skip constraints (tech stack, patterns)
- ❌ Jump to Tier 3 without trying Tier 1 first
- ❌ Push directly to production without testing

---

## Examples

### Example 1: Tier 1 (Fast)
```
Feature: Logout button with confirmation dialog

Reference: https://github.com/competitor/outlook-addin/src/app/components/auth

Scope:
- login.component.ts (modify logout handler)
- (new) logout-dialog.component.ts

Constraints:
- Must use Angular Material Dialog
- No custom CSS, use existing Material theme
- Stack: Angular 16+, RxJS 7

Expected time: 15 min
```

### Example 2: Tier 2 (Medium)
```
Feature: Document version history with diff view

Reference project: ~/projects/doc-system

Scope:
- outlook-add-to-document.component.ts (add version tab)
- (new) version-history.service.ts
- (new) diff-viewer.component.ts

Constraints:
- Must use existing Document model
- RxJS for state management
- No websockets (REST API only)

Graphify queries:
graphify query "How does version history work?"
graphify path "VersionService" "DocumentAPI"
graphify explain "DocumentVersion"

Expected time: 20 min
```

---

## File Structure

When sharing reference projects, maintain this structure:

```
reference-project/
├── src/
│   └── app/
│       └── [component/service directories]
├── graphify-out/  (if available)
│   ├── graph.json
│   ├── GRAPH_REPORT.md
│   └── graph.html
└── README.md
```

---

## Support

**Questions?**
- Feature too complex? Use Tier 2 (graphify query)
- Still unclear? Use Tier 3 (full graphify-out reference)
- Tech constraint conflict? State it explicitly before implementation

**Feedback loop:**
1. Submit task with Tier choice
2. Get draft implementation
3. Review + suggest changes
4. Agent revises
5. Verify in app

---

## Version
Created: 2026-07-23  
Last updated: 2026-07-23
