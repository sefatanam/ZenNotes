
Below is a concise cheatsheet summarizing the most essential cursor-navigation commands in Vim/Neovim—focused on the jump list, change list, and related marks—so you can traverse your editing history quickly.

## Cheatsheet: Jump List & Change List Navigation

| **Action**                                                 | **Command(s)**            | **Description**                                                                  |
| ---------------------------------------------------------- | ------------------------- | -------------------------------------------------------------------------------- |
| **Jump backward (older location)**                         | `<C-o>`                   | Move to a previous cursor-position entry in the jump list                       |
| **Jump forward (newer location)**                          | `<C-i>` (or `<Tab>`)      | Move to a later cursor-position entry in the jump list                          |
| **Jump to last jump’s exact position**                     | `````` (two backticks)    | Return to the precise column/line before the most recent jump                   |
| **Jump to last jump’s line-start position**                | `''` (two single quotes)  | Return to the first non-blank character of the line before the most recent jump  |
| **Jump backward through change list (older edits)**         | `g;`                      | Move to an older location in the change list (locations of actual edits)        |
| **Jump forward through change list (newer edits)**          | `g,`                      | Move to a newer location in the change list                                     |
| **Jump to last Insert-mode location**                       | `gi`                      | Place cursor where you last entered Insert mode and re-enter Insert mode        |
| **View the current jump list**                              | `:jumps` or `:echo getjumplist()[0]` | Display recent jump locations for the current window        |
| **View the current change list**                            | `:changes`                | Display recent change locations (edits) in the buffer                            |
| **Clear the jump list**                                     | `:let &jumps = []`        | Reset the jump list for the current window to empty                              |

## Brief Usage Notes

1. **When is a “jump” recorded?**
   - A jump is any **non-local** movement—e.g., using `G`/`gg`, searching (`/pattern` + `n`/`N`), tag navigation (`:tag` or `<C-]>`), or matching bracket `%`—that moves the cursor more than one line away.
   - Relative motions like `50j` or arrow keys do **not** count as jumps.

2. **The jump list is per-window and limited in length (default 100 entries).**
   - You can inspect entries via `:jumps`; the current position is marked by “>” in the list.

3. **Difference between jump list and change list**
   - **Jump list** tracks cursor **movements** (navigations).
   - **Change list** tracks cursor positions where **edits** occurred (insertions/deletions).

4. **Marks vs. Jump list**
   - The unnamed mark ``"`` stores your last position upon leaving a buffer; use `''` to jump to the start of that line, or `````` to jump to that exact column/line.
   - Named marks (`ma`, ```a``) let you manually set and return to specific positions.

5. **Insert-mode return with `gi`**
   - `gi` re-positions the cursor at the last place you entered Insert mode and automatically enters Insert mode there.

## Workflow Examples

- **After searching for a symbol** (`/myFunc<CR>`), you land mid-file. Press `<C-o>` once to return to where you were before the search, then `<C-i>` to go back to the search result.

- **Jumping between definitions and edits**
  1. Press `gd` (LSP “go to definition”); cursor jumps to another file.
  2. Press `<C-o>` to go back to your original location.
  3. Press `g;` to move to the last line you edited in that file.

- **Using change list to review recent edits**
  1. You make edits on line 10, then scroll and edit line 50.
  2. Press `g;` → jumps back to line 50’s edit; press again → jumps to line 10’s edit.
  3. Press `g,` to return forward through those edits.

- **Rapidly return to the precise spot after jumping**
  1. Jump down to line 200 with `G`.
  2. Press `````` to return exactly to your column/row at line 1.
  3. Press `''` to go back to the start of line 1 if your column changed.

## Additional Tips

- **View jump list contents**:
  ```vim
  :jumps
  ```
  Listed entries show buffer number, line, column, and file. The arrow (`>`) marks the current index.

- **Limit jump list size** (if needed):
  ```vim
  set jumplist = 50
  ```
  (Adjusts maximum entries stored.)

- **Manually add a jump** (rarely needed):
  ```
  mA
  ```
  (sets mark `A`), then use `` `A `` or `'A` to jump. Forcing a mark counts as a jump.

- **Clear jump list**:
  ```vim
  :let &jumps = []
  ```
  (Resets the list for that window.)

- **Check jump-versus-change behaviour**:
  - Use `<C-o>`/`<C-i>` for navigation history.
  - Use `g;`/`g,` to revisit **where you edited** rather than where you navigated.
