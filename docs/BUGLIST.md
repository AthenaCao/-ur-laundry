# Bug List

Running log of bugs. Add a row when a bug is found; update **status** as it moves
(open → investigating → fixed → verified).

| id | symptom | cause | fix | status |
|----|---------|-------|-----|--------|
| 1 | Swiping a machine row too hard / off the screen edge auto-triggers the first swipe action (Claim/Picked up/Nudge) without a tap. | SwiftUI `.swipeActions` defaults to `allowsFullSwipe: true`, so a full swipe runs the first action. | Set `allowsFullSwipe: false` on the trailing swipe actions in `MachineOverviewView` — a swipe now only reveals the buttons; an action fires only on tap. | fixed (pending developer verify) |
