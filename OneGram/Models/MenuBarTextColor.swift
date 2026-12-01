//
//  MenuBarTextColor.swift
//  OneGram
//
//  【Model 层】菜单栏文字颜色选项。
//  原始值（rawValue）会存进 UserDefaults。
//

import Foundation

enum MenuBarTextColor: String, CaseIterable, Identifiable {
    case white
    case black

    var id: String { rawValue }

    // 展示给用户的中文名（偏好设置里用）。
    var title: String {
        switch self {
        case .white: return "白色"
        case .black: return "黑色"
        }
    }
}
