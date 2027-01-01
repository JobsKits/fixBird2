//
//  UILabel+字体颜色渐变.swift
//  JobsByUIKit
//
//  Created by Jobs on 2026年5月13日，星期三.
//

#if os(OSX)
import AppKit
#elseif os(iOS) || os(tvOS)
import UIKit
#endif
import JobsSwiftDSL          // 链式配置扩展
import JobsByQuartzCore      // 图层与动画封装
import JobsSwiftBaseDefines  // 基础常量与系统工具

extension UILabel {

    public func jobs_setGradientText(
        colors: [UIColor],
        direction: JobsGradientDirection = .leftToRight
    ) {
        guard let text,
              !text.isEmpty else {
            return
        }
        layer.sublayers?.removeAll(where: {
            $0 is CAGradientLayer
        })
        layer.addSublayer(
            CAGradientLayer().byFrame(bounds)
                .byColors(colors.map(\.cgColor))
                .byStartPoint(direction.points.start)
                .byEndPoint(direction.points.end)
                .byMask(
                    CATextLayer().byString(text)
                        .byFont(font)
                        .byFontSize(font.pointSize)
                        .byAlignmentMode(.center)
                        .byContentsScale(UIScreen.main.scale)))
        byTextColor(JobsCor.clear)
    }
}
