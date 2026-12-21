# frozen_string_literal: true

require "spec_helper"

RSpec.describe Shadcn::Assignee::Crew::Component do
  let(:crew) do
    [ { name: "Francesca Rossi", status: :pending },
      { name: "Mario Mancini", status: :pending, label: "Mario Mancini, not signed" },
      { name: "Nicola Conti", status: :done },
      "Mario Rossi",
      { name: "Fabio Russo", status: :done } ]
  end

  def row = page.find("[data-slot=assignee-crew]")
  def faces = page.all("[data-slot=assignee-crew] [data-reveal-name]", visible: :all)

  it "draws nothing for no one" do
    render_inline(described_class.new(people: []))
    expect(page).to have_no_css("[data-slot=assignee-crew]")
  end

  it "draws every face, the ones past the cap hidden, each carrying its name", :aggregate_failures do
    render_inline(described_class.new(people: crew))

    expect(faces.map { |face| face["data-reveal-name"] })
      .to eq([ "Francesca Rossi", "Mario Mancini", "Nicola Conti", "Mario Rossi", "Fabio Russo" ])
    expect(faces.map { |face| face[:hidden].present? }).to eq([ false, false, false, true, true ])
  end

  it "paints a pending face red, the rest green, and labels each for a screen reader", :aggregate_failures do
    render_inline(described_class.new(people: crew))

    tags = page.all("[data-assignee]", visible: :all)
    expect(tags.map { |face| face["data-variant"] }).to eq(%w[alert alert default default default])
    expect(tags.map { |face| face["aria-label"] })
      .to eq([ "Francesca Rossi, Pending", "Mario Mancini, not signed", "Nicola Conti, Done", "Mario Rossi",
               "Fabio Russo, Done" ])
  end

  # A face names itself to a resting mouse: a roll opening over it would say
  # the name twice.
  it "puts the Tooltip on the +n alone, naming the whole crew, pending first", :aggregate_failures do
    render_inline(described_class.new(people: crew))

    trigger = page.find("[data-slot=tooltip-trigger]")
    expect(trigger).to have_no_css("[data-assignee]")
    expect(trigger.find("[data-slot=assignee-crew-more]").text).to eq("+2")
    expect(page.find("[data-slot=assignee-crew-more]")["aria-label"]).to eq("Mario Rossi, Fabio Russo, Done")

    roll = Nokogiri::HTML.fragment(page.native.to_html).at_css("[data-slot=assignee-crew-roll]")
    groups = roll.element_children.map { |group| group.element_children.map { |part| part.text.strip } }
    expect(groups).to eq([ [ "Pending", "Francesca Rossi", "Mario Mancini" ],
                           [ "Done", "Nicola Conti", "Fabio Russo" ],
                           [ "Mario Rossi" ] ])
  end

  it "draws the +n bare with roll: :shared, for the host's one roll to name the crew", :aggregate_failures do
    render_inline(described_class.new(people: crew, roll: :shared))

    expect(page).to have_no_css("[data-slot=tooltip-trigger], [data-slot=tooltip-content]", visible: :all)
    trigger = page.find("[data-slot=assignee-crew-more-trigger]")
    expect(trigger.find("[data-slot=assignee-crew-more]").text).to eq("+2")
    expect(trigger["data-shadcn--assignee-crew-target"]).to eq("more")
  end

  it "draws the shared roll's groups to clone, pending, done and no status", :aggregate_failures do
    render_inline(Shadcn::Assignee::Crew::Roll::Component.new)

    groups = Nokogiri::HTML.fragment(rendered_content).css("template [data-roll-status]")
    expect(groups.map { |group| group["data-roll-status"] }).to eq([ "pending", "done", "" ])
    expect(groups.map { |group| group.text.strip }).to eq([ "Pending", "Done", "" ])
    expect(groups.map { |group| group.css("[data-roll-row] [data-roll-name]").size }).to all(eq(1))
    expect(page.find("[data-slot=tooltip-content] [data-slot=assignee-crew-roll]", visible: :all)).to be_present
  end

  it "hides the +n while everyone shows" do
    render_inline(described_class.new(people: crew.first(3)))
    expect(page.find("[data-slot=tooltip-trigger]", visible: :all)[:hidden]).to be_present
  end

  # A host's own icon set: the gem draws whatever markup it is handed,
  # before the initials, as `Assignee` does with its `icon` slot.
  it "draws a person's icon before the initials", :aggregate_failures do
    icon = ActiveSupport::SafeBuffer.new('<svg data-host-icon="hard-hat"></svg>')
    render_inline(described_class.new(people: [ { name: "Grace Hopper", status: :done, icon: }, "Alan Turing" ]))

    tags = page.all("[data-assignee]", visible: :all)
    expect(tags.first).to have_css("[data-slot=avatar-fallback] svg[data-host-icon=hard-hat]", visible: :all)
    expect(tags.first.find("[data-slot=avatar-fallback]", visible: :all).text).to eq("GH")
    expect(tags.last).to have_no_css("svg", visible: :all)
  end

  it "takes another cap" do
    render_inline(described_class.new(people: crew, cap: 2))
    expect(page.find("[data-slot=assignee-crew-more]", visible: :all).text).to eq("+3")
  end

  it "brings its own behaviour, fitting and bounded only when asked", :aggregate_failures do
    render_inline(described_class.new(people: crew))
    expect(row["data-controller"]).to eq("shadcn--assignee-crew")
    expect(row["data-shadcn--assignee-crew-fit-value"]).to be_nil

    render_inline(described_class.new(people: crew, fit: true, bounds: "[data-slot=card]"))
    expect(row["data-shadcn--assignee-crew-fit-value"]).to eq("true")
    expect(row["data-shadcn--assignee-crew-bounds-value"]).to eq("[data-slot=card]")
  end

  # The crew writes its faces out instead of rendering `Assignee`, for the
  # calendar's render time. What it writes has to be what `Assignee` draws,
  # to the byte: the reference below is the crew as it was, a face through
  # `Assignee::Component` with `tooltip: false`.
  describe "faces written out" do
    let(:through_assignee) do
      Class.new(described_class) do
        def self.name = "Shadcn::Assignee::Crew::Component"

        private

        def face(person)
          icon = person.icon
          render(Shadcn::Assignee::Component.new(
            name: person.name, initials: person.initials, image: person.image,
            variant: (person.status == :pending ? :alert : :default),
            label: label_for(person), tooltip: false, class: self.class::FACE_CLASS,
            fallback_class: [ self.class::FACE_INITIALS_CLASS, (self.class::FACE_ICON_CLASS if icon) ].compact.join(" "),
            "data-status": person.status
          )) do |assignee|
            assignee.with_icon { icon } if icon
          end
        end
      end
    end

    let(:svg) { ActiveSupport::SafeBuffer.new('<svg viewBox="0 0 8 8"><path d="M0 0h8"></path></svg>') }

    let(:people) do
      [ { name: "Francesca Rossi", status: :pending },
        { name: "Mario Mancini", status: :pending, label: "Mario Mancini, not signed" },
        { name: "Nicola Conti", status: :done, icon: svg },
        { name: "Anna D'Amico & <Figli>", status: "pending", icon: "<b>not markup</b>" },
        { name: "Zoë Öberg", image: "/people/zoe.png" },
        { name: "Luca Bianchi", status: :done, image: "/people/luca.png?v=1&size=2", icon: svg },
        { name: "Cher", status: :unknown, label: "ignored without a status" },
        { name: "  Spaced   Out  Name  ", status: :done, label: "   " },
        "Mario Rossi" ]
    end

    it "draws every face as Assignee does", :aggregate_failures do
      [ {}, { cap: 1 }, { cap: 9 }, { fit: true, bounds: "[data-chip]" }, { roll: :shared } ].each do |options|
        people.each_index do |from|
          crew = people.rotate(from)
          expected = render_inline(through_assignee.new(people: crew, **options)).to_html
          actual = render_inline(described_class.new(people: crew, **options)).to_html

          expect(actual).to eq(expected), "#{options.inspect}, starting at #{crew.first.inspect}"
        end
      end
    end

    it "draws a lone face, of each kind, as Assignee does", :aggregate_failures do
      people.each do |person|
        expected = render_inline(through_assignee.new(people: [ person ])).to_html
        actual = render_inline(described_class.new(people: [ person ])).to_html

        expect(actual).to eq(expected), person.inspect
      end
    end
  end
end
