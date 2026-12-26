//
//  Theme.swift
//  CreatorOS
//
//  The native design system. Every value here mirrors the web app's single
//  source of truth (src/app/globals.css @theme and src/lib/design-tokens.ts)
//  so native screens and the website read as one product.
//
//  Rule: no raw colors, font sizes, paddings, radii or animation timings in
//  feature code. Use these tokens. If a value is missing, add a token here.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum Theme {

    // MARK: Color (dark-only product)

    enum Palette {
        /// --color-background #0e1116
        static let background = Color(hex: 0x0E1116)
        /// --color-surface #171b22
        static let surface = Color(hex: 0x171B22)
        /// --color-surface-hover #1f242d (pressed / selected rows)
        static let surfaceRaised = Color(hex: 0x1F242D, increasedContrast: 0x2A303B)
        /// --color-border #262b34. Under Increase Contrast, a line you can
        /// see: card edges, separators and the stages still to come.
        static let border = Color(hex: 0x262B34, increasedContrast: 0x5A6372)
        /// --color-accent #f5a623 (primary actions, the brand amber)
        static let accent = Color(hex: 0xF5A623)
        /// --color-accent-teal #2dd4bf (secondary accent, positive trends)
        static let teal = Color(hex: 0x2DD4BF)
        /// --color-text #e8eaed (white under Increase Contrast)
        static let text = Color(hex: 0xE8EAED, increasedContrast: 0xFFFFFF)
        /// --color-text-muted #8b93a1 (#b8bfca under Increase Contrast,
        /// over 8:1 on `surface`)
        static let textMuted = Color(hex: 0x8B93A1, increasedContrast: 0xB8BFCA)
        /// Text placed on the amber accent (buttons).
        static let onAccent = Color.black
        static let danger = Color(hex: 0xF87171)

        /// One quiet tint per teammate (see `Teammate.tint`). Soft pastels
        /// that sit back on dark surfaces and stay clear of amber (primary
        /// actions), teal (positive trends) and danger.
        enum Team {
            static let writer = Color(hex: 0xC4B5FD)
            static let researcher = Color(hex: 0x7DD3FC)
            static let packager = Color(hex: 0xF9A8D4)
            static let director = Color(hex: 0xD9F99D)
            static let producer = Color(hex: 0xE7D3B0)
            static let analyst = Color(hex: 0xCBD5E1)
        }
    }

    // MARK: Tint fills (soft colored backgrounds behind labels)
    //
    // Measured against `surface`: at these strengths even `textMuted` on
    // top keeps WCAG AA (4.5:1) for small text. Stronger fills fail it.

    enum Tint {
        /// Behind InsightBadge and presence pills.
        static let labelFill: Double = 0.08
        /// Behind a teammate's glyph (no text on it).
        static let glyphFill: Double = 0.14
        /// The top of a trend chart's area fill (it fades to nothing).
        static let chartArea: Double = 0.25
        /// The inset highlight along a card's top edge.
        static let cardHighlight: Double = 0.06
        /// The band of light that sweeps across a teammate's presence text.
        static let shimmerHighlight: Double = 0.55
    }

    // MARK: Spacing (design-tokens.ts `spacing`)

    enum Space {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let base: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 40
        static let xxxl: CGFloat = 48
    }

    // MARK: Radius (design-tokens.ts `radius`)

    enum Radius {
        static let sm: CGFloat = 10
        static let md: CGFloat = 14
        static let lg: CGFloat = 18
        static let xl: CGFloat = 22
        static let xxl: CGFloat = 28
    }

    // MARK: Size (fixed dimensions that aren't spacing or radius)

    enum Size {
        /// Marks drawn inside a chart's plot stop growing here, so they
        /// never cover the line; the Large Content Viewer takes over.
        static let largestChartMark: DynamicTypeSize = .xxLarge
        /// Height of the load progress bar under the navigation bar.
        static let progressBar: CGFloat = 2.5
        /// Max width for centered explanatory text, so lines stay readable.
        static let readableText: CGFloat = 320
        /// Smallest tappable area for any control (Apple HIG).
        static let minTapTarget: CGFloat = 44
        /// How far a single long word (an insight's kind) may shrink at
        /// accessibility sizes instead of breaking mid-word.
        static let singleWordMinimumScale: CGFloat = 0.75
        /// How close to a Pipeline column's side a dragged card has to be
        /// to page the board that way.
        static let dragEdge: CGFloat = 56
        /// The account's photo: in Settings' first row, and on the Account
        /// screen. Scaled with Dynamic Type where used.
        static let avatar: CGFloat = 56
        static let avatarLarge: CGFloat = 88
        /// The "something new" dot on a toolbar button (the room's Activity).
        static let newDot: CGFloat = 8
        /// The column a row's leading symbol sits in, so titles line up
        /// (the Video Room's sections). Scaled with Dynamic Type where used.
        static let rowSymbol: CGFloat = 24
        /// Height of a sparkline chart in a card.
        static let sparklineHeight: CGFloat = 44
        static let sparklineStroke: CGFloat = 2
        /// The dot on each capture, as a Charts symbol size (area).
        static let sparklinePoint: CGFloat = 16
        /// Channel detail's full chart.
        static let channelChartHeight: CGFloat = 240
        /// The marker on the capture being scrubbed.
        static let chartSelectedPoint: CGFloat = 90
        /// One bar in a this-video-versus-your-average pair.
        static let comparisonBar: CGFloat = 10
        /// The Analyst's chart of a video's captured views.
        static let captureChartHeight: CGFloat = 120
        /// Dots marking each real capture on that chart.
        static let captureDot: CGFloat = 18
        /// The ring in Home's health row.
        static let scoreRingRow: CGFloat = 44
        static let scoreRingRowStroke: CGFloat = 4
        /// The circular teammate glyph on contribution cards.
        static let teammateGlyph: CGFloat = 28
        /// How soft a streamed line starts before it settles ("ink settle").
        static let inkBlur: CGFloat = 3
        /// The thin rule down the side of a teammate's margin notes.
        static let marginRule: CGFloat = 2
        /// The glyph box in the Writer bar, so every glyph sits on one line.
        static let barGlyph: CGFloat = 22
    }

    // MARK: Teleprompter
    //
    // The one place the app uses fixed point sizes for text: the reader picks
    // a size for reading from a distance, independent of Dynamic Type.

    enum Teleprompter {
        static let fontSizes: ClosedRange<Double> = 28...72
        static let defaultFontSize: Double = 40
        static let fontStep: Double = 4
        /// Line spacing as a fraction of the font size.
        static let lineSpacingRatio: Double = 0.25
        /// The script being read: the creator's own words, so New York like
        /// the script page, semibold to hold up at arm's length. The size is
        /// the reader's choice (A and A in the controls), not Dynamic Type.
        static func font(size: Double) -> SwiftUI.Font {
            .system(size: size, weight: .semibold, design: .serif)
        }
        /// Scroll speed in points per second.
        static let speeds: ClosedRange<Double> = 20...180
        static let defaultSpeed: Double = 60
        /// Where the reading line sits, as a fraction of the screen height.
        static let readingLine: Double = 0.3
        /// The reading line: a faint white hairline, a guide, not an action.
        static let readingLineOpacity: Double = 0.35
        /// How long the text takes to ease to a stop after Pause.
        static let easeToStop: Double = 0.6
        /// Controls brought back by a tap while reading fold away again
        /// after this long.
        static let controlsHideDelay: Duration = .seconds(4)
        /// The small pause button left while reading.
        static let collapsedButton: CGFloat = 52
    }

    // MARK: Filming
    //
    // The camera screen: the script floats over the picture near the front
    // camera, so the creator's eyes stay close to the lens.

    enum Filming {
        /// Script text size over the camera (smaller than the full-screen
        /// Teleprompter: it shares the screen with the picture).
        static let promptFontSizes: ClosedRange<Double> = 20...44
        static let defaultPromptFontSize: Double = 26
        /// Height of the script panel, as a fraction of the screen.
        static let promptHeight: Double = 0.28
        /// The panel's background, dark enough to read over any picture.
        static let promptBackdropOpacity: Double = 0.62

        /// What sits behind text and buttons over the camera. Solid under
        /// Reduce Transparency, so nothing on screen shows through.
        static func backdrop(reduceTransparency: Bool) -> Color {
            reduceTransparency ? Palette.background : Palette.background.opacity(promptBackdropOpacity)
        }
        /// Opacity of the rule-of-thirds lines.
        static let gridOpacity: Double = 0.35
        static let gridLineWidth: CGFloat = 0.5
        /// The record button and its ring, big enough to hit at arm's
        /// length with the phone on a stand.
        static let recordButton: CGFloat = 88
        static let recordRing: CGFloat = 5
        static let recordDotStopped: CGFloat = 70
        static let recordDotRecording: CGFloat = 34
        /// Every other control over the camera (well above 44 pt, for arm's
        /// length).
        static let control: CGFloat = 60
        /// How close glass controls sit before they start to blend.
        static let glassSpacing: CGFloat = 12
        /// The dark layer under clear glass, so white symbols stay readable
        /// over a bright picture (Apple's guidance for `.clear`).
        static let clearGlassDim: Double = 0.5
        /// The countdown's number over the picture.
        static let countdownSize: CGFloat = 160
        /// The countdown digit, as a fraction of its circle.
        static let countdownDigitRatio: CGFloat = 0.55
        /// The mic level above which sound is likely to clip.
        static let loudLevel: Double = 0.85
        /// Camera and teleprompter controls are a fixed size, so their
        /// text stops growing here; the Large Content Viewer takes over.
        static let largestControlText: DynamicTypeSize = .xxxLarge
        /// The microphone level meter.
        static let meterWidth: CGFloat = 32
        static let meterHeight: CGFloat = 4
        /// How long "Take saved" stays up.
    }

    // MARK: Filming buffer (Home: videos ready to film against a target)

    enum Buffer {
        /// Targets the creator can pick.
        static let targets: ClosedRange<Int> = 1...10
        static let defaultTarget = 3
        /// One slot per targeted video in the meter.
        static let slotHeight: CGFloat = 6
        /// The meter's width in Home's Ready to Film row.
        static let rowMeterWidth: CGFloat = 88
        /// Most "closest to ready" videos listed under the count.
        static let almostShown = 3
    }

    // MARK: Onboarding (the first-run flow)

    enum Onboarding {
        /// The step dots under each page; the current one stretches.
        static let dot: CGFloat = 6
        static let activeDotWidth: CGFloat = 20
        /// Keeps the welcome page's feature symbols in one column.
        static let symbolColumn: CGFloat = 32
    }

    // MARK: Take Check (a take's player above its check against the script)

    enum TakeCheck {
        /// Height of the take's player, as a fraction of the screen.
        static let playerHeight: Double = 0.36
        /// A timestamp plays from this many seconds before the moment, so
        /// the creator hears the run-up.
        static let seekLeadIn: Double = 1
        /// The timeline under the player.
        static let timelineHeight: CGFloat = 44
        static let timelineTrack: CGFloat = 4
        static let markSize: CGFloat = 12
        static let playheadWidth: CGFloat = 2
        /// A tap within this many points of a mark goes to the mark.
        static let markHitSlop: CGFloat = 16
        /// Marks: shape and color both say what they are.
        static let skippedColor = Palette.danger
        static let addedColor = Palette.Team.researcher
        static let pauseColor = Palette.Team.producer
    }

    // MARK: Type (design-tokens.ts `typeScale`, SF Pro like the site)
    //
    // Built on Dynamic Type text styles so every screen scales with the
    // user's text size setting. Never use fixed point sizes in features.

    enum Font {
        static let display = SwiftUI.Font.system(.largeTitle, design: .default).weight(.bold)
        static let h1 = SwiftUI.Font.system(.title, design: .default).weight(.bold)
        static let h2 = SwiftUI.Font.system(.title2, design: .default).weight(.semibold)
        static let h3 = SwiftUI.Font.system(.headline, design: .default)
        static let bodyLarge = SwiftUI.Font.system(.body, design: .default)
        static let body = SwiftUI.Font.system(.subheadline, design: .default)
        static let caption = SwiftUI.Font.system(.footnote, design: .default)
        static let muted = SwiftUI.Font.system(.caption, design: .default)
        /// Section titles (`SectionHeader`): headline weight, title case.
        static let section = SwiftUI.Font.system(.headline, design: .default)
        /// Tiny mono labels inside components (stage names, team tags).
        static let eyebrow = SwiftUI.Font.system(.caption2, design: .monospaced).weight(.semibold)
        /// Full monospace: timecodes and script counts only.
        static let mono = SwiftUI.Font.system(.footnote, design: .monospaced)
        /// Big numbers: the health score, headline stats. SF Pro with
        /// digits of equal width, so a refreshing number doesn't jitter.
        static let metric = SwiftUI.Font.system(.title, design: .default).weight(.semibold).monospacedDigit()
        /// Smaller numbers in rows.
        static let metricSmall = SwiftUI.Font.system(.title3, design: .default).weight(.semibold).monospacedDigit()

        /// The creator's own words (script text, the brief, an accepted
        /// draft): New York. Never app copy, buttons, numbers or a
        /// teammate's unaccepted proposal.
        static let writing = SwiftUI.Font.system(.body, design: .serif)
        /// The creator's words where they're the hero (focus mode, a title).
        static let writingLarge = SwiftUI.Font.system(.title3, design: .serif)
        /// The creator's words when they pick Sans for the script page.
        static let writingSans = SwiftUI.Font.system(.body, design: .default)
        /// A script's title on the page, in the chosen style.
        static let writingTitle = SwiftUI.Font.system(.title, design: .serif).weight(.bold)
        static let writingTitleSans = SwiftUI.Font.system(.title, design: .default).weight(.bold)
    }

    // MARK: Page (the script editor: one continuous page)

    enum Page {
        /// Left and right margins around the writing.
        static let margin: CGFloat = 24
        /// Extra space between lines of the creator's text. Scaled with
        /// Dynamic Type where it's used.
        static let lineSpacing: CGFloat = 6
        /// The widest a line of writing gets, so it stays readable.
        static let readableWidth: CGFloat = 640
        /// Space between one section's text and the next heading.
        static let sectionGap: CGFloat = 40
        /// How far everything but the text steps back while typing.
        static let quietOpacity: Double = 0.2
        /// Under Reduce Transparency it steps back less, so nothing gets
        /// hard to read.
        static func quietOpacity(reduceTransparency: Bool) -> Double {
            reduceTransparency ? Emphasis.disabled : quietOpacity
        }
        /// The text editor's built-in inset around its text (UIKit's text
        /// container inset and line padding), given back so the creator's
        /// text lines up with the heading.
        static let editorInset = EdgeInsets(top: 8, leading: 5, bottom: 8, trailing: 5)
        /// Room at the end of the page so its last lines can scroll clear
        /// of the Writer bar.
        static let writerBarClearance: CGFloat = 96
        /// The Writer's tint line beside a draft that isn't the creator's yet.
        static let draftRuleOpacity: Double = 0.6
    }

    // MARK: Lines and states

    enum Stroke {
        /// Separators and borders.
        static let hairline: CGFloat = 1
    }

    enum Emphasis {
        /// A disabled control's content. Clearly off, still legible.
        static let disabled: Double = 0.45
        /// A disabled text-only button: dimmer, since it has no fill or
        /// border to lose.
        static let disabledQuiet: Double = 0.3
    }

    // MARK: Stage Track (Idea → Published, the app's signature)

    // MARK: Widgets

    enum Widget {
        /// The Stage Track's height in a widget.
        static let trackHeight: CGFloat = 6
        /// Tinted, clear and Lock Screen widgets have no color to say which
        /// stage is current, so the current segment is taller.
        static let trackCurrentHeight: CGFloat = 10
        /// Stages still to come, when the widget has no color.
        static let upcomingOpacity: Double = 0.3
        /// The Lock Screen track is thinner.
        static let accessoryTrackHeight: CGFloat = 4
        static let accessoryTrackCurrentHeight: CGFloat = 7
    }

    enum StageTrack {
        /// The thin line under a row.
        static let compactHeight: CGFloat = 3
        /// The track above the stage name.
        static let regularHeight: CGFloat = 6
        /// The bar inside each 44 pt target of the interactive track.
        static let interactiveHeight: CGFloat = 8
        /// Gap between segments.
        static let gap: CGFloat = 3
    }

    // MARK: Motion (design-tokens.ts `motion` + `easing`)

    enum Motion {
        static let fast: Double = 0.15
        static let base: Double = 0.20
        static let slow: Double = 0.25
        /// Larger moves: the launch screen leaving, things settling into place.
        static let settle: Double = 0.45

        /// premiumOut cubic-bezier(0.16, 1, 0.3, 1): content settling into place.
        static let premiumOut = Animation.timingCurve(0.16, 1, 0.3, 1, duration: settle)
        /// overshoot cubic-bezier(0.34, 1.56, 0.64, 1): things that should "land". Use sparingly.
        static let overshoot = Animation.timingCurve(0.34, 1.56, 0.64, 1, duration: 0.5)
        /// soft cubic-bezier(0.25, 0.1, 0.25, 1): ambient motion.
        static let soft = Animation.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.6)
        /// Default for taps, toggles and list changes.
        static let snappy = Animation.snappy(duration: 0.25)
        /// A pressed button gives a little (scale), or only dims under
        /// Reduce Motion.
        static let pressedScale: CGFloat = 0.97
        static let pressedOpacity: Double = 0.9

        /// One sweep of the presence pill's shimmer ("Writer is drafting…").
        static let shimmer: Double = 1.8
        /// One breath of the presence pill's fade, used under Reduce Motion.
        static let breathe: Double = 1.4
        /// The lowest opacity the Reduce Motion fade reaches.
        static let breatheFloor: Double = 0.55

        /// How long a load runs before its skeleton appears. Shorter loads
        /// show nothing, so a fast one never flashes (DESIGN.md rule 9).
        static let skeletonDelay: Duration = .milliseconds(200)

        /// How long a saved item shows its done state before the next one
        /// takes its place (the lesson pager).
        static let doneHold: Duration = .milliseconds(1200)

        /// How long typing pauses before the script page takes in the new
        /// text (word counts, the Writer, autosave's countdown).
        static let typingSettle: Duration = .milliseconds(250)

        /// How long a dismissed or accepted proposal can be taken back
        /// before the decision is final.
        static let undoWindow: Duration = .seconds(5)

        /// How long a dragged card rests near the board's edge before the
        /// board pages to the next stage. Long enough that passing through
        /// doesn't page.
        static let dragEdgeDwell: Duration = .milliseconds(450)

        /// Respect Reduce Motion: pass the environment value in.
        /// A Stage Track drawing itself in, left to right, the first time a
        /// new video appears (the first run's idea).
        static let trackDraw: Double = 0.9
        static let trackDrawIn = Animation.timingCurve(0.16, 1, 0.3, 1, duration: trackDraw)

        static func standard(reduceMotion: Bool) -> Animation {
            reduceMotion ? .easeInOut(duration: fast) : premiumOut
        }
    }
}

extension Color {
    /// A color that turns to `increasedContrast` when Increase Contrast is
    /// on. Resolved by the system, so every view using the token follows
    /// the setting without reading it itself.
    init(hex: UInt32, increasedContrast: UInt32) {
        #if canImport(UIKit)
        let normal = UIColor(Color(hex: hex))
        let strong = UIColor(Color(hex: increasedContrast))
        self.init(uiColor: UIColor { traits in
            traits.accessibilityContrast == .high ? strong : normal
        })
        #else
        self.init(hex: hex)
        #endif
    }

    /// 0xRRGGBB literal, sRGB.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
