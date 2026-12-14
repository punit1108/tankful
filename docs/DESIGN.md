# Design: picking a system that isn't boring

The brief: a fuel-mileage tracker that stays *engaging*. Fuel logs are the
definition of a boring utility, so the design has to do real work. Here is
what the research turned up and what Tankful uses.

## The contenders

| System | What it is | Verdict for Tankful |
|---|---|---|
| **Material 3 Expressive** (Google, 2025) | Material 3 plus bolder colour, big shape contrast, springy motion and emphasized type. Shipped across Pixel and Google apps from Android 16. | **Foundation.** The only option backed by published usability research (below). Built for "energetic, playful, friendly" without becoming a toy. |
| **Liquid Glass** (Apple, iOS 26) | Translucent, content-aware material across controls, Home Screen, widgets. | **Respect it on iOS, don't fake it.** The iOS widget uses `containerBackground` and `widgetAccentable()` so the system can render it as tinted/clear glass. Imitating glass on Android would look wrong. |
| **Duolingo-style delight** | Gamified design: streaks, rewards, mascot, motion with "a payoff". | **Borrow the payoff moments, skip the guilt.** Celebrate a personal best; never nag about a missed fill-up. |
| **shadcn-style kits** (forui, shadcn_ui for Flutter) | Neutral, minimal, beautifully crafted components. | **Too calm for this brief.** Great for dashboards and admin apps; "tasteful" here would read as "boring". |
| Moon and other niche kits | Community ports of web design systems. | Smaller ecosystems; nothing they add that Expressive lacks. |

### Why Material 3 Expressive

* Google's eye-tracking study across 10 apps found that with Expressive designs,
  older users spotted key interactive elements as fast as younger users, and
  people rated the designs far higher for "energetic", "playful" and "friendly".
  ([Google Design](https://design.google/library/expressive-material-design-google-research))
* A CHI '26 paper from Google argues expressive design pushes past the
  "usability plateau" on both performance and aesthetics. I only saw the abstract.
  ([Google Research](https://research.google/pubs/usability-hasnt-peaked-exploring-how-expressive-design-overcomes-the-usability-plateau/))
* It's in production across Android 16 and Google's own apps.
  ([Android Authority](https://www.androidauthority.com/google-material-3-expressive-features-changes-availability-supported-devices-3556392/))
* Caveat: this is Google's own research, and Google also notes some people prefer
  softer colour. Tankful has a Day theme for that.

**Flutter status (Dec 2026):** Flutter 3.50 moved Material into the `material_ui`
package; an official Expressive implementation is still in progress.
Community packages exist (`material_3_expressive`), but Tankful applies the
Expressive *principles* directly on top of standard Material 3. That keeps it
free of a young dependency and makes it easy to adopt the official version later.

## Tankful's visual language: "Night Drive"

Expressive foundations, dressed as a car's instrument cluster.

* **Colour:** a deep midnight canvas (`#0A0C10`), one electric **volt** accent
  (`#D7FF3C`) for anything good, **ember** (`#FF7A45`) for anything that needs
  attention, **aqua** (`#45D9FF`) for information. The hero gauge stays dark even
  in Day mode, like a real dashboard.
* **Type:** Space Grotesk for numbers and headlines (with tabular figures so
  digits don't jiggle), Inter for body text. Both are bundled under the SIL Open
  Font License.
* **Shape:** 28–32 px card radii, pill buttons and chips, a squircle FAB:
  Expressive's high shape contrast.
* **Motion with a payoff:**
  * the gauge sweeps in with a small overshoot, like a needle settling
  * numbers roll into place like a mechanical odometer
  * trend bars grow in with a stagger
  * cards squish slightly when pressed and spring back
  * a personal best gets confetti
* **Voice:** a few classy pop-culture winks ("Roads? Where we're going, we need
  data.", "Great Scott! A new personal best.", "Smooth operator."). Never more
  than one per screen.
* **Bento stats:** a two-column grid of tiles instead of a table.

## Reference screens (Mobbin)

* [WHOOP widgets](https://mobbin.com/screens/eb710c39-dc18-4cd5-954d-d71b96c42519?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp):
  dark rounded tiles, ring gauges and one big number. Direct inspiration for the
  home-screen widget.
* [Ladder steps widget](https://mobbin.com/screens/4d05053c-e79d-4be8-940f-925a187ae85e?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp):
  sporty neon accent on black, bold display numerals, "vs. yesterday" trend line.
  It's the model for the volt accent and the "6% better than avg" line.
* [Mercedes-Benz trip data](https://mobbin.com/screens/9885fc6e-2b3d-4e30-b5a2-aed13899728f?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp):
  thorough and precise, but a list of numbers. The contrast shows why Tankful
  leads with one big number and puts the rest behind it.

## Other sources

* [Apple: Liquid Glass announcement](https://www.apple.com/newsroom/2025/06/apple-introduces-a-delightful-and-elegant-new-software-design/)
* [Android Developers: benefits of expressive design](https://developer.android.com/design/ui/wear/guides/get-started/benefits)
* [LottieFiles: Duolingo case study](https://lottiefiles.com/case-studies/duolingo)
* [UXPin: mobile app design examples 2026](https://www.uxpin.com/studio/blog/mobile-app-design-examples)
* [Mantlr: free mobile UI kits](https://mantlr.com/blog/free-mobile-ui-kits) (kits built for pre-Expressive Material or iOS 17 now look dated)
* [Muzli: Figma UI kits and design systems for 2026](https://muz.li/blog/best-figma-ui-kits-and-design-systems-for-2026/)
* [pub.dev: forui](https://pub.dev/packages/forui), [shadcn_ui](https://pub.dev/packages/shadcn_ui), [material_3_expressive](https://pub.dev/packages/material_3_expressive)
