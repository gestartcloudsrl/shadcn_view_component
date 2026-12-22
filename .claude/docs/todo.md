# TODO

Ordered by what blocks a release, then by value. Rationale for anything already
decided is in `decisions/`.

The dummy serves two full pages a Lookbook preview cannot give: `/sidebar` and
`/chat`. Both double as system-spec fixtures — `/chat` is where the message
scroller's load behaviour is asserted, because it is the realistic case.

## Before publishing

- [ ] **Nothing exercises the install path end to end, in CI.**
      It has now been exercised *by hand*, once, and it found the second half of
      the install broken: the generator appended
      `registerShadcnControllers(application)` to `app/javascript/application.js`,
      where a stock Rails 8 app defines no such binding. `ReferenceError:
      application is not defined`, nothing registered, every dialog and select
      inert — while the CSS worked, so it looked installed. Fixed, and
      `spec/install_generator_spec.rb` now covers both halves.

      **How it was found, because it is the only way this class of bug is
      found:** `rails new` in a scratch directory, the gem added with `path:`,
      the generator run, a page with a Button and a Dialog, and a click. The
      dummy cannot stand in for that — it has no `controllers/` directory at
      all and starts Stimulus in its own `application.js`, and its Tailwind
      entrypoint reaches the engine with `../../../../..`. It is the one
      application arranged unlike every host.

      What is still missing is doing that *in CI*, on every commit: generate a
      throwaway app, install into it, boot it, click one component. Until then
      the install is verified by the two specs plus whoever remembers to try it
      by hand.

- [x] **Create the GitHub repository and push.** Done, at
      `github.com/gestartcloudsrl/shadcn_view_component` — **not** the
      `sirion1987/…` the gemspec named, which made its `homepage`,
      `source_code_uri`, `changelog_uri` and `bug_tracker_uri` four links to a
      repository that does not exist. Corrected; they all derive from
      `spec.homepage`, so it was one line.

      The first push was rejected: `test/dummy/log/test.log.0` had been in the
      history since the initial commit at 100 MiB *plus four bytes*, against
      GitHub's hard limit of exactly 100 MiB. `.gitignore` said
      `/test/dummy/log/*.log` and Rails rotates to `test.log.0`, which that glob
      does not match. Removed with `git filter-repo`; the repository went from
      23 MB to 1.9 MB.
- [x] **Decide the version.** `0.1.0`, tagged. Not because the API is unsettled
      — `part`, the FormBuilder and the `Shadcn::` namespace have held through
      every family since — but because nothing has been used by an application
      that is not this repository's own dummy, and three days of leaving this
      machine produced three real defects (a 100 MiB blob, a palette never
      audited, controllers never registered). A first release says *this is
      complete and unproven in the field*, which is the truth.

      What 0.1.0 contains is written in the CHANGELOG rather than here: every
      family in the vendored registry, `not_yet_ported` empty.
- [x] **Check the CI actually passes on GitHub.** It runs, and it is green —
      `browser-actions/setup-chrome` and the whole browser suite included.

      It earned its keep on the first red run, and the lesson is worth more than
      the item: **it audited a palette this machine never had.** Headless Chrome
      takes `prefers-color-scheme` from the desktop it runs on, so a Mac in dark
      mode and a Linux runner with no preference audit different halves of the
      themes — and eleven real contrast violations had been sitting in the half
      nobody ran. The suite now pins the scheme and audits both; see
      [decisions/03-testing.md](decisions/03-testing.md).

      What CI is still not proving is anything a *host* does: it runs this
      repository's own suite, against the dummy, which is the one application
      arranged unlike every other. That is the entry above.

## Coverage gaps worth closing

