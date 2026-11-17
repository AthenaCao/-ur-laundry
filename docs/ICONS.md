# Custom Icons — Setup

`LaundryIcon.swift` defines icon slots for custom artwork. Until artwork is added,
every slot shows an SF Symbol fallback and the app looks identical to before.
Nothing breaks while art is missing.

## Icon slots

| Case | Asset name in xcassets | SF Symbol fallback | Used in |
|------|------------------------|--------------------|---------|
| `washer` | `icon-washer` | `washer` | `MachineRow` (washer machines) |
| `dryer` | `icon-dryer` | `dryer` | `MachineRow` (dryer machines) |
| `logo` | `logo` | `washer` | `SignInView` (96 pt logo) |
| `notificationsOff` | `icon-notifications-off` | `bell.slash.fill` | `NotificationsDisabledBanner` |

## Adding custom artwork

1. Export the image from Figma as a **PDF** (vector) or **PNG @1x/2x/3x**.
2. In Xcode, open **Assets.xcassets**.
3. Click **+** → **New Image Set**.
4. Name it exactly as shown in the **Asset name** column above
   (e.g. `icon-washer`).
5. Drag your image into the appropriate scale slot(s).
6. Build and run — `LaundryIconView` will automatically switch from the SF Symbol
   to your artwork because `LaundryIcon.hasCustomArt` checks `UIImage(named:)` at
   runtime.

## Adding a new icon slot

1. Add a case to `LaundryIcon` in `LaundryIcon.swift` with a raw value that matches
   the intended asset name.
2. Add a `fallbackSymbol` case returning an appropriate SF Symbol name.
3. Use `LaundryIconView(icon: .yourCase, size: N)` wherever the icon is needed.
4. Add the slot to the table above.
