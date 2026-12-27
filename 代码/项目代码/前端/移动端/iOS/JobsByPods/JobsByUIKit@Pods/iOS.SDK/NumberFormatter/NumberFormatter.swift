//
//  NumberFormatter.swift
//  JobsByUIKit
//
//  Created by Jobs on 2026年5月13日，星期三.
//

import Foundation
import JobsSwiftDSL    // 链式配置扩展
import JobsSwiftBlock  // 闭包类型封装

extension NumberFormatter {

    /// 统一入口：NumberFormatter.make { $0.byNumberStyle(...).byLocale(...) }
    public static func make(_ configure: jobsByNumberFormatterBlock) -> NumberFormatter {
        let formatter = NumberFormatter()
        configure(formatter)
        return formatter
    }
}
