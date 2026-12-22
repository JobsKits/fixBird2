//
//  DemoGate.swift
//  啄木鸟维修平台接入示例
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Foundation

/// 与 macOS 共用 ServiceMode.swift。网络失败时保留正式登录流程。
func allowDemo(origin: URL) async -> Bool {
    let mode = try? await ServiceMode.read(origin: origin)
    return mode == .demo
}
