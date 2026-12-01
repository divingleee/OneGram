//
//  MetricToggles.swift
//  OneGram
//
//  【View 层】「显示图标 + 5 个指标」这一组开关。
//
//  注意：这里只输出「内容」，不套外面的容器（VStack / Form Section），
//  由调用方决定排版。
//

import SwiftUI

struct MetricToggles: View {

    @ObservedObject var settings: AppSettings

    var body: some View {
        Group {
            Toggle("显示图标", isOn: $settings.showMenuBarIcon)
            ForEach(MetricType.allCases) { metric in
                Toggle(metric.title, isOn: settings.binding(for: metric))
            }
        }
    }
}
