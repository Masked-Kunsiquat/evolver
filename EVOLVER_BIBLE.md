# EVOLER — PROJECT BIBLE (v2)

## Core Philosophy

Evolver is a **slow, interpretive creature simulation**.
The creature does not react immediately to input — it **learns patterns**, forms **internal state**, and only gradually expresses change.

The goal is *attachment through interpretation*, not control.

---

## Stages Overview

### Stage 0 — Reflexive Organism (LOCKED)
**Status:** Complete

- Input: taps only
- Learns:
  - Timing (intervals)
  - Variance (rhythm vs chaos)
- Internal State:
  - Traits: trust, curiosity, understanding
  - Emotion: neutral, excited, calm, focused, confused
- Output:
  - Subtle animation shifts
  - Emotional persistence
- No memory abstraction
- No goals
- No intent

Stage 0 establishes **baseline personality**.

---

### Stage 1 — Pattern Awareness (SKIPPED / MERGED)

Stage 1 concepts (pattern detection, emotional labeling) were **merged into Stage 0** during development.

No standalone Stage 1 exists.

---

### Stage 2 — Intent Formation (CURRENT TARGET)

Stage 2 introduces **desire without agency**.

The creature:
- Notices *what tends to happen*
- Develops **preferences**
- Begins to **wait**, **anticipate**, and **withhold reaction**

Still cannot act on its own.

---

## Design Rules (Non-Negotiable)

1. **No menus**
2. **No text explanations**
3. **No meters or HUD**
4. **No explicit goals**
5. Player must *infer* meaning
6. Creature state always changes **slowly**
7. One interaction primitive per stage

---

## Data Ownership Model

- Each stage has its own files:
  - `CreatureStageX.gd`
  - `CreatureBrainX.gd`
- No inheritance chains
- No abstract base classes
- Duplication is acceptable
- Clarity > DRY

---

## Persistence Rules

- Save file remains a single `creature.json`
- New stages may add keys
- Never remove or reinterpret old data
- Older stages must remain loadable

---

## Stage 2 — Intent Formation (Detailed Spec)

### New Internal Concepts

#### 1. Preference Weights
Creature tracks **which interaction patterns feel “better”**.

Examples:
- Fast rhythmic taps → stimulating
- Slow consistent taps → soothing
- Erratic taps → confusing

These are **implicit**, numeric, hidden.

---

#### 2. Anticipation Window
Creature learns:
- Typical delay between interactions
- Becomes subtly restless when expected input does not arrive

This is *not punishment*.
It is *waiting*.

---

#### 3. Reaction Delay
Creature does **not always react immediately**.

- Sometimes pauses
- Sometimes under-reacts
- Sometimes exaggerates

Delay depends on:
- Emotion
- Preference alignment
- Recent overstimulation

---

#### 4. Soft Internal Needs (Invisible)

Examples:
- “Need for stimulation”
- “Need for calm”
- “Need for clarity”

These:
- Drift over time
- Are influenced by past interactions
- Are never exposed to the player

---

### What Stage 2 Does NOT Add

- No new inputs
- No autonomous actions
- No locomotion
- No sounds
- No UI
- No branching evolution yet

---

## Stage Transition Rule (0 → 2)

Creature may enter Stage 2 when **all** are true:

- Total taps ≥ threshold (≈150–300)
- At least 2 emotions have been dominant for sustained periods
- Tap variance has stabilized at least once
- Creature is no longer “surprised” by interaction

Transition should feel *quiet*.

No announcement.

---

## Visual Language (Stage 2)

- Micro-delays before reactions
- Longer idle animations
- Slight changes in breathing / pulse timing
- Emotion shifts are rarer but more stable

---

## Success Criteria

Stage 2 is successful if:
- Player feels the creature has expectations
- Player hesitates before tapping
- Player experiments with timing intentionally
- Creature feels less toy-like, more present

---

## Forbidden Mistakes

- Making the creature efficient
- Rewarding grinding
- Obvious progression indicators
- Letting the player “win”

---

## End of Bible
