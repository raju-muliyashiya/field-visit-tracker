# Fieldline design system

## Design direction

Fieldline is a calm, high-contrast field productivity tool. It prioritizes outdoor legibility, quick one-handed actions and unambiguous synchronization status. Surfaces are light, borders are crisp and color is reserved for actions and status. The interface uses Material 3 behavior with a custom visual language.

The product name is **Fieldline**. The dashboard pairs the name with the current date and a short local-first assurance.

## Color palette

| Token | HEX | Use |
|---|---|---|
| `ink` | `#14213D` | Primary text and strong headers |
| `inkMuted` | `#5B6677` | Supporting text |
| `canvas` | `#F3F5F1` | Application background |
| `surface` | `#FFFFFF` | Cards and form controls |
| `surfaceMuted` | `#E9EDE7` | Secondary fills and disabled controls |
| `border` | `#D5DCD4` | Hairlines and control borders |
| `primary` | `#0B6E69` | Primary actions and selected controls |
| `primaryDark` | `#07524F` | High-emphasis secondary color |
| `primarySoft` | `#DDF1EE` | Selected and assurance backgrounds |
| `pending` | `#9A6700` | Pending status text and icon |
| `pendingSoft` | `#FFF1CC` | Pending status background |
| `synced` | `#237A57` | Synced status text and icon |
| `syncedSoft` | `#DDF3E8` | Synced status background |
| `failed` | `#B42318` | Failed status text and icon |
| `failedSoft` | `#FDE7E4` | Failed status background |
| `syncing` | `#2F5DA8` | Active sync text and icon |
| `syncingSoft` | `#E3ECFA` | Active sync background |
| `focus` | `#2F6FED` | General focus tint |

Status colors always appear with an icon and text label. Color alone never communicates state.

## Typography

The application uses the platform text family through Material 3 `TextTheme`. This avoids a network font dependency and preserves native rendering.

| Role | Size | Weight | Line height |
|---|---:|---:|---:|
| Display | 32 | 700 | 38 |
| Headline | 24 | 700 | 30 |
| Title | 18 | 700 | 24 |
| Body | 16 | 400 | 24 |
| Body strong | 16 | 600 | 24 |
| Label | 14 | 600 | 20 |
| Caption | 12 | 500 | 16 |

The small uppercase Fieldline wordmark uses wider letter spacing for hierarchy.

## Spacing system

All layout uses a 4-point grid.

| Token | Value |
|---|---:|
| `xs` | 4 |
| `sm` | 8 |
| `md` | 12 |
| `lg` | 16 |
| `xl` | 24 |
| `xxl` | 32 |
| `xxxl` | 48 |

Screen padding is 16 on compact widths and 24 from 700 logical pixels. Sections use 24 vertical spacing. Related controls use 12.

## Radius and elevation

- Small controls use a 12 radius.
- Cards use a 16 radius.
- Summary panels use a 20 radius.
- The primary button uses a 14 radius.
- Status badges use a pill radius.
- Cards use a one-pixel border and no shadow.
- The interface avoids decorative elevation and gradients.

## Component specifications

### Primary button

The button is 52 high, uses the primary color, white 16-pixel semibold text and a leading icon when the action benefits from one. It shows a 20-pixel progress indicator while busy, disables interaction and keeps its width stable. The 150-millisecond content transition becomes immediate when the platform disables animations.

### Text fields

Single-line fields are at least 56 high, use a 12 radius, a visible label, a one-pixel border and 16-pixel input text. Focused fields use a two-pixel primary border. Error text sits below the field and remains associated with the control.

### Outcome selector

The outcome uses a Material dropdown with the same field dimensions. Each option pairs a recognizable icon with its label. The selected label remains visible when the menu is closed.

### Status badge

Badges are at least 28 high, use a pill radius, a 16-pixel icon and 12-pixel semibold text. Pending uses a clock, synced uses a check and failed uses an error icon.

### Visit card

The card has 16-pixel padding and a one-pixel border. The first row contains the shop name and status badge and wraps when needed. The second row shows the outcome with an icon. The optional note preview is limited to two lines. The footer shows local visit time and retry count when relevant.

### Sync summary

The summary is a compact panel with an overall state, counts for pending, synced and failed visits and one manual synchronization action. Counts cover all stored visits, while the visit list and total count remain limited to today. A progress indicator appears during active synchronization.

### Empty state

The empty state uses a storefront icon, a short title, one sentence of guidance and the Add Visit action. It appears as a centered panel in the list area.

### Loading and error states

Initial loading uses a centered progress indicator with a short label. Refresh loading uses the pull-to-refresh indicator. Errors use a neutral icon, plain-language text and a retry action. An inline banner appears when a stream refresh fails but saved visits are still available.

## Screen layouts

### Today's Visits

The dashboard uses a scrollable column.

1. The header contains the Fieldline wordmark, current date and local-first assurance.
2. The summary area contains today's total and the synchronization panel.
3. A prominent Add Visit button spans the content width on compact screens.
4. A section header identifies today's visits and states that they are newest first.
5. Visit cards appear newest first.

From 700 pixels, the total and synchronization panel sit side by side, the Add Visit action aligns to the right and content remains centered at a maximum width of 760.

### Log a Visit

The app bar contains a back action and the title **Log a visit**. The body is one form constrained to 640 pixels. Shop Name appears first, Outcome second and Note third. A local-save assurance appears above the Save Visit button. The scrollable body and keyboard inset padding keep the action reachable.

## Form behavior

- Shop Name trims surrounding whitespace and requires 2 to 80 characters.
- Outcome is required and must be one of the four domain values.
- Note is optional, trims surrounding whitespace and allows at most 500 characters.
- The note field grows from four to six lines.
- Validation runs on submit and then updates each field after interaction.
- The Save Visit button disables while local persistence is running.
- A successful save shows a dashboard snackbar stating that the visit is saved on this device.
- A local failure keeps the form open and shows a retryable message.

## Synchronization status design

| State | Icon | Label | Meaning |
|---|---|---|---|
| Pending | Clock | Pending | Saved locally and waiting |
| Synced | Check circle | Synced | Confirmed by the endpoint |
| Failed | Error outline | Retry required | Preserved locally after a failed attempt |

Failed cards include the attempt count. The summary border accent and icon follow the most urgent state. Manual synchronization remains available whenever any stored visit is unsynced.

## Responsive behavior

- The minimum supported width is 320 logical pixels.
- Content uses safe areas and a maximum width of 760.
- Cards use flexible rows and wrapping text.
- The form uses keyboard-aware scrolling and avoids a fixed bottom action.
- Tablet and desktop windows retain the same two-screen flow with wider margins.

## Accessibility

- Interactive targets are at least 48 by 48 logical pixels.
- Body text meets WCAG AA contrast on its surface.
- The back action has a tooltip.
- Status badges expose one readable semantic label and are not color-only.
- Status counts expose combined count and label semantics.
- Focus order follows the visual order.
- Text scaling is supported through Flutter's text scaler with wrapping instead of clipping.
- Motion is limited to a short button state transition and respects the platform animation preference.
