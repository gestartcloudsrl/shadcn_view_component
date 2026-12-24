# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Select", :js do
  let(:trigger) { "[data-slot=select-trigger]" }
  let(:content) { "[data-slot=select-content]" }

  # The gallery header carries a ThemeSelector, which is also a Select. Scope
  # every lookup to the preview's own.
  def preview
    all("[data-slot=select]").last
  end

  def open_select
    within(preview) { find(trigger).click }
    expect(page).to have_css(content)
  end

  def value
    within(preview) { find("input[name=fruit]", visible: :all).value }
  end

  # A method rather than a `let`: every caller reads it after a keystroke has
  # moved the highlight, and a memoised value would answer with the state
  # before the key was pressed.
  def highlighted
    page.evaluate_script(
      "document.querySelector('[data-slot=select-item][data-highlighted]')?.dataset.value"
    )
  end

  # Both are methods rather than `let` for the reason above: each is read after
  # a keystroke has changed the DOM, and a memoised value would answer with the
  # state before it.
  def fill_in_search(query)
    within(preview) { find("[data-slot=select-input-wrapper] input").set(query) }
  end

  # Scoped to the preview's own select: the gallery's ThemeSelector is one too,
  # and its options would otherwise be counted among these.
  def visible_item_values
    page.evaluate_script(<<~JS)
      [...[...document.querySelectorAll("[data-slot=select]")].pop()
        .querySelectorAll("[data-slot=select-item]")]
        .filter((item) => !item.hidden)
        .map((item) => item.dataset.value)
    JS
  end

  before do
    visit_preview(:select)
    wait_for_stimulus
  end

  it "starts closed, with the trigger a combobox showing the placeholder" do
    within(preview) do
      expect(find(trigger)["role"]).to eq("combobox")
      expect(find(trigger)["aria-expanded"]).to eq("false")
      expect(find(trigger)).to have_text("Select a fruit")
      expect(page).to have_no_css(content)
    end
  end

  # `crypto.randomUUID()` is secure-context only, so over plain HTTP it was
  # `undefined` and the controller threw on connect.
  it "uses sequential ids, so it works outside a secure context" do
    id = within(preview) { find(content, visible: :all)["id"] }

    expect(id).to match(/\Ashadcn-select-\d+\z/)
  end

  context "when opened" do
    before { open_select }

    it "marks the trigger expanded" do
      within(preview) { expect(find(trigger)["aria-expanded"]).to eq("true") }
    end

    it "positions itself under the trigger", :aggregate_failures do
      boxes = page.evaluate_script(<<~JS)
        (() => {
          const root = [...document.querySelectorAll("[data-slot=select]")].pop();
          const t = root.querySelector("[data-slot=select-trigger]").getBoundingClientRect();
          const c = root.querySelector("[data-slot=select-content]").getBoundingClientRect();
          return { below: c.top >= t.bottom - 1, aligned: Math.abs(c.left - t.left) < 40, width: c.width };
        })()
      JS

      expect(boxes["below"]).to be(true)
      expect(boxes["aligned"]).to be(true)
      expect(boxes["width"]).to be > 0
    end

    it "selects with the mouse and mirrors the value into the hidden input" do
      find("[data-slot=select-item][data-value=blueberry]").click

      within(preview) do
        expect(find("[data-slot=select-value]")).to have_text("Blueberry")
        expect(find(trigger)["aria-expanded"]).to eq("false")
        expect(find("[data-slot=select-item][data-value=blueberry]", visible: :all)["data-state"])
          .to eq("checked")
      end
      expect(value).to eq("blueberry")
    end

    it "navigates with the arrow keys and picks with Enter" do
      press(:arrow_down)
      press(:arrow_down)
      press(:enter)

      expect(value).to eq("blueberry")
    end

    it "jumps to an option by typing" do
      press("g")

      expect(highlighted).to eq("grapes")
    end

    it "narrows the match as more characters arrive" do
      press("b")
      press("l")

      expect(highlighted).to eq("blueberry")
    end

    # The counterpart to the example above: there, the second character narrows
    # to a real match; here it narrows to none. `findNextItem` returns
    # `undefined` and the caller leaves the highlight alone
    # (vendor/radix/ui/select.tsx:1920), so a mistyped second character parks
    # the search for the rest of the second rather than falling back to
    # matching on it alone. Waiting out the buffer and pressing "p" again does
    # reach pineapple — that half is the 1s timer in typeahead.js:32.
    it "stays put when the accumulated search matches nothing" do
      press("g")
      press("p")

      expect(highlighted).to eq("grapes")
    end

    # Radix resets the buffer when the panel opens — "reset typeahead when we
    # open" (vendor/radix/ui/select.tsx:331-336) — so a character typed before
    # the last dismissal cannot join the next search.
    #
    # The buffer also empties itself one second after the last keystroke, which
    # would hide a missing reset and turn this into a race against however long
    # Capybara takes to reopen the panel. Disabling exactly the 1s timeout that
    # `typeahead.js:32` schedules leaves the reset as the only thing that can
    # explain an empty buffer.
    it "starts a fresh search when reopened, rather than continuing the last one" do
      page.execute_script(<<~JS)
        window.realSetTimeout ||= window.setTimeout
        window.setTimeout = (fn, delay, ...rest) =>
          delay === 1000 ? 0 : window.realSetTimeout(fn, delay, ...rest)
      JS

      press("g")
      expect(highlighted).to eq("grapes")

      press(:escape)
      expect(page).to have_no_css(content)
      open_select

      press("p")

      expect(highlighted).to eq("pineapple")
    end

    # Radix's findNextItem collapses a repeated character to one and excludes
    # the currently highlighted item from the search (vendor/radix/ui/select.tsx:1906-1921),
    # so holding a letter cycles through every item starting with it rather than
    # staying on the first match.
    it "cycles to the next match when a character repeats" do
      press("b")
      press("b")

      expect(highlighted).to eq("blueberry")
    end

    # Radix compares the raw characters to decide whether they repeat
    # (vendor/radix/ui/select.tsx:1911) and only lowercases for the match
    # itself (:1918) — "Bb" is not a repeat of "b", so it searches for the
    # literal two-character string, finds nothing, and does not move.
    it "does not treat a shifted letter as a repeat of the same letter" do
      press("B")
      press("b")

      expect(highlighted).to eq("banana")
    end

    # Radix has no wrap-around at either end of the listbox
    # (vendor/radix/ui/select.tsx:904). These two guard both ends.
    it "does not move past the first item with ArrowUp" do
      press(:arrow_up)

      expect(highlighted).to eq("apple")
    end

    it "does not move past the last item with ArrowDown" do
      5.times { press(:arrow_down) }

      expect(highlighted).to eq("pineapple")
    end

    it "closes on Escape without changing the value" do
      press(:escape)

      expect(page).to have_no_css(content)
      expect(value).to eq("")
    end

    it "closes when clicking outside" do
      click_outside

      expect(page).to have_no_css(content)
    end
  end

  # The two chevrons were markup only: reproduced because shadcn emits them,
  # wired to nothing, so a list too long to fit showed a scroll affordance that
  # did not scroll. Radix mounts each one only while the viewport can scroll
  # that way (vendor/radix/ui/select.tsx:1585, :1630-1634) and auto-scrolls on
  # pointer (:1697-1706).
  #
  # The preview's five fruits fit, so the container is shrunk here rather than
  # by adding a preview whose only purpose is to overflow — a preview is also a
  # snapshot and an axe fixture, and this needs neither.
  # The two chevrons were markup only: reproduced because shadcn emits them,
  # wired to nothing, so a list too long to fit showed a scroll affordance that
  # did not scroll. Radix mounts each one only while the viewport can scroll
  # that way (vendor/radix/ui/select.tsx:1585, :1630-1634) and auto-scrolls on
  # pointer at 50ms intervals (:1697-1706).
  #
  # Driven from a preview that really overflows rather than by shrinking the
  # panel from JavaScript: the floating layer rewrites the inline style when it
  # positions, so a height set beforehand does not survive the open.
  context "when the options overflow" do
    before do
      visit_preview(:select, :scrollable)
      wait_for_stimulus
      open_select
    end

    def scroll_button(direction)
      within(preview) { find("[data-slot=select-scroll-#{direction}-button]", visible: :all) }
    end

    # `expect(element).to be_visible` reads the state once and never retries, so
    # it races the scroll event that flips these. These wait.
    def expect_offered(direction)
      within(preview) do
        expect(page).to have_css("[data-slot=select-scroll-#{direction}-button]", visible: :visible)
      end
    end

    def expect_not_offered(direction)
      within(preview) do
        expect(page).to have_css("[data-slot=select-scroll-#{direction}-button]", visible: :hidden)
      end
    end

    # The viewport scrolls now, not the content — that move is the point of the
    # example below.
    def viewport
      "[data-slot=select-content] > div:not([data-slot])"
    end

    def scroll_top
      page.evaluate_script(
        "[...document.querySelectorAll(\"#{viewport}\")].pop().scrollTop"
      )
    end

    it "offers to scroll down, but not up, at the top of the list" do
      expect_offered("down")
      expect_not_offered("up")
    end

    # Assigning scrollTop fires a real scroll event, which is the listener this
    # example is about.
    it "swaps them at the bottom" do
      page.execute_script(
        "const b = [...document.querySelectorAll(\"#{'[data-slot=select-content] > div:not([data-slot])'}\")].pop();" \
        "b.scrollTop = b.scrollHeight"
      )

      expect_offered("up")
      expect_not_offered("down")
    end

    # Pinned, not carried away with the options. The whole reason the two
    # chevrons went unseen was that they lived inside the element that scrolled;
    # Radix keeps them outside its viewport (vendor/radix/ui/select.tsx:1240-1247).
    it "keeps the buttons inside the panel while the options move" do
      bottom = -> { page.evaluate_script(<<~JS) }
        (() => {
          const root = [...document.querySelectorAll("[data-slot=select]")].pop()
          const panel = root.querySelector("[data-slot=select-content]")
          const button = root.querySelector("[data-slot=select-scroll-down-button]")
          return Math.round(button.getBoundingClientRect().bottom - panel.getBoundingClientRect().bottom)
        })()
      JS

      expect(bottom.call).to be_within(2).of(0)

      page.execute_script(
        "const b = [...document.querySelectorAll(\"[data-slot=select-content] > div:not([data-slot])\")].pop();" \
        "b.scrollTop = Math.round((b.scrollHeight - b.clientHeight) / 2)"
      )

      expect(bottom.call).to be_within(2).of(0)
    end

    # Driven through Chrome's own input pipeline rather than WebDriver's
    # Actions API. `move_to` and `click_and_hold` both leave this button
    # untouched — four attempts, no movement — while a `PointerEvent` dispatched
    # from the page scrolls it at once, which said the handler was fine and the
    # driver was not. `Input.dispatchMouseEvent` is a real browser input event,
    # so it exercises the same path a hand does.
    #
    # Measured twice after the pointer lands, never against the position before
    # it: putting a pointer on an element can scroll it into view, and comparing
    # across that would pass with no timer running at all.
    #
    # The button is asked where it is until two answers agree: the panel is open
    # before the floating layer has placed it, and a pointer sent to the first
    # answer lands on an option instead.
    it "keeps scrolling while the pointer rests on the button" do
      centre = lambda do
        page.evaluate_script(<<~JS)
          (() => {
            const root = [...document.querySelectorAll("[data-slot=select]")].pop()
            const r = root.querySelector("[data-slot=select-scroll-down-button]").getBoundingClientRect()
            return { x: Math.round(r.left + r.width / 2), y: Math.round(r.top + r.height / 2) }
          })()
        JS
      end

      expect_offered("down")
      box = centre.call
      page.document.synchronize do
        previous = box
        sleep 0.1
        box = centre.call
        raise Capybara::ExpectationNotMet, "the button is still moving" unless box == previous
      end

      page.driver.browser.execute_cdp(
        "Input.dispatchMouseEvent", type: "mouseMoved", x: box["x"], y: box["y"], button: "none"
      )

      settled = scroll_top
      sleep 0.3

      expect(scroll_top).to be > settled
    end
  end

  # `onOpen` always highlights, so nothing a user can do reaches the listbox
  # with the cursor unset — with one exception: `selectedItem` searches every
  # item and `enabledItems` filters, so a selection that is also *disabled* is
  # highlighted on open and then not found among the candidates. Radix reverses
  # the candidates for ArrowUp and slices from an index of -1, which takes
  # nothing off (vendor/radix/ui/select.tsx:898-904), so focus enters at the
  # end.
  #
  # No preview renders that combination, and the state is set here directly
  # rather than by adding one — a preview is also a snapshot and an
  # accessibility fixture, and this is the same move
  # spec/system/typeahead_spec.rb makes for behaviour no preview reaches.
  context "when the selected item is disabled" do
    before do
      page.execute_script(<<~JS)
        const root = [...document.querySelectorAll("[data-slot=select]")].pop();
        root.querySelector("[data-slot=select-item][data-value=apple]").dataset.disabled = "";
        root.setAttribute("data-shadcn--select-value-value", "apple");
      JS
      open_select
    end

    it "highlights the selection even though it is not a candidate" do
      expect(highlighted).to eq("apple")
    end

    it "enters at the last item on ArrowUp, rather than the first candidate" do
      press(:arrow_up)

      expect(highlighted).to eq("pineapple")
    end
  end

  # What the server wrote is already right, so connecting writes nothing. The
  # helper reconnects the Select under a MutationObserver and returns what was
  # written. `between` runs after the disconnect and before the observer
  # starts, so the state a server would have written is not itself recorded.
  context "when it connects to what the server wrote" do
    def reconnect_writes(between: "")
      page.evaluate_async_script(<<~JS)
        const done = arguments[arguments.length - 1];
        const root = [...document.querySelectorAll("[data-slot=select]")].pop();
        const application = window.Stimulus;
        const identifier = root.dataset.controller.split(" ").find((name) => name.includes("select"));
        const controller = application.getControllerForElementAndIdentifier(root, identifier);
        const trigger = root.querySelector("[data-slot=select-trigger]");
        const content = root.querySelector("[data-slot=select-content]");
        root.removeAttribute("data-controller");
        Promise.resolve().then(() => {
          #{between}
          const writes = [];
          const observer = new MutationObserver((records) => records.forEach((record) => {
            writes.push(record.type + ":" + (record.attributeName || record.target.nodeName));
          }));
          observer.observe(root, { attributes: true, childList: true, characterData: true, subtree: true });
          root.setAttribute("data-controller", identifier);
          setTimeout(() => {
            const records = observer.takeRecords();
            records.forEach((record) => writes.push(record.type + ":" + (record.attributeName || record.target.nodeName)));
            observer.disconnect();
            done(writes.filter((write) => !write.startsWith("attributes:data-controller")));
          }, 100);
        });
      JS
    end

    it "records no write for the default preview" do
      expect(reconnect_writes).to eq([])
    end

    it "records no write when the server chose banana" do
      between = <<~JS
        const input = root.querySelector("input[name=fruit]");
        input.setAttribute("value", "banana");
        input.value = "banana";
        root.setAttribute("data-shadcn--select-value-value", "banana");
        root.querySelectorAll("[data-slot=select-item]").forEach((item) => {
          const chosen = item.dataset.value === "banana";
          item.setAttribute("aria-selected", String(chosen));
          item.dataset.state = chosen ? "checked" : "unchecked";
          const indicator = item.querySelector("[data-slot=select-item-indicator] > *");
          if (indicator) indicator.hidden = !chosen;
        });
        trigger.removeAttribute("data-placeholder");
        const valueNode = root.querySelector("[data-slot=select-value]");
        const itemText = root.querySelector("[data-slot=select-item][data-value=banana] [data-slot=select-item-text]");
        valueNode.replaceChildren(...itemText.cloneNode(true).childNodes);
      JS

      expect(reconnect_writes(between: between)).to eq([])
    end

    it "rewrites a value holding the word but not the icon", :aggregate_failures do
      visit_preview(:select, :grouped)
      wait_for_stimulus
      between = <<~JS
        root.setAttribute("data-shadcn--select-value-value", "anything");
        root.querySelector("input[name=food]").value = "anything";
        root.querySelector("[data-slot=select-value]").textContent = "Anything";
      JS

      reconnect_writes(between: between)

      within(preview) do
        expect(page).to have_css("[data-slot=select-value] svg")
        expect(find("[data-slot=select-value]").text).to eq("Anything")
        expect(find(trigger)["data-placeholder"]).to be_nil
      end
    end

    it "clears a stale checked state on a later render", :aggregate_failures do
      open_select
      within(preview) { find("[data-slot=select-item][data-value=banana]").click }
      page.execute_script(<<~JS)
        const root = [...document.querySelectorAll("[data-slot=select]")].pop();
        const apple = root.querySelector("[data-slot=select-item][data-value=apple]");
        apple.dataset.state = "checked";
        apple.setAttribute("aria-selected", "true");
        const indicator = apple.querySelector("[data-slot=select-item-indicator] > *");
        if (indicator) indicator.hidden = false;
        const identifier = root.dataset.controller.split(" ").find((name) => name.includes("select"));
        window.Stimulus.getControllerForElementAndIdentifier(root, identifier).render();
      JS

      expect(page.evaluate_script(<<~JS)).to eq([ "banana" ])
        [...[...document.querySelectorAll("[data-slot=select]")].pop()
          .querySelectorAll("[data-slot=select-item][data-state=checked]")].map((item) => item.dataset.value)
      JS
      expect(page.evaluate_script(<<~JS)).to eq(1)
        [...[...document.querySelectorAll("[data-slot=select]")].pop()
          .querySelectorAll("[data-slot=select-item-indicator] > *")].filter((el) => !el.hidden).length
      JS
    end
  end

  # The content is moved into a positioned wrapper while open. It used to come
  # back at the end of its container, which permanently reordered the markup.
  context "when opened and closed repeatedly" do
    it "puts the content back where it was" do
      order = lambda do
        page.evaluate_script(<<~JS)
          [...[...document.querySelectorAll("[data-slot=select]")].pop().children]
            .map(c => c.dataset.slot || c.tagName.toLowerCase())
        JS
      end
      original = order.call

      3.times do
        open_select
        press(:escape)
        expect(page).to have_no_css(content)
      end

      expect(order.call).to eq(original)
    end
  end

  # The searchable select is this gem's own component rather than a port — no
  # Radix base has one. What it takes from shadcn's React Aria variant is the
  # shape, and the shape is the thing worth asserting: a text field and a
  # listbox cannot share an element, so the popover is a dialog holding both.
  # See decisions/01-architecture.md.
  context "with groups" do
    before do
      visit_preview(:select, :grouped)
      wait_for_stimulus
      within(preview) { find(trigger).click }
      expect(page).to have_css(content)
    end

    it "heads each group and rules them apart until a search is typed", :aggregate_failures do
      within(preview) do
        expect(page).to have_css("[data-slot=select-label]", text: "Fruits")
        expect(page).to have_css("[data-slot=select-separator]", count: 2)
      end

      fill_in_search("ca")

      within(preview) do
        expect(page).to have_css("[data-slot=select-label]", text: "Vegetables")
        expect(page).to have_no_css("[data-slot=select-label]", text: "Fruits")
        expect(page).to have_no_css("[data-slot=select-separator]")
      end
    end

    it "shows the chosen option's icon in the trigger, not only its words", :aggregate_failures do
      within(preview) do
        find("[data-slot=select-item][data-value=anything]").click
        expect(page).to have_css("[data-slot=select-value] svg")
        expect(find("[data-slot=select-value]").text).to eq("Anything")
      end
    end
  end

  context "when searchable" do
    before do
      visit_preview(:select, :searchable)
      wait_for_stimulus
      within(preview) { find(trigger).click }
      expect(page).to have_css(content)
    end

    it "opens a dialog holding a search field and a separate listbox" do
      within(preview) do
        expect(find(content)["role"]).to eq("dialog")
        expect(find("[data-slot=select-list]")["role"]).to eq("listbox")
        expect(page).to have_css("[data-slot=select-input-wrapper] [data-slot=input-group-control]")
      end
    end

    it "gives the trigger a popup button's semantics rather than a combobox's" do
      within(preview) do
        expect(find(trigger)["role"]).to be_nil
        expect(find(trigger)["aria-haspopup"]).to eq("listbox")
      end
    end

    # Two deviations from upstream in one example. The field is named, which
    # upstream's is not — axe calls an unnamed one a critical `label` violation.
    # And it keeps `input-group-control` rather than upstream's `select-input`,
    # because this port's group raises its focus ring off that exact slot name.
    # The highlight cannot move DOM focus here: it would leave the search field
    # on the first arrow key and typing would stop. It becomes virtual instead —
    # `aria-activedescendant` on the field, pointing at the item that carries
    # `data-highlighted`.
    #
    # `banana` rather than `apple` because opening already highlights the first
    # item, so the first ArrowDown is a move off it.
    it "moves the highlight with the arrows while focus stays in the search field" do
      press(:arrow_down)

      expect(highlighted).to eq("banana")
      expect(page.evaluate_script("document.activeElement.dataset.slot")).to eq("input-group-control")
      expect(page.evaluate_script(<<~JS)).to be(true)
        (() => {
          const field = document.querySelector("[data-slot=select-input-wrapper] input")
          const id = field.getAttribute("aria-activedescendant")
          return !!id && document.getElementById(id).dataset.value === "banana"
        })()
      JS
    end

    # The id is assigned where it is read rather than in `connect`, which only
    # ever saw the options the server rendered. A host refilling the list — a
    # dependent select, the case this came from — left the new items without
    # one, and `aria-activedescendant` pointed at nothing: the highlight moved
    # on screen and a screen reader followed none of it.
    it "points at an option added after the controller connected" do
      page.execute_script(<<~JS)
        // Scoped to the open panel: the gallery layout carries its own
        // ThemeSelector and ModeToggle, so this preview's select is not the only
        // one on the page.
        const list = document.querySelector("[data-slot=select-content]:not([hidden]) [data-slot=select-list]")
        const original = list.querySelector("[data-slot=select-item]")
        const clone = original.cloneNode(true)
        clone.removeAttribute("id")
        delete clone.dataset.highlighted
        clone.dataset.value = "damson"
        clone.textContent = "Damson"
        list.appendChild(clone)
      JS

      # Filtering rather than arrowing: it leaves exactly one visible option, so
      # the highlight lands on the new item whatever the list order is.
      fill_in_search("damson")

      expect(page.evaluate_script(<<~JS)).to be(true)
        (() => {
          const field = document.querySelector("[data-slot=select-input-wrapper] input")
          const id = field.getAttribute("aria-activedescendant")
          return !!id && document.getElementById(id).dataset.value === "damson"
        })()
      JS
    end

    # Substring, not prefix — which is what shadcn's aria variant does, and what
    # makes a filter worth having over the typeahead the plain select already
    # has. "err" is in the middle of Blueberry.
    it "narrows the list to substring matches, not just prefixes" do
      fill_in_search("err")

      expect(visible_item_values).to eq(%w[blueberry])
    end

    it "shows the empty state when nothing matches, and hides the list" do
      fill_in_search("zzz")

      within(preview) do
        expect(page).to have_css("[data-slot=select-empty]")
        expect(page).to have_no_css("[data-slot=select-list]")
      end
    end

    # The filtered-away rows are still in the DOM, so every consumer of
    # `enabledItems` has to skip them or the arrows walk into nothing.
    it "keeps the arrow keys inside what is left after filtering" do
      fill_in_search("p")
      press(:arrow_down)

      # apple, grapes and pineapple survive "p"; the highlight lands on the
      # first of them, so one ArrowDown reaches the second.
      expect(highlighted).to eq("grapes")
    end

    # `contentKeydown` is bound on the content and keystrokes from the field
    # bubble up to it, so three of its cases have to stand down: Space selects
    # there and is a character here, Home and End jump the highlight there and
    # move the caret here. The assertion that the panel is still open is the one
    # that matters — Space used to select, and selecting closes.
    it "lets the search field keep the keys that belong to a text field" do
      fill_in_search("g")
      press(:space)
      press(:home)

      within(preview) do
        expect(find("[data-slot=select-input-wrapper] input").value).to eq("g ")
        expect(page).to have_css(content)
      end
    end

    it "chooses the highlighted option with Enter" do
      fill_in_search("pine")
      press(:enter)

      within(preview) { expect(page).to have_no_css(content) }
      expect(value).to eq("pineapple")
    end

    it "starts from a clean query the next time it opens" do
      fill_in_search("pine")
      press(:escape)
      expect(page).to have_no_css(content)

      within(preview) { find(trigger).click }
      expect(page).to have_css(content)

      within(preview) do
        expect(find("[data-slot=select-input-wrapper] input").value).to eq("")
      end
      expect(visible_item_values).to eq(%w[apple banana blueberry grapes pineapple])
    end

    # The plain select colours its cursor with `focus:bg-accent`, which works
    # because the item really is focused. A searchable one keeps focus in the
    # field, so the cursor is only `data-highlighted` — and nothing styled that,
    # so the arrows moved and the panel looked frozen.
    #
    # Asserted on the computed colour rather than the attribute, because the
    # attribute was correct for the whole time this was broken. Every other
    # instrument here agreed: the specs checked `data-highlighted`, the
    # snapshots compared HTML, axe read roles. None of them can see a colour.
    it "shows which option the cursor is on" do
      background = page.evaluate_script(<<~JS)
        (() => {
          const root = [...document.querySelectorAll("[data-slot=select]")].pop()
          const item = root.querySelector("[data-slot=select-item][data-highlighted]")
          return getComputedStyle(item).backgroundColor
        })()
      JS

      expect(background).not_to eq("rgba(0, 0, 0, 0)")
    end

    it "names the search field and leaves the input-group's own hook intact" do
      within(preview) do
        field = find("[data-slot=select-input-wrapper] input")

        expect(field["aria-label"]).to be_present
        expect(field["data-slot"]).to eq("input-group-control")
      end
    end
  end

  # Placed above its trigger, the panel's top edge is computed from its own
  # height. When the search hides rows the panel gets shorter, and unless the
  # layer is placed again its bottom edge climbs away from the trigger.
  context "when searchable and opened above the trigger" do
    def gap_to_trigger
      page.evaluate_script(<<~JS)
        (() => {
          const root = [...document.querySelectorAll("[data-slot=select]")].pop();
          const t = root.querySelector("[data-slot=select-trigger]").getBoundingClientRect();
          const c = document.getElementById(
            root.querySelector("[data-slot=select-trigger]").getAttribute("aria-controls")
          ).getBoundingClientRect();
          return Math.round(t.top - c.bottom);
        })()
      JS
    end

    before do
      visit_preview(:select, :searchable)
      wait_for_stimulus
      page.execute_script(<<~JS)
        const root = [...document.querySelectorAll("[data-slot=select]")].pop();
        const controller = root.getAttribute("data-controller");
        document.body.style.paddingTop = "480px";
        root.setAttribute("data-shadcn--select-side-value", "top");
        root.removeAttribute("data-controller");
        requestAnimationFrame(() => root.setAttribute("data-controller", controller));
      JS
      sleep 0.1
      within(preview) { find(trigger).click }
      expect(page).to have_css(content)
    end

    it "opens against the trigger" do
      expect(gap_to_trigger).to be_between(0, 8)
    end

    it "stays against the trigger when the search shortens the list" do
      fill_in_search("err")
      expect(visible_item_values).to eq(%w[blueberry])

      page.evaluate_async_script(
        "requestAnimationFrame(() => requestAnimationFrame(arguments[0]))"
      )

      expect(gap_to_trigger).to be_between(0, 8)
    end
  end
end