- [x] **The workload's «Show all» link carried `aria-pressed`.** With
      `show_all_url:` it was an `<a>` from `nav_button(…, pressed: show_all)`,
      which ARIA does not allow (axe's `aria-allowed-attr`). Gone with the
      toggle: *Show all events* is now a `menuitemcheckbox` in the options
      panel, whose `aria-checked` a link may carry
      ([event-calendar](features/event-calendar.md#show-all-events-in-the-panel)).

- [x] **Reverse parity.** `spec/reverse_parity_spec.rb` compares the classes
      rendered on each `data-slot` against the whole vendored corpus. Took three
      designs; the two that failed and the trade the third makes are in
      [decisions/03-testing.md](decisions/03-testing.md).
- [ ] **A screen-reader pass.** axe covers names, roles, required parents and
      contrast. It does not tell you whether the experience makes sense in
      VoiceOver or NVDA — for a library whose pitch is Radix's accessibility,
      that is the claim least tested, and it cannot be automated: it needs a
      person and assistive technology.

      Where to spend the hour, in descending order of how likely each is to be
      wrong:

      1. **The searchable select** (`select/previews/searchable.html.erb`). The
         newest pattern in the gem and the only one using virtual focus —
         `aria-activedescendant` on the field while DOM focus never moves.
         Listen for whether the active option is announced as the arrows move,
         and whether filtering to nothing says anything at all: there is no
         `aria-live` region, deliberately, and upstream has none either.
      2. **Select, Checkbox and Switch**, which are `<button>`s carrying an ARIA
         role — `default_tag :button` plus `role: "checkbox"` and
         `role: "switch"` respectively. The FormBuilder points a name at each;
         a bare component has nothing. Confirm the name is heard. On the
         **plain** select (`previews/default.html.erb`) the trigger is
         `role="combobox"`, and whether that reads sensibly on something not
         editable is the question; the searchable one's trigger carries no role
         at all, so listen to both.
      3. **The dialog and sheet**, for focus return and whether the exit
         animation's window leaks anything — `inert` is set while an exit is
         deferred, and the reasoning is in
         [decisions/02-javascript.md](decisions/02-javascript.md).
      4. **The accordion**, whose collapsing panel is deliberately exempt from
         `inert` and stays interactive while it closes.

      Anything found here is worth more than another automated check: axe has
      been run over every family, at rest and with each layer open, and it is
      green.
- [x] **The select's scroll-button auto-scroll.** Covered, once the pointer was
      driven through Chrome's own input pipeline rather than WebDriver's Actions
      API — see [decisions/03-testing.md](decisions/03-testing.md).
- [x] **`transform`/`filter`/`contain` ancestors.** Reproduced and measured:
      `spec/system/containing_block_spec.rb` opens a popover inside each of the
      three and asserts it still lands centred under its trigger. It does — the
      top layer covers this too, not only what paints over. Removing the
      promotion drops the panel 82, 176 and 270 pixels, one figure per ancestor,
      which is what a containing-block failure looks like.

## Examples upstream's docs show and this registry does not have

The gallery is being filled from the ToC of each component's docs page. Some of
what is there cannot be shown here, and the reason is always the same: the docs
now serve a different registry from the `new-york-v4` this gem ports. Measured
against the cva blocks and the `data-[…]` keys in `vendor/shadcn/ui`, not by
grepping — `button rounded` matches `rounded-md` in a class string and means
nothing.

- `accordion` — borders, card
- `badge` — with-spinner
- `button` — spinner, cursor
- `card` — size, spacing
- `empty` — background
- `toggle-group` — custom, **vertical** (`toggle-group.tsx` takes no
  orientation at all; this one was invented twice before it was checked, once
  as an `orientation:` that landed as an inert HTML attribute and once as a
  `flex-col` that stacked three items of three different widths)

Anything added to this list belongs in a preview comment too, so the next
person reads it where they would look for it.

## Components not ported (0)

All 27 unported sources were vendored, so this list is derived from what they
actually import rather than from memory, and `spec/parity_spec.rb` holds it as
`not_yet_ported` and fails if the two drift. All twenty-five have since been
ported —
`empty`, `button-group`, `input-group`, `item`, `sidebar`, the four markup-only
ones (`message`, `bubble`, `attachment`, `marker`), `message-scroller`,
`hover-card`, `direction`, `scroll-area`, `navigation-menu`, `slider`,
`context-menu`, `menubar`, `drawer`, `carousel`, `input-otp`, `calendar`,
`chart`, `resizable`, `command` and `combobox` — leaving **none**, with `form`
and `sonner` decided rather than pending (below).

The grouping this replaced was wrong in four ways, each recorded below. A fifth
error was mine, and is recorded with the group it belongs to.

- **Markup only** (0 left): `message`, `bubble`, `attachment` and `marker` have
  shipped — 22 parts, no controller, no event handlers.
  *The classification held on behaviour and understated the rest. Three of the
  four carry cva variants, `attachment` restamps `Button`, and `attachment`
  also reaches for three utilities that are shadcn's own CSS rather than
  Tailwind's — `shimmer`, `scroll-fade-x`, `scrollbar-none` — which no vendored
  source here defines. They were read from the stylesheet ui.shadcn.com serves
  and are now at the end of `shadcn.css`, which is the only hand-written CSS in
  this gem with nothing local to diff it against.*

  *`input-group` was in this group and should not have been.* It has an
  `onClick` on its addon — clicking the addon focuses the group's control — so
  it needed a Stimulus controller and a system spec. The classification missed
  it because it was reached by grepping for React hooks and not for inline
  event handlers. All eight candidates were re-checked with the right
  instrument afterwards; `input-group` was the only one affected.

- **Radix behaviour to reimplement in Stimulus** (0): the group is empty.
  *`context-menu` was one, and the guess held: eleven of its fifteen slots
  are the dropdown's restamped, and it needed no controller of its own — only a
  `contextmenu` handler and an anchor measured at a point.*
  *`menubar` was the other, and the guess held only halfway. Each menu is
  indeed a `shadcn--dropdown-menu` with a different prefix, but the bar around
  them is not the dropdown's at all: one menu open at a time, hover switching
  once one is, a tab stop managed by hand, and arrows that keep walking from
  inside an open panel. That is a controller of its own, and Radix's own
  `menubar.tsx` — vendored while porting it — is what the four behaviours are
  answerable to.*
  *`navigation-menu` has shipped, in the one of upstream's two configurations
  that does not need a portal — see
  [features/navigation-menu.md](features/navigation-menu.md).*
  *`scroll-area` has shipped, and it is the sharpest case yet of the line count
  in this list measuring the wrong thing: 58 lines of shadcn over 1,189 of
  Radix. Most of that did not survive — the layout is CSS, and the controller
  computes two numbers per axis. Take these four numbers as the size of the
  markup, never of the work.*
  *`direction` (22) has shipped and turned out to be a different shape from the
  rest of this group: shadcn's file wraps Radix's `DirectionProvider`, which is
  a React context and renders no DOM, so there was no component to port. What
  there was to port was the *consequence* — nothing in this gem's JavaScript
  read reading direction at all, and three controllers' arrow keys depend on
  it. `parity_spec` grew a third list for it, `no_markup`, because a component
  with no classes cannot be compared against any.*
  *`hover-card` (44) was the smallest and has shipped. It cost almost no new
  machinery — `floating.js` and `dismiss.js` already existed — and what it
  needed instead was reading Radix's source for two behaviours the shadcn file
  cannot show: every tabbable inside the card leaves the tab order, and the
  card stays open while text in it is selected. The first is ported; the second
  is not, and is recorded in features/README.md.*
  *Six of these were filed as "plain ports, no blocker". They are the same class
  of work as `dropdown_menu` and `select` — roving focus, typeahead, submenus,
  drag — not the same class as `badge`.*

- **Decided, not pending** (1): `form`. It will not be ported as components.
  `form.tsx` is react-hook-form's per-field state given five wrappers; the state
  has no counterpart on a server, and what the wrappers do with it — id, name,
  `aria-describedby`, `aria-invalid`, the error text — is what Rails'
  `FormBuilder` already does with a model. `ShadcnViewComponent::FormBuilder` is
  that, over the `Field` components. `parity_spec` holds it in its own list,
  `ported_as_a_form_builder`, so "not yet" stops being claimed. The seven
  divergences that follow are in [features/form.md](features/form.md) — and
  writing them found one that was not a divergence at all but a defect shared
  with upstream, since fixed: `aria-describedby` naming a description element
  that was never rendered.

- **Ours rather than ported** (1): `sonner`. `sonner.tsx` is forty lines of
  configuration and emits no `data-slot` at all — every element and every rule
  belongs to the package, 1,601 lines of TypeScript and 729 of CSS that no
  vendored source here contains. There was nothing to be 1:1 with, so this is a
  component of this port's own, holding sonner's measurements and its stacking
  and adding the two ways in a Rails app actually wants: a flash rendered with
  the page, and a `turbo_stream.append`. `parity_spec` holds it in
  `ported_as_ours`. See [features/toaster.md](features/toaster.md).

- **Blocked by a third-party npm package** (0): the group is empty.
  *`combobox` has shipped, and it was the last one. It is the only family
  answerable to **Base UI** rather than Radix — `data-open` where everything
  else writes `data-state`, `--anchor-width` where everything else reads
  `--radix-popper-*` — so those names are emitted here and nowhere else, and
  `popper.js` publishes the four unprefixed properties only when asked. Adding
  chips is the one half not wired; see
  [features/combobox.md](features/combobox.md).*
  *`command` has shipped. `cmdk` is 1,091 lines plus a 162-line fuzzy scorer,
  and the scorer was **ported rather than replaced**: the ranking is the
  component, and a palette that filters by substring is not one. Its `cmdk-*`
  attributes are rendered too, because shadcn's classes select them — the
  opposite call from the chart, whose `[&_.recharts-*]` classes select a DOM
  this port does not render. See [features/command.md](features/command.md).*
  *`resizable` has shipped. `react-resizable-panels` is 2,252 lines and no
  dependencies, and what it supplies is a drag, a keyboard and arithmetic over
  `flex-grow` — the layout itself is the browser's, which is the shape the rule
  above predicts. See [features/resizable.md](features/resizable.md).*
  *`chart` has shipped in part, and it is the one case where "blocked by a
  package" was **right**: recharts is 29,091 lines over eleven dependencies and
  it is doing the work — `chart.tsx` draws nothing at all. So the frame is
  ported 1:1 and the shapes are drawn here: pie, bar, line and area. Radar and
  radial are not drawn yet — they need their own trigonometry rather than the
  cartesian axis the other three share. See
  [features/chart.md](features/chart.md).*
  *`calendar` has shipped, and it is the fourth time in a row that "blocked by
  a package" was the wrong reading. `react-day-picker` is 9,744 lines of
  compiled ESM, of which 3,479 are locale data and 2,046 are the Ethiopic,
  Hebrew, Hijri, Persian and Jalali calendars — date arithmetic and names, which
  `Date` and `I18n` already are. It is also the first family here that renders
  correctly with no JavaScript at all. See
  [features/calendar.md](features/calendar.md).*
  *`input-otp` has shipped, and it went the same way `carousel` did: 715 lines
  of package, of which the component uses three values per box and a six-line
  rule. What the package mostly is — 21 of its lines name Safari, iOS, a
  password manager or a selection quirk — is what this port does *not* have,
  and that is written down rather than implied. See
  [features/input-otp.md](features/input-otp.md).*
  *`carousel` has shipped, and it is the clearest case yet that "blocked by a
  package" is a question to ask rather than a fact to record. embla is 3,170
  lines; `carousel.tsx` asks it for six things — two scrolls, two `canScroll`s
  and two events — and a scroll container answers all six. What did not come
  across is `loop`, the rest of `opts`, the `api` object, plugins and
  mouse-drag; see [features/carousel.md](features/carousel.md). Read the
  remaining seven the same way: measure what the component actually uses before
  taking the dependency as the answer.*
  *`drawer` has shipped, and "blocked by a package" turned out to be the wrong
  reading of it twice over. vaul is a Radix Dialog with a drag bolted on, so
  the open/close half was already ported and only the drag was new — measured,
  337 of vaul's 2,292 lines are the gesture and four features worth 541 more
  were cut. And the actual obstacle was not the package at all but its
  *stylesheet*: `drawer.tsx` renders no `touch-action` and no entrance
  animation, both live in the 256 lines vaul ships beside it, and without
  `touch-action: none` the browser takes the gesture and the drag never starts.
  See [features/drawer.md](features/drawer.md). Read the remaining eight the
  same way: the number in brackets is the package, not the work.*
  *`message-scroller` was in this group and has shipped. The package it depends
  on turned out to be MIT, dependency-free and in `shadcn-ui/ui` — the repo this
  gem already vendors from — so it was vendored to `vendor/shadcn-react/` and
  reimplemented against it rather than treated as a blocker. Prepend anchoring
  is the one piece still unwritten; see
  [features/message-scroller.md](features/message-scroller.md).*
  *Two of these were not recorded as blocked at all. `combobox` has moved off
  Radix to Base UI, so reimplementing it means tracking a second headless API
  rather than the one already understood; `message-scroller` depends on a
  package shadcn publishes itself. `drawer` was filed as a plain port and is
  vaul — which was right to correct, though the correction then overstated it:
  it has since shipped.*

- **A case of its own** (1): `form` is react-hook-form, and the Rails answer is
  the FormBuilder that already exists plus `field`, already ported — so it may
  be a question already answered rather than a port.
  *`sidebar` was the second entry here and has shipped: all 23 renderable parts,
  the open state and its cookie, `cmd/ctrl+b`, the menu button's `tooltip:`, and
  a mobile branch with the Sheet's backdrop and slide. The twenty-fourth export
  is `useSidebar`, a React hook whose job here is the Stimulus controller. See
  [features/sidebar.md](features/sidebar.md) and
  [decisions/02-javascript.md](decisions/02-javascript.md).*

The old list said "command/combobox" on one line. They are two files upstream,
which is why the total was 27 and not 26.

Most wanted in a real Rails app, roughly: command, combobox and the rest of
that list — `calendar`, `sonner`, `slider` and `sidebar` were on it and have
shipped.

Filtering is no longer wholly behind them: `Select::Component.new(searchable: true)`
ships a filterable select, built rather than ported since no Radix-based shadcn
select has one. `command`'s palette and `combobox`'s free-text entry are still
unported and still blocked on npm — a filter over options already rendered is a
smaller thing than either.

## Upstream has three variants now, and Radix is not the one it shows first

Observed on 2026-08-08 by opening the docs:
`ui.shadcn.com/docs/components/dropdown-menu` **redirects to
`/docs/components/base/dropdown-menu`**, and the page offers three tabs — Base
UI, React Aria, Radix UI — in that order. This gem ports the Radix variant (37
of the 61 files in `vendor/shadcn/ui/` import `radix-ui`).

They are not the same component. Driven from the keyboard, ArrowDown on the last
item wraps to the first in the Base UI demo and does not move in the Radix one —
the divergence that started this entry. That is a default, not a behaviour:
Base UI's `Menu.Root` takes `loopFocus`, `boolean`, **defaulting to `true`**,
where Radix's `loop` defaults to `false`. Same knob, opposite ends. Read from
base-ui.com's API reference, not from Base UI's source.

Base UI documents no prop for typeahead, its buffer or its timeout, on either
Menu or Select — but its release notes list "Reset typeahead on external blur"
as behaviour, which Radix also does (vendor/radix/ui/menu.tsx:585-590). Two
independent upstreams agreeing is what moved that from a curiosity to a gap;
it is the now-closed "typeahead buffer survived a close" entry below.

What is *not* established: whether shadcn considers the Radix variant legacy,
deprecated, or simply one of three supported choices. Tab order and a redirect
are not a statement of intent, and no such statement was read. Answering that is
the first step here, not picking a variant.

The immediate practical cost is a trap: **checking the port against the docs site
now compares it to a different library by default.** Anyone reaching for
"upstream says…" has to select the Radix tab first.

Select is reported to differ between the two variants as well. What was checked
here is only the Radix side, and the port matches it: with `apple, banana,
blueberry, grapes, pineapple`, pressing `g` then `p` inside one second searches
`"gp"`, matches nothing and stays on grapes, while `p` after the 1s buffer
expires reaches pineapple — now covered by "stays put when the accumulated search
matches nothing" in `spec/system/select_spec.rb`. **What Base UI does instead was
not measured**: the docs demo's panel closed on every click attempt, by mouse and
by keyboard, and driving it was abandoned rather than guessed at.

## Do not compare the look against the docs site

Measured 2026-08-09 while checking the message scroller's buttons: the live
demo's button computes to `rounded-2xl` with a 1px border, and this port's to
`rounded-md` with none. Neither is wrong. The docs page serves the **Base UI**
registry, whose Button is a different component from `new-york-v4`'s — the
variant order recorded above, showing up as a visual difference rather than a
behavioural one.

So the rule in `CLAUDE.md` — open upstream's example and read what it renders —
holds for *shape*: which parts nest where, which element owns which attribute.
It does not transfer to **appearance**, because the appearance on that page
belongs to a registry this gem does not port. Check a class string against
`vendor/shadcn/ui/`, not against a screenshot.

**It happened twice, the same way, with the rule already written down.** The
second time, 2026-08-10: a person compared the two context menus side by side
and ours had a visibly thicker line where a submenu meets its parent. Both
panels were measured, both overlaps came out the same, and the difference was
still there — because the *shape* was identical and the difference was not
geometric at all. The docs' panel computes `border-width: 0` and is drawn with
`ring-1 ring-foreground/10`; ours carries `border`, which is what
`vendor/shadcn/ui/context-menu.tsx` asks for. Two borders meeting read as one
thick line; a ring meeting a border reads as one thin one.

So the rule needs its practical half, because knowing it abstractly did not
stop either mistake:

> **Read the element's class list before measuring anything.** `cn-*` classes,
> `ring-` instead of `border`, `rounded-lg` instead of `rounded-md`, `data-open:`
> instead of `data-[state=open]:` — any of those means the page is rendering the
> other registry, and no measurement taken after that point is a comparison.

It costs one `getComputedStyle`-free look at `element.className` and settles in
seconds what pixels cannot settle at all.

## The registry moved, and this gem ports the older one

Found while looking for the searchable select's source, 2026-08-08.

shadcn now authors components as **bases** (`base`, `radix`, `aria`) crossed with
**style token sheets** (`nova`, `sera`, `vega`, …), and the generated components
carry semantic `cn-*` classes whose rules live in those sheets.
`apps/v4/registry/README.md:16` calls `new-york-v4` — the registry this gem ports
— "the legacy source registry".

Measured rather than inferred: `new-york-v4` and `bases/radix` hold 61 components
each, differing by one in each direction (`questionnaire` there, `form` here),
and `select.tsx`, `dropdown-menu.tsx`, `button.tsx` and `card.tsx` are
byte-identical to the copies in `vendor/shadcn/ui/`. The changelog says "Radix is
not being deprecated. We still support it, and every update and new component
will ship for both libraries." So: **frozen, not abandoned.**

Not established: whether `new-york-v4` will keep pace. That is the open question,
and it is not answerable from the repository.

What following the new architecture would cost: adopting `cn-*` plus the style
sheets that define them, which is a different gem from this one — every class
string here is a Tailwind utility, and `parity_spec` compares utilities. Worth
noting that it would not have delivered the component that raised the question:
`bases/radix` has no searchable select either.

## Smaller things

- [ ] **`floating.js` leaves a stray content after a morph while a layer is
      open.** `dismount()` (`app/javascript/shadcn/floating.js:158-162`) puts
      the content back with `placeholder.replaceWith` or `home.appendChild`; if
      a Turbo morph replaced the wrapper's surroundings meanwhile, the content
      it restores is the old one, beside the server's new one. Found reviewing
      V2's head roll; not reproduced in a spec, not fixed.
- [ ] **A row inside `agenda: :drawer` cannot open a host's Sheet.** The
      documented recipe, `attributes: { data: { turbo_frame: "event", action:
      "shadcn--dialog#open" } }`, resolves in Stimulus to the nearest
      `shadcn--dialog` controller above the row, and inside the drawer that is
      the agenda's own drawer. Found while checking that a Sheet stacks over the
      drawer (228210c). The row click was observed not to open the Sheet while
      building and is explained by Stimulus' scope resolution; no committed spec
      clicks a row. What a spec does pin: a Sheet opened through its own
      controller lands on top and Escape closes it first
      (`spec/system/event_calendar_spec.rb`, "a Sheet over the drawer", which
      calls the controller from script). What is not: any way to open it *from a
      row* — none has been run, so none is documented. See
      [the feature doc](features/event-calendar.md#the-agenda-in-a-drawer).
      For an event's *detail*, `agenda_detail:` is the path and does not need
      this; what stays open is a host's own Sheet from a row
      ([the detail](features/event-calendar.md#an-events-detail-in-the-drawer)).

- [ ] **`agenda: :drawer` follow-ups.** Link cells (`day_url:`) never announce
      the selection: on a full-page link the navigation would cut it, and a
      frame-backed drawer stays silent because `openDay` marks the cell without
      calling `announceSelection`. And a Turbo morph while the drawer is open is
      unverified (the morph may strip the open state, or the dialog may hide
      without tearing down its scroll lock and dismiss layer).
      [The feature doc](features/event-calendar.md#the-agenda-in-a-drawer).

- [ ] **The event calendar's desktop month takes two clicks to open an event**
      (the day, then the row), where it took one. Events open from the row in
      the day's list and the chip stays decoration, see
      [the feature doc](features/event-calendar.md#what-an-event-says-and-where-it-opens).
      A product owner is deciding. **Trigger: if two clicks are refused, revisit
      the month alone**; the week and the day ship either way. Nothing built
      toward the alternative, and none is designed.

- [x] **Profile the client-side redraw before optimising it.** Done, and the
      answer is *don't*. A 2,000-event month redraws in **19.4 ms** — one frame,
      for a density no host should be shipping in the first place, and against
      54 ms for the server render of a smaller month. Where it goes, nested:

      | | ms | of 19.4 |
      |---|---|---|
      | `ticksElement` | 9.5 | 49% |
      | `segmentsIn` | 5.2 | 27% |
      | `format` | 0.3 | 1.5% |
      | `eventsOn` | 0.1 | — |

      Inside `ticksElement`, sorting is **0.4 ms** and building the nodes 1.4;
      the remaining ~7.7 ms is the DOM itself — cloning, writing `data-color`
      onto two thousand spans, attaching them. No reordering touches that, and
      the per-span cost is already as low as it goes: the strip carries the
      classes, which is why a mark has two attributes and nothing else.

      So the three optimisations that looked obvious are worth, measured: a
      colour-rank `Map` instead of `colorsValue.indexOf` — **0.4 ms against
      0.4 ms**, because it scans six elements; caching the locale arrays that
      `format` rebuilds — 1.5% at the absolute most; a single pass over a week's
      segments instead of nine — a slice of the 3.7 ms `fillDay` spends outside
      `ticksElement`. The one with headroom is `segmentsIn`, six full scans of
      every event per redraw, and it is 27% of a number that was never the
      problem.

      Kept as a closed entry rather than deleted, because the proposal is
      re-derivable from the code in about a minute and the measurement is not.

- [ ] **`agenda` means two things in `density`'s parameters.** It is a value of
      `showing` — the daily reading's list half, labelled *List only* — and a
      value of `turbo`, where the day view lands. They never collide in the UI,
      because the label is "List only" and the panel never shows the second at
      all; they collide in the URL, where `showing=agenda&turbo=agenda` is two
      unrelated facts wearing one word. Renaming `turbo`'s value — `inline`,
      say, for "in the flow of the page" — costs three spec URLs and takes a
      word back. Found beside the `view`/`period` merge and left alone
      deliberately: one incongruence at a time, and this one misleads a reader
      rather than the code.

- [ ] **The hours axis positions with `left`, and the family has never been
      seen in RTL.** The crossing rail and the band's margins now use logical
      edges, and `direction_spec` holds them — but `Hours::Component` places
      chips and bars with `left-(--at)`, so a right-to-left locale gets a
      correctly-cut chip on a timeline that still runs the other way. Flipping
      it is a decision about behaviour, not a token swap: the ruler, the
      gridlines, `axis_style` and the controller's own arithmetic all have to
      agree, and `inset-inline-start` only moves the first of those. The rest of
      the gem stays physical on purpose — upstream is, and diverging on class
      strings is the thing this port does not do.

- [ ] **Split `event_calendar_controller.js` — not yet, and here is the
      trigger.** The split was built and thrown away rather than argued about,
      so the numbers below are measured and not estimated. 570 lines came apart
      cleanly into **298 frame + 308 drawing**: the frame walks between months,
      selects, handles the keyboard and announces what the options panel asks
      for; the drawing packs lanes, builds the index and fills the cells, which
      three of the four readings never run.

      Four things the spike found that the argument had not:

      - **The dependency runs the wrong way.** The drawing asks the frame for
        `mark` and `mod`, two helpers of three lines — and, since the focus fix,
        for `cellFor` and `focusCell` as well, which is four rather than two but
        the same shape. It is the frame that reaches into the drawing — `next`,
        `previous`, `today` and `focusDay` through `goTo` to `render`, and
        `select` to `eventsOn` and `renderAgenda`. Splitting therefore costs
        three no-op hooks on the base.
      - **Those hooks would be dead.** Only the subclass is ever registered, and
        it overrides all three, so the base has one implementation and no
        caller. It is an abstraction with nothing to abstract over yet.
      - **`stimulus_contract_spec` goes blind** — 35 failures at once, because it
        maps an identifier to *one* file by name and half the surface moves
        elsewhere. Teaching it to follow the base costs about seven lines, and
        introduces a hole of its own: `static targets` takes the first match, so
        a subclass declaring its own would silently hide one of the two groups.
      - **`get month()` is the member that gets misfiled**, and it did: a split
        that lists methods by name misses the getter, which then travels with
        whatever it was sitting next to. It went to the drawing, and `next` and
        `previous` need it — so the base was broken and nothing said so, because
        the base is never the class that runs. Whoever does this for real should
        check the seam by *running the frame alone*, which is the one thing this
        spike could not do.

      **It saves no bytes** — `+835` of them, in fact, for the imports and the
      class headers. `shadcn/index.js` imports all thirty-three controllers
      eagerly, so the second file is imported too. A host that wants fewer
      already has the door open, since `CONTROLLERS` is exported and every
      controller is pinned individually; registering is not loading.

      And the premise was false *then*: `calendar_controller.js` is **616 lines**
      and unsplit, so 570 was never an outlier — it was second. Against the bar
      this repo already holds itself to, that file was not too big.

      **That half has since stopped being true, and the numbers should be read
      with the date on them.** 570 was the file when the split was measured; the
      focus fix took it to 647 and moving an event took it to **896**. It is not
      second any more — it is the longest controller here by 45%, and the
      measured 298/308 seam was cut through a file two thirds this size, so
      those two numbers are stale as well.

      What does *not* change is the rest of the entry, and that is the point: the
      size was never the argument. The hooks would still be dead, the dependency
      would still run the wrong way, and `stimulus_contract_spec` would still go
      blind. Size was the one reason **against** splitting, and it has gone —
      which moves this from "the case is weak" to "the case is untested", and
      the test is a second reading drawn in the browser.

      **What was going to change the answer was the week view, and it did
      not.** This entry predicted the week would need a `render` of its own,
      giving the base its second subclass and the three hooks a life. The week
      is built and needs none: `Hours::Component#client_drawn?` is `false`, so
      the server draws it whole and the controller's `render()` returns before
      reaching it. The prediction was made before looking at which half of the
      family the week would sit in.

      The trigger is therefore a second **client-drawn** reading — something no
      reading has needed yet, and not by accident: the events reading is the
      only one drawn in the browser, and the other four — workload, hours, the
      day and the week — are server-drawn because their data should not travel. Until one exists
      the seam is worth having in the *order of the methods*, which is where it
      now is, and not in a second file.

- [x] **The Sidebar's mobile sheet has no role and no accessible name.** Fixed:
      the controller writes `role="dialog"`, `aria-modal` and both relationships
      while the sheet is open, and takes all four back when it closes — on
      desktop the panel is not a dialog, and saying it is would be worse than
      saying nothing. The name and the description are upstream's own strings
      (`sidebar.tsx:198-201`), rendered `hidden` rather than merely `sr-only` so
      a desktop screen reader does not read them into a page with no sheet.
      `accessibility_spec` now has a mobile case — it resizes to 375×667, opens
      the sheet and audits it — which is the first time that branch has been
      audited at all.
- [x] **`--animate-caret-blink` was left out of the reduced-motion pass.** Fixed,
      and the fix is not the one the other animations got: an `infinite`
      animation does not stop when its duration collapses to `0.01ms` — it runs
      the cycle a hundred thousand times a second, which is a flicker rather
      than stillness. It is `animation: none` under
      `prefers-reduced-motion: reduce`, which leaves the caret visible, which is
      what a caret is for. The token also moved out of `@theme inline` into the
      plain `@theme` beside the accordion's, so a host can retune it without
      rebuilding, and `reduced_motion_spec` now scans for it — it had never
      looked, because its pattern named three animations and this was the
      fourth.

- [x] **Two previews claimed `<label for>` cannot name a `<button>`.** Fixed, and
      the claim was settled by measurement rather than by argument: Chrome's
      accessibility tree gives a bare `<button role="switch">` with nothing but a
      `<label for>` the name from that label, `relatedElement` and all. So both
      previews now use `<label for>`, which is also what upstream's own switch
      example does — the `aria-labelledby` they carried was a workaround for a
      problem that does not exist. The FormBuilder keeps `aria-labelledby`,
      which is equally valid and which it can do without the caller managing an
      id.

      Measured in Chrome only. Firefox and Safari compute names from their own
      implementations of HTML-AAM, and nothing here has run in either.

- [x] **`typeahead.js` searches over items where Radix's *menu* searches over
      strings.** Decided: the divergence is **kept**, and it is now pinned by an
      example rather than left to be rediscovered.

      What Radix's menu does with `["Copy", "Copy", "Delete"]` and the second
      Copy highlighted: `values.indexOf("Copy")` finds the *first*, then the
      single-character filter drops every value equal to the current match, so
      both leave the candidates and the highlight does not move — the duplicate
      cannot be reached by typing at all. This port compares elements, so `c`
      walks from one to the other, which is what a typeahead is for.

      Nothing else diverges: Radix's own *select* compares by identity, and this
      is a port of that file. The reasoning is at the top of `typeahead.js` and
      the case is `spec/system/dropdown_menu_spec.rb` — mutating the search back
      to strings turns it red.

- [x] **An aliased icon name cannot be registered over.** Fixed on the *write*
      side: `IconRegistry.register` stores under the canonical name, so
      registering `"more-horizontal"` or `"ellipsis"` reaches every call site
      using either — one icon, one entry. The alias table moved to
      `IconRegistry` with it, which is the file that has to know: the component
      resolved the alias in its constructor and the registry never saw the
      spelling a host used.

      An example per alias, both directions, plus one that pins the single
      entry. Mutating either half — `register` not canonicalising, the component
      not resolving — turns five and four of them red.

      A `fetch` that canonicalised on read was written and then deleted: no
      mutation could distinguish it, because the component resolves the name
      before asking.

- [x] **The chart draws one shape.** Bar, line and area have shipped over a
      shared `Chart::Plot` — the nice maximum, the ticks, the bands, the points
      and how many category labels fit — and the prediction held: the axis was
      the work and the shapes were an afternoon. `Plot` is a plain object, so
      the arithmetic is asserted without a browser.

      Three of the four decisions in it were made by looking at the gallery, not
      by a spec: a line's axis is a point scale where a bar's is a band one, the
      labels at the two ends of a point scale would be clipped by the `viewBox`
      unless they anchor `start` and `end`, and a stacked bar has to be a
      `<path>` because `rx` cannot leave a seam square. Each of those renders
      HTML that is exactly what the code meant to produce.

      Still not drawn: radar and radial, which need their own trigonometry
      rather than this axis; and stacked lines and areas, since `Plot` computes
      no cumulative points — which is why `stacked:` is a `Bar` option rather
      than a frame one that the other two would accept and ignore.

- [x] **The chart has no route to its numbers except the pointer.** Every shape
      now renders a `sr-only` table beside its graphic — caption, column per
      series, row per category, `scope` on both — and the graphic is
      `aria-hidden`, because the two must not both speak. A table is navigable
      where a name is one utterance: a screen reader moves by row and column and
      rereads the header, which is what a year of months needs.

      Measured against Chrome's accessibility tree rather than against axe,
      since axe checks rules and this is a question about what a reader is
      handed: exactly one node carries the chart's name and it is the table.

- [x] **A sighted keyboard user cannot summon the tooltip.** Done, and upstream's
      shape was read from the rendered example rather than guessed at: it is the
      *surface* that takes `role="application" tabindex="0"`, not a wrapper —
      which is not what this entry predicted when it said the container.

      One divergence, deliberate: upstream leaves its graphic exposed, so the
      axis labels reach the accessibility tree as loose text. Here the drawing
      is inside an `aria-hidden` group, so the focusable element is not the
      hidden one and nothing is read twice. Arrows walk the marks, Home and End
      take the ends, Escape and blur dismiss, and the cursor clamps rather than
      wraps.

- [x] **A hand-written element carrying a `data-shadcn--*-target` gets no
      ARIA.** The README now says so, under "How the mapping works": the ARIA
      is the component's and the controllers only write what changes as the
      user acts, so `data-controller` plus a target attribute on a bare `<div>`
      is a div — with no error to say so. It shows what to copy instead, from
      `bin/console`.

      What the entry did not know: the mapping table was **asserting the
      opposite**, in the row that said the controllers emit "the same
      `data-state`, `role`, `aria-*`". That is what `4e88573` deleted, so the
      README had been carrying the pre-`4e88573` claim ever since. The row is
      corrected, and the count above the differences list said "Three" over
      four items.
- [x] **Nothing routed a reader to `vendor/radix/`.**
      `decisions/03-testing.md` now carries "What the two vendored references
      are worth": `vendor/shadcn/` is policed by `parity_spec` on every run,
      `vendor/radix/` by nobody. It also records the sharper point that came out
      of using them — reading either one correctly still answers "what does the
      vendored version do", never "what does upstream do today" — and the
      control-measurement rule that two void readings this session earned.
- [x] **`icon.rb`'s two comments disagreed with each other** — the header said no
      autoloadable constant resolves in an initializer, and the comment on the
      delegating `.register` fifteen lines below still called it what a host
      calls "once, at boot". The lower one now names the same constraint.
- [x] **`bin/console`** — boots the dummy so components can be rendered by hand.
- [x] **Exit animations** — every `data-[state=closed]:animate-out` class was
      inert, on three closing paths rather than the two this list used to name.
      See [decisions/02-javascript.md](decisions/02-javascript.md).

## Deliberately not doing

- **Two of the event calendar's four halves** — a "+2 more" popover and
  recurrence. Each is named with its reason in
  [features/event-calendar.md](features/event-calendar.md#not-done); the popover
  would cost the one-tap-target-per-day property the mobile reading is built on,
  and expanding a recurrence rule into occurrences is a job `ice_cube` already
  does.

  **Drag to move came off this list**, and what it cost to find that out is
  worth keeping: the reason it was on it — that a write path is an application's
  — turned out to be the easy half. See
  [the design](specs/2026-08-27-event-calendar-drag-to-move-design.md) for what
  actually blocked it and [the plan](plans/2026-08-27-event-calendar-drag-to-move.md)
  for what building it corrected in both.

  **Drag to resize is still not done**, and now for a smaller reason than it
  had: the machinery exists — `movable:`, the identity, the value as the source
  of truth, the two grips — and what is missing is a second gesture on the end
  of a bar and a rule for what a resize means to a `to` that is inclusive.

  The fourth was the week view, which went to *Smaller things* once the time
  axis it was blocked on had been built, and has since been built itself, as a
  timeline and as the month's rows (`arrangement: :rows`) — see the
  [feature doc](features/event-calendar.md#the-period-the-week-and-the-day).
  The day view came off this list the same way — it was named as deliberately not
  done for a while after it was done.
- **Reverse parity as a token-set diff** — measured, 12 of 13 families dirty with
  false positives.
- **Portalling to `document.body`** — unbinds the Stimulus actions inside the
  content. The Popover API solved the problem it was meant to solve.
- **A `<dialog>.showModal()` rewrite** — the Popover API already fixed the
  stacking-context issue with far less change.

- **Falling back to the last character when the typeahead buffer matches
  nothing.** Type `g` then `p` inside a second and the search is `"gp"`, which
  matches nothing, so the keystroke is discarded — it *feels* like having to
  wait a second between letters. Retrying with just `"p"` would fix it and
  could only affect a branch that currently does nothing at all.
  Measured on both upstreams before deciding, in the same list and the same
  way: shadcn's Radix select stays put, and Base UI's own demo (Gala, Fuji,
  Honeycrisp, Granny Smith, Pink Lady) lands on **Gala** for a fast `gp` — the
  `g` moves, the `p` is swallowed. `gr` reaching Granny Smith on both was the
  control, so this is "the key is ignored", not "the keys never arrived".
  The objection worth taking seriously is that matching upstream does not make
  it good — a swallowed keystroke reads as a bug to someone who does not know a
  buffer exists. That argument stands or falls on the *native* `<select>`, which
  is where a user's expectation actually comes from, so it was measured too: on
  the gem's own `native_select` preview (Apple, Banana, Blueberry), `bl` reaches
  blueberry and a fast `ab` **stays on apple**. Chrome on macOS; other engines
  not checked.
  Three independent references agreeing — including the platform control — makes
  this the typeahead contract rather than an oversight to correct. And the
  clincher is local: this gem ships `shadcn_select` *and* `shadcn_native_select`
  and recommends the latter, so adding the fallback would make two selects in
  one form answer the same keystrokes differently. The 1s window is hardcoded
  upstream too (vendor/radix/ui/select.tsx:1871) and exposed as no prop.
