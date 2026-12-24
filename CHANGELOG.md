# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.8] — 2026-12-24

### Changed

- The `group-has-*` variants are rewritten as an arbitrary variant that names
  the group by class and keeps the same condition and the same utility, with
  the same look: `[:where([class~='group/NAME']):has(CONDITION)_&]:UTILITY`.
  The upstream form compiles to a rule whose subject is any descendant of
  the group, and with one of those in a stylesheet Chrome restyles the whole
  page for every node inserted. Fourteen distinct classes in fifteen uses
  (`Message`'s `px-0` is in the header and the footer), component by
  component:
  `AlertDialog` (the title's `col-start-2` when there is media), `Message`
  (the avatar's `-translate-y-8` with a footer, the header's and footer's
  `px-0` for the ghost bubble), `Avatar` (the group count's two sizes and the
  icon's two sizes), `Field` (the description's `text-balance`),
  `Sidebar::MenuButton` (`pr-8` with a menu action), `Combobox` (the trigger's
  `hidden` when a clear button is there), `Item::Media` (`translate-y-0.5`
  and `self-start` with a description) and `InputGroup::Addon` (`pt-2.5` and
  `pb-2.5` with an input). `spec/parity_spec.rb` lists upstream's classes
  under `allowed_missing`, and `spec/reverse_parity_spec.rb` the new ones.
- `EventCalendar`: in a day's head, the child lifted above a lit face is
  named by its slot (`event-calendar-day-count`), where the rule was every
  child but the faces and the label. The head has no other child, so the look
  is the same.

### Added

- `EventCalendar`: `data-fade-others="false"` on the calendar turns off the
  fade to 30% of the other events while one's popover is open. Without it
  nothing changes. A done event still rests at its own 40%, as before.

### Upgrading

- An override in the old `group-has-…` form used to replace the gem's,
  because tailwind-merge saw the same variant on the same property. The gem's
  class now has a different variant, so both stay on the element and the
  gem's wins by order in the sheet: write the override in the new form.
- A caller's single-condition variant on the same property (for instance a
  `hover:` or a `data-[…]:` one) can now lose where it used to win by order:
  the new variants come later in the stylesheet at equal specificity. A plain
  utility and an important one behave as before.

### Measured

In Gestart's lab page, medians of five: inserting an iframe restyles 1,862
elements instead of 8,630 and takes 9.7 ms instead of 18.9; opening an event
restyles 1,866 instead of 8,632 and takes 8.3 ms instead of 17.8. The figures
include Gestart's own `:has()` rules rewritten in the same work, so they are
not the gem's share alone.

## [0.4.7] — 2026-12-22

### Changed

- `Select` skips each write the DOM already holds. At connect: the content's
  `hidden`, the trigger's `data-state`, and the `aria-controls` of the trigger
  and of the search input once a reconnect finds them already pointing at
  their content and list. In `render()`: the trigger's value,
  `data-placeholder`, the hidden input's value, and each item's
  `aria-selected`, `data-state` and indicator `hidden`. The value is compared
  whole and the DOM is read live, so a Select the server drew in its current
  state is left untouched.

## [0.4.6] — 2026-12-22

### Changed

- `EventCalendar`: a day's "+n" no longer carries a Tooltip of its own. The
  roll naming everyone who marks the day, grouped by reason, is drawn once a
  day in a `<template>` that both counts share, the folded "+n" and the
  normal one, and `shadcn--event-calendar-head-roll` copies it into the one
  Tooltip the calendar draws when the pointer reaches a count. The day action
  preview, with its new absences past three, goes from 20 `tooltip-content`
  and 439,944 bytes to 16 and 432,800.
- The fold rule hides the normal count by its trigger
  (`[&>[data-slot=event-calendar-day-faces-more-trigger]]:hidden`), a direct
  child of the faces, instead of a `:has()` through the Tooltip's wrapper.
  This also fixes a narrow cell showing both "+n": the wrapper's inline
  `display:contents` beat the rule's `hidden`, so the normal count stayed
  visible beside the folded one.

### Removed

- The markup a consumer could select changed:
  - The counts no longer sit in `[data-slot=tooltip]` and
    `[data-slot=tooltip-trigger]`, but in
    `[data-slot=event-calendar-day-faces-more-trigger]`.
  - `[data-slot=event-calendar-day-faces-roll]` is one per calendar that draws a
    count, at the calendar's end, outside the day, and empty in the server's
    HTML. A day's names live only in
    `template[data-slot=event-calendar-day-faces-roll-template]`, so a test
    that reads names from the server's HTML must read the template.
  - The reason heading has no `data-slot`, and no other hook: it is a bare
    `span`, the first child of a group that has a reason.
  - New slots: `event-calendar-day-faces-more-trigger`,
    `event-calendar-day-faces-roll-template` and
    `event-calendar-day-faces-shared-roll`.

## [0.4.5] — 2026-12-21

### Changed

- `Assignee::Crew` rewrites its "+n" in the text node it was drawn with
  rather than replacing it. Chrome answers a replaced text node, with any
  `:has(…) *` rule in the stylesheet, by restyling the whole page: about
  30ms for each crew that fits a new number of faces, on a month of ten
  thousand elements.

## [0.4.4] — 2026-12-21

### Changed

- No state inside `:has()`. With one rule whose `:has()` asks for `:focus`,
  `:focus-visible`, `:disabled` or `:last-child` anywhere in a page's
  stylesheet, Chrome restyles the whole document for every element added or
  removed: about 30ms on a page of ten thousand elements, at each tooltip,
  badge or row that comes or goes. The look is unchanged, screenshot for
  screenshot:
  - `InputGroup` draws its focus ring from `data-control-focus-visible`,
    which its controller writes while the control has a visible focus.
  - The `Calendar`'s caption dropdowns use `focus-within:` in place of
    `has-focus:`.
  - `Combobox` chips, `InputOTP` and `NativeSelect` dim on the `disabled`
    attribute (`has-[[disabled]]`, `has-[select[disabled]]`).
  - `ButtonGroup` drops upstream's rounding for a Select trigger followed by
    Radix's hidden `<select>`, which this port does not render.

## [0.4.3] — 2026-12-21

### Changed

- `EventCalendar`: a chip's kind icon and its "done" and paperclip marks are
  drawn once a render for each set of arguments, and reused on every chip
  that asks for the same. The markup is unchanged; a month of a hundred jobs
  renders about a tenth faster.

## [0.4.2] — 2026-12-21

### Changed

- `Assignee::Crew` writes its faces out instead of rendering an `Assignee`
  (an `Avatar` with its `Image` and `Fallback`) for each person. The markup
  is the same to the byte, with its classes still computed by those
  components, once per variant and icon. A month of a busy event calendar
  renders its crews about a quarter faster, with a third fewer allocations.

## [0.4.1] — 2026-12-21

### Changed

- `EventCalendar`: the chips' crews share one "+n" roll. Each chip used to
  carry a Tooltip naming its whole crew, hidden in the markup: about 1.8 KB
  a crew, some 200 KB of a month with a hundred jobs. The calendar now
  renders one `Assignee::Crew::Roll`, only when a chip draws a crew, and the
  crew's controller fills it from the faces on hover, pending first, and
  closes it when the pointer leaves or a fit hides the "+n".

### Added

- `Assignee::Crew`: `roll: :shared` draws the "+n" without its own Tooltip,
  for a host that renders one `Assignee::Crew::Roll` for all its crews.
  Without it the crew is as before.

## [0.4.0] — 2026-12-20

### Added

- `ToggleGroup`: `required: true`, in `single` mode, keeps one item on:
  pressing the item that is on leaves it on, as in a group of radios. For a
  choice that always has a value, such as a filter with a default. Preview
  `toggle_group/default`, its third group.

- `Popover::Tray`: a popover's drawer, kept in a pocket under it. Its
  trigger sits in the popover's body; the panel slides out from beneath the
  popover's edge on the side with room (`side: :auto`, or `:left` /
  `:right`), a step lower than the popover (12px shorter at each end, on the
  muted surface, the popover's shadow across the seam), and back in. It has
  an eyebrow, a title, a description, a scrolling body and a footer, which
  takes attributes of its own (`with_footer(class: "md:hidden")`). Below
  `md` it covers the popover as a second sheet, with a back chevron at 44px.
  Escape and a press outside the popover close it first; closing the
  popover puts it away. The panel is moved to the end of the popover's
  content, which has to be positioned without a stacking context and must
  not clip. Its controller is `shadcn--popover-tray`; preview
  `popover/tray`.

- `Assignee::Crew`: a row of `Assignee` tags for the people on a job, the one
  row a host uses wherever it shows more than one person. Red while pending,
  green when done; past `cap` (3), "+n", and only "+n" opens a Tooltip naming
  the whole crew, pending first. A face held under the mouse for 350 ms grows
  to say the person's name, over the row, which does not move: a copy of the
  face in a layer of its own, 2px larger and lifted by a shadow, the longest
  form of the name that fits. `bounds:` keeps the name inside the face's box
  (a chip) while it fits there, else centres it on the box. `fit: true`
  moves the split to what the row's parent has room for, each face as wide
  as it was last seen, so one face with an icon does not crowd out the rest.
  A person's `icon:` is the host's own markup, drawn before the initials and
  kept when the face grows to the name. Mouse only; the
  copy takes no pointer events, so a press still reaches what is under it.
  Its controller is `shadcn--assignee-crew`; preview `assignee/crew`.

### Changed

- `EventCalendar`: a chip that shows the client reads the event's title
  after it to a screen reader (` · <title>`, `sr-only`). Without the
  native `title` the chip was named by the client alone.

- The event calendar's chip whose popover is open takes a grey line on
  its left, bottom and right (inset shadows, so the chip keeps its size), to
  lift it off the calendar's ground; the top keeps the event's rail. So
  does any element with `shadcn-event-calendar-chip` whose popover is open.
- The event calendar's popover no longer clips (`overflow-hidden` moved from
  the content to its frame, which takes the content's radius) and is
  positioned without a stacking context (`relative z-auto`), so a
  `Popover::Tray` in the event's preview can slide out from under it.

- A done job's chip (`data-done`) goes to 40% opacity, card and text
  together, and back to full under the pointer, keyboard focus or its open
  popover. It used to fade only its ground (`--event-calendar-done-tint`,
  no longer read) and its rail, keeping the text whole.
- `EventCalendar`'s chips draw their people as `Assignee::Crew`, fitted to
  the foot. Its controller replaces `shadcn--event-calendar-people`, and the
  "+n" and its roll are now `assignee-crew-more` and `assignee-crew-roll`.
- `EventCalendar::Event::Assignee` takes an `icon:` (the host's markup), so a
  calendar event's people carry their icon to the chip as `Assignee::Crew`
  draws it anywhere.
  The crew Tooltip opens on the "+n" alone, no longer on the whole row of
  faces, each face naming itself.
- No `title` on an `EventCalendar` chip, in the rows and in the day's
  agenda: the browser's own tooltip opened over the faces and the "+n",
  saying a title the popover says anyway.

### Removed

- `EventCalendar::Chips` constants `CHIP_PEOPLE_FACE_CLASS`,
  `CHIP_PEOPLE_TRIGGER_CLASS`, `CHIP_PEOPLE_CAP`, `CHIP_PEOPLE_MORE_CLASS` and
  `CHIP_ROLL_DONE_DOT_CLASS`: the crew's classes are `Assignee::Crew`'s. A
  host drawing a crew of its own renders the component instead.

### Fixed

- A floating layer opened on the left or right (`side: :left` / `:right`:
  `DropdownMenu`, `Popover`, `Tooltip`) may be as tall as the viewport, less
  the collision padding, as in Radix. Its available height was the room
  *beside* the anchor, a width: a menu opened beside a button near the
  screen's edge, such as a sidebar's user menu on a phone, was cut to a
  couple of items and scrolled.

- A `ToggleGroup` in `single` mode says it is a choice of one, as Radix's
  does: the group is `role="group"` and each item a `radio` with
  `aria-checked`, where they were toggles with `aria-pressed`, which a screen
  reader announced as independent switches. `multiple` keeps `aria-pressed`.

## [0.3.6] — 2026-11-02

### Fixed

- A `Combobox` opens again after a click outside has closed it. The click
  dismisses the floating layer directly, which runs the controller's
  `closed()` but not `close()`, and only `close()` reset `openValue`: the
  controller still thought the panel open, and the next click on the field
  returned early from `open()`. `closed()`, where every way of closing ends,
  now resets it. Single and chips mode alike.

  `spec/system/combobox_spec.rb` closes the panel with a click outside, in
  both modes, and opens it again from the field.

## [0.3.5] — 2026-11-02

### Fixed

- A `Combobox` in **chips** mode is anchored to its chips box, as upstream's
  `useComboboxAnchor()` does, and its content carries `data-chips="true"`. It
  was anchored to the search field, which is only what the last chip leaves of
  its line: with the chips filling the box the panel shrank to a sliver —
  47px under a 147px box on a host's form — and started at the caret instead
  of at the box's left edge. With `data-chips` the content's own
  `data-[chips=true]:min-w-(--anchor-width)` applies, so the panel is exactly
  as wide as the box.

  `spec/system/combobox_spec.rb` checks the panel against the chips box, and
  that it follows the box down when a chip wraps to a new line.

## [0.3.4] — 2026-10-29

### Fixed

- A floating layer is placed again when **its own** size changes, not only the
  trigger's. A searchable `Select` opened above its trigger computes its top
  edge from its height, so when the search hid rows the panel shrank towards
  its top and its bottom edge climbed away from the field — 132px in the
  gallery, 329px on a host's form. The resize observer in `FloatingLayer` now
  watches the content as well as the anchor, which is what floating-ui's
  `autoUpdate` does, so every component built on it (Select, Combobox,
  Popover, DropdownMenu, HoverCard, Tooltip) follows its own size.

  `spec/system/select_spec.rb` opens the searchable select above its trigger,
  filters it down to one row, and checks the panel is still against the field.

## [0.3.3] — 2026-08-20

### Fixed

- A palette the **server** rendered now survives the boot. `getTheme` fell back
  to the literal `"neutral"` whenever `localStorage` held nothing, and
  `applyTheme` runs on every connect — so a host that sets a default with
  `shadcn_theme_class(default: "sky")` saw its palette until the JavaScript
  loaded and then watched it swap back, with nothing to explain it. That is
  every host without a `ThemeSelector`, since only the selector writes storage.

  The fallback now reads what the document already says: the `theme-*` class the
  server rendered, then the `data-shadcn-theme` the theme script tag stamps on
  `<html>`. The class comes first because it is resolved from the cookie this
  module mirrors every choice into, so it still knows the visitor's answer when
  storage has been cleared.

  Two bugs deep, and the second only showed once the first was fixed:
  `applyTheme` asked for the theme *after* removing the `theme-*` classes, so
  the fallback read a body it had just erased. It resolves before the loop now.

  `spec/system/theming_spec.rb` covers it with a palette chosen, storage
  cleared, and a fresh page — which was neutral before and is the chosen one
  after.

## [0.3.2] — 2026-08-19

### Fixed

- A button inside a `Drawer` now receives its click. `press` captured the
  pointer on the panel at every press inside it, whatever the press had landed
  on; capture retargets `pointerup` — and the compatibility `mouseup` with it —
  at the panel, and a click is dispatched at the common ancestor of down and up.
  So the click landed on the panel and the button got nothing. Every button in
  every drawer, the footer's own Close included.

  A press landing on `a`, `button`, `input`, `select`, `textarea`, `label` or
  inside `[data-vaul-no-drag]` is no longer a drag, so nothing is captured. That
  attribute is vaul's own way of saying "not from here" and was already
  honoured — but only in `shouldDrag`, which runs on the first *move*, by which
  time the capture has happened. The cost is dragging the panel by pressing on a
  control, which is not a gesture anyone makes deliberately.

  It hid because the two obvious ways of checking both work: typing in a field
  is fine, since focus follows `pointerdown`, and so is submitting with Enter,
  since no pointer is involved. It also survives a JavaScript `.click()`, which
  skips the pointer path — so no test driving the page that way could see it.
  Found in a host app, by a person: a form in a side drawer submitted with the
  keyboard and did nothing with the mouse.

## [0.3.1] — 2026-08-18

### Fixed

- An option added to a `Select`, `Combobox` or `Command` after its controller
  connected now gets an id, so `aria-activedescendant` has something to point
  at. The ids were handed out once in `connect`, which only ever saw what the
  server rendered — anything appended later arrived without one, the attribute
  pointed at nothing, and the highlight moved on screen while a screen reader
  followed none of it. Silent, and invisible to anyone not listening.

  The id is assigned where it is read instead, so it no longer matters when or
  by whom the option was created. Found wiring a dependent select in a host app:
  choosing a client refills the sites beside it.

## [0.3.0] — 2026-08-18

### Added

- **`input_attributes:` on `Select`, `RadioGroup` and `ToggleGroup`**, reaching
  the hidden input that carries the control's value into the form and nothing
  else. That input is the library's own invention — Radix bubbles a native
  control instead — and a host had no way to name it. `id`, which a
  `<label for>` or an external script needs, and `form`, which is how HTML lets
  a control submit with a form it does not sit inside, had no workaround at all.
  `name` and `value` stay the component's.

  Not offered on Combobox in `multiple` mode, Slider with several thumbs or
  Calendar in `range`/`multiple`: those render several inputs, and copying a
  caller's attributes onto each would duplicate `id` and connect a
  `data-controller` once per input. Those take their attributes on the root.

  Every rendered snapshot is unchanged: the attribute order the components
  emitted before is preserved.

## [0.2.1] — 2026-08-17

### Fixed

- `data-controller` from a caller now concatenates onto the component's own
  instead of being emitted twice. `data-action` was given this treatment
  already; `data-controller` was missed, and its failure is quieter — two
  attributes is invalid HTML, the browser keeps the first, which is the
  component's, so the *caller's* controller never connects with nothing logged
  and the component still working. Found in a host app wiring a dependent
  select: `data: { controller: "set-location" }` on a Select, and choosing a
  client silently stopped reloading its locations.

## [0.2.0] — 2026-08-17

### Added

- **Multiple selection in `Combobox`.** `multiple: true` takes an array in
  `value:` and renders the chips box in place of the field, through a new
  `combobox_chips` slot. Choosing an option adds a chip, taking it again puts it
  back, and Backspace on an empty field removes the last one. It submits as a
  Rails collection — `name` gains `[]`, one hidden input per value, plus an
  empty one so clearing every chip still sends the parameter. The chips markup
  was already ported; adding one is what was missing. Two of the rules are ours
  rather than upstream's, because Base UI documents neither and is not vendored
  here to check against; both are named as such in the system spec. See
  [features/combobox.md](.claude/docs/features/combobox.md).

- `bin/eslint`, and a lint step for it in CI. It covers the one thing Ruby
  tooling cannot see: whether the JavaScript refers to something that exists.
  `stimulus_contract_spec` checks the other direction, from the components in.
  Node is a development dependency and only that — the gem ships no npm package
  and needs none at runtime.

### Fixed

- `shadcn_t` did not fall back to the bundled English, though the comment above
  it had claimed it did since it was written. Every string the components render
  went through a bare `I18n.t`, so a host whose locale was not `en` got
  `I18n::MissingTranslationData` — and with `config.i18n.raise_on_missing_translations`,
  which the Rails generators turn on in development and test, a raised page
  rather than a fallback string. Found by installing the gem in an Italian app,
  where the searchable select took the page down.

- `MessageScroller`'s controller called `getContentBottom`, which is exported by
  `scroll_geometry.js` and was never imported there. The method around it was
  called by nothing, so it is gone rather than repaired — it would have thrown
  for the first caller. Found by eslint's first run.

## [0.1.0] — 2026-08-17

The first release. shadcn/ui ported to Rails ViewComponent 1:1 — the same part
names, variants, Tailwind classes and `data-slot` attributes — with Radix UI's
behaviour reimplemented in Stimulus, and no React and no npm at runtime.

### Added

- **Every component in the vendored registry.** 64 families under `Shadcn::`,
  from `Accordion` to `Tooltip`, with `parity_spec`'s `not_yet_ported` list
  empty. `form` is the one deliberate exception: it is answered by a Rails
  FormBuilder rather than transcribed, since Rails already owns ids, names and
  errors.
- **32 Stimulus controllers**, one per family with behaviour, over shared
  modules for positioning (`popper.js`, `floating.js`), the dismiss stack, the
  focus trap, the browser's top layer, typeahead and exit animations.
- **Shapes drawn on the server where the React version reaches for a package.**
  The calendar builds its own months, the carousel its own track, the OTP input
  its own boxes, and the chart draws pie, bar, line and area over a `Chart::Plot`
  that computes the scale, the ticks and the bands — because `chart.tsx` draws
  nothing at all, and recharts is 29,091 lines. Where a package *is* the work,
  that is recorded rather than pretended away.
- **The icons are lucide's own files**, vendored under `vendor/lucide/icons` and
  generated into the registry the component reads. A host adds its own with
  `IconRegistry.load_directory`, a directory of SVGs and one line — no asset
  pipeline involved.
- **An accessibility audit in both palettes**, over every preview, at rest and
  with each layer open. The colour scheme is pinned, because headless Chrome
  otherwise takes it from the desktop it runs on and audits whichever palette
  the author is sitting in front of.

- RuboCop, on [Rails omakase](https://github.com/rails/rubocop-rails-omakase) —
  which is the style the codebase was already written in — with `bin/rubocop`
  and a lint job in CI. The generated theme registry, the dummy application and
  the vendored shadcn sources are excluded.
- An axe audit over every family, at rest and with each layer open, plus
  contrast in dark mode. It found that Select, Checkbox and Switch reached the
  browser with no accessible name — a `<label for>` does not name a `<button>`,
  and `role="combobox"` forbids taking the name from content. The FormBuilder
  now wires `aria-labelledby` for them, and the previews demonstrate it.
- System specs driving headless Chrome against the gallery, so the
  Stimulus controllers, `popper.js`, the dismiss stack and the focus trap are
  executed rather than merely name-checked. They cover open/close, keyboard
  navigation, focus trapping and restoration, scroll locking, positioning and
  flipping, ARIA wiring, and mode/palette persistence across reloads.
- `shadcn_form_with` and `ShadcnViewComponent::FormBuilder`, wiring the `Field`
  family to a model: ids and names from Rails, error text, `aria-invalid`,
  `aria-describedby` and `data-invalid` from `ActiveModel::Errors`. Controls for
  input, textarea, native select, select, checkbox, switch, radio group and
  submit.
- A `part` macro for the sub-components that are only an element with a
  `data-slot` and fixed classes. Declared on the family module, they no longer
  need a file each — 53 files and their directories are gone, and a family now
  reads on one screen. The generated classes are identical, which the rendered
  snapshots confirm.
- Theming: 24 shadcn palettes generated from the upstream registry, a
  `shadcn--theme` Stimulus controller, `ModeToggle`, `ModeSwitcher` and
  `ThemeSelector` components, and `shadcn_theme_script_tag` to apply the stored
  preference before the first paint.
- `bin/rails generate shadcn_view_component:install`, which resolves the
  Tailwind `@source` path from the loaded gem instead of asking you to guess
  where bundler put it.
- Every user-visible string goes through I18n under `shadcn_view_component.*`,
  with shadcn's English as the default.
- `spec/snapshot_spec.rb`: golden snapshots of the rendered HTML for every
  preview, which is what catches a class that moved to the wrong part or the
  wrong variant.
- `spec/stimulus_contract_spec.rb`: asserts every `shadcn--x#action`, target and
  value a component emits exists on the matching controller.
- `config.shadcn_view_component.cache_size` for tailwind-merge's LRU, defaulting
  to 10,000 rather than the gem's 500.

### Fixed

- The controllers re-sync on `turbo:morph`. A morph refresh rewrites attributes
  in place without disconnecting them, so `connect()` never ran again and the
  DOM went back to the server's state while the controller kept the old ids,
  targets and open/closed state. The dummy app now runs Turbo, and
  `spec/system/turbo_spec.rb` covers Drive navigation, cache restoration and
  morph refreshes.
- Floating layers and modals are promoted to the browser's top layer with the
  Popover API, so a stacking context above them — a `sticky z-40` header, an
  `isolate` card, anything with `opacity < 1` — can no longer bury them. They
  stay where they are in the DOM, so the Stimulus actions inside them keep
  working. Browsers without the API keep the previous `position: fixed`
  behaviour.
- Attributes passed by the caller now win over the component's own, matching
  React's `{...props}` spread. Previously `Icon.new("x", width: "16")` rendered
  `width="24"` and every caller override was silently ignored.
- `data: { action: … }` no longer emits a second `data-action` attribute. The
  duplicate was invalid HTML, and the browser kept the first — so the
  component's own action never fired.
- DOM ids use a counter instead of `crypto.randomUUID()`, which is defined only
  in a secure context: over plain HTTP the controllers threw on connect and
  dialog, select, dropdown and tooltip were silently dead.
- Escape no longer stops propagating at the document capture phase, where an
  open layer — a tooltip was enough — swallowed the key for the whole page.
- Floating content returns to its original position in the DOM instead of the
  end of its container, which reordered the markup after one open/close.
- Repositioning is coalesced into one animation frame, instead of forcing a
  synchronous layout on every scroll event.
- The gem ships its own `[data-slot][hidden]` rule rather than relying on
  Tailwind's preflight, which a host app may not import — without it every
  dialog, sheet, dropdown and select painted open on load.
- `:root` and `.dark` are generated from the same registry data as the palettes,
  so the default look really is `theme-neutral`. They had drifted.

### Removed

- The `surface-*`, `code-*`, `selection-*` and `destructive-foreground` tokens.
  They dress ui.shadcn.com's own chrome, no ported component uses them, and no
  registry palette defines them.
- Dead scaffolding from `rails plugin new`: `test/test_helper.rb` (no minitest
  tests exist), and the dummy's `config/ci.rb`, `bin/ci` and `bin/setup`, which
  ran `bin/rails test` against nothing.
