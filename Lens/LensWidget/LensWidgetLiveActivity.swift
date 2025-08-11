//
//  LensWidgetLiveActivity.swift
//  LensWidget
//
//  Created by Ying Huang on 26/07/2025.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct LensWidgetAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var emoji: String
    }

    // Fixed non-changing properties about your activity go here!
    var name: String
}

struct LensWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LensWidgetAttributes.self) { context in
            // Lock screen/banner UI goes here
            VStack {
                Text("Hello \(context.state.emoji)")
            }
            .activityBackgroundTint(Color.cyan)
            .activitySystemActionForegroundColor(Color.black)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here.  Compose the expanded UI through
                // various regions, like leading/trailing/center/bottom
                DynamicIslandExpandedRegion(.leading) {
                    Text("Leading")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Trailing")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Bottom \(context.state.emoji)")
                    // more content
                }
            } compactLeading: {
                Text("L")
            } compactTrailing: {
                Text("T \(context.state.emoji)")
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "http://www.apple.com"))
            .keylineTint(Color.red)
        }
    }
}

extension LensWidgetAttributes {
    fileprivate static var preview: LensWidgetAttributes {
        LensWidgetAttributes(name: "World")
    }
}

extension LensWidgetAttributes.ContentState {
    fileprivate static var smiley: LensWidgetAttributes.ContentState {
        LensWidgetAttributes.ContentState(emoji: "😀")
     }
     
     fileprivate static var starEyes: LensWidgetAttributes.ContentState {
         LensWidgetAttributes.ContentState(emoji: "🤩")
     }
}

//#Preview("Notification", as: .content, using: LensWidgetAttributes.preview) {
//   LensWidgetLiveActivity()
//} contentStates: {
//    LensWidgetAttributes.ContentState.smiley
//    LensWidgetAttributes.ContentState.starEyes
//}
