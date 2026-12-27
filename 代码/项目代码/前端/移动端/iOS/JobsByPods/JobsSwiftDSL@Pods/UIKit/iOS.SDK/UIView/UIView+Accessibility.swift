//
//  UIView+Accessibility.swift
//  JobsSwiftDSL
//
//  Created by Jobs on 2026年10月5日，星期一.
//

import UIKit

public extension UIView {

    @discardableResult
    func byIsAccessibilityElement(_ isElement: Bool) -> Self {
        isAccessibilityElement = isElement
        return self
    }

    @discardableResult
    func byAccessibilityLabel(_ label: String?) -> Self {
        accessibilityLabel = label
        return self
    }

    @discardableResult
    func byAccessibilityValue(_ value: String?) -> Self {
        accessibilityValue = value
        return self
    }

    @discardableResult
    func byAccessibilityTraits(_ traits: UIAccessibilityTraits) -> Self {
        accessibilityTraits = traits
        return self
    }
}
