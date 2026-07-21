---
name: write-learning-note
description: Explain a Home Cloud engineering concept and maintain a focused Markdown lesson under docs/learning. Use when the user says a concept is unclear, asks why a technology or architecture is used, asks to be taught something encountered during this project, or explicitly requests a learning note.
---

# Write Learning Note

Turn a point of confusion into a durable, project-specific lesson while answering
the user's immediate question in plain language.

## Workflow

1. Read `AGENTS.md` and the project document directly related to the concept.
2. Search `docs/learning/` for an existing lesson on the same concept.
3. Explain the concept before assuming it is an accepted project decision.
   Clearly separate general facts, project choices, and open questions.
4. Create `docs/learning/NNNN-short-topic.md` for a new concept. Use the next
   available four-digit number. If the same concept already has a lesson, improve
   that file instead of creating a near-duplicate.
5. Link the lesson from `docs/learning/README.md`.
6. Check links and run `git diff --check`.

Do not modify application code merely because a concept was explained. Do not
turn an illustrative example into an accepted architecture decision.

## Lesson format

Use only the sections that help the concept:

```markdown
# Concept name

## Why this came up
## Mental model
## How it applies to Home Cloud
## Small example
## Benefits and costs
## Common mistakes
## Questions to check your understanding
## Related project documents
```

Prefer one concrete Home Cloud example over several generic definitions. Define
jargon on first use. For comparisons, explain failure modes and operational costs,
not only advantages. Cite current primary documentation when a factual claim may
have changed; timeless explanations do not require web research.

