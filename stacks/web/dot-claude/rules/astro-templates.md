---
paths:
  - "**/*.astro"
---

# Astro templates

- **An inline element right before punctuation.** prettier-plugin-astro reflows `<span>Acme</span>?` into `Acme`, `</span>` and `?` on separate lines, with `{' '}` beside them. The line break renders as a space, so the page shows "ACME ?". Put `{/* prettier-ignore */}` on the line before the element that holds the text, and write the inline element tight against the punctuation. Use the `{/* */}` form, because an HTML `<!-- prettier-ignore -->` ships into `dist`. Guard it with a test that scans every template recursively (`src/components`, `src/layouts`, `src/pages`) and fails when a closing `span`, `a`, `strong`, `em`, `b` or `i` is split from its punctuation. The pattern is:

  ```astro
  {/* prettier-ignore */}
  <p>Is it <strong>Acme</strong>?</p>
  ```

- **A text node that has to stay tight.** A line in the middle of markup is whitespace, and whitespace inside an inline element shows as a space (`<span> Acme </span>`). Where the text is built from pieces (a title and the list of items it names, a count's `<span>` between the words round it, a skip link's note) put `{/* prettier-ignore */}` on the line before and keep the pieces on one line. A `</span>` followed by `:` in the source is flagged like one followed by a comma, so put the span in the last branch of a conditional (`kind === 'words' ? text : <span>{text}</span>`).
