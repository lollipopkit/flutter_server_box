//
//  StatusWidgetBundle.swift
//  StatusWidget (macOS)
//
//  The same two widgets the iPhone has — `StatusWidgetSmall` and
//  `StatusWidgetMedium`, compiled from `ios/StatusWidget` — without the Live
//  Activity, which is iOS's. The Lock Screen families are left out of the small
//  widget by `StatusWidget.swift` itself.
//

import SwiftUI
import WidgetKit

@main
struct StatusWidgetBundle: WidgetBundle {
    var body: some Widget {
        StatusWidgetSmall()
        StatusWidgetMedium()
    }
}
