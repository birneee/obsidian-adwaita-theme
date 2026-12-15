---
tags:
  - adwaita
  - showcase
date: 2026-12-16
done: true
rating: 5
aliases:
  - All elements
---

Every element of a note in one place, to check the theme at a glance.

## Text

**Bold**, _italic_, ~~strikethrough~~, ==highlight==, `inline code`, a [[GNOME or KDE|link to a note]], an [[Unresolved note]], an [external link](https://gnome.org), a #tag and a footnote[^1].

### Heading 3

#### Heading 4

##### Heading 5

###### Heading 6

---

## Lists

- Bullet
  - Nested bullet
    - Third level

1. Numbered
2. Second
   1. Nested numbered

- [ ] Task
- [x] Done task
  - [ ] Nested task

## Quotes and callouts

> A block quote,
> over two lines.

> [!note] Note
> With a [[Reading list|link]] and `code`.

> [!tip] Tip

> [!warning] Warning

> [!danger] Danger

> [!question]- Collapsed question
> Hidden until expanded.

## Code

```python
def greet(name: str) -> str:
    return f"Hello {name}"  # comment
```

## Table

| Left | Center | Right |
| :--- | :----: | ----: |
| one  |  two   | three |
| four |  five  |   six |

## Math

Inline $e^{i\pi} + 1 = 0$ and a block:

$$
\sum_{n=1}^{\infty} \frac{1}{n^2} = \frac{\pi^2}{6}
$$

## Diagram

```mermaid
graph LR
  Sidebar --> Content --> Header
```

## Embed

![[Reading list]]

[^1]: The footnote.
